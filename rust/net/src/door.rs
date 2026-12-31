//! Lets connections in: whoever says hello properly is handed on, all others are dropped.

use crate::handover::Siblings;
use crate::protocol::{
    ClientMessage, HELLO_LIMIT, Room, ServerMessage, encode, mismatch, read_bytes, version_of,
};
use std::collections::HashMap;
use std::io::{self, BufReader, Write};
use std::net::{IpAddr, Shutdown, SocketAddr, TcpListener, TcpStream};
use std::sync::{Arc, Mutex};
use std::time::Duration;

/// Time to say hello.
const PATIENCE: Duration = Duration::from_secs(5);
/// A client that is silent for longer is gone; it answers a ping every few seconds.
const SILENCE: Duration = Duration::from_secs(12);
const PAUSE: Duration = Duration::from_millis(10);

/// Someone who may come in.
pub(crate) struct Newcomer {
    pub name: String,
    pub reader: BufReader<TcpStream>,
    pub stream: TcpStream,
    pub is_local: bool,
    pub guest: Guest,
}

impl Newcomer {
    /// Say why not, and hang up.
    pub fn refuse(self, reason: &str) {
        refuse(&self.stream, reason);
    }
}

fn refuse(mut stream: &TcpStream, reason: &str) {
    let _ = stream.write_all(&encode(&ServerMessage::Refused(reason.into())));
    let _ = stream.shutdown(Shutdown::Both);
}

/// How many connections there may be.
#[derive(Clone, Copy)]
pub(crate) struct Limits {
    pub total: usize,
    pub per_address: usize,
}

#[derive(Default)]
struct Guests {
    all: usize,
    by_address: HashMap<IpAddr, usize>,
}

/// Counts as a connection for as long as it exists.
pub(crate) struct Guest {
    guests: Arc<Mutex<Guests>>,
    address: IpAddr,
}

impl Guest {
    fn admit(guests: &Arc<Mutex<Guests>>, address: IpAddr, limits: Limits) -> Option<Self> {
        let mut now = guests.lock().ok()?;
        let here = now.by_address.get(&address).copied().unwrap_or(0);
        if now.all >= limits.total || here >= limits.per_address {
            return None;
        }
        now.all += 1;
        *now.by_address.entry(address).or_default() += 1;
        Some(Self {
            guests: guests.clone(),
            address,
        })
    }
}

impl Drop for Guest {
    fn drop(&mut self) {
        let Ok(mut now) = self.guests.lock() else {
            return;
        };
        now.all -= 1;
        if let Some(here) = now.by_address.get_mut(&self.address) {
            *here -= 1;
            if *here == 0 {
                now.by_address.remove(&self.address);
            }
        }
    }
}

pub(crate) struct Door<D> {
    version: String,
    limits: Limits,
    guests: Arc<Mutex<Guests>>,
    /// Other versions on the same computer.
    siblings: Option<Siblings>,
    /// What to do with newcomers. It may take its time: every connection has its own
    /// thread until then.
    deliver: D,
}

impl<D: Fn(Newcomer, Room) + Send + Sync + 'static> Door<D> {
    pub fn new(version: &str, limits: Limits, siblings: Option<Siblings>, deliver: D) -> Self {
        Self {
            version: version.into(),
            limits,
            guests: Arc::default(),
            siblings,
            deliver,
        }
    }

    /// Lets people in until `is_closed`.
    pub fn keep(
        self: &Arc<Self>,
        listener: &TcpListener,
        is_closed: impl Fn() -> bool,
    ) -> io::Result<()> {
        listener.set_nonblocking(true)?;
        while !is_closed() {
            let Ok((stream, from)) = listener.accept() else {
                std::thread::sleep(PAUSE);
                continue;
            };
            let Some(guest) = self.admit(from) else {
                continue;
            };
            let door = self.clone();
            let _ = std::thread::Builder::new()
                .name("server door".into())
                .spawn(move || {
                    // Whoever is gone again already needs no answer.
                    let _ = door.greet(stream, guest);
                });
        }
        Ok(())
    }

    fn admit(&self, from: SocketAddr) -> Option<Guest> {
        // An address of the older kind may come in the clothes of the newer one.
        Guest::admit(&self.guests, from.ip().to_canonical(), self.limits)
    }

    fn greet(&self, stream: TcpStream, guest: Guest) -> io::Result<()> {
        stream.set_nonblocking(false)?;
        stream.set_read_timeout(Some(PATIENCE))?;
        // Otherwise a client that stops reading could hold a thread forever.
        stream.set_write_timeout(Some(SILENCE))?;
        let hello = read_bytes(&mut &stream, HELLO_LIMIT)?;
        let version = version_of(&hello).ok_or(io::ErrorKind::InvalidData)?;
        if version == self.version {
            return self.enter(stream, guest, &hello);
        }
        let siblings = self.siblings.as_ref();
        if !siblings.is_some_and(|others| others.pass_on(&version, &stream, &hello)) {
            refuse(&stream, &mismatch(&self.version, &version));
        }
        Ok(())
    }

    /// Somebody who came to another version, and what they said there.
    #[cfg_attr(not(unix), allow(dead_code))]
    pub fn receive(&self, stream: TcpStream, hello: &[u8]) -> io::Result<()> {
        match self.admit(stream.peer_addr()?) {
            Some(guest) => self.enter(stream, guest, hello),
            None => Ok(()),
        }
    }

    fn enter(&self, stream: TcpStream, guest: Guest, hello: &[u8]) -> io::Result<()> {
        let hello = postcard::from_bytes(hello).map_err(io::Error::other)?;
        let ClientMessage::Hello { name, room, .. } = hello else {
            return Err(io::Error::other("no hello"));
        };
        stream.set_nodelay(true)?;
        stream.set_read_timeout(Some(SILENCE))?;
        let newcomer = Newcomer {
            name,
            reader: BufReader::new(stream.try_clone()?),
            stream,
            is_local: guest.address.is_loopback(),
            guest,
        };
        (self.deliver)(newcomer, room);
        Ok(())
    }
}
