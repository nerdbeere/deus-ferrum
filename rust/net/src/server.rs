//! The server: lobby and match, on its own thread. It only trusts itself; clients say
//! what their players want, and `Match::apply` decides whether they may.

use crate::discovery::{Answer, Beacon};
use crate::protocol::*;
use hb_sim::view::{Observer, PlayerView};
use hb_sim::{Command, DT, Kind, MapId, Match, Mode, Rules, Seat, Setup};
use std::io::{self, BufReader, Write};
use std::net::{Ipv4Addr, Shutdown, SocketAddr, TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, SyncSender, TrySendError};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

const LONGEST_MESSAGE: usize = 1 << 18;
/// Clients that fall behind by this many messages are dropped: about 5 seconds.
const BACKLOG: usize = 300;

pub struct Server {
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
    port: u16,
}

impl Server {
    /// A public server can be found and joined by others in the network. The first one to
    /// connect from this machine is the host.
    pub fn start(is_public: bool, mode: Mode) -> io::Result<Self> {
        let listener = if is_public {
            let any = Ipv4Addr::UNSPECIFIED;
            // Another match on this machine may already use the usual port.
            TcpListener::bind((any, PORT)).or_else(|_| TcpListener::bind((any, 0)))?
        } else {
            TcpListener::bind((Ipv4Addr::LOCALHOST, 0))?
        };
        listener.set_nonblocking(true)?;
        let port = listener.local_addr()?.port();
        let stop = Arc::new(AtomicBool::new(false));
        let mut hall = Hall {
            listener,
            port,
            // Without it, others still can join by address.
            beacon: is_public.then(|| Beacon::new().ok()).flatten(),
            next_client: 0,
            clients: Vec::new(),
            inbox: mpsc::channel(),
            lobby: Lobby {
                mode,
                map: if mode == Mode::Battle {
                    MapId::Duel
                } else {
                    MapId::OneLane
                },
                fog: true,
                rules: Rules::default(),
                slots: Vec::new(),
                host: u32::MAX,
                is_playing: false,
            },
            game: None,
        };
        let thread = std::thread::Builder::new().name("server".into()).spawn({
            let stop = stop.clone();
            move || hall.run(&stop)
        })?;
        Ok(Self {
            stop,
            thread: Some(thread),
            port,
        })
    }

    pub fn port(&self) -> u16 {
        self.port
    }

    /// For the host's own client.
    pub fn address(&self) -> SocketAddr {
        (Ipv4Addr::LOCALHOST, self.port).into()
    }
}

impl Drop for Server {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
        if let Some(thread) = self.thread.take() {
            // A panic was already reported when it happened.
            let _ = thread.join();
        }
    }
}

struct Client {
    id: u32,
    is_local: bool,
    /// Empty until it introduced itself.
    name: String,
    outbox: SyncSender<Arc<[u8]>>,
    stream: TcpStream,
    is_lost: bool,
}

impl Client {
    fn send(&mut self, bytes: &Arc<[u8]>) {
        if let Err(TrySendError::Full(_)) = self.outbox.try_send(bytes.clone()) {
            self.is_lost = true;
        }
    }
}

enum Event {
    Message(ClientMessage),
    Lost,
}

struct Game {
    running: Match,
    observers: [Observer; 2],
    /// Connection of each player; `None` for bots.
    clients: Vec<Option<u32>>,
    due: Instant,
}

type Inbox = (mpsc::Sender<(u32, Event)>, mpsc::Receiver<(u32, Event)>);

struct Hall {
    listener: TcpListener,
    port: u16,
    beacon: Option<Beacon>,
    next_client: u32,
    clients: Vec<Client>,
    /// Filled by the reader threads, with the number of the connection.
    inbox: Inbox,
    lobby: Lobby,
    game: Option<Game>,
}

/// Otherwise macOS may wake the thread several milliseconds late, or run it on a slow core.
#[cfg(target_os = "macos")]
fn raise_priority() {
    // SAFETY: only changes the scheduling of the current thread.
    unsafe {
        libc::pthread_set_qos_class_self_np(libc::qos_class_t::QOS_CLASS_USER_INTERACTIVE, 0);
    }
}

#[cfg(not(target_os = "macos"))]
fn raise_priority() {}

fn message(message: &ServerMessage) -> Arc<[u8]> {
    encode(message).into()
}

impl Hall {
    fn run(&mut self, stop: &AtomicBool) {
        raise_priority();
        let tick = Duration::from_secs_f32(DT);
        while !stop.load(Ordering::Relaxed) {
            let now = Instant::now();
            let due = self.game.as_ref().map_or(now + tick, |game| game.due);
            if now < due {
                std::thread::sleep(due - now);
            }
            self.welcome();
            self.answer_searches();
            while let Ok((client, event)) = self.inbox.1.try_recv() {
                self.handle(client, event);
            }
            self.play();
            self.drop_lost();
        }
        for client in &self.clients {
            let _ = client.stream.shutdown(Shutdown::Both);
        }
    }

    /// Accept new connections. Each has one thread for reading and one for writing.
    fn welcome(&mut self) {
        while let Ok((stream, from)) = self.listener.accept() {
            // Whoever is gone again already needs no answer.
            let _ = self.add_client(stream, from);
        }
    }

    fn add_client(&mut self, stream: TcpStream, from: SocketAddr) -> io::Result<()> {
        stream.set_nonblocking(false)?;
        stream.set_nodelay(true)?;
        let id = self.next_client;
        self.next_client += 1;
        let (outbox, messages) = mpsc::sync_channel::<Arc<[u8]>>(BACKLOG);
        let mut writer = stream.try_clone()?;
        std::thread::Builder::new()
            .name("server writer".into())
            .spawn(move || {
                for bytes in messages {
                    if writer.write_all(&bytes).is_err() {
                        break;
                    }
                }
                let _ = writer.shutdown(Shutdown::Both);
            })?;
        let mut reader = BufReader::new(stream.try_clone()?);
        let inbox = self.inbox.0.clone();
        std::thread::Builder::new()
            .name("server reader".into())
            .spawn(move || {
                while let Ok(message) = read(&mut reader, LONGEST_MESSAGE) {
                    if inbox.send((id, Event::Message(message))).is_err() {
                        return;
                    }
                }
                let _ = inbox.send((id, Event::Lost));
            })?;
        self.clients.push(Client {
            id,
            is_local: from.ip().is_loopback(),
            name: String::new(),
            outbox,
            stream,
            is_lost: false,
        });
        Ok(())
    }

    fn answer_searches(&self) {
        if let Some(beacon) = &self.beacon {
            beacon.answer(|| Answer {
                version: VERSION.to_string(),
                port: self.port,
                host: self
                    .clients
                    .iter()
                    .find(|client| client.id == self.lobby.host)
                    .map_or(String::new(), |client| client.name.clone()),
                players: self.lobby.slots.len() as u8,
                mode: self.lobby.mode,
                is_playing: self.lobby.is_playing,
            });
        }
    }

    fn handle(&mut self, id: u32, event: Event) {
        let Some(index) = self.clients.iter().position(|client| client.id == id) else {
            return;
        };
        let has_joined = !self.clients[index].name.is_empty();
        match event {
            Event::Lost => self.clients[index].is_lost = true,
            Event::Message(ClientMessage::Hello { version, name }) if !has_joined => {
                self.join(index, &version, &name);
            }
            Event::Message(ClientMessage::Lobby(change)) if has_joined => {
                self.change_lobby(id, change);
            }
            Event::Message(ClientMessage::Command(command)) if has_joined => {
                self.command(id, command);
            }
            // Out of order: not our game.
            Event::Message(_) => self.clients[index].is_lost = true,
        }
    }

    fn join(&mut self, index: usize, version: &str, name: &str) {
        let count = |team| self.lobby.slots.iter().filter(|s| s.team == team).count();
        let team = (count(1) < count(0)) as u8;
        let refusal = if version != VERSION {
            Some(format!(
                "The host plays version {VERSION}, you have {version}."
            ))
        } else if self.lobby.is_playing {
            Some("The match has already started.".into())
        } else if count(team) >= MAX_PER_TEAM {
            Some("The match is full.".into())
        } else {
            None
        };
        let client = &mut self.clients[index];
        if let Some(reason) = refusal {
            client.send(&message(&ServerMessage::Refused(reason)));
            // Closing the outbox lets the writer finish before it hangs up.
            client.outbox = mpsc::sync_channel(1).0;
            return;
        }
        client.name = clean_name(name);
        client.send(&message(&ServerMessage::Welcome(client.id)));
        if self.lobby.host == u32::MAX && client.is_local {
            self.lobby.host = client.id;
        }
        self.lobby.slots.push(Slot {
            name: client.name.clone(),
            team,
            commander: Kind::Kiln,
            client: Some(client.id),
        });
        self.publish_lobby();
    }

    fn publish_lobby(&mut self) {
        let bytes = message(&ServerMessage::Lobby(self.lobby.clone()));
        for client in &mut self.clients {
            if !client.name.is_empty() {
                client.send(&bytes);
            }
        }
    }

    fn change_lobby(&mut self, from: u32, change: LobbyChange) {
        let is_host = from == self.lobby.host;
        let count = |team| self.lobby.slots.iter().filter(|s| s.team == team).count();
        let (left, right) = (count(0), count(1));
        let has_room = |team: u8| team < 2 && count(team) < MAX_PER_TEAM;
        if self.lobby.is_playing {
            if change == LobbyChange::BackToLobby && is_host {
                self.game = None;
                self.lobby.is_playing = false;
                self.publish_lobby();
            }
            return;
        }
        match change {
            LobbyChange::Team { slot, team } => {
                let may = |slot: &Slot| is_host || slot.client == Some(from);
                let room = has_room(team);
                if let Some(slot) = self.lobby.slots.get_mut(slot as usize)
                    && room
                    && may(slot)
                {
                    slot.team = team;
                }
            }
            LobbyChange::Commander { slot, commander } if commander.is_commander() => {
                if let Some(slot) = self.lobby.slots.get_mut(slot as usize)
                    && (is_host || slot.client == Some(from))
                {
                    slot.commander = commander;
                }
            }
            LobbyChange::Mode(mode) if is_host => self.lobby.mode = mode,
            LobbyChange::Map(map) if is_host => self.lobby.map = map,
            LobbyChange::Fog(fog) if is_host => self.lobby.fog = fog,
            LobbyChange::Turrets(on) if is_host => self.lobby.rules.turrets = on,
            LobbyChange::RepairPads(on) if is_host => self.lobby.rules.repair_pads = on,
            LobbyChange::AddBot(team) if is_host && has_room(team) => {
                // Whichever is played least so far, for variety.
                let slots = &self.lobby.slots;
                let played = |kind: Kind| slots.iter().filter(|s| s.commander == kind).count();
                let commander = Kind::COMMANDERS
                    .into_iter()
                    .min_by_key(|&kind| played(kind));
                let commander = commander.expect("there are commanders");
                self.lobby.slots.push(Slot {
                    name: "Bot".into(),
                    team,
                    commander,
                    client: None,
                });
            }
            LobbyChange::Remove(slot) if is_host => {
                let slot = slot as usize;
                match self.lobby.slots.get(slot).map(|s| s.client) {
                    Some(None) => {
                        self.lobby.slots.remove(slot);
                    }
                    Some(Some(id)) if id != from => {
                        let kicked = self.clients.iter_mut().find(|c| c.id == id);
                        kicked.into_iter().for_each(|c| c.is_lost = true);
                    }
                    _ => {}
                }
            }
            LobbyChange::Start if is_host && left > 0 && right > 0 => self.start_match(),
            _ => {}
        }
        self.publish_lobby();
    }

    fn start_match(&mut self) {
        if self.lobby.mode == Mode::Battle {
            // One player per team, and the rules for it only know this map.
            self.lobby.map = MapId::Duel;
            self.lobby.slots.sort_by_key(|slot| slot.team);
            self.lobby.slots.dedup_by_key(|slot| slot.team);
        }
        let slots = &self.lobby.slots;
        let setup = Setup {
            mode: self.lobby.mode,
            map: self.lobby.map,
            fog: self.lobby.fog,
            rules: self.lobby.rules,
            seats: slots
                .iter()
                .map(|slot| Seat {
                    team: slot.team,
                    commander: slot.commander,
                    is_bot: slot.client.is_none(),
                })
                .collect(),
        };
        let names: Vec<String> = slots.iter().map(|slot| slot.name.clone()).collect();
        let clients: Vec<Option<u32>> = slots.iter().map(|slot| slot.client).collect();
        self.lobby.is_playing = true;
        for client in &mut self.clients {
            if let Some(you) = clients.iter().position(|&id| id == Some(client.id)) {
                client.send(&message(&ServerMessage::Start(Start {
                    setup: setup.clone(),
                    names: names.clone(),
                    you: you as u8,
                })));
            }
        }
        self.game = Some(Game {
            running: Match::new(setup),
            observers: [Observer::new(0), Observer::new(1)],
            clients,
            due: Instant::now(),
        });
    }

    fn command(&mut self, from: u32, command: Command) {
        if let Some(game) = &mut self.game
            && let Some(player) = game.clients.iter().position(|&id| id == Some(from))
        {
            game.running.apply(player, command);
        }
    }

    fn play(&mut self) {
        let Some(game) = &mut self.game else { return };
        let now = Instant::now();
        let tick = Duration::from_secs_f32(DT);
        if now < game.due {
            return;
        }
        game.due += tick;
        if now > game.due + tick * 4 {
            // After a long hitch, drop time instead of catching up all of it.
            game.due = now;
        }
        game.running.step();
        let step_ms = now.elapsed().as_secs_f32() * 1e3;
        for (team, observer) in game.observers.iter_mut().enumerate() {
            let seats = game.running.setup().seats.iter().enumerate();
            let players: Vec<(usize, u32)> = seats
                .filter(|(_, seat)| seat.team as usize == team)
                .filter_map(|(player, _)| game.clients[player].map(|id| (player, id)))
                .collect();
            if players.is_empty() {
                continue;
            }
            let update = observer.observe(&game.running, step_ms);
            let update = message(&ServerMessage::Team(Box::new(update)));
            for (player, id) in players {
                let Some(client) = self.clients.iter_mut().find(|c| c.id == id) else {
                    continue;
                };
                let view = PlayerView::new(&game.running.world, player);
                client.send(&message(&ServerMessage::Player(view)));
                client.send(&update);
            }
        }
    }

    /// Bots take over for players who left a match.
    fn drop_lost(&mut self) {
        let mut changed = false;
        while let Some(index) = self.clients.iter().position(|client| client.is_lost) {
            let client = self.clients.swap_remove(index);
            let _ = client.stream.shutdown(Shutdown::Both);
            if let Some(game) = &mut self.game
                && let Some(player) = game.clients.iter().position(|&id| id == Some(client.id))
            {
                game.clients[player] = None;
                game.running.replace_by_bot(player);
            }
            self.lobby.slots.retain(|s| s.client != Some(client.id));
            changed = true;
        }
        if changed {
            self.publish_lobby();
        }
    }
}
