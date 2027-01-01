use hb_net::{
    ClientMessage, Lobby, LobbyChange, Options, Performance, Receiver, Room, Sender, ServerMessage,
    VERSION, connect, list_rooms, serve,
};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{Kind, Skill};
use std::io::{Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, mpsc};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

struct Online {
    address: SocketAddr,
    admin: SocketAddr,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Online {
    fn start(rooms: usize) -> Self {
        Self::version(VERSION, rooms, None)
    }

    /// With a folder, versions take over from each other.
    fn version(version: &str, rooms: usize, folder: Option<&Path>) -> Self {
        Self::with(Options {
            port: 0,
            rooms,
            admin: Some(0),
            version: version.to_string(),
            handover: folder.map(Path::to_path_buf),
            reports: None,
        })
    }

    fn with(options: Options) -> Self {
        let stop = Arc::new(AtomicBool::new(false));
        let (ready, port) = mpsc::channel();
        let thread = std::thread::spawn({
            let stop = stop.clone();
            move || {
                serve(&options, &stop, |port, admin| {
                    ready.send((port, admin.unwrap())).unwrap()
                })
                .unwrap();
            }
        });
        let (port, admin) = port.recv().unwrap();
        Self {
            address: ([127, 0, 0, 1], port).into(),
            admin: ([127, 0, 0, 1], admin).into(),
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
fn the_list_shows_open_rooms_and_says_when_they_play() {
    let online = Online::start(4);
    let _secret = Player::enter(&online, "Secret", NEW).unwrap();
    let mut open = Player::enter(&online, "Open", Room::New { is_open: true }).unwrap();
    open.lobby(|lobby| lobby.slots.len() == 1);
    std::thread::sleep(Duration::from_millis(100));
    let rooms = list_rooms(online.address).unwrap().list.rooms;
    assert_eq!(rooms.len(), 1);
    assert_eq!(
        (rooms[0].host.as_str(), &rooms[0].code),
        ("Open", &open.code)
    );
    open.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    open.lobby(|lobby| lobby.slots.len() == 2);
    open.change(LobbyChange::StartNow);
    open.lobby(|lobby| lobby.is_playing);
    std::thread::sleep(Duration::from_millis(100));
    let list = list_rooms(online.address).unwrap().list;
    assert!(list.rooms[0].is_playing);
    assert_eq!((list.rooms[0].people, list.rooms[0].bots), (1, 1));
    // Counts, but nobody learns more about it.
    assert_eq!((list.rooms.len(), list.people), (1, 2));
}

#[test]
fn only_the_host_opens_and_closes_a_room_for_strangers() {
    let online = Online::start(2);
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    let ben = Player::enter(&online, "Ben", Room::Code(anna.code.clone())).unwrap();
    anna.lobby(|lobby| lobby.slots.len() == 2);
    ben.change(LobbyChange::Open(true));
    std::thread::sleep(Duration::from_millis(150));
    assert!(list_rooms(online.address).unwrap().list.rooms.is_empty());
    anna.change(LobbyChange::Open(true));
    anna.lobby(|lobby| lobby.is_open);
    std::thread::sleep(Duration::from_millis(100));
    assert_eq!(list_rooms(online.address).unwrap().list.rooms.len(), 1);
}

/// Says hello like a game of that version.
fn hello(online: &Online, version: &str, room: Room) -> TcpStream {
    let hello = ClientMessage::Hello {
        version: version.into(),
        name: "Raw".into(),
        room,
    };
    let content = postcard::to_stdvec(&hello).unwrap();
    let mut stream = TcpStream::connect(online.address).unwrap();
    let length = (content.len() as u32).to_le_bytes();
    stream.write_all(&length).unwrap();
    stream.write_all(&content).unwrap();
    stream
}

#[test]
fn other_versions_learn_what_to_do() {
    let online = Online::start(1);
    let ask = |version: &str| {
        let mut answer = Vec::new();
        let mut stream = hello(&online, version, Room::List);
        stream.read_to_end(&mut answer).unwrap();
        String::from_utf8_lossy(&answer).into_owned()
    };
    assert!(ask("0.0.9").contains("Restart the game"));
    assert!(ask("999.0.0").contains("Try again later"));
    assert!(ask("nonsense \u{1f480}\u{1f480}\u{1f480}\u{1f480}\u{1f480}").contains("version"));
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
    anna.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    let commander = Kind::Shrike;
    ben.change(LobbyChange::Commander { slot: 1, commander });
    let is_ready = |lobby: &Lobby| lobby.slots.len() == 3 && lobby.slots[1].commander == commander;
    anna.lobby(is_ready);
    anna.change(LobbyChange::StartNow);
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

/// What the page of the server answers.
fn ask(online: &Online, request: &str, headers: &str) -> String {
    let mut stream = TcpStream::connect(online.admin).unwrap();
    write!(stream, "{request} HTTP/1.1\r\n{headers}\r\n").unwrap();
    let mut answer = String::new();
    stream.read_to_string(&mut answer).unwrap();
    answer
}

const FROM_PAGE: &str = "Host: localhost:47811\r\nX-Deus-Ferrum: admin\r\n";

/// Waits until the server tells that, or gives up.
fn sees(online: &Online, what: &str) -> bool {
    let until = Instant::now() + Duration::from_secs(5);
    while Instant::now() < until {
        if ask(online, "GET /state", FROM_PAGE).contains(what) {
            return true;
        }
        std::thread::sleep(Duration::from_millis(50));
    }
    false
}

#[test]
fn pages_of_strangers_cannot_look_after_the_server() {
    let online = Online::start(2);
    let _anna = Player::enter(&online, "Anna", Room::New { is_open: true }).unwrap();
    let strangers = [
        // A form or a script of another page.
        "Host: localhost:47811\r\nOrigin: https://evil.example\r\n",
        // A name that was made to point at this computer.
        "Host: evil.example:47811\r\nX-Deus-Ferrum: admin\r\n",
        "Host: localhost.evil.example\r\nX-Deus-Ferrum: admin\r\n",
        "X-Deus-Ferrum: admin\r\n",
    ];
    for headers in strangers {
        for request in ["GET /state", "POST /closing/on"] {
            let answer = ask(&online, request, headers);
            assert!(answer.starts_with("HTTP/1.1 403"), "{headers}{answer}");
            assert!(!answer.contains("Anna"));
        }
    }
    assert!(sees(&online, "\"is_closing\":false"));
    // Asking for permission first gets none.
    let answer = ask(&online, "OPTIONS /closing/on", FROM_PAGE);
    assert!(!answer.contains("Access-Control"), "{answer}");
}

#[test]
fn the_page_closes_rooms_and_keeps_new_ones_away() {
    let online = Online::start(4);
    let mut anna = Player::enter(&online, "Anna", Room::New { is_open: true }).unwrap();
    let mut ben = Player::enter(&online, "Ben", Room::New { is_open: true }).unwrap();
    assert!(sees(&online, "Anna"));

    ask(&online, "POST /closing/on", FROM_PAGE);
    assert!(Player::enter(&online, "Cem", Room::New { is_open: true }).is_err());
    // Those that exist go on.
    Player::enter(&online, "Dora", Room::Code(ben.code.clone())).unwrap();
    ask(&online, "POST /closing/off", FROM_PAGE);
    Player::enter(&online, "Cem", Room::New { is_open: true }).unwrap();

    let close = format!("POST /rooms/{}/close", anna.code);
    assert!(ask(&online, &close, FROM_PAGE).starts_with("HTTP/1.1 204"));
    while anna.receiver.receive().is_ok() {}
    assert!(Player::enter(&online, "Eve", Room::Code(anna.code.clone())).is_err());
    let nonsense = ask(&online, "POST /rooms/NOPE/close", FROM_PAGE);
    assert!(nonsense.starts_with("HTTP/1.1 404"));
    // Nobody else was disturbed.
    ben.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    while !matches!(ben.receiver.receive().unwrap(), ServerMessage::Lobby(l) if l.slots.iter().any(|s| s.client.is_none()))
    {
    }
}

#[test]
fn ping_and_stalls_are_known_on_both_sides() {
    let online = Online::start(1);
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    anna.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    anna.change(LobbyChange::StartNow);
    let ping = loop {
        if let ServerMessage::Ping(Some(ping)) = anna.receiver.receive().unwrap() {
            break ping;
        }
    };
    assert!(ping < 1000, "{ping} ms on the same computer");
    for milliseconds in [80, 240, 60] {
        anna.sender.send(&ClientMessage::Stalled(milliseconds));
    }
    assert!(sees(&online, "\"longest_stall\":240"));
    assert!(sees(&online, "\"stalls\":3"));
    // The next match counts from the start.
    anna.change(LobbyChange::BackToLobby);
    anna.lobby(|lobby| !lobby.is_playing);
    anna.change(LobbyChange::StartNow);
    anna.lobby(|lobby| lobby.is_playing);
    anna.sender.send(&ClientMessage::Stalled(70));
    assert!(sees(&online, "\"longest_stall\":70"));
    assert!(sees(&online, "\"stalls\":1"));
}

#[test]
fn only_what_players_share_is_saved_and_without_their_names() {
    let folder = std::env::temp_dir().join(format!("hb-reports-{}", std::process::id()));
    let online = Online::with(Options {
        port: 0,
        rooms: 1,
        admin: Some(0),
        version: VERSION.into(),
        handover: None,
        reports: Some(folder.clone()),
    });
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    let friends = ["Ben", "Carla"];
    let friends = friends.map(|name| {
        let room = Room::Code(anna.code.clone());
        Player::enter(&online, name, room).unwrap()
    });
    anna.lobby(|lobby| lobby.slots.len() == 3);
    anna.change(LobbyChange::StartNow);
    anna.play(&mut Known::default(), 5);
    let performance = |graphics: &str| {
        ClientMessage::Performance(Some(Box::new(Performance {
            seconds: 60.0,
            frame_usual: 8.3,
            frame_slow: f32::NAN,
            hitches: 2,
            buffer: 4.0,
            processor: "A processor".into(),
            graphics: graphics.into(),
            memory: 16_384,
            system: "Windows 10".into(),
            width: 1920,
            height: 1080,
            is_fullscreen: true,
            render_scale: 1.0,
            antialiasing: 2,
            shadows: 2,
            frame_limit: 0,
            has_vsync: false,
        })))
    };
    // Each one replaces the one before, and the last word counts.
    anna.sender.send(&performance("An old card"));
    let long = format!("A \"new\"\ncard{}", "!".repeat(200));
    anna.sender.send(&performance(&long));
    friends[0].sender.send(&performance("A secret card"));
    friends[0].sender.send(&ClientMessage::Performance(None));
    anna.play(&mut Known::default(), 10);
    for friend in &friends {
        friend.sender.close();
    }
    anna.lobby(|lobby| lobby.slots.len() == 1);
    anna.change(LobbyChange::BackToLobby);
    anna.lobby(|lobby| !lobby.is_playing);

    let files: Vec<_> = std::fs::read_dir(&folder).unwrap().collect();
    assert_eq!(files.len(), 1);
    let saved = std::fs::read_to_string(files[0].as_ref().unwrap().path()).unwrap();
    assert_eq!(saved.lines().count(), 1, "{saved}");
    let graphics = format!("A \\\"new\\\"card{}\"", "!".repeat(64 - 11));
    for part in [
        &graphics,
        "\"frame_usual\":8.3",
        "\"frame_slow\":null",
        "\"players\":3",
        "\"map\":\"OneLane\"",
        "\"stalls\":0",
    ] {
        assert!(saved.contains(part), "{part} is not in {saved}");
    }
    for secret in ["Anna", "127.0.0.1", &anna.code, "old card", "secret"] {
        assert!(!saved.contains(secret), "{secret} is in {saved}");
    }
    std::fs::remove_dir_all(folder).unwrap();
}

#[test]
fn who_is_kicked_from_a_match_cannot_return_to_it() {
    let online = Online::start(1);
    let mut anna = Player::enter(&online, "Anna", Room::New { is_open: false }).unwrap();
    anna.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    anna.change(LobbyChange::StartNow);
    assert!(sees(&online, "\"is_playing\":true"));
    let kick = format!("POST /rooms/{}/kick/{}", anna.code, anna.you);
    assert!(ask(&online, &kick, FROM_PAGE).starts_with("HTTP/1.1 204"));
    while anna.receiver.receive().is_ok() {}
    let back = Room::Back {
        code: anna.code.clone(),
        key: anna.key,
    };
    assert!(Player::enter(&online, "Anna", back).is_err());
}

#[test]
fn bots_make_room_for_people_but_people_do_not() {
    let online = Online::start(1);
    let mut anna = Player::enter(&online, "Anna", NEW).unwrap();
    for team in [0, 0, 0, 0, 1, 1, 1, 1, 1] {
        anna.change(LobbyChange::AddBot {
            team,
            skill: Skill::Hard,
        });
    }
    anna.lobby(|lobby| lobby.slots.len() == 10);
    let enter = |name: &str| Player::enter(&online, name, Room::Code(anna.code.clone()));
    let _guests: Vec<Player> = (0..9).map(|_| enter("Guest").unwrap()).collect();
    assert_eq!(enter("Late").err().unwrap(), "The match is full.");
    let lobby = anna.lobby(|lobby| lobby.slots.iter().all(|slot| slot.client.is_some()));
    let west = lobby.slots.iter().filter(|slot| slot.team == 0).count();
    assert_eq!((lobby.slots.len(), west), (10, 5));
}

#[cfg(unix)]
mod updates {
    use super::*;

    /// Removed at the end. Paths of sockets have to be short.
    struct Folder(PathBuf);

    impl Folder {
        fn new(name: &str) -> Self {
            let path = PathBuf::from(format!("/tmp/df-{}-{name}", std::process::id()));
            std::fs::create_dir_all(&path).unwrap();
            Self(path)
        }
    }

    impl Drop for Folder {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    const NEWER: &str = "999.0.0";

    /// The first answer of the server to a game of that version.
    fn answer(online: &Online, version: &str, room: Room) -> ServerMessage {
        let mut stream = hello(online, version, room);
        let mut length = [0; 4];
        stream.read_exact(&mut length).unwrap();
        let mut content = vec![0; u32::from_le_bytes(length) as usize];
        stream.read_exact(&mut content).unwrap();
        postcard::from_bytes(&content).unwrap()
    }

    fn opens(online: &Online, version: &str) -> bool {
        matches!(answer(online, version, NEW), ServerMessage::Welcome { .. })
    }

    /// Everything until the server hangs up, and its last word.
    fn last_word(player: &mut Player) -> Option<String> {
        let mut word = None;
        while let Ok(message) = player.receiver.receive() {
            if let ServerMessage::Refused(reason) = message {
                word = Some(reason);
            }
        }
        word
    }

    fn in_match(online: &Online, name: &str) -> Player {
        let mut player = Player::enter(online, name, NEW).unwrap();
        player.change(LobbyChange::AddBot {
            team: 1,
            skill: Skill::Hard,
        });
        player.lobby(|lobby| lobby.slots.len() == 2);
        player.change(LobbyChange::StartNow);
        player.play(&mut Known::default(), 5);
        player
    }

    fn ends(online: &Online) -> bool {
        let until = Instant::now() + Duration::from_secs(10);
        while Instant::now() < until {
            if online.thread.as_ref().unwrap().is_finished() {
                return true;
            }
            std::thread::sleep(Duration::from_millis(50));
        }
        false
    }

    #[test]
    fn a_new_version_takes_over_and_the_old_one_finishes_its_match() {
        let folder = Folder::new("over");
        let old = Online::version(VERSION, 4, Some(&folder.0));
        let mut anna = in_match(&old, "Anna");
        let mut waiting = Player::enter(&old, "Waiting", NEW).unwrap();
        let new = Online::version(NEWER, 4, Some(&folder.0));
        assert_eq!((new.address, new.admin), (old.address, old.admin));

        // Who only waits learns why it ends. The match goes on.
        assert!(last_word(&mut waiting).unwrap().contains("Restart"));
        anna.play(&mut Known::default(), 60);

        // The new version is there at once, the old one starts nothing any more.
        assert!(opens(&new, NEWER));
        for room in [NEW, Room::List, Room::Code(anna.code.clone())] {
            let ServerMessage::Refused(reason) = answer(&new, VERSION, room) else {
                panic!("let in");
            };
            assert!(reason.contains("Restart the game"), "{reason}");
        }

        // Who loses the connection gets back into the match, through the new version.
        anna.sender.close();
        std::thread::sleep(Duration::from_millis(200));
        let back = Room::Back {
            code: anna.code.clone(),
            key: anna.key,
        };
        let mut anna = Player::enter(&new, "Anna", back).unwrap();
        anna.play(&mut Known::default(), 60);

        // The page of the new one looks after both.
        assert!(sees(&new, &format!("\"version\":\"{VERSION}\"")));
        assert!(sees(&new, "Anna"));

        // Back in the lobby there is no next match.
        anna.change(LobbyChange::BackToLobby);
        anna.change(LobbyChange::StartNow);
        assert!(last_word(&mut anna).unwrap().contains("Restart"));
        assert!(ends(&old));
        assert!(opens(&new, NEWER));
        let gone = answer(&new, VERSION, Room::List);
        assert!(matches!(gone, ServerMessage::Refused(reason) if reason.contains(NEWER)));
    }

    #[test]
    fn old_and_new_matches_share_the_limit_and_the_page_closes_both() {
        let folder = Folder::new("limit");
        let old = Online::version(VERSION, 1, Some(&folder.0));
        let mut anna = in_match(&old, "Anna");
        let new = Online::version(NEWER, 1, Some(&folder.0));
        assert!(!opens(&new, NEWER));
        let close = format!("POST /rooms/{}/close", anna.code);
        assert!(ask(&new, &close, FROM_PAGE).starts_with("HTTP/1.1 204"));
        last_word(&mut anna);
        assert!(ends(&old));
        assert!(opens(&new, NEWER));
    }

    #[test]
    fn several_updates_during_one_match() {
        let folder = Folder::new("chain");
        let old = Online::version(VERSION, 4, Some(&folder.0));
        let anna = in_match(&old, "Anna");
        let middle = Online::version("998.0.0", 4, Some(&folder.0));
        let new = Online::version(NEWER, 4, Some(&folder.0));
        assert!(ends(&middle), "had nothing to finish");
        anna.sender.close();
        std::thread::sleep(Duration::from_millis(200));
        let back = Room::Back {
            code: anna.code.clone(),
            key: anna.key,
        };
        let mut anna = Player::enter(&new, "Anna", back).unwrap();
        anna.play(&mut Known::default(), 30);
        assert!(opens(&new, NEWER));
    }

    #[test]
    fn old_versions_do_not_take_over_and_failed_updates_change_nothing() {
        let folder = Folder::new("fail");
        let online = Online::version(VERSION, 4, Some(&folder.0));
        let start = |version: &str| {
            let options = Options {
                port: 0,
                rooms: 1,
                admin: None,
                version: version.into(),
                handover: Some(folder.0.clone()),
                reports: None,
            };
            serve(&options, &AtomicBool::new(true), |_, _| {})
        };
        for version in ["0.0.1", VERSION] {
            let error = start(version).unwrap_err();
            assert_eq!(error.kind(), std::io::ErrorKind::AlreadyExists);
        }
        // One that asks for the port and dies before it is ready.
        {
            let path = folder.0.join(format!("{VERSION}.sock"));
            let mut stream = std::os::unix::net::UnixStream::connect(path).unwrap();
            stream.write_all(b"T").unwrap();
            stream.read_exact(&mut [0]).unwrap();
        }
        std::thread::sleep(Duration::from_millis(200));
        assert!(opens(&online, VERSION));
        // What a crash leaves behind is no hindrance.
        std::fs::write(folder.0.join("0.0.2.sock"), "").unwrap();
        std::fs::write(folder.0.join("998.0.0.sock"), "").unwrap();
        let new = Online::version(NEWER, 4, Some(&folder.0));
        assert!(opens(&new, NEWER));
        // Not every version that strangers claim to have is the name of a file.
        let strange = answer(&new, "../../etc/passwd", Room::List);
        assert!(matches!(strange, ServerMessage::Refused(_)));
    }
}
