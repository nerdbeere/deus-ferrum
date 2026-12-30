//! A page to look after an internet server: its rooms, the players and the load. It is
//! only reachable from the same computer, usually through SSH (`tools/admin.sh`), so it
//! needs no password. Browsers run pages of strangers on the same computer, though:
//! those can neither read it nor give orders, see `is_trusted`.

use crate::rooms::Rooms;
use serde::Serialize;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::{Ipv4Addr, TcpListener, TcpStream};
use std::sync::mpsc;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

const PAGE: &str = include_str!("admin.html");
const LONGEST_REQUEST: u64 = 16 * 1024;
const PATIENCE: Duration = Duration::from_secs(5);

/// What the page shows of a room. The room itself keeps it up to date.
#[derive(Clone, Default, Serialize)]
pub(crate) struct Report {
    pub players: Vec<PlayerReport>,
    pub is_playing: bool,
    /// Length of the match so far.
    pub seconds: f32,
    /// Part of a core that the match needs.
    pub load: f32,
}

#[derive(Clone, Serialize)]
pub(crate) struct PlayerReport {
    pub name: String,
    pub team: u8,
    pub commander: String,
    /// Number of the connection; `None` for bots.
    pub client: Option<u32>,
    /// Milliseconds there and back.
    pub ping: Option<u32>,
    pub kills: u16,
    pub deaths: u16,
}

pub(crate) enum Order {
    Close,
    Kick(u32),
}

/// The room's side of it.
pub(crate) struct Desk {
    pub report: Arc<Mutex<Report>>,
    pub orders: mpsc::Receiver<Order>,
}

#[derive(Serialize)]
pub(crate) struct RoomState {
    pub code: String,
    pub is_open: bool,
    /// Since it was opened.
    pub age: u64,
    #[serde(flatten)]
    pub report: Report,
}

#[derive(Serialize)]
struct State {
    version: &'static str,
    uptime: u64,
    most: usize,
    cores: usize,
    /// No new rooms at the moment.
    is_closing: bool,
    /// Megabytes, where the system tells.
    memory: Option<u64>,
    rooms: Vec<RoomState>,
}

/// Listens until the program ends.
pub(crate) fn open(port: u16, rooms: Rooms) -> io::Result<u16> {
    let listener = TcpListener::bind((Ipv4Addr::LOCALHOST, port))?;
    let port = listener.local_addr()?.port();
    let start = Instant::now();
    std::thread::Builder::new()
        .name("admin".into())
        .spawn(move || {
            // One after the other is enough for one person.
            for stream in listener.incoming().flatten() {
                let _ = answer(stream, &rooms, start);
            }
        })?;
    Ok(port)
}

struct Request {
    method: String,
    path: String,
    host: String,
    is_from_page: bool,
}

impl Request {
    fn read(stream: &TcpStream) -> io::Result<Self> {
        let mut lines = BufReader::new(stream.take(LONGEST_REQUEST)).lines();
        let mut next = || lines.next().unwrap_or(Ok(String::new()));
        let first = next()?;
        let mut words = first.split(' ');
        let mut request = Self {
            method: words.next().unwrap_or_default().into(),
            path: words.next().unwrap_or_default().into(),
            host: String::new(),
            is_from_page: false,
        };
        loop {
            let line = next()?;
            let Some((name, value)) = line.split_once(':') else {
                return Ok(request);
            };
            match name.to_ascii_lowercase().as_str() {
                "host" => request.host = value.trim().into(),
                "x-deus-ferrum" => request.is_from_page = true,
                _ => {}
            }
        }
    }

    /// Pages of others cannot add this header without asking first, which is never
    /// answered, and cannot pretend to be this computer under a name of their own.
    fn is_trusted(&self) -> bool {
        let name = self.host.rsplit_once(':').map_or(&*self.host, |(n, _)| n);
        let is_here = matches!(name, "localhost" | "127.0.0.1");
        is_here && (self.is_from_page || self.path == "/")
    }
}

fn answer(mut stream: TcpStream, rooms: &Rooms, start: Instant) -> io::Result<()> {
    stream.set_read_timeout(Some(PATIENCE))?;
    stream.set_write_timeout(Some(PATIENCE))?;
    let request = Request::read(&stream)?;
    let (mut status, mut kind, mut body) = ("404 Not Found", "text/plain", String::new());
    if !request.is_trusted() {
        status = "403 Forbidden";
    } else if request.method == "GET" && request.path == "/" {
        (status, kind, body) = ("200 OK", "text/html; charset=utf-8", PAGE.into());
    } else if request.method == "GET" && request.path == "/state" {
        let state = State {
            version: env!("CARGO_PKG_VERSION"),
            uptime: start.elapsed().as_secs(),
            most: rooms.most(),
            cores: std::thread::available_parallelism().map_or(1, |n| n.get()),
            is_closing: rooms.is_closing(),
            memory: memory(),
            rooms: rooms.states(),
        };
        (status, kind) = ("200 OK", "application/json");
        body = serde_json::to_string(&state).map_err(io::Error::other)?;
    } else if request.method == "POST" && obey(&request.path, rooms) {
        status = "204 No Content";
    }
    write!(
        stream,
        "HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {}\r\n\
         Cache-Control: no-store\r\nX-Frame-Options: DENY\r\nConnection: close\r\n\r\n{body}",
        body.len()
    )
}

/// Whether there was something to do.
fn obey(path: &str, rooms: &Rooms) -> bool {
    let words: Vec<&str> = path.split('/').skip(1).collect();
    match words[..] {
        ["closing", "on"] => rooms.set_closing(true),
        ["closing", "off"] => rooms.set_closing(false),
        ["rooms", code, "close"] => return rooms.order(code, Order::Close),
        ["rooms", code, "kick", client] => {
            let client = client.parse().map(Order::Kick);
            return client.is_ok_and(|order| rooms.order(code, order));
        }
        _ => return false,
    }
    true
}

fn memory() -> Option<u64> {
    let status = std::fs::read_to_string("/proc/self/status").ok()?;
    let line = status
        .lines()
        .find_map(|line| line.strip_prefix("VmRSS:"))?;
    let kilobytes: u64 = line.split_whitespace().next()?.parse().ok()?;
    Some(kilobytes / 1024)
}
