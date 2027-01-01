//! Many matches on one server, for playing over the internet. Every room is a hall with
//! its own thread, and players get in with its code.

use crate::admin::{self, Desk, Order, Report, RoomState};
use crate::door::{Door, Limits, Newcomer};
use crate::handover::{Doors, Host, Siblings};
use crate::performance::Archive;
use crate::protocol::{OUTDATED, Room, RoomInfo, RoomList, ServerMessage, encode};
use crate::server::{Hall, Newcomers};
use hb_sim::{MapId, Mode};
use std::cmp::Reverse;
use std::collections::HashMap;
use std::io::{self, Write};
use std::net::{Ipv4Addr, Shutdown, TcpListener, TcpStream};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, mpsc};
use std::time::{Duration, Instant};

/// Without letters and digits that are easy to confuse.
const LETTERS: &[u8] = b"ABCDEFGHJKLMNPQRSTUVWXYZ";
const CODE_LENGTH: usize = 5;
const MOST_LISTED: usize = 50;
const PAUSE: Duration = Duration::from_millis(50);
/// For the last words to all players.
const GOODBYE: Duration = Duration::from_secs(1);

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
    version: String,
    /// Other versions on this computer.
    siblings: Option<Siblings>,
    /// Whether a newer version has taken over. From then on, this one only finishes its
    /// matches.
    is_leaving: Arc<AtomicBool>,
    archive: Option<Arc<Archive>>,
}

pub struct Options {
    pub port: u16,
    /// How many matches there can be at the same time.
    pub rooms: usize,
    /// Port of the page to look after it, only for this computer.
    pub admin: Option<u16>,
    /// Only equal versions play together. Usually `VERSION`.
    pub version: String,
    /// Folder where versions meet: a newer one takes over the ports of the one before,
    /// which finishes its matches and ends.
    pub handover: Option<PathBuf>,
    /// Folder for what players share about the performance of their game. Without it, that is
    /// not saved.
    pub reports: Option<PathBuf>,
}

/// What other versions get to see of this one.
struct Desks<D> {
    rooms: Rooms,
    door: Arc<Door<D>>,
    /// `None` once they belong to a newer version.
    doors: Mutex<Option<Doors>>,
}

impl<D: Fn(Newcomer, Room) + Send + Sync + 'static> Host for Desks<D> {
    fn doors(&self) -> Option<Doors> {
        let doors = self.doors.lock().ok()?;
        doors.as_ref()?.try_clone().ok()
    }

    fn leave(&self) {
        // Otherwise the port would stay taken if the new version has to start again.
        if let Ok(mut doors) = self.doors.lock() {
            *doors = None;
        }
        self.rooms.is_leaving.store(true, Ordering::Relaxed);
        println!(
            "a newer version takes over, {} rooms left",
            self.rooms.lock().len()
        );
    }

    fn receive(&self, stream: TcpStream, hello: Vec<u8>) {
        // Whoever is gone again already needs no answer.
        let _ = self.door.receive(stream, &hello);
    }

    fn rooms(&self) -> Vec<u8> {
        serde_json::to_vec(&self.rooms.states()).unwrap_or_default()
    }

    fn obey(&self, path: &str) -> bool {
        path.starts_with("/rooms/") && admin::obey(path, &self.rooms)
    }
}

fn open_doors(options: &Options) -> io::Result<Doors> {
    // Both kinds of addresses where the system has them.
    let matches = TcpListener::bind(("::", options.port))
        .or_else(|_| TcpListener::bind(("0.0.0.0", options.port)))?;
    let admin = |port| TcpListener::bind((Ipv4Addr::LOCALHOST, port));
    let admin = options.admin.map(admin).transpose()?;
    Ok(Doors { matches, admin })
}

/// Runs a server until `stop`, or until a newer version has taken over and all matches
/// are finished. `ready` gets the ports of the matches and of the page.
pub fn serve(
    options: &Options,
    stop: &AtomicBool,
    ready: impl FnOnce(u16, Option<u16>),
) -> io::Result<()> {
    let archive = options.reports.clone().map(Archive::open).transpose()?;
    let archive = archive.map(Arc::new);
    let folder = options.handover.as_deref();
    let siblings = folder.map(|folder| Siblings::new(folder, &options.version));
    let mut takeover = siblings.as_ref().map(|s| s.take_over()).transpose()?;
    let inherited = takeover.as_mut().and_then(|takeover| takeover.doors.take());
    let doors = inherited.map_or_else(|| open_doors(options), Ok)?;
    let port = |listener: &TcpListener| Ok::<_, io::Error>(listener.local_addr()?.port());
    let ports = (
        port(&doors.matches)?,
        doors.admin.as_ref().map(port).transpose()?,
    );
    let rooms = Rooms {
        all: Arc::default(),
        most: options.rooms,
        is_closing: Arc::default(),
        version: options.version.clone(),
        siblings: siblings.clone(),
        is_leaving: Arc::default(),
        archive: archive.clone(),
    };
    let limits = Limits {
        total: options.rooms * 12,
        // A whole team may sit behind one router.
        per_address: 16,
    };
    let door = Arc::new(Door::new(&options.version, limits, siblings.clone(), {
        let rooms = rooms.clone();
        move |newcomer, room| rooms.receive(newcomer, room)
    }));
    let own = doors.try_clone()?;
    let host = Arc::new(Desks {
        rooms: rooms.clone(),
        door: door.clone(),
        doors: Mutex::new(Some(doors)),
    });
    let is_stopped = || stop.load(Ordering::Relaxed);
    let is_over = AtomicBool::new(false);
    std::thread::scope(|scope| {
        if let Some(siblings) = &siblings {
            // From here on, the version before finds us as well.
            let listener = siblings.open()?;
            let (host, is_over) = (host.clone(), &is_over);
            std::thread::Builder::new()
                .name("siblings".into())
                .spawn_scoped(scope, move || {
                    siblings.answer(&listener, &host, || is_over.load(Ordering::Relaxed));
                })?;
        }
        if let Some(archive) = &archive {
            let is_over = &is_over;
            std::thread::Builder::new()
                .name("archive".into())
                .spawn_scoped(scope, move || {
                    archive.keep_tidy(|| is_over.load(Ordering::Relaxed));
                })?;
        }
        let result = (|| {
            if let Some(listener) = own.admin {
                admin::open(listener, rooms.clone())?;
            }
            if let Some(takeover) = takeover {
                takeover.finish();
            }
            ready(ports.0, ports.1);
            let matches = own.matches;
            door.keep(&matches, || is_stopped() || rooms.is_leaving())?;
            drop(matches);
            while !is_stopped() && !rooms.lock().is_empty() {
                std::thread::sleep(PAUSE);
            }
            if rooms.is_leaving() {
                std::thread::sleep(GOODBYE);
            }
            Ok(())
        })();
        is_over.store(true, Ordering::Relaxed);
        result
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

    pub fn version(&self) -> &str {
        &self.version
    }

    pub fn is_leaving(&self) -> bool {
        self.is_leaving.load(Ordering::Relaxed)
    }

    /// The rooms of old versions, as they describe them.
    fn old_states(&self) -> Vec<serde_json::Value> {
        let lists = self.siblings.as_ref().map(|others| others.rooms());
        let lists = lists.unwrap_or_default().into_iter();
        let read = |list: Vec<u8>| serde_json::from_slice::<Vec<_>>(&list).unwrap_or_default();
        lists.flat_map(read).collect()
    }

    /// Together with those of old versions.
    pub fn all_states(&self) -> Vec<serde_json::Value> {
        let own = self.states().into_iter();
        let own = own.filter_map(|state| serde_json::to_value(state).ok());
        own.chain(self.old_states()).collect()
    }

    /// Whether an old version had something to do.
    pub fn pass_order(&self, path: &str) -> bool {
        self.siblings
            .as_ref()
            .is_some_and(|others| others.order(path))
    }

    pub fn states(&self) -> Vec<RoomState> {
        let all = self.lock();
        let state = |(code, entry): (&String, &Entry)| {
            Some(RoomState {
                version: self.version.clone(),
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
        if self.is_leaving() {
            // Only those who are in a match may return to it.
            match room {
                Room::Back { code, key } => self.enter(newcomer, &code, Some(key)),
                _ => newcomer.refuse(OUTDATED),
            }
            return;
        }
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
        // Matches of old versions need the same computer.
        let old = self.old_states().len();
        let mut all = self.lock();
        if all.len() + old >= self.most {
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
        hall.is_leaving = self.is_leaving.clone();
        hall.archive = self.archive.clone();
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
