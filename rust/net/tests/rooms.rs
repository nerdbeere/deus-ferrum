use hb_net::{
    ClientMessage, Lobby, LobbyChange, Options, Receiver, Room, Sender, ServerMessage, connect,
    list_rooms, serve,
};
use hb_sim::Kind;
use hb_sim::view::{Known, PlayerView};
use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, mpsc};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

struct Online {
    address: SocketAddr,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Online {
    fn start(rooms: usize) -> Self {
        let stop = Arc::new(AtomicBool::new(false));
        let (ready, port) = mpsc::channel();
        let thread = std::thread::spawn({
            let stop = stop.clone();
            move || {
                let options = Options { port: 0, rooms };
                serve(&options, &stop, |port| ready.send(port).unwrap()).unwrap();
            }
        });
        Self {
            address: ([127, 0, 0, 1], port.recv().unwrap()).into(),
            stop,
            thread: Some(thread),
        }
    }
}

impl Drop for Online {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
        self.thread.take().unwrap().join().unwrap();
    }
}

struct Player {
    sender: Arc<Sender>,
    receiver: Receiver,
    code: String,
    key: u64,
    you: u32,
}

impl Player {
    fn enter(online: &Online, name: &str, room: Room) -> Result<Self, String> {
        let (sender, mut receiver) = connect(online.address, name, room).unwrap();
        match receiver.receive().map_err(|error| error.to_string())? {
            ServerMessage::Welcome { you, code, key } => Ok(Self {
                sender,
                receiver,
                code,
                key,
                you,
            }),
            ServerMessage::Refused(reason) => Err(reason),
            other => panic!("{other:?}"),
        }
    }

    fn change(&self, change: LobbyChange) {
        self.sender.send(&ClientMessage::Lobby(change));
    }

    fn lobby(&mut self, until: impl Fn(&Lobby) -> bool) -> Lobby {
        loop {
            if let ServerMessage::Lobby(lobby) = self.receiver.receive().unwrap()
                && until(&lobby)
            {
                return lobby;
            }
        }
    }

    /// Follows the match for so many updates.
    fn play(&mut self, known: &mut Known, updates: usize) -> PlayerView {
        let mut me = PlayerView::default();
        let mut seen = 0;
        while seen < updates {
            match self.receiver.receive().unwrap() {
                ServerMessage::Player(view) => me = view,
                ServerMessage::Team(update) => {
                    known.apply(*update);
                    seen += 1;
                }
                _ => {}
            }
        }
        me
    }
}

const NEW: Room = Room::New { is_open: false };

#[test]
fn friends_meet_by_code_and_rooms_do_not_mix() {
    let online = Online::start(4);
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    let mut other = Player::enter(&online, "Other", NEW).unwrap();
    assert_ne!(anna.code, other.code);
    // However people type it.
    let typed = format!(" {}-{} ", &anna.code[..2].to_lowercase(), &anna.code[2..]);
    let ben = Player::enter(&online, "Ben", Room::Code(typed)).unwrap();
    let lobby = anna.lobby(|lobby| lobby.slots.len() == 2);
    assert_eq!(
        (lobby.host, lobby.slots[1].name.as_str()),
        (anna.you, "Ben")
    );
    assert_eq!(other.lobby(|_| true).slots.len(), 1);

    // When the host leaves, somebody else takes over.
    anna.sender.close();
    let mut ben = ben;
    let lobby = ben.lobby(|lobby| lobby.slots.len() == 1);
    assert_eq!(lobby.host, ben.you);
}

#[test]
fn wrong_codes_and_full_servers_say_so() {
    let online = Online::start(1);
    let reason = Player::enter(&online, "Lost", Room::Code("QQQQQ".into())).err();
    assert!(reason.unwrap().contains("QQQQQ"));
    let _room = Player::enter(&online, "First", NEW).unwrap();
    let reason = Player::enter(&online, "Second", NEW).err();
    assert!(reason.unwrap().contains("full"));
}

#[test]
fn only_open_rooms_are_listed_until_they_start() {
    let online = Online::start(4);
    let _secret = Player::enter(&online, "Secret", NEW).unwrap();
    let mut open = Player::enter(&online, "Open", Room::New { is_open: true }).unwrap();
    open.lobby(|lobby| lobby.slots.len() == 1);
    std::thread::sleep(Duration::from_millis(100));
    let rooms = list_rooms(online.address).unwrap();
    assert_eq!(rooms.len(), 1);
    assert_eq!(
        (rooms[0].host.as_str(), &rooms[0].code),
        ("Open", &open.code)
    );
    open.change(LobbyChange::AddBot(1));
    open.lobby(|lobby| lobby.slots.len() == 2);
    open.change(LobbyChange::Start);
    open.lobby(|lobby| lobby.is_playing);
    std::thread::sleep(Duration::from_millis(100));
    assert!(list_rooms(online.address).unwrap().is_empty());
}

#[test]
fn after_a_lost_connection_the_player_goes_on_with_the_same_commander() {
    let online = Online::start(2);
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    let room = Room::Code(anna.code.clone());
    let mut ben = Player::enter(&online, "Ben", room.clone()).unwrap();
    anna.lobby(|lobby| lobby.slots.len() == 2);
    // On the same side, so that the new beginning concerns both.
    anna.change(LobbyChange::Team { slot: 1, team: 0 });
    anna.change(LobbyChange::AddBot(1));
    let commander = Kind::Shrike;
    ben.change(LobbyChange::Commander { slot: 1, commander });
    let is_ready = |lobby: &Lobby| lobby.slots.len() == 3 && lobby.slots[1].commander == commander;
    anna.lobby(is_ready);
    anna.change(LobbyChange::Start);
    let (mut hers, mut his) = (Known::default(), Known::default());
    let before = ben.play(&mut his, 40).commander.unwrap();
    anna.play(&mut hers, 40);

    ben.sender.close();
    anna.lobby(|lobby| lobby.slots.len() == 2);
    // Strangers do not get in, with or without a key.
    assert!(Player::enter(&online, "Eve", room).is_err());
    let code = anna.code.clone();
    let wrong = Room::Back {
        code: code.clone(),
        key: ben.key ^ 1,
    };
    assert!(Player::enter(&online, "Eve", wrong).is_err());
    let back = Room::Back { code, key: ben.key };
    let mut ben = Player::enter(&online, "Ben", back.clone()).unwrap();
    let mut his = Known::default();
    let after = ben.play(&mut his, 40).commander.unwrap();
    assert_eq!(before, after);
    assert_eq!(his.unit(after).unwrap().kind, commander);
    // Each key works only once.
    assert!(Player::enter(&online, "Eve", back).is_err());
    // The old connection may still look alive when the player returns.
    let back = Room::Back {
        code: anna.code.clone(),
        key: ben.key,
    };
    let mut ben = Player::enter(&online, "Ben", back).unwrap();
    let mut his = Known::default();
    assert_eq!(ben.play(&mut his, 5).commander.unwrap(), before);

    // Both see the same, without leftovers.
    let target = his.now.tick.max(hers.now.tick) + 60;
    while his.now.tick < target {
        ben.play(&mut his, 1);
    }
    while hers.now.tick < target {
        anna.play(&mut hers, 1);
    }
    let ids = |known: &Known| {
        let mut ids: Vec<_> = known.units.iter().map(|unit| unit.id).collect();
        ids.sort();
        ids
    };
    assert_eq!(ids(&his), ids(&hers));
}

#[test]
fn garbage_and_silence_are_dropped_and_do_no_harm() {
    let online = Online::start(2);
    let hangs_up = |bytes: &[u8]| {
        let mut stream = TcpStream::connect(online.address).unwrap();
        stream.write_all(bytes).unwrap();
        stream
            .set_read_timeout(Some(Duration::from_secs(8)))
            .unwrap();
        let start = Instant::now();
        let mut answer = Vec::new();
        // An error is fine as well, as long as it is not a timeout.
        let _ = stream.read_to_end(&mut answer);
        assert!(start.elapsed() < Duration::from_secs(7), "still connected");
    };
    hangs_up(b"GET / HTTP/1.1\r\nHost: example.com\r\n\r\n");
    hangs_up(&[255; 64]);
    hangs_up(&[4, 0, 0, 0, 9, 9, 9, 9]);
    hangs_up(b"");
    assert!(Player::enter(&online, "Fine", NEW).is_ok());
}

#[test]
fn one_address_cannot_take_all_connections() {
    let online = Online::start(8);
    let crowd: Vec<_> = (0..40)
        .map(|_| TcpStream::connect(online.address).unwrap())
        .collect();
    std::thread::sleep(Duration::from_millis(300));
    // The last ones were turned away at once, not after a while.
    let mut last = crowd.last().unwrap();
    last.set_read_timeout(Some(Duration::from_secs(1))).unwrap();
    let start = Instant::now();
    let _ = last.read(&mut [0]);
    assert!(start.elapsed() < Duration::from_millis(500));
    drop(crowd);
    std::thread::sleep(Duration::from_millis(300));
    assert!(Player::enter(&online, "Later", NEW).is_ok());
}
