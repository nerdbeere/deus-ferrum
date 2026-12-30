//! Many matches on one server, for playing over the internet. Every room is a hall with
//! its own thread, and players get in with its code.

use crate::admin::{self, Desk, Order, Report, RoomState};
use crate::door::{self, Limits, Newcomer};
use crate::protocol::{Room, RoomInfo, RoomList, ServerMessage, encode};
use crate::server::{Hall, Newcomers};
use hb_sim::{MapId, Mode};
use std::cmp::Reverse;
use std::collections::HashMap;
use std::io::{self, Write};
use std::net::{Shutdown, TcpListener};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, mpsc};
use std::time::Instant;

/// Without letters and digits that are easy to confuse.
const LETTERS: &[u8] = b"ABCDEFGHJKLMNPQRSTUVWXYZ";
const CODE_LENGTH: usize = 5;
const MOST_LISTED: usize = 50;

struct Entry {
    newcomers: Newcomers,
    info: Arc<Mutex<RoomInfo>>,
    report: Arc<Mutex<Report>>,
    orders: mpsc::Sender<Order>,
    since: Instant,
}

#[derive(Clone)]
pub(crate) struct Rooms {
    all: Arc<Mutex<HashMap<String, Entry>>>,
    most: usize,
    /// No new ones, because the server is about to be updated.
    is_closing: Arc<AtomicBool>,
}

pub struct Options {
    pub port: u16,
    /// How many matches there can be at the same time.
    pub rooms: usize,
    /// Port of the page to look after it, only for this computer.
    pub admin: Option<u16>,
}

/// Runs a server until `stop`; `ready` gets the ports of the matches and of the page.
pub fn serve(
    options: &Options,
    stop: &AtomicBool,
    ready: impl FnOnce(u16, Option<u16>),
) -> io::Result<()> {
    // Both kinds of addresses where the system has them.
    let listener = TcpListener::bind(("::", options.port))
        .or_else(|_| TcpListener::bind(("0.0.0.0", options.port)))?;
    let limits = Limits {
        total: options.rooms * 12,
        // A whole team may sit behind one router.
        per_address: 16,
    };
    let rooms = Rooms {
        all: Arc::default(),
        most: options.rooms,
        is_closing: Arc::default(),
    };
    let admin = options.admin.map(|port| admin::open(port, rooms.clone()));
    ready(listener.local_addr()?.port(), admin.transpose()?);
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

    pub fn most(&self) -> usize {
        self.most
    }

    pub fn is_closing(&self) -> bool {
        self.is_closing.load(Ordering::Relaxed)
    }

    pub fn set_closing(&self, is_closing: bool) {
        self.is_closing.store(is_closing, Ordering::Relaxed);
    }

    pub fn states(&self) -> Vec<RoomState> {
        let all = self.lock();
        let state = |(code, entry): (&String, &Entry)| {
            Some(RoomState {
                code: code.clone(),
                is_open: entry.info.lock().ok()?.is_open,
                age: entry.since.elapsed().as_secs(),
                report: entry.report.lock().ok()?.clone(),
            })
        };
        all.iter().filter_map(state).collect()
    }

    /// Whether that room exists.
    pub fn order(&self, code: &str, order: Order) -> bool {
        let all = self.lock();
        all.get(code)
            .is_some_and(|entry| entry.orders.send(order).is_ok())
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
        let mut list = RoomList {
            rooms: Vec::new(),
            people: 0,
        };
        for entry in self.lock().values() {
            let (Ok(info), Ok(report)) = (entry.info.lock(), entry.report.lock()) else {
                continue;
            };
            list.people += info.people as u16;
            if info.is_open && info.people > 0 {
                list.rooms.push(RoomInfo {
                    seconds: report.seconds as u32,
                    ..info.clone()
                });
            }
        }
        // Those that still can be joined first, and among them the ones with most people.
        let order = |info: &RoomInfo| (info.is_playing, Reverse(info.people), info.code.clone());
        list.rooms.sort_by_cached_key(order);
        list.rooms.truncate(MOST_LISTED);
        let _ = newcomer
            .stream
            .write_all(&encode(&ServerMessage::Rooms(list)));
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
        if self.is_closing() {
            newcomer.refuse("The server is about to be updated. Try again in a while.");
            return;
        }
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
            people: 0,
            bots: 0,
            map: MapId::OneLane,
            is_open,
            is_playing: false,
            seconds: 0,
        }));
        let (newcomers, arrivals) = mpsc::channel();
        let mut hall = Hall::new(Mode::Lanes, arrivals, Some(info.clone()));
        let (orders, desk) = mpsc::channel();
        let report = Arc::<Mutex<Report>>::default();
        hall.desk = Some(Desk {
            report: report.clone(),
            orders: desk,
        });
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
        let entry = Entry {
            newcomers,
            info,
            report,
            orders,
            since: Instant::now(),
        };
        all.insert(code, entry);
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
