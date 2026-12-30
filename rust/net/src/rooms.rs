//! Many matches on one server, for playing over the internet. Every room is a hall with
//! its own thread, and players get in with its code.

use crate::door::{self, Limits, Newcomer};
use crate::protocol::{Room, RoomInfo, ServerMessage, encode};
use crate::server::{Hall, Newcomers};
use hb_sim::Mode;
use std::collections::HashMap;
use std::io::{self, Write};
use std::net::{Shutdown, TcpListener};
use std::sync::atomic::AtomicBool;
use std::sync::{Arc, Mutex, MutexGuard, mpsc};

/// Without letters and digits that are easy to confuse.
const LETTERS: &[u8] = b"ABCDEFGHJKLMNPQRSTUVWXYZ";
const CODE_LENGTH: usize = 5;
const MOST_LISTED: usize = 50;

struct Entry {
    newcomers: Newcomers,
    info: Arc<Mutex<RoomInfo>>,
}

#[derive(Clone)]
struct Rooms {
    all: Arc<Mutex<HashMap<String, Entry>>>,
    most: usize,
}

pub struct Options {
    pub port: u16,
    /// How many matches there can be at the same time.
    pub rooms: usize,
}

/// Runs a server until `stop`; `ready` gets the port that it listens on.
pub fn serve(options: &Options, stop: &AtomicBool, ready: impl FnOnce(u16)) -> io::Result<()> {
    // Both kinds of addresses where the system has them.
    let listener = TcpListener::bind(("::", options.port))
        .or_else(|_| TcpListener::bind(("0.0.0.0", options.port)))?;
    ready(listener.local_addr()?.port());
    let limits = Limits {
        total: options.rooms * 12,
        // A whole team may sit behind one router.
        per_address: 16,
    };
    let rooms = Rooms {
        all: Arc::default(),
        most: options.rooms,
    };
    door::keep(&listener, limits, stop, move |newcomer, room| {
        rooms.receive(newcomer, room);
    })
}

/// Fills numbers with what nobody can guess.
pub(crate) fn random() -> u64 {
    let mut bytes = [0; 8];
    getrandom::fill(&mut bytes).expect("the system has random numbers");
    u64::from_le_bytes(bytes)
}

fn new_code() -> String {
    let mut number = random();
    let mut letter = || {
        let letter = LETTERS[(number % LETTERS.len() as u64) as usize];
        number /= LETTERS.len() as u64;
        letter as char
    };
    (0..CODE_LENGTH).map(|_| letter()).collect()
}

fn tidy(code: &str) -> String {
    let letters = code.chars().filter(char::is_ascii_alphanumeric);
    letters.map(|c| c.to_ascii_uppercase()).take(16).collect()
}

impl Rooms {
    fn lock(&self) -> MutexGuard<'_, HashMap<String, Entry>> {
        self.all.lock().unwrap_or_else(|broken| broken.into_inner())
    }

    fn receive(&self, newcomer: Newcomer, room: Room) {
        match room {
            Room::List => self.list(newcomer),
            Room::New { is_open } => self.open(newcomer, is_open),
            Room::Any => newcomer.refuse("This server needs the code of a room."),
            Room::Code(code) => self.enter(newcomer, &code, None),
            Room::Back { code, key } => self.enter(newcomer, &code, Some(key)),
        }
    }

    fn list(&self, mut newcomer: Newcomer) {
        let infos = self.lock();
        let infos = infos.values().filter_map(|entry| entry.info.lock().ok());
        let open = infos.filter(|info| info.is_open && !info.is_playing);
        let open: Vec<RoomInfo> = open.take(MOST_LISTED).map(|info| info.clone()).collect();
        let _ = newcomer
            .stream
            .write_all(&encode(&ServerMessage::Rooms(open)));
        let _ = newcomer.stream.shutdown(Shutdown::Both);
    }

    fn enter(&self, newcomer: Newcomer, code: &str, key: Option<u64>) {
        let code = tidy(code);
        let door = self.lock().get(&code).map(|entry| entry.newcomers.clone());
        let Some(door) = door else {
            newcomer.refuse(&format!("There is no match with the code {code}."));
            return;
        };
        // The room may be closing at this very moment.
        if let Err(mpsc::SendError((newcomer, _))) = door.send((newcomer, key)) {
            newcomer.refuse("This match is over.");
        }
    }

    fn open(&self, newcomer: Newcomer, is_open: bool) {
        let mut all = self.lock();
        if all.len() >= self.most {
            drop(all);
            newcomer.refuse("The server is full. Try again in a few minutes.");
            return;
        }
        let mut code = new_code();
        while all.contains_key(&code) {
            code = new_code();
        }
        let info = Arc::new(Mutex::new(RoomInfo {
            code: code.clone(),
            host: String::new(),
            players: 0,
            mode: Mode::Lanes,
            is_open,
            is_playing: false,
        }));
        let (newcomers, arrivals) = mpsc::channel();
        let mut hall = Hall::new(Mode::Lanes, arrivals, Some(info.clone()));
        let rooms = self.clone();
        let name = code.clone();
        let thread = std::thread::Builder::new()
            .name(format!("room {code}"))
            .spawn(move || {
                // Leaves the list even if the match crashes.
                let _leave = Leave { rooms, code: name };
                hall.run(&AtomicBool::new(false));
            });
        if let Err(error) = thread {
            drop(all);
            newcomer.refuse(&format!("The server cannot open another room: {error}"));
            return;
        }
        println!("room {code} opened, {} in all", all.len() + 1);
        let _ = newcomers.send((newcomer, None));
        all.insert(code, Entry { newcomers, info });
    }
}

struct Leave {
    rooms: Rooms,
    code: String,
}

impl Drop for Leave {
    fn drop(&mut self) {
        let mut all = self.rooms.lock();
        all.remove(&self.code);
        println!("room {} closed, {} left", self.code, all.len());
    }
}
