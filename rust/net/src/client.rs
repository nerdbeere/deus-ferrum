//! A connection to a server.

use crate::pack::Unpacker;
use crate::protocol::{ClientMessage, Room, RoomList, ServerMessage, VERSION, encode, read};
use hb_sim::DT;
use std::io::{self, BufReader, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(4);
const LONGEST_MESSAGE: usize = 8 << 20;
/// The server pings every few seconds. After this much silence it is gone.
const SILENCE: Duration = Duration::from_secs(10);

pub struct Sender(Mutex<TcpStream>);

impl Sender {
    /// Errors show up at the receiver, which notices the lost connection as well.
    pub fn send(&self, message: &ClientMessage) {
        let mut stream = self.0.lock().expect("sending does not panic");
        let _ = stream.write_all(&encode(message));
    }

    /// Ends the connection, which also wakes up a waiting receiver.
    pub fn close(&self) {
        let stream = self.0.lock().expect("sending does not panic");
        let _ = stream.shutdown(Shutdown::Both);
    }
}

pub struct Receiver {
    reader: BufReader<TcpStream>,
    sender: Arc<Sender>,
    unpacker: Unpacker,
}

impl Receiver {
    /// Waits for the next message. Pings are answered here already.
    pub fn receive(&mut self) -> io::Result<ServerMessage> {
        match read(&mut self.reader, LONGEST_MESSAGE)? {
            ServerMessage::Packed(bytes) => {
                let update = self.unpacker.unpack(&bytes)?;
                Ok(ServerMessage::Team(Box::new(update)))
            }
            message => {
                if matches!(message, ServerMessage::Ping(_)) {
                    self.sender.send(&ClientMessage::Pong);
                }
                Ok(message)
            }
        }
    }
}

pub fn connect(address: SocketAddr, name: &str, room: Room) -> io::Result<(Arc<Sender>, Receiver)> {
    greet(
        TcpStream::connect_timeout(&address, CONNECT_TIMEOUT)?,
        name,
        room,
    )
}

fn greet(stream: TcpStream, name: &str, room: Room) -> io::Result<(Arc<Sender>, Receiver)> {
    stream.set_nodelay(true)?;
    stream.set_read_timeout(Some(SILENCE))?;
    stream.set_write_timeout(Some(SILENCE))?;
    let sender = Arc::new(Sender(Mutex::new(stream.try_clone()?)));
    sender.send(&ClientMessage::Hello {
        version: VERSION.to_string(),
        name: name.to_string(),
        room,
    });
    let receiver = Receiver {
        reader: BufReader::with_capacity(1 << 16, stream),
        sender: sender.clone(),
        unpacker: Unpacker::default(),
    };
    Ok((sender, receiver))
}

/// What an internet server says about itself.
pub struct Answer {
    pub list: RoomList,
    /// There and back.
    pub ping: Duration,
}

/// The rooms of an internet server that everyone may see.
pub fn list_rooms(address: SocketAddr) -> io::Result<Answer> {
    let start = Instant::now();
    let stream = TcpStream::connect_timeout(&address, CONNECT_TIMEOUT)?;
    // The systems do this among themselves, so nobody's program adds to it.
    let ping = start.elapsed();
    let (_, mut receiver) = greet(stream, "", Room::List)?;
    match receiver.receive()? {
        ServerMessage::Rooms(list) => Ok(Answer { list, ping }),
        ServerMessage::Refused(reason) => Err(io::Error::other(reason)),
        _ => Err(io::Error::other("unexpected answer")),
    }
}

/// Finds an even rhythm in updates that arrive unevenly.
pub struct Playout {
    /// When tick 0 would have arrived without any delay.
    start: Option<Instant>,
    /// How late updates usually are, in seconds.
    delay: f32,
    /// Since when updates come too late to smooth them.
    behind_since: Option<Instant>,
}

/// Longer delays are not smoothed any more.
const MAX_DELAY: f32 = 0.15;
/// How much of the delay is left after each update that is on time. Half of it is gone after
/// about 12 seconds.
const DELAY_DECAY: f32 = 0.998;
/// If updates are late for this long, the connection is slower now, and the rhythm moves.
const LONGEST_BEHIND: Duration = Duration::from_millis(500);
/// The picture stands still for at least so many seconds before it counts as a stall.
const STALL: f32 = 0.05;

impl Playout {
    #[expect(
        clippy::new_without_default,
        reason = "there is nothing default about it"
    )]
    pub fn new() -> Self {
        Self {
            start: None,
            delay: 0.0,
            behind_since: None,
        }
    }

    /// For an update that arrived at `now`: when its tick was due, and how many seconds
    /// after that to show it. If it came too late for that, also how long the picture stood
    /// still.
    pub fn arrived(&mut self, tick: u32, now: Instant) -> (Instant, f32, Option<Duration>) {
        let time = Duration::from_secs_f64(tick as f64 * DT as f64);
        let start = self.start.get_or_insert(now - time);
        // The clocks may drift apart, so the estimate slowly gives way.
        *start += Duration::from_micros(20);
        if *start + time > now {
            *start = now - time;
        }
        let due = *start + time;
        let late = (now - due).as_secs_f32();
        let still = late - self.delay;
        let is_behind = self.behind_since.is_some();
        // What was held up comes all at once, and is only one stall.
        let stall = (still >= STALL && !is_behind).then(|| Duration::from_secs_f32(still));
        if late > MAX_DELAY || is_behind && still > 0.0 {
            // A long hitch: show what comes at once, and keep the delay for the time after it.
            let since = *self.behind_since.get_or_insert(now);
            if now - since >= LONGEST_BEHIND {
                *start = now - time;
                self.behind_since = None;
            }
            return (now, 0.0, stall);
        }
        self.behind_since = None;
        self.delay = late.max(self.delay * DELAY_DECAY);
        (due, self.delay, stall)
    }
}
