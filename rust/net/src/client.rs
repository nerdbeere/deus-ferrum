//! A connection to a server.

use crate::protocol::{ClientMessage, ServerMessage, VERSION, encode, read};
use hb_sim::DT;
use std::io::{self, BufReader, Write};
use std::net::{Shutdown, SocketAddr, TcpStream};
use std::sync::Mutex;
use std::time::{Duration, Instant};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(4);
const LONGEST_MESSAGE: usize = 8 << 20;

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

pub struct Receiver(BufReader<TcpStream>);

impl Receiver {
    /// Waits for the next message.
    pub fn receive(&mut self) -> io::Result<ServerMessage> {
        read(&mut self.0, LONGEST_MESSAGE)
    }
}

pub fn connect(address: SocketAddr, name: &str) -> io::Result<(Sender, Receiver)> {
    let stream = TcpStream::connect_timeout(&address, CONNECT_TIMEOUT)?;
    stream.set_nodelay(true)?;
    let sender = Sender(Mutex::new(stream.try_clone()?));
    sender.send(&ClientMessage::Hello {
        version: VERSION.to_string(),
        name: name.to_string(),
    });
    Ok((sender, Receiver(BufReader::with_capacity(1 << 16, stream))))
}

/// Finds an even rhythm in updates that arrive unevenly.
pub struct Playout {
    /// When tick 0 would have arrived without any delay.
    start: Option<Instant>,
    /// How late updates usually are, in seconds.
    delay: f32,
}

/// Longer delays are not smoothed any more.
const MAX_DELAY: f32 = 0.15;

impl Playout {
    #[expect(
        clippy::new_without_default,
        reason = "there is nothing default about it"
    )]
    pub fn new() -> Self {
        Self {
            start: None,
            delay: 0.0,
        }
    }

    /// For an update that arrived at `now`: when its tick was due, and how many seconds
    /// after that to show it.
    pub fn arrived(&mut self, tick: u32, now: Instant) -> (Instant, f32) {
        let time = Duration::from_secs_f64(tick as f64 * DT as f64);
        let start = self.start.get_or_insert(now - time);
        // The clocks may drift apart, so the estimate slowly gives way.
        *start += Duration::from_micros(20);
        if *start + time > now {
            *start = now - time;
        }
        let due = *start + time;
        let late = (now - due).as_secs_f32();
        if late > MAX_DELAY {
            // A long hitch: go on from here instead of catching up.
            *start = now - time;
            self.delay = 0.0;
            return (now, 0.0);
        }
        self.delay = late.max(self.delay * 0.995);
        (due, self.delay)
    }
}
