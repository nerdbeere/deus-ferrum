//! The server: lobby and match, on its own thread. It only trusts itself; clients say
//! what their players want, and `Match::apply` decides whether they may.

use crate::admin::{Desk, Order, PlayerReport, Report};
use crate::discovery::{Answer, Beacon};
use crate::door::{Door, Guest, Limits, Newcomer};
use crate::pack::Packer;
use crate::performance::{Archive, Entry};
use crate::protocol::*;
use crate::rooms::random;
use hb_sim::view::{Observer, PlayerView};
use hb_sim::{Command, DT, Kind, MapId, Match, Mode, Rules, Seat, Setup, Skill};
use std::collections::VecDeque;
use std::io::{self, Write};
use std::net::{Ipv4Addr, Shutdown, SocketAddr, TcpListener, TcpStream};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, SyncSender, TrySendError};
use std::sync::{Arc, Mutex};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

const LONGEST_MESSAGE: usize = 1 << 18;
/// Clients that fall behind by this many messages are dropped: about 5 seconds.
const BACKLOG: usize = 300;
/// Messages from all clients that wait to be handled. Beyond that, clients have to wait.
const INBOX: usize = 2048;
/// Of those, how many are handled per tick.
const PER_TICK: usize = 500;
const REPORT_INTERVAL: Duration = Duration::from_secs(1);
const PING_INTERVAL: Duration = Duration::from_secs(3);
/// How long a room of an internet server stays open without anybody.
const EMPTY_SECONDS: u64 = 60;
/// How long players of an old version can look at the result of their last match.
/// To choose a commander, if others wait.
const CHOICE_TIME: Duration = Duration::from_secs(60);
/// Seconds from the first look at the map until the match begins. Slow computers need some of
/// them to load it.
const COUNTDOWN: f32 = 5.5;
/// How long a match with more than one person stands still, and how often each may ask for it.
const PAUSE: Duration = Duration::from_secs(15);
const MOST_PAUSES: u8 = 2;
/// A player can write one line of chat in this time, and may be ahead by so much.
const CHAT_PAUSE: Duration = Duration::from_secs(1);
const CHAT_AHEAD: Duration = Duration::from_secs(5);
/// How often a match for a film looks whether it may go on.
const STEP_PAUSE: Duration = Duration::from_micros(500);
const RESULT_TIME: Duration = Duration::from_secs(300);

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
        let port = listener.local_addr()?.port();
        let stop = Arc::new(AtomicBool::new(false));
        let (newcomers, arrivals) = mpsc::channel();
        let mut hall = Hall::new(mode, arrivals, None);
        // Without it, others still can join by address.
        hall.beacon = is_public
            .then(|| Beacon::new().ok())
            .flatten()
            .map(|beacon| (beacon, port));
        let limits = Limits {
            total: 32,
            per_address: 32,
        };
        let door = std::thread::Builder::new().name("door".into()).spawn({
            let stop = stop.clone();
            move || {
                let door = Door::new(VERSION, limits, None, move |newcomer, room| {
                    let key = match room {
                        Room::Back { key, .. } => Some(key),
                        _ => None,
                    };
                    let _ = newcomers.send((newcomer, key));
                });
                let _ = Arc::new(door).keep(&listener, || stop.load(Ordering::Relaxed));
            }
        })?;
        let thread = std::thread::Builder::new().name("server".into()).spawn({
            let stop = stop.clone();
            move || {
                hall.run(&stop);
                let _ = door.join();
            }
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
    name: String,
    /// Whoever knows it may continue for this player.
    key: u64,
    outbox: SyncSender<Arc<[u8]>>,
    stream: TcpStream,
    is_lost: bool,
    /// When the pings left that have no answer yet, the oldest first.
    unanswered: VecDeque<Instant>,
    quality: Quality,
    /// Only from players who share it.
    performance: Option<Box<Performance>>,
    /// When all lines of the chat so far are paid for, see `CHAT_PAUSE`.
    chat_paid: Instant,
    _guest: Guest,
}

/// How good a connection is. All but `ping` is about the current match.
#[derive(Clone, Copy, Default)]
struct Quality {
    /// The latest one, in milliseconds there and back.
    ping: Option<u32>,
    pings: u32,
    ping_sum: u64,
    highest_ping: u32,
    /// How often the picture of the player stood still.
    stalls: u32,
    /// In milliseconds.
    longest_stall: u32,
}

impl Quality {
    fn add_ping(&mut self, ping: u32) {
        self.ping = Some(ping);
        self.pings += 1;
        self.ping_sum += ping as u64;
        self.highest_ping = self.highest_ping.max(ping);
    }

    fn usual_ping(&self) -> Option<u32> {
        let usual = self.ping_sum.checked_div(self.pings as u64);
        usual.map(|usual| usual as u32)
    }

    fn add_stall(&mut self, milliseconds: u32) {
        self.stalls = self.stalls.saturating_add(1);
        self.longest_stall = self.longest_stall.max(milliseconds);
    }

    fn start_match(&mut self) {
        *self = Self {
            ping: self.ping,
            ..Self::default()
        };
    }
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
    /// The answer to a ping, and when it came.
    Pong(Instant),
    Lost,
}

struct Stream {
    observer: Observer,
    packer: Packer,
}

impl Stream {
    fn new(team: usize) -> io::Result<Self> {
        Ok(Self {
            observer: Observer::new(team),
            packer: Packer::new()?,
        })
    }
}

struct Game {
    running: Match,
    /// What each team sees, and how that is packed for its players.
    streams: [Stream; 2],
    /// Connection of each player; `None` for bots.
    clients: Vec<Option<u32>>,
    /// The keys of players who may come back, with their names.
    away: Vec<Option<(u64, String)>>,
    /// The player who was the host at the start, and is the host again after a lost connection.
    host: Option<usize>,
    names: Vec<String>,
    due: Instant,
    /// Ticks that the host has asked for. `None` in an ordinary match, which follows the clock.
    steps: Option<u32>,
    /// Still to come, after the first step.
    countdown: Duration,
    won_at: Option<Instant>,
    /// Milliseconds for all ticks, and for the slowest one.
    step_sum: f32,
    slowest_step: f32,
    most_units: usize,
    /// The players only look at the result now, which says nothing about the match.
    is_recorded: bool,
    pause: Option<(u8, Option<Instant>)>,
    /// How many pauses each player has had.
    pauses: Vec<u8>,
}

impl Game {
    /// For a message.
    fn pause(&self) -> Option<Pause> {
        let (by, ends) = self.pause?;
        let left = |ends: Instant| ends.saturating_duration_since(Instant::now());
        Some(Pause {
            by,
            seconds: ends.map(|ends| left(ends).as_secs_f32()),
        })
    }

    /// The countdown is not over yet.
    fn is_waiting(&self) -> bool {
        self.running.world.tick() == 1
    }
}

type Inbox = (SyncSender<(u32, Event)>, mpsc::Receiver<(u32, Event)>);
/// Who wants to come in, with their key if they were here before.
pub(crate) type Newcomers = mpsc::Sender<(Newcomer, Option<u64>)>;

pub(crate) struct Hall {
    arrivals: mpsc::Receiver<(Newcomer, Option<u64>)>,
    /// Answers searches in the local network, with the port to join.
    beacon: Option<(Beacon, u16)>,
    /// Only for rooms of an internet server: what its list shows.
    info: Option<Arc<Mutex<RoomInfo>>>,
    /// Only for those rooms, too: to look after them.
    pub desk: Option<Desk>,
    /// Where the performance goes that players share.
    pub archive: Option<Arc<Archive>>,
    /// Whether a newer version has taken over: the running match is the last one.
    pub is_leaving: Arc<AtomicBool>,
    next_report: Instant,
    /// Seconds of work since the last report.
    work: f32,
    is_closed: bool,
    next_ping: Instant,
    /// Since when nobody is here.
    empty_since: Option<Instant>,
    next_client: u32,
    clients: Vec<Client>,
    /// Filled by the reader threads, with the number of the connection.
    inbox: Inbox,
    lobby: Lobby,
    /// When the match starts, also without the choice of everybody.
    choice_ends: Option<Instant>,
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
    pub fn new(
        mode: Mode,
        arrivals: mpsc::Receiver<(Newcomer, Option<u64>)>,
        info: Option<Arc<Mutex<RoomInfo>>>,
    ) -> Self {
        let is_open = info.as_ref().and_then(|info| info.lock().ok());
        let is_open = is_open.is_some_and(|info| info.is_open);
        Self {
            arrivals,
            beacon: None,
            info,
            desk: None,
            archive: None,
            is_leaving: Arc::default(),
            next_report: Instant::now(),
            work: 0.0,
            is_closed: false,
            next_ping: Instant::now(),
            empty_since: None,
            next_client: 0,
            clients: Vec::new(),
            inbox: mpsc::sync_channel(INBOX),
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
                is_choosing: false,
                seconds_left: None,
                is_open,
                mission: None,
            },
            choice_ends: None,
            game: None,
        }
    }

    /// Until `stop`, or until nobody is left in a room of an internet server.
    pub fn run(&mut self, stop: &AtomicBool) {
        raise_priority();
        let tick = Duration::from_secs_f32(DT);
        while !stop.load(Ordering::Relaxed) && !self.is_closed && !self.is_deserted() {
            let now = Instant::now();
            let due = self.game.as_ref().map_or(now + tick, |game| game.due);
            // During the countdown, others still have something to say.
            let due = due.min(now + tick);
            // A film waits for each tick.
            let is_stepped = self.game.as_ref().is_some_and(|game| game.steps.is_some());
            let due = if is_stepped { now + STEP_PAUSE } else { due };
            if now < due {
                std::thread::sleep(due - now);
            }
            self.welcome();
            self.answer_searches();
            for _ in 0..PER_TICK {
                let Ok((client, event)) = self.inbox.1.try_recv() else {
                    break;
                };
                self.handle(client, event);
            }
            self.end_choice();
            self.play();
            self.ping();
            self.obey();
            self.report();
            self.drop_lost();
            if self.is_leaving.load(Ordering::Relaxed) && self.is_done() {
                self.say_goodbye();
                return;
            }
        }
        self.record_match();
        for client in &self.clients {
            let _ = client.stream.shutdown(Shutdown::Both);
        }
    }

    /// Whether there is no match that somebody could want to finish.
    fn is_done(&self) -> bool {
        let Some(game) = &self.game else { return true };
        let won_at = game.won_at;
        won_at.is_some_and(|at| at.elapsed() >= RESULT_TIME)
    }

    fn say_goodbye(&mut self) {
        self.record_match();
        let bytes = message(&ServerMessage::Refused(OUTDATED.into()));
        for client in &mut self.clients {
            client.send(&bytes);
        }
        // The threads for writing hang up once everything is sent.
        self.clients.clear();
    }

    fn is_deserted(&mut self) -> bool {
        if self.info.is_none() || !self.clients.is_empty() {
            self.empty_since = None;
            return false;
        }
        let since = *self.empty_since.get_or_insert_with(Instant::now);
        since.elapsed().as_secs() >= EMPTY_SECONDS
    }

    /// Finds out who is gone without saying so.
    fn ping(&mut self) {
        let now = Instant::now();
        if now >= self.next_ping {
            self.next_ping = now + PING_INTERVAL;
            for client in &mut self.clients {
                client.unanswered.push_back(now);
                client.send(&message(&ServerMessage::Ping(client.quality.ping)));
            }
        }
    }

    /// Writes down how the match was for all who are still here.
    fn record_match(&self) {
        for client in &self.clients {
            self.record(client);
        }
    }

    /// Writes down how the match was for a player, without the name. Only on an internet
    /// server.
    fn record(&self, client: &Client) {
        let Some(game) = self.game.as_ref().filter(|game| !game.is_recorded) else {
            return;
        };
        let player = game.clients.iter().position(|&id| id == Some(client.id));
        let (Some(player), Some(info)) = (player, &self.info) else {
            return;
        };
        let code = info.lock().map_or(String::new(), |info| info.code.clone());
        let quality = &client.quality;
        let ping = match quality.usual_ping() {
            Some(usual) => format!("{usual} ms, highest {} ms", quality.highest_ping),
            None => "unknown".into(),
        };
        println!(
            "room {code}, player {}: ping {ping}; {} stalls, longest {} ms",
            player + 1,
            quality.stalls,
            quality.longest_stall
        );
        let (Some(archive), Some(performance)) = (&self.archive, &client.performance) else {
            return;
        };
        let (setup, ticks) = (game.running.setup(), game.running.world.tick());
        let saved = archive.add(Entry {
            version: VERSION,
            mode: setup.mode,
            map: setup.map,
            players: setup.seats.len(),
            minutes: ticks as f32 * DT / 60.0,
            units: game.most_units,
            server_usual: game.step_sum / ticks.max(1) as f32,
            server_worst: game.slowest_step,
            ping_usual: quality.usual_ping(),
            ping_highest: quality.highest_ping,
            stalls: quality.stalls,
            longest_stall: quality.longest_stall,
            game: (**performance).clone(),
        });
        if let Err(error) = saved {
            println!("cannot save performance data: {error}");
        }
    }

    fn obey(&mut self) {
        let Some(desk) = &self.desk else { return };
        for order in desk.orders.try_iter() {
            match order {
                Order::Close => self.is_closed = true,
                Order::Kick(id) => {
                    if let Some(client) = self.clients.iter_mut().find(|c| c.id == id) {
                        client.is_lost = true;
                        // Otherwise the game would come right back.
                        client.key = random();
                    }
                }
            }
        }
    }

    /// Tells the page of the server how it is going.
    fn report(&mut self) {
        let now = Instant::now();
        let Some(desk) = self.desk.as_ref().filter(|_| now >= self.next_report) else {
            return;
        };
        let since = REPORT_INTERVAL + now.duration_since(self.next_report);
        let load = std::mem::take(&mut self.work) / since.as_secs_f32();
        self.next_report = now + REPORT_INTERVAL;
        let quality = |id: Option<u32>| {
            let client = self.clients.iter().find(|c| Some(c.id) == id);
            client.map_or(Quality::default(), |client| client.quality)
        };
        let mut report = Report {
            load,
            ..Report::default()
        };
        if let Some(game) = &self.game {
            let world = &game.running.world;
            report.is_playing = true;
            report.seconds = world.tick() as f32 * DT;
            let seats = game.running.setup().seats.iter().enumerate();
            report.players = seats
                .map(|(player, seat)| {
                    let quality = quality(game.clients[player]);
                    PlayerReport {
                        name: game.names[player].clone(),
                        team: seat.team,
                        commander: format!("{:?}", seat.commander),
                        client: game.clients[player],
                        ping: quality.ping,
                        stalls: quality.stalls,
                        longest_stall: quality.longest_stall,
                        kills: world.tally(player).kills,
                        deaths: world.tally(player).deaths,
                    }
                })
                .collect();
        } else {
            let slots = self.lobby.slots.iter();
            report.players = slots
                .map(|slot| PlayerReport {
                    name: slot.name.clone(),
                    team: slot.team,
                    commander: format!("{:?}", slot.commander),
                    client: slot.client,
                    ping: quality(slot.client).ping,
                    stalls: 0,
                    longest_stall: 0,
                    kills: 0,
                    deaths: 0,
                })
                .collect();
        }
        if let Ok(mut shown) = desk.report.lock() {
            *shown = report;
        }
    }

    fn welcome(&mut self) {
        while let Ok((newcomer, key)) = self.arrivals.try_recv() {
            // The old connection may be dead without anybody having noticed yet.
            if let Some(old) = self.clients.iter_mut().find(|c| Some(c.key) == key) {
                old.is_lost = true;
                self.drop_lost();
            }
            let player = key.and_then(|key| {
                // Nothing is sent any more once it is over.
                let game = self.game.as_ref().filter(|game| !game.running.is_over())?;
                let away = &game.away;
                let is_it = |away: &Option<(u64, String)>| {
                    away.as_ref().is_some_and(|(other, _)| *other == key)
                };
                away.iter().position(is_it)
            });
            let count = |team| self.lobby.slots.iter().filter(|s| s.team == team).count();
            let team = (count(1) < count(0)) as u8;
            // Whoever is gone again already needs no answer.
            let _ = if let Some(player) = player {
                self.take_back(newcomer, player)
            } else if key.is_some() && self.game.is_some() {
                newcomer.refuse("This match is over.");
                Ok(())
            } else if self.lobby.is_playing || self.lobby.is_choosing {
                newcomer.refuse("The match has already started.");
                Ok(())
            } else if let Some(team) = self.make_room(team) {
                self.join(newcomer, team)
            } else {
                newcomer.refuse("The match is full.");
                Ok(())
            };
        }
    }

    /// Where one more person can play: on that team if it has a free place, or else
    /// instead of a bot.
    fn make_room(&mut self, team: u8) -> Option<u8> {
        let slots = &mut self.lobby.slots;
        if slots.iter().filter(|slot| slot.team == team).count() < MAX_PER_TEAM {
            return Some(team);
        }
        let bot = slots.iter().rposition(|slot| slot.client.is_none())?;
        Some(slots.remove(bot).team)
    }

    /// Each client has one thread for reading and one for writing.
    fn add_client(&mut self, newcomer: Newcomer, name: String) -> io::Result<&mut Client> {
        let Newcomer {
            mut reader,
            stream,
            guest,
            ..
        } = newcomer;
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
        let inbox = self.inbox.0.clone();
        std::thread::Builder::new()
            .name("server reader".into())
            .spawn(move || {
                while let Ok(message) = read(&mut reader, LONGEST_MESSAGE) {
                    let event = match message {
                        ClientMessage::Pong => Event::Pong(Instant::now()),
                        other => Event::Message(other),
                    };
                    if inbox.send((id, event)).is_err() {
                        return;
                    }
                }
                let _ = inbox.send((id, Event::Lost));
            })?;
        let client = Client {
            id,
            name,
            key: random(),
            outbox,
            stream,
            is_lost: false,
            unanswered: VecDeque::new(),
            quality: Quality::default(),
            performance: None,
            chat_paid: Instant::now(),
            _guest: guest,
        };
        let code = self.info.as_ref().and_then(|info| info.lock().ok());
        let code = code.map_or(String::new(), |info| info.code.clone());
        self.clients.push(client);
        let client = self.clients.last_mut().expect("just added");
        client.send(&message(&ServerMessage::Welcome {
            you: id,
            code,
            key: client.key,
        }));
        Ok(client)
    }

    fn join(&mut self, newcomer: Newcomer, team: u8) -> io::Result<()> {
        // On the internet, whoever opened the room comes first.
        let may_host = newcomer.is_local || self.info.is_some();
        let name = clean_name(&newcomer.name);
        let id = self.add_client(newcomer, name.clone())?.id;
        if self.lobby.host == u32::MAX && may_host {
            self.lobby.host = id;
        }
        self.lobby.slots.push(Slot {
            name,
            team,
            commander: Kind::Kiln,
            client: Some(id),
            skill: Skill::default(),
            is_locked: false,
        });
        self.publish_lobby();
        Ok(())
    }

    /// Somebody lost the connection during a match and is here again.
    fn take_back(&mut self, newcomer: Newcomer, player: usize) -> io::Result<()> {
        let Some(game) = &mut self.game else {
            return Ok(());
        };
        let Some((_, name)) = game.away[player].take() else {
            return Ok(());
        };
        let seat = game.running.setup().seats[player];
        let stream = Stream::new(seat.team as usize)?;
        let setup = game.running.setup().clone();
        let names = game.names.clone();
        let is_stepped = game.steps.is_some();
        let countdown = if game.is_waiting() {
            game.due
                .saturating_duration_since(Instant::now())
                .as_secs_f32()
        } else {
            0.0
        };
        let id = self.add_client(newcomer, name.clone())?.id;
        let was_host = self.game.as_ref().is_some_and(|g| g.host == Some(player));
        // Without a host, nobody can end this match or start the next one.
        if was_host || self.lobby.host == u32::MAX && self.info.is_some() {
            self.lobby.host = id;
        }
        self.lobby.slots.push(Slot {
            name,
            team: seat.team,
            commander: seat.commander,
            client: Some(id),
            skill: Skill::default(),
            is_locked: false,
        });
        self.publish_lobby();
        let start = message(&ServerMessage::Start(Start {
            setup,
            names,
            you: player as u8,
            countdown,
            is_stepped,
        }));
        if let Some(client) = self.clients.last_mut() {
            client.send(&start);
            if let Some(pause) = self.game.as_ref().and_then(Game::pause) {
                client.send(&message(&ServerMessage::Paused(Some(pause))));
            }
        }
        if let Some(game) = &mut self.game {
            game.clients[player] = Some(id);
            game.running.replace_bot(player);
            // Tells the whole team everything again, which is simple and happens rarely.
            game.streams[seat.team as usize] = stream;
        }
        Ok(())
    }

    fn answer_searches(&self) {
        if let Some((beacon, port)) = &self.beacon {
            beacon.answer(|| Answer {
                version: VERSION.to_string(),
                port: *port,
                host: self
                    .clients
                    .iter()
                    .find(|client| client.id == self.lobby.host)
                    .map_or(String::new(), |client| client.name.clone()),
                players: self.lobby.slots.len() as u8,
                mode: self.lobby.mode,
                is_playing: self.lobby.is_playing || self.lobby.is_choosing,
            });
        }
    }

    fn handle(&mut self, id: u32, event: Event) {
        let Some(index) = self.clients.iter().position(|client| client.id == id) else {
            return;
        };
        match event {
            Event::Lost => self.clients[index].is_lost = true,
            Event::Pong(at) => {
                // Answers come in the same order as the pings.
                let client = &mut self.clients[index];
                if let Some(sent) = client.unanswered.pop_front() {
                    let way = at.saturating_duration_since(sent);
                    client.quality.add_ping(way.as_millis() as u32);
                }
            }
            Event::Message(ClientMessage::Stalled(milliseconds)) => {
                self.clients[index].quality.add_stall(milliseconds);
            }
            Event::Message(ClientMessage::Performance(performance)) => {
                self.clients[index].performance = performance;
            }
            Event::Message(ClientMessage::Lobby(change)) => self.change_lobby(id, change),
            Event::Message(ClientMessage::Command(command)) => self.command(id, command),
            Event::Message(ClientMessage::Pause(wanted)) => self.change_pause(id, wanted),
            Event::Message(ClientMessage::Chat { channel, text }) => self.chat(id, channel, &text),
            // Out of order: not our game.
            Event::Message(ClientMessage::Hello { .. } | ClientMessage::Pong) => {
                self.clients[index].is_lost = true
            }
        }
    }

    fn publish_lobby(&mut self) {
        let left = |ends: Instant| ends.saturating_duration_since(Instant::now()).as_secs_f32();
        self.lobby.seconds_left = self.choice_ends.map(left);
        let bytes = message(&ServerMessage::Lobby(self.lobby.clone()));
        for client in &mut self.clients {
            client.send(&bytes);
        }
        if let Some(mut info) = self.info.as_ref().and_then(|info| info.lock().ok()) {
            let host = |slot: &&Slot| slot.client == Some(self.lobby.host);
            let host = self.lobby.slots.iter().find(host);
            info.host = host.map_or(String::new(), |slot| slot.name.clone());
            info.people = self.clients.len() as u8;
            info.bots = self
                .lobby
                .slots
                .iter()
                .filter(|s| s.client.is_none())
                .count() as u8;
            info.map = self.lobby.map;
            info.is_open = self.lobby.is_open;
            info.is_playing = self.lobby.is_playing || self.lobby.is_choosing;
        }
    }

    fn change_lobby(&mut self, from: u32, change: LobbyChange) {
        let is_host = from == self.lobby.host;
        let count = |team| self.lobby.slots.iter().filter(|s| s.team == team).count();
        let (left, right) = (count(0), count(1));
        let has_room = |team: u8| team < 2 && count(team) < MAX_PER_TEAM;
        if self.lobby.is_playing {
            if let LobbyChange::Step(count) = change
                && is_host
                && let Some(steps) = self.game.as_mut().and_then(|game| game.steps.as_mut())
            {
                *steps += count as u32;
                return;
            }
            if change == LobbyChange::BackToLobby && is_host {
                self.record_match();
                self.game = None;
                self.lobby.is_playing = false;
                self.publish_lobby();
            }
            return;
        }
        if self.lobby.is_choosing {
            match change {
                LobbyChange::Commander { slot, commander } if commander.is_commander() => {
                    if let Some(slot) = self.lobby.slots.get_mut(slot as usize)
                        && !slot.is_locked
                        && (slot.client == Some(from) || is_host && slot.client.is_none())
                    {
                        slot.commander = commander;
                    }
                }
                LobbyChange::Lock => {
                    let mine = self.lobby.slots.iter_mut();
                    for slot in mine.filter(|slot| slot.client == Some(from)) {
                        slot.is_locked = true;
                    }
                }
                LobbyChange::BackToLobby if is_host => self.cancel_choice(),
                _ => {}
            }
            self.publish_lobby();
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
            LobbyChange::Open(on) if is_host => self.lobby.is_open = on,
            LobbyChange::RepairPads(on) if is_host => self.lobby.rules.repair_pads = on,
            LobbyChange::StartLevel(level) if is_host => self.lobby.rules.start_level = level,
            LobbyChange::Rounds(on) if is_host => self.lobby.rules.has_rounds = on,
            // Rooms on the internet are for people.
            LobbyChange::Mission(mission)
                if is_host && self.info.is_none() && self.clients.len() == 1 =>
            {
                let setup = mission.setup();
                self.lobby.mode = setup.mode;
                self.lobby.map = setup.map;
                self.lobby.fog = setup.fog;
                self.lobby.rules = setup.rules;
                self.lobby.mission = setup.mission;
                self.lobby.slots.retain(|slot| slot.client == Some(from));
                for slot in &mut self.lobby.slots {
                    slot.team = 0;
                    slot.commander = Kind::Kiln;
                }
                self.lobby.slots.push(Slot {
                    name: format!("{:?}", mission.id.enemy()),
                    team: 1,
                    commander: mission.id.enemy(),
                    client: None,
                    skill: Skill::default(),
                    is_locked: false,
                });
            }
            LobbyChange::AddBot { team, skill } if is_host && has_room(team) => {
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
                    skill,
                    is_locked: false,
                });
            }
            LobbyChange::Skill { slot, skill } if is_host => {
                if let Some(slot) = self.lobby.slots.get_mut(slot as usize) {
                    slot.skill = skill;
                }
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
            // Old versions start nothing any more; the lobby closes right after this.
            LobbyChange::Start | LobbyChange::StartNow | LobbyChange::StartStepped
                if self.is_leaving.load(Ordering::Relaxed) => {}
            LobbyChange::StartNow if is_host && left > 0 && right > 0 => {
                self.start_match(0.0, false)
            }
            LobbyChange::StartStepped
                if is_host && left > 0 && right > 0 && self.info.is_none() =>
            {
                self.start_match(0.0, true);
            }
            LobbyChange::Start if is_host && left > 0 && right > 0 => {
                // The campaign says who fights.
                if self.lobby.mission.is_some() {
                    self.start_match(COUNTDOWN, false);
                } else {
                    self.let_choose();
                }
            }
            _ => {}
        }
        self.publish_lobby();
    }

    fn let_choose(&mut self) {
        self.fit_battle();
        self.lobby.is_choosing = true;
        // Who plays alone keeps nobody waiting.
        let is_alone = self.clients.len() == 1;
        self.choice_ends = (!is_alone).then(|| Instant::now() + CHOICE_TIME);
        // Bots choose at random, but no two of them the same as long as there are others.
        let mut kinds: Vec<Kind> = Vec::new();
        for slot in &mut self.lobby.slots {
            slot.is_locked = false;
            if slot.client.is_none() {
                if kinds.is_empty() {
                    kinds.extend(Kind::COMMANDERS);
                }
                let pick = random() as usize % kinds.len();
                slot.commander = kinds.swap_remove(pick);
            }
        }
    }

    fn cancel_choice(&mut self) {
        self.lobby.is_choosing = false;
        self.choice_ends = None;
    }

    /// The match starts once every person has chosen, or when the time is over.
    fn end_choice(&mut self) {
        if !self.lobby.is_choosing {
            return;
        }
        let has = |team| self.lobby.slots.iter().any(|slot| slot.team == team);
        if !has(0) || !has(1) {
            // Whole teams have left.
            self.cancel_choice();
            self.publish_lobby();
            return;
        }
        let mut people = self.lobby.slots.iter().filter(|slot| slot.client.is_some());
        let is_late = self.choice_ends.is_some_and(|ends| ends <= Instant::now());
        if is_late || people.all(|slot| slot.is_locked) {
            self.cancel_choice();
            self.start_match(COUNTDOWN, false);
            self.publish_lobby();
        }
    }

    /// One player per team, and the rules for it only know this map.
    fn fit_battle(&mut self) {
        if self.lobby.mode == Mode::Battle {
            self.lobby.map = MapId::Duel;
            self.lobby.slots.sort_by_key(|slot| slot.team);
            self.lobby.slots.dedup_by_key(|slot| slot.team);
        }
    }

    /// `countdown` is in seconds.
    fn start_match(&mut self, countdown: f32, is_stepped: bool) {
        self.fit_battle();
        let slots = &self.lobby.slots;
        let setup = Setup {
            mode: self.lobby.mode,
            map: self.lobby.map,
            fog: self.lobby.fog,
            rules: self.lobby.rules,
            mission: self.lobby.mission,
            seats: slots
                .iter()
                .map(|slot| Seat {
                    team: slot.team,
                    commander: slot.commander,
                    bot: slot.client.is_none().then_some(slot.skill),
                })
                .collect(),
        };
        let names: Vec<String> = slots.iter().map(|slot| slot.name.clone()).collect();
        let clients: Vec<Option<u32>> = slots.iter().map(|slot| slot.client).collect();
        let host = clients.iter().position(|&id| id == Some(self.lobby.host));
        let (Ok(west), Ok(east)) = (Stream::new(0), Stream::new(1)) else {
            return;
        };
        self.lobby.is_playing = true;
        for client in &mut self.clients {
            client.quality.start_match();
            client.performance = None;
            if let Some(you) = clients.iter().position(|&id| id == Some(client.id)) {
                client.send(&message(&ServerMessage::Start(Start {
                    setup: setup.clone(),
                    names: names.clone(),
                    you: you as u8,
                    countdown,
                    is_stepped,
                })));
            }
        }
        self.game = Some(Game {
            running: Match::new(setup),
            streams: [west, east],
            away: vec![None; clients.len()],
            host,
            pause: None,
            pauses: vec![0; clients.len()],
            names,
            clients,
            due: Instant::now(),
            steps: is_stepped.then_some(1),
            countdown: Duration::from_secs_f32(countdown),
            won_at: None,
            step_sum: 0.0,
            slowest_step: 0.0,
            most_units: 0,
            is_recorded: false,
        });
    }

    fn command(&mut self, from: u32, command: Command) {
        if let Some(game) = &mut self.game
            && let Some(player) = game.clients.iter().position(|&id| id == Some(from))
            && game.pause.is_none()
        {
            game.running.apply(player, command);
            if game.is_waiting()
                && let Some(client) = self.clients.iter_mut().find(|client| client.id == from)
            {
                // There are no updates yet that would show the result.
                let view = PlayerView::new(&game.running.world, player);
                client.send(&message(&ServerMessage::Player(view)));
            }
        }
    }

    /// Anyone in the match may stop it for a moment, and anyone else may let it go on.
    fn change_pause(&mut self, from: u32, wanted: bool) {
        let Some(game) = &mut self.game else { return };
        let Some(player) = game.clients.iter().position(|&id| id == Some(from)) else {
            return;
        };
        let is_alone = game.clients.iter().flatten().count() == 1;
        let can_start = game.pause.is_none()
            && !game.is_waiting()
            && !game.running.is_over()
            && (is_alone || game.pauses[player] < MOST_PAUSES);
        if wanted && can_start {
            game.pauses[player] += u8::from(!is_alone);
            let ends = (!is_alone).then(|| Instant::now() + PAUSE);
            game.pause = Some((player as u8, ends));
        } else if !wanted && game.pause.is_some() {
            game.pause = None;
        } else {
            return;
        }
        self.tell_pause();
    }

    /// Passes on a line to all who may read it. The other team never gets what a team writes.
    fn chat(&mut self, from: u32, channel: Channel, text: &str) {
        let Some(game) = &self.game else { return };
        let Some(by) = game.clients.iter().position(|&id| id == Some(from)) else {
            return;
        };
        let text = clean_chat(text);
        let Some(writer) = self.clients.iter_mut().find(|client| client.id == from) else {
            return;
        };
        let now = Instant::now();
        let paid = writer.chat_paid.max(now) + CHAT_PAUSE;
        if text.is_empty() || paid > now + CHAT_AHEAD {
            return;
        }
        writer.chat_paid = paid;
        let by_team = game.running.setup().seats[by].team;
        let line = message(&ServerMessage::Chat(ChatLine {
            by: by as u8,
            channel,
            text,
        }));
        for (seat, &id) in game.running.setup().seats.iter().zip(&game.clients) {
            if (channel == Channel::All || seat.team == by_team)
                && let Some(client) = self.clients.iter_mut().find(|c| Some(c.id) == id)
            {
                client.send(&line);
            }
        }
    }

    fn tell_pause(&mut self) {
        let Some(game) = &self.game else { return };
        let message = message(&ServerMessage::Paused(game.pause()));
        for client in &mut self.clients {
            client.send(&message);
        }
    }

    fn play(&mut self) {
        if let Some(game) = &mut self.game
            && let Some((_, ends)) = game.pause
        {
            let now = Instant::now();
            game.due = now + Duration::from_secs_f32(DT);
            if ends.is_some_and(|ends| now >= ends) {
                game.pause = None;
                self.tell_pause();
            }
            return;
        }
        let Some(game) = &mut self.game else { return };
        let now = Instant::now();
        let tick = Duration::from_secs_f32(DT);
        if let Some(steps) = &mut game.steps {
            if *steps == 0 {
                return;
            }
            *steps -= 1;
        } else if now < game.due {
            return;
        }
        // The players look at the result. Everything stands still, but `run` still waits for
        // the next tick. Without this, it would use a whole core.
        if game.running.is_over() {
            game.due = now + tick;
            return;
        }
        game.due += tick;
        if now > game.due + tick * 4 {
            // After a long hitch, drop time instead of catching up all of it.
            game.due = now;
        }
        // One step shows everybody where they are. Then the match waits.
        game.due += std::mem::take(&mut game.countdown);
        game.running.step();
        if game.won_at.is_none() && game.running.winner().is_some() {
            game.won_at = Some(now);
        }
        let step_ms = now.elapsed().as_secs_f32() * 1e3;
        game.step_sum += step_ms;
        game.slowest_step = game.slowest_step.max(step_ms);
        game.most_units = game.most_units.max(game.running.world.len());
        for (team, stream) in game.streams.iter_mut().enumerate() {
            let seats = game.running.setup().seats.iter().enumerate();
            let players: Vec<(usize, u32)> = seats
                .filter(|(_, seat)| seat.team as usize == team)
                .filter_map(|(player, _)| game.clients[player].map(|id| (player, id)))
                .collect();
            if players.is_empty() {
                continue;
            }
            let update = stream.observer.observe(&game.running, step_ms);
            let Ok(update) = stream.packer.pack(update) else {
                continue;
            };
            let update = message(&ServerMessage::Packed(update));
            for (player, id) in players {
                let Some(client) = self.clients.iter_mut().find(|c| c.id == id) else {
                    continue;
                };
                let view = PlayerView::new(&game.running.world, player);
                client.send(&message(&ServerMessage::Player(view)));
                client.send(&update);
            }
        }
        // The last summaries of the players came while the Core burst.
        if game.running.is_over() {
            self.record_match();
            if let Some(game) = &mut self.game {
                game.is_recorded = true;
            }
        }
        self.work += now.elapsed().as_secs_f32();
    }

    /// Bots take over for players who left a match.
    fn drop_lost(&mut self) {
        let mut changed = false;
        while let Some(index) = self.clients.iter().position(|client| client.is_lost) {
            let client = self.clients.swap_remove(index);
            self.record(&client);
            let _ = client.stream.shutdown(Shutdown::Both);
            if let Some(game) = &mut self.game
                && let Some(player) = game.clients.iter().position(|&id| id == Some(client.id))
            {
                game.clients[player] = None;
                game.away[player] = Some((client.key, client.name.clone()));
                game.running.replace_by_bot(player);
            }
            self.lobby.slots.retain(|s| s.client != Some(client.id));
            if self.info.is_some() && self.lobby.host == client.id {
                // The next one decides.
                let next = self.lobby.slots.iter().find_map(|slot| slot.client);
                self.lobby.host = next.unwrap_or(u32::MAX);
            }
            changed = true;
        }
        if changed {
            self.publish_lobby();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::client::connect;
    use hb_sim::{Company, Gifts, Mission, MissionId};

    #[test]
    fn a_match_is_saved_once_when_it_is_over_and_not_when_the_players_leave() {
        let folder = std::env::temp_dir().join(format!("hb-over-{}", std::process::id()));
        let (newcomers, arrivals) = mpsc::channel();
        let mut hall = Hall::new(Mode::Lanes, arrivals, None);
        let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, 0)).unwrap();
        let address = listener.local_addr().unwrap();
        let limits = Limits {
            total: 1,
            per_address: 1,
        };
        let is_inside = Arc::new(AtomicBool::new(false));
        let door = std::thread::spawn({
            let is_inside = is_inside.clone();
            move || {
                let door = Door::new(VERSION, limits, None, move |newcomer, _| {
                    newcomers.send((newcomer, None)).unwrap();
                });
                let door = Arc::new(door);
                door.keep(&listener, || is_inside.load(Ordering::Relaxed))
            }
        });
        let _connection = connect(address, "Anna", Room::Any).unwrap();
        while hall.clients.is_empty() {
            hall.welcome();
            std::thread::yield_now();
        }
        is_inside.store(true, Ordering::Relaxed);
        door.join().unwrap().unwrap();

        // Nobody defends the Core, so this is over soon.
        let anna = hall.clients[0].id;
        let mission = Mission {
            id: MissionId::Night,
            gifts: Gifts::default(),
            company: Company::default(),
        };
        let say = |hall: &mut Hall, message| hall.handle(anna, Event::Message(message));
        let change = |hall: &mut Hall, change| say(hall, ClientMessage::Lobby(change));
        change(&mut hall, LobbyChange::Mission(mission));
        change(&mut hall, LobbyChange::StartNow);
        // What a room on the internet has.
        hall.info = Some(Arc::new(Mutex::new(RoomInfo {
            code: "ABCDE".into(),
            host: String::new(),
            people: 1,
            bots: 1,
            map: MapId::OneLane,
            is_open: false,
            is_playing: true,
            seconds: 0,
        })));
        hall.archive = Some(Arc::new(Archive::open(folder.clone()).unwrap()));
        let saved = || -> Vec<String> {
            let files = std::fs::read_dir(&folder).unwrap();
            let texts = files.map(|file| std::fs::read_to_string(file.unwrap().path()).unwrap());
            texts
                .flat_map(|text| text.lines().map(String::from).collect::<Vec<_>>())
                .collect()
        };
        let share = |seconds| {
            ClientMessage::Performance(Some(Box::new(Performance {
                seconds,
                ..Performance::default()
            })))
        };
        say(&mut hall, share(30.0));
        say(&mut hall, ClientMessage::Stalled(70));
        let mut has_ended = false;
        while !hall.game.as_ref().unwrap().running.is_over() {
            hall.game.as_mut().unwrap().due = Instant::now();
            hall.play();
            let game = hall.game.as_ref().unwrap();
            assert!(game.running.world.tick() < 600 * 30, "nobody has won");
            if game.won_at.is_some() && !has_ended {
                has_ended = true;
                assert!(saved().is_empty(), "too early for the last summary");
                say(&mut hall, share(222.0));
            }
        }
        let lines = saved();
        assert_eq!(lines.len(), 1, "{lines:?}");
        for part in ["\"seconds\":222.0", "\"stalls\":1,\"longest_stall\":70"] {
            assert!(lines[0].contains(part), "{part} is not in {lines:?}");
        }

        // The result is still on the screen.
        say(&mut hall, ClientMessage::Stalled(5000));
        hall.game.as_mut().unwrap().due = Instant::now();
        hall.play();
        change(&mut hall, LobbyChange::BackToLobby);
        hall.clients[0].is_lost = true;
        hall.drop_lost();
        assert_eq!(saved(), lines);
        std::fs::remove_dir_all(folder).unwrap();
    }
}
