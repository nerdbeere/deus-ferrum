//! The connection to a match, from the menu to the end. Reading and preparing snapshots
//! happens on its own threads, so the game never waits for the network.

use crate::GameSim;
use crate::snapshot::{Snapshot, SnapshotMaker, ViewSettings, shade};
use godot::prelude::*;
use hb_net::{
    Channel, ChatLine, ClientMessage, Lobby, LobbyChange, MAX_PER_TEAM, PORT, Pause, Performance,
    Playout, Room, RoomList, Search, Sender, Server, ServerMessage, Start, connect, list_rooms,
};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{
    Command, Company, Gifts, Kind, MOST_SAVED, Map, MapId, Mission, MissionId, Mode, Skill,
    TeamRule,
};
use std::io::ErrorKind;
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
    /// What friends need to join, in a match on the internet.
    code: String,
    /// The connection was lost and is being made again.
    is_returning: bool,
    /// With the time when it arrived.
    lobby: Option<(Lobby, Instant)>,
    sender: Option<Arc<Sender>>,
    game: Option<Arc<Running>>,
}

/// A match, as the client's threads and the game share it.
pub struct Running {
    pub start: Start,
    pub map: Map,
    latest: Mutex<Arc<Snapshot>>,
    settings: Mutex<ViewSettings>,
    connection: Mutex<Connection>,
    /// The match stands still: who wanted it, and when it goes on by itself.
    pause: Mutex<Option<(u8, Option<Instant>)>>,
    /// What the interface has not shown yet.
    chat: Arc<Mutex<Vec<ChatLine>>>,
    sender: Arc<Sender>,
    /// The end of the countdown.
    pub begins: Instant,
}

/// How good the connection is during a match.
#[derive(Clone, Copy, Default)]
pub struct Connection {
    /// Milliseconds there and back.
    pub ping: Option<u32>,
    /// How often the picture stood still because an update was late.
    pub stalls: u32,
    pub longest_stall: Duration,
}

impl Running {
    pub fn pause(&self) -> Option<(u8, Option<Instant>)> {
        *lock(&self.pause)
    }

    pub fn set_pause(&self, wanted: bool) {
        self.sender.send(&ClientMessage::Pause(wanted));
    }

    pub fn write(&self, channel: Channel, text: String) {
        self.sender.send(&ClientMessage::Chat { channel, text });
    }

    /// The lines since the last call.
    pub fn take_chat(&self) -> Vec<ChatLine> {
        std::mem::take(&mut *lock(&self.chat))
    }

    pub fn latest(&self) -> Arc<Snapshot> {
        lock(&self.latest).clone()
    }

    pub fn connection(&self) -> Connection {
        *lock(&self.connection)
    }

    /// `None` takes back what was shared.
    pub fn share(&self, performance: Option<Performance>) {
        let performance = performance.map(Box::new);
        self.sender.send(&ClientMessage::Performance(performance));
    }

    pub fn send(&self, command: Command) {
        self.sender.send(&ClientMessage::Command(command));
    }

    pub fn change_settings(&self, change: impl FnOnce(&mut ViewSettings)) {
        change(&mut lock(&self.settings));
    }
}

/// Open rooms of the internet server, asked for now and then.
#[derive(Default)]
struct Browser {
    list: Option<RoomList>,
    ping: Duration,
    /// Why there is no list.
    error: String,
    /// Which server this is about.
    server: String,
    is_asking: bool,
    asked: Option<Instant>,
}

const ASK_ROOMS: Duration = Duration::from_secs(3);
/// How long to try to get back into a match.
const RETURN_TIME: Duration = Duration::from_secs(60);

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
    /// Whether other people cannot reach the own server.
    is_alone: bool,
    internet_server: GString,
    search: Option<Search>,
    rooms: Arc<Mutex<Browser>>,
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
                self.join_address(Ok(server.address()), name.to_string(), Room::Any);
                self.server = Some(server);
                self.is_alone = !public;
            }
            Err(error) => lock(&self.link.state).error = format!("Could not host: {error}"),
        }
    }

    /// `address` is a name or number, optionally with a port.
    #[func]
    fn join(&mut self, address: GString, name: GString) {
        self.leave();
        self.join_address(Err(with_port(&address)), name.to_string(), Room::Any);
    }

    /// Open a room on an internet server. Strangers only find it if it is `open`.
    #[func]
    fn create_room(&mut self, server: GString, name: GString, open: bool) {
        self.leave();
        self.internet_server = server.clone();
        let room = Room::New { is_open: open };
        self.join_address(Err(with_port(&server)), name.to_string(), room);
    }

    #[func]
    fn join_room(&mut self, server: GString, code: GString, name: GString) {
        self.leave();
        self.internet_server = server.clone();
        let room = Room::Code(code.to_string());
        self.join_address(Err(with_port(&server)), name.to_string(), room);
    }

    /// Open rooms of an internet server. Call this regularly while the list is visible.
    /// `error` says why there is no list; `is_known` is false before the first answer.
    #[func]
    fn rooms(&mut self, server: GString) -> VarDictionary {
        let server = with_port(&server);
        let asked = server.clone();
        let mut list = lock(&self.rooms);
        if list.server != server && !list.is_asking {
            *list = Browser {
                server: server.clone(),
                ..Browser::default()
            };
        }
        let is_due = list.asked.is_none_or(|asked| asked.elapsed() > ASK_ROOMS);
        if is_due && !list.is_asking {
            list.is_asking = true;
            let rooms = self.rooms.clone();
            let thread = std::thread::Builder::new().name("room list".into());
            let thread = thread.spawn(move || {
                let answer = find(&server).and_then(|address| {
                    list_rooms(address).map_err(|error| match error.kind() {
                        // The server has said why itself.
                        ErrorKind::Other => error.to_string(),
                        _ => "The server does not answer.".into(),
                    })
                });
                let (list, ping, error) = match answer {
                    Ok(answer) => (Some(answer.list), answer.ping, String::new()),
                    Err(error) => (None, Duration::ZERO, error),
                };
                *lock(&rooms) = Browser {
                    list,
                    ping,
                    error,
                    server,
                    is_asking: false,
                    asked: Some(Instant::now()),
                };
            });
            list.is_asking = thread.is_ok();
        }
        // The answer about another server may still be on its way.
        let known = list.list.as_ref().filter(|_| list.server == asked);
        let rooms: Array<VarDictionary> = known
            .iter()
            .flat_map(|known| &known.rooms)
            .map(|room| {
                vdict! {
                    "code": room.code.as_str(),
                    "host": room.host.as_str(),
                    "people": room.people as i64,
                    "bots": room.bots as i64,
                    "map": room.map as i64,
                    "is_playing": room.is_playing,
                    "minutes": room.seconds as i64 / 60,
                    "is_full": room.people as usize >= 2 * MAX_PER_TEAM,
                }
            })
            .collect();
        vdict! {
            "rooms": rooms,
            "people": known.map_or(0, |known| known.people as i64),
            "ping": list.ping.as_millis() as i64,
            "is_known": known.is_some(),
            "error": if list.server == asked { list.error.as_str() } else { "" },
        }
    }

    /// This can change during a match: if the host leaves, another person is the host.
    #[func]
    fn is_host(&self) -> bool {
        let state = lock(&self.link.state);
        let lobby = state.lobby.as_ref();
        lobby.is_some_and(|(lobby, _)| lobby.host == state.me)
    }

    /// Whether the connection was lost during a match and is being made again.
    #[func]
    fn is_returning(&self) -> bool {
        lock(&self.link.state).is_returning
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
        self.is_alone = false;
        self.internet_server = GString::new();
    }

    /// The address as the player gave it, or empty if this is not an internet server.
    #[func]
    fn internet_server(&self) -> GString {
        self.internet_server.clone()
    }

    /// Leave, and continue with the match of `other`. After this, `other` is offline.
    #[func]
    fn take_over(&mut self, mut other: Gd<Session>) {
        self.leave();
        let mut other = other.bind_mut();
        self.link = std::mem::take(&mut other.link);
        self.server = other.server.take();
        self.is_alone = std::mem::take(&mut other.is_alone);
        self.internet_server = std::mem::take(&mut other.internet_server);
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
    /// While everybody chooses a commander, `is_choosing` is true.
    /// `code` is empty except on the internet; `is_alone` means that nobody can join.
    #[func]
    fn lobby(&self) -> VarDictionary {
        let state = lock(&self.link.state);
        let Some((lobby, _)) = &state.lobby else {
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
                    "skill": slot.skill as i64,
                    "is_me": slot.client == Some(state.me),
                    "is_host": slot.client == Some(lobby.host),
                    "is_locked": slot.is_locked,
                }
            })
            .collect();
        vdict! {
            "mode": lobby.mode as i64,
            "map": lobby.map as i64,
            "fog": lobby.fog,
            "turrets": lobby.rules.turrets,
            "repair_pads": lobby.rules.repair_pads,
            "start_level": lobby.rules.start_level as i64,
            "has_rounds": lobby.rules.has_rounds,
            "is_host": lobby.host == state.me,
            "code": state.code.as_str(),
            "is_alone": self.is_alone,
            "mission": lobby.mission.map_or(-1, |mission| mission.id as i64),
            "has_team_rule": TeamRule::counts_in(
                lobby.mode,
                lobby.slots.len(),
                lobby.mission.is_some(),
            ),
            "has_round_rule": TeamRule::counts_in_rounds(
                lobby.mode,
                lobby.slots.len(),
                lobby.mission.is_some(),
                lobby.rules.has_rounds,
            ),
            "is_open": lobby.is_open,
            "is_choosing": lobby.is_choosing,
            "can_start": has(0) && has(1),
            "slots": slots,
        }
    }

    /// Seconds left to choose a commander, or -1 without a limit.
    #[func]
    fn choice_seconds(&self) -> f32 {
        let state = lock(&self.link.state);
        let left = state.lobby.as_ref().and_then(|(lobby, arrived)| {
            let left = lobby.seconds_left? - arrived.elapsed().as_secs_f32();
            Some(left.max(0.0))
        });
        left.unwrap_or(-1.0)
    }

    #[func]
    fn map_names(&self) -> PackedStringArray {
        let names = MapId::ALL.iter().map(|map| map.layout().name);
        names.map(GString::from).collect()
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

    /// Players always have fog of war. Only the map pictures and films turn it off.
    #[func]
    fn set_fog(&self, fog: bool) {
        self.change(LobbyChange::Fog(fog));
    }

    /// Whether strangers find the room in the list of the server.
    #[func]
    fn set_open(&self, fog: bool) {
        self.change(LobbyChange::Open(fog));
    }

    /// Whether commanders may build turrets.
    #[func]
    fn set_turrets(&self, on: bool) {
        self.change(LobbyChange::Turrets(on));
    }

    /// Level of the commanders at the start, for films and tests.
    #[func]
    fn set_start_level(&self, level: i64) {
        self.change(LobbyChange::StartLevel(level.clamp(1, 12) as u8));
    }

    /// Whether a wave waits until the fight of the last one is over.
    #[func]
    fn set_rounds(&self, on: bool) {
        self.change(LobbyChange::Rounds(on));
    }

    #[func]
    fn set_repair_pads(&self, on: bool) {
        self.change(LobbyChange::RepairPads(on));
    }

    /// Prepare a mission of the campaign. `gifts` has one bit for each gift, `friends` one for
    /// each of the three children who is alive. `saved` common engines come along.
    #[func]
    fn set_mission(&self, mission: i64, gifts: i64, saved: i64, friends: i64) {
        let id = match mission {
            0 => MissionId::Ford,
            1 => MissionId::Night,
            _ => MissionId::Foundry,
        };
        let gifts = Gifts(gifts as u8);
        let company = Company {
            saved: saved.clamp(0, MOST_SAVED as i64) as u8,
            friends: friends as u8,
        };
        self.change(LobbyChange::Mission(Mission { id, gifts, company }));
    }

    #[func]
    fn add_bot(&self, team: i64, skill: i64) {
        let (team, skill) = (team as u8, skill_from(skill));
        self.change(LobbyChange::AddBot { team, skill });
    }

    /// How well a bot plays: 0 is easy, 2 is hard.
    #[func]
    fn set_skill(&self, slot: i64, skill: i64) {
        let (slot, skill) = (slot as u8, skill_from(skill));
        self.change(LobbyChange::Skill { slot, skill });
    }

    #[func]
    fn remove(&self, slot: i64) {
        self.change(LobbyChange::Remove(slot as u8));
    }

    /// Let everybody choose a commander. The match starts after that.
    #[func]
    fn start(&self) {
        self.change(LobbyChange::Start);
    }

    /// The own commander is final.
    #[func]
    fn lock_commander(&self) {
        self.change(LobbyChange::Lock);
    }

    /// For films: the match only goes on when `step` says so. Then use `GameSim.set_alpha`.
    #[func]
    fn start_stepped(&self) {
        self.change(LobbyChange::StartStepped);
    }

    #[func]
    fn step(&self, count: i64) {
        self.change(LobbyChange::Step(count.clamp(0, 1000) as u16));
    }

    /// Without the choice and the countdown, for films and tests.
    #[func]
    fn start_now(&self) {
        self.change(LobbyChange::StartNow);
    }

    #[func]
    fn back_to_lobby(&self) {
        self.change(LobbyChange::BackToLobby);
    }
}

fn skill_from(skill: i64) -> Skill {
    Skill::ALL[skill.clamp(0, 2) as usize]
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
    fn join_address(&mut self, address: Result<SocketAddr, String>, name: String, room: Room) {
        let link = Arc::new(Link::default());
        lock(&link.state).phase = Phase::Connecting;
        self.link = link.clone();
        std::thread::Builder::new()
            .name("client".into())
            .spawn(move || {
                let error = run(&link, address, &name, room);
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

/// `address` is a name or number, optionally with a port.
fn with_port(address: &GString) -> String {
    let address = address.to_string();
    let address = address.trim();
    if address.contains(':') {
        address.to_string()
    } else {
        format!("{address}:{PORT}")
    }
}

fn find(server: &str) -> Result<SocketAddr, String> {
    let found: Vec<SocketAddr> = server.to_socket_addrs().into_iter().flatten().collect();
    // The older kind of address works in more places.
    let best = found.iter().find(|address| address.is_ipv4());
    let best = best.or(found.first()).copied();
    best.ok_or_else(|| {
        format!("The game cannot find {server}. Check the address and your connection.")
    })
}

/// How a connection ended.
enum End {
    Refused(String),
    Lost,
    /// During a match, which goes on without us.
    LostInMatch(Room),
}

/// Follow the server until there is no way to go on. Returns why.
fn run(link: &Link, address: Result<SocketAddr, String>, name: &str, mut room: Room) -> String {
    let address = match address.or_else(|text| find(&text)) {
        Ok(address) => address,
        Err(error) => return error,
    };
    let mut lost: Option<Instant> = None;
    loop {
        let end = match connect(address, name, room.clone()) {
            Ok((sender, receiver)) => follow(link, sender, receiver, &mut lost),
            Err(_) if lost.is_some() => End::LostInMatch(room.clone()),
            Err(error) => return format!("No answer from {address} ({error})."),
        };
        if link.is_closed.load(Ordering::Relaxed) {
            return String::new();
        }
        room = match end {
            End::Refused(reason) => return reason,
            End::Lost => return "The connection to the host was lost.".into(),
            End::LostInMatch(back) => back,
        };
        if lost.get_or_insert_with(Instant::now).elapsed() > RETURN_TIME {
            return "The connection was lost, and the server does not answer.".into();
        }
        {
            let mut state = lock(&link.state);
            state.phase = Phase::Connecting;
            state.is_returning = true;
            state.game = None;
        }
        std::thread::sleep(Duration::from_secs(1));
    }
}

/// From the first message to the end of the connection. `lost` is cleared as soon as a
/// match is running again.
fn follow(
    link: &Link,
    sender: Arc<Sender>,
    mut receiver: hb_net::Receiver,
    lost: &mut Option<Instant>,
) -> End {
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
        return End::Refused(error.to_string());
    }

    let mut refusal = None;
    let mut back = None;
    let mut playing: Option<Playing> = None;
    let mut latest_ping = None;
    for (arrival, message) in messages {
        // The game may have left in the meantime.
        if link.is_closed.load(Ordering::Relaxed) {
            break;
        }
        match message {
            ServerMessage::Welcome { you, code, key } => {
                let mut state = lock(&link.state);
                state.me = you;
                state.code = code.clone();
                back = Some(Room::Back { code, key });
            }
            ServerMessage::Refused(reason) => refusal = Some(reason),
            ServerMessage::Lobby(lobby) => {
                let mut state = lock(&link.state);
                if !lobby.is_playing {
                    state.phase = Phase::InLobby;
                    state.game = None;
                    playing = None;
                }
                state.lobby = Some((lobby, arrival));
            }
            ServerMessage::Start(start) => playing = Some(Playing::new(start, latest_ping)),
            ServerMessage::Ping(ping) => {
                latest_ping = ping;
                if let Some(playing) = &mut playing {
                    playing.connection.ping = ping;
                }
            }
            ServerMessage::Paused(pause) => {
                if let Some(playing) = &mut playing {
                    playing.pause(pause, arrival);
                }
            }
            ServerMessage::Chat(line) => {
                if let Some(playing) = &playing {
                    lock(&playing.chat).push(line);
                }
            }
            ServerMessage::Player(me) => {
                if let Some(playing) = &mut playing {
                    playing.me = me;
                    playing.answer();
                }
            }
            ServerMessage::Team(update) => {
                if let Some(playing) = &mut playing {
                    playing.known.apply(*update);
                    playing.show(link, &sender, arrival);
                    *lost = None;
                }
            }
            // The receiver takes care of these, or they answer other questions.
            ServerMessage::Rooms(_) | ServerMessage::Packed(_) => {}
        }
    }
    sender.close();
    match (refusal, back) {
        (Some(reason), _) => End::Refused(reason),
        (None, Some(back)) if playing.is_some() => End::LostInMatch(back),
        _ => End::Lost,
    }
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
    connection: Connection,
    /// See `LobbyChange::StartStepped`.
    is_stepped: bool,
    pause: Option<(u8, Option<Instant>)>,
    chat: Arc<Mutex<Vec<ChatLine>>>,
}

impl Playing {
    fn new(start: Start, ping: Option<u32>) -> Self {
        let map = start.setup.map.layout().build();
        let team = start.setup.seats[start.you as usize].team;
        let is_stepped = start.is_stepped;
        let players = 0..start.setup.seats.len() as u8;
        let shades = players.map(|player| shade(&start.setup, start.you, player));
        let (ground, size) = (map.ground().clone(), map.size());
        Self {
            maker: SnapshotMaker::new(ground, size, team, start.you, shades.collect()),
            fresh: Some((start, map)),
            running: None,
            known: Known::default(),
            me: PlayerView::default(),
            playout: Playout::new(),
            connection: Connection {
                ping,
                ..Connection::default()
            },
            is_stepped,
            pause: None,
            chat: Arc::default(),
        }
    }

    fn pause(&mut self, pause: Option<Pause>, arrival: Instant) {
        let ends = |seconds: f32| arrival + Duration::from_secs_f32(seconds);
        self.pause = pause.map(|pause| (pause.by, pause.seconds.map(ends)));
        // The next update is not late.
        self.playout = Playout::new();
        if let Some(running) = &self.running {
            *lock(&running.pause) = self.pause;
        }
    }

    /// Time stands still during the countdown, but what the player buys or learns shows at once.
    fn answer(&mut self) {
        let Some(running) = &self.running else {
            return;
        };
        if Instant::now() < running.begins {
            let latest = running.latest();
            let settings = lock(&running.settings).clone();
            let (due, delay) = (latest.due, latest.delay);
            let snapshot = self
                .maker
                .make(&self.known, &self.me, &settings, due, delay);
            *lock(&running.latest) = Arc::new(snapshot);
        }
    }

    fn show(&mut self, link: &Link, sender: &Arc<Sender>, arrival: Instant) {
        // The match waits after the first tick, until the countdown is over.
        let (due, delay, stall) = if self.is_stepped || self.known.now.tick <= 1 {
            (arrival, 0.0, None)
        } else {
            self.playout.arrived(self.known.now.tick, arrival)
        };
        if let Some(stall) = stall {
            self.connection.stalls += 1;
            self.connection.longest_stall = self.connection.longest_stall.max(stall);
            sender.send(&ClientMessage::Stalled(stall.as_millis() as u32));
        }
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
            *lock(&running.connection) = self.connection;
            *lock(&running.latest) = snapshot;
        } else if let Some((start, map)) = self.fresh.take() {
            let begins = arrival + Duration::from_secs_f32(start.countdown);
            let running = Arc::new(Running {
                start,
                map,
                latest: Mutex::new(snapshot),
                settings: Mutex::default(),
                connection: Mutex::new(self.connection),
                pause: Mutex::new(self.pause),
                chat: self.chat.clone(),
                sender: sender.clone(),
                begins,
            });
            self.running = Some(running.clone());
            let mut state = lock(&link.state);
            state.game = Some(running);
            state.phase = Phase::Playing;
            state.is_returning = false;
        }
    }
}
