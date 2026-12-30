//! The connection to a match, from the menu to the end. Reading and preparing snapshots
//! happens on its own threads, so the game never waits for the network.

use crate::GameSim;
use crate::snapshot::{Snapshot, SnapshotMaker, ViewSettings};
use crate::terrain;
use godot::classes::Image;
use godot::classes::image::Format;
use godot::prelude::*;
use hb_net::{
    ClientMessage, Lobby, LobbyChange, PORT, Playout, Search, Sender, Server, ServerMessage, Start,
    connect,
};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{Command, Kind, Map, MapId, Mode};
use std::net::{SocketAddr, ToSocketAddrs};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, mpsc};
use std::time::{Duration, Instant};

#[derive(Clone, Copy, PartialEq, Default)]
enum Phase {
    #[default]
    Offline,
    Connecting,
    InLobby,
    Playing,
}

#[derive(Default)]
struct State {
    phase: Phase,
    /// Why the connection ended or never happened.
    error: String,
    me: u32,
    lobby: Option<Lobby>,
    sender: Option<Arc<Sender>>,
    game: Option<Arc<Running>>,
}

/// A match, as the client's threads and the game share it.
pub struct Running {
    pub start: Start,
    pub map: Map,
    latest: Mutex<Arc<Snapshot>>,
    settings: Mutex<ViewSettings>,
    sender: Arc<Sender>,
}

impl Running {
    pub fn latest(&self) -> Arc<Snapshot> {
        lock(&self.latest).clone()
    }

    pub fn send(&self, command: Command) {
        self.sender.send(&ClientMessage::Command(command));
    }

    pub fn change_settings(&self, change: impl FnOnce(&mut ViewSettings)) {
        change(&mut lock(&self.settings));
    }
}

#[derive(Default)]
struct Link {
    state: Mutex<State>,
    is_closed: AtomicBool,
}

fn lock<T>(mutex: &Mutex<T>) -> MutexGuard<'_, T> {
    mutex.lock().expect("the client thread has crashed")
}

/// Host, find, join and leave matches.
#[derive(GodotClass)]
#[class(init, base = RefCounted)]
struct Session {
    link: Arc<Link>,
    server: Option<Server>,
    search: Option<Search>,
    /// Changes with every new match.
    game: Option<Gd<GameSim>>,
}

#[godot_api]
impl Session {
    #[constant]
    const OFFLINE: i64 = Phase::Offline as i64;
    #[constant]
    const CONNECTING: i64 = Phase::Connecting as i64;
    #[constant]
    const IN_LOBBY: i64 = Phase::InLobby as i64;
    #[constant]
    const PLAYING: i64 = Phase::Playing as i64;

    #[constant]
    const MODE_RTS: i64 = Mode::Rts as i64;
    #[constant]
    const MODE_LANES: i64 = Mode::Lanes as i64;
    #[constant]
    const MODE_BATTLE: i64 = Mode::Battle as i64;

    #[constant]
    const PORT: i64 = PORT as i64;

    #[func]
    fn phase(&self) -> i64 {
        lock(&self.link.state).phase as i64
    }

    /// Why the last connection ended. Empty if the player wanted it.
    #[func]
    fn error(&self) -> GString {
        GString::from(&lock(&self.link.state).error)
    }

    /// Start a server and join it. Others only find it if it is `public`.
    #[func]
    fn host(&mut self, name: GString, public: bool, mode: i64) {
        self.leave();
        match Server::start(public, mode_from(mode)) {
            Ok(server) => {
                self.join_address(Ok(server.address()), name.to_string());
                self.server = Some(server);
            }
            Err(error) => lock(&self.link.state).error = format!("Could not host: {error}"),
        }
    }

    /// `address` is a name or number, optionally with a port.
    #[func]
    fn join(&mut self, address: GString, name: GString) {
        self.leave();
        let address = address.to_string();
        let address = address.trim();
        let full = if address.contains(':') {
            address.to_string()
        } else {
            format!("{address}:{PORT}")
        };
        self.join_address(Err(full), name.to_string());
    }

    #[func]
    fn leave(&mut self) {
        self.link.is_closed.store(true, Ordering::Relaxed);
        if let Some(sender) = lock(&self.link.state).sender.take() {
            sender.close();
        }
        self.link = Arc::default();
        self.game = None;
        self.server = None;
    }

    /// The running match, or null. It is a new one for every match.
    #[func]
    fn game(&mut self) -> Option<Gd<GameSim>> {
        let running = {
            let state = lock(&self.link.state);
            state.game.clone().filter(|_| state.phase == Phase::Playing)
        };
        let Some(running) = running else {
            self.game = None;
            return None;
        };
        let is_same = |game: &Gd<GameSim>| Arc::ptr_eq(&game.bind().running, &running);
        if !self.game.as_ref().is_some_and(is_same) {
            self.game = Some(GameSim::create(running));
        }
        self.game.clone()
    }

    /// Matches in the local network. Call this regularly while the list is visible.
    #[func]
    fn search(&mut self) -> Array<VarDictionary> {
        if self.search.is_none() {
            self.search = Search::new().ok();
        }
        let Some(search) = &mut self.search else {
            return Array::new();
        };
        let found = search.poll().iter().map(|found| {
            vdict! {
                "address": found.address.to_string(),
                "host": found.host.as_str(),
                "players": found.players as i64,
                "mode": found.mode as i64,
                "is_playing": found.is_playing,
                "fits": found.fits,
            }
        });
        found.collect()
    }

    /// Empty while there is none, otherwise: mode, map, fog, is_host, can_start, slots.
    #[func]
    fn lobby(&self) -> VarDictionary {
        let state = lock(&self.link.state);
        let Some(lobby) = &state.lobby else {
            return VarDictionary::new();
        };
        let has = |team| lobby.slots.iter().any(|slot| slot.team == team);
        let slots: Array<VarDictionary> = lobby
            .slots
            .iter()
            .map(|slot| {
                vdict! {
                    "name": slot.name.as_str(),
                    "team": slot.team as i64,
                    "commander": slot.commander as i64,
                    "is_bot": slot.client.is_none(),
                    "is_me": slot.client == Some(state.me),
                    "is_host": slot.client == Some(lobby.host),
                }
            })
            .collect();
        vdict! {
            "mode": lobby.mode as i64,
            "map": lobby.map as i64,
            "fog": lobby.fog,
            "turrets": lobby.rules.turrets,
            "repair_pads": lobby.rules.repair_pads,
            "is_host": lobby.host == state.me,
            "can_start": has(0) && has(1),
            "slots": slots,
        }
    }

    #[func]
    fn map_names(&self) -> PackedStringArray {
        let names = MapId::ALL.iter().map(|map| map.layout().name);
        names.map(GString::from).collect()
    }

    /// Small picture of a map from above, for the menu.
    #[func]
    fn map_picture(&self, map: i64) -> Option<Gd<Image>> {
        let layout = MapId::ALL[map as usize].layout();
        let (width, height) = terrain::picture_size(layout.size);
        let data = terrain::picture(layout, layout.build().ground());
        Image::create_from_data(
            width as i32,
            height as i32,
            false,
            Format::RGB8,
            &PackedByteArray::from(data),
        )
    }

    /// Port of the own server, or 0.
    #[func]
    fn port(&self) -> i64 {
        self.server
            .as_ref()
            .map_or(0, |server| server.port() as i64)
    }

    #[func]
    fn set_team(&self, slot: i64, team: i64) {
        let (slot, team) = (slot as u8, team as u8);
        self.change(LobbyChange::Team { slot, team });
    }

    /// `commander` is a unit kind, like `GameSim.BARROW`.
    #[func]
    fn set_commander(&self, slot: i64, commander: i64) {
        let commander = Kind::ALL[commander as usize];
        let slot = slot as u8;
        self.change(LobbyChange::Commander { slot, commander });
    }

    #[func]
    fn set_mode(&self, mode: i64) {
        self.change(LobbyChange::Mode(mode_from(mode)));
    }

    #[func]
    fn set_map(&self, map: i64) {
        self.change(LobbyChange::Map(MapId::ALL[map as usize]));
    }

    #[func]
    fn set_fog(&self, fog: bool) {
        self.change(LobbyChange::Fog(fog));
    }

    /// Whether commanders may build turrets.
    #[func]
    fn set_turrets(&self, on: bool) {
        self.change(LobbyChange::Turrets(on));
    }

    #[func]
    fn set_repair_pads(&self, on: bool) {
        self.change(LobbyChange::RepairPads(on));
    }

    #[func]
    fn add_bot(&self, team: i64) {
        self.change(LobbyChange::AddBot(team as u8));
    }

    #[func]
    fn remove(&self, slot: i64) {
        self.change(LobbyChange::Remove(slot as u8));
    }

    #[func]
    fn start(&self) {
        self.change(LobbyChange::Start);
    }

    #[func]
    fn back_to_lobby(&self) {
        self.change(LobbyChange::BackToLobby);
    }
}

fn mode_from(mode: i64) -> Mode {
    match mode {
        Session::MODE_LANES => Mode::Lanes,
        Session::MODE_BATTLE => Mode::Battle,
        _ => Mode::Rts,
    }
}

impl Session {
    fn change(&self, change: LobbyChange) {
        if let Some(sender) = &lock(&self.link.state).sender {
            sender.send(&ClientMessage::Lobby(change));
        }
    }

    /// The address is either known or still has to be looked up.
    fn join_address(&mut self, address: Result<SocketAddr, String>, name: String) {
        let link = Arc::new(Link::default());
        lock(&link.state).phase = Phase::Connecting;
        self.link = link.clone();
        std::thread::Builder::new()
            .name("client".into())
            .spawn(move || {
                let error = run(&link, address, &name);
                let mut state = lock(&link.state);
                *state = State::default();
                if !link.is_closed.load(Ordering::Relaxed) {
                    state.error = error;
                }
            })
            .expect("the system can start a thread");
    }
}

impl Drop for Session {
    fn drop(&mut self) {
        self.leave();
    }
}

/// Follow the server until the connection ends. Returns why.
fn run(link: &Link, address: Result<SocketAddr, String>, name: &str) -> String {
    let address = match address {
        Ok(address) => address,
        Err(text) => {
            let found = text.to_socket_addrs().ok();
            match found.and_then(|mut all| all.find(SocketAddr::is_ipv4)) {
                Some(address) => address,
                None => return format!("There is no computer called {text}."),
            }
        }
    };
    let (sender, mut receiver) = match connect(address, name) {
        Ok(connection) => connection,
        Err(error) => return format!("No answer from {address} ({error})."),
    };
    let sender = Arc::new(sender);
    lock(&link.state).sender = Some(sender.clone());

    // Reading on another thread tells when messages really arrive.
    let (inbox, messages) = mpsc::channel();
    let reader = std::thread::Builder::new().name("client reader".into());
    let reader = reader.spawn(move || {
        while let Ok(message) = receiver.receive() {
            if inbox.send((Instant::now(), message)).is_err() {
                break;
            }
        }
    });
    if let Err(error) = reader {
        return error.to_string();
    }

    let mut refusal = None;
    let mut playing: Option<Playing> = None;
    for (arrival, message) in messages {
        // The game may have left in the meantime.
        if link.is_closed.load(Ordering::Relaxed) {
            break;
        }
        match message {
            ServerMessage::Welcome(id) => lock(&link.state).me = id,
            ServerMessage::Refused(reason) => refusal = Some(reason),
            ServerMessage::Lobby(lobby) => {
                let mut state = lock(&link.state);
                if !lobby.is_playing {
                    state.phase = Phase::InLobby;
                    state.game = None;
                    playing = None;
                }
                state.lobby = Some(lobby);
            }
            ServerMessage::Start(start) => playing = Some(Playing::new(start)),
            ServerMessage::Player(me) => {
                if let Some(playing) = &mut playing {
                    playing.me = me;
                }
            }
            ServerMessage::Team(update) => {
                if let Some(playing) = &mut playing {
                    playing.known.apply(*update);
                    playing.show(link, &sender, arrival);
                }
            }
        }
    }
    sender.close();
    refusal.unwrap_or("The connection to the host was lost.".into())
}

/// What the client thread needs during a match.
struct Playing {
    /// Until the first snapshot is ready.
    fresh: Option<(Start, Map)>,
    running: Option<Arc<Running>>,
    maker: SnapshotMaker,
    known: Known,
    me: PlayerView,
    playout: Playout,
}

impl Playing {
    fn new(start: Start) -> Self {
        let map = start.setup.map.layout().build();
        let team = start.setup.seats[start.you as usize].team;
        Self {
            maker: SnapshotMaker::new(
                map.ground().clone(),
                map.size(),
                match start.setup.mode {
                    Mode::Battle => Vec::new(),
                    _ => vec![map.fountain(0), map.fountain(1)],
                },
                team,
                start.you,
            ),
            fresh: Some((start, map)),
            running: None,
            known: Known::default(),
            me: PlayerView::default(),
            playout: Playout::new(),
        }
    }

    fn show(&mut self, link: &Link, sender: &Arc<Sender>, arrival: Instant) {
        let (due, delay) = self.playout.arrived(self.known.now.tick, arrival);
        let settings = self.running.as_ref().map(|r| lock(&r.settings).clone());
        let settings = settings.unwrap_or_default();
        let snapshot = self
            .maker
            .make(&self.known, &self.me, &settings, due, delay);
        let snapshot = Arc::new(snapshot);
        // Hold back what came early, for an even rhythm.
        let time = due + Duration::from_secs_f32(delay);
        std::thread::sleep(time.saturating_duration_since(Instant::now()));
        if let Some(running) = &self.running {
            *lock(&running.latest) = snapshot;
        } else if let Some((start, map)) = self.fresh.take() {
            let running = Arc::new(Running {
                start,
                map,
                latest: Mutex::new(snapshot),
                settings: Mutex::default(),
                sender: sender.clone(),
            });
            self.running = Some(running.clone());
            let mut state = lock(&link.state);
            state.game = Some(running);
            state.phase = Phase::Playing;
        }
    }
}
