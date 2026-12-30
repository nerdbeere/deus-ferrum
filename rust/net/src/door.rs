//! Lets connections in: whoever says hello properly is handed on, all others are dropped.

use crate::protocol::{ClientMessage, HELLO_LIMIT, Room, ServerMessage, VERSION, encode, read};
use std::collections::HashMap;
use std::io::{self, BufReader, Write};
use std::net::{IpAddr, Shutdown, TcpListener, TcpStream};
use std::sync::atomic::{AtomicBool, Ordering};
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
    pub fn refuse(mut self, reason: &str) {
        let _ = self
            .stream
            .write_all(&encode(&ServerMessage::Refused(reason.into())));
        let _ = self.stream.shutdown(Shutdown::Both);
    }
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

/// Runs until `stop`. What to do with newcomers is up to `deliver`, which may take its
/// time: every connection has its own thread until then.
pub(crate) fn keep(
    listener: &TcpListener,
    limits: Limits,
    stop: &AtomicBool,
    deliver: impl Fn(Newcomer, Room) + Send + Sync + 'static,
) -> io::Result<()> {
    listener.set_nonblocking(true)?;
    let deliver = Arc::new(deliver);
    let guests = Arc::new(Mutex::new(Guests::default()));
    while !stop.load(Ordering::Relaxed) {
        let Ok((stream, from)) = listener.accept() else {
            std::thread::sleep(PAUSE);
            continue;
        };
        // An address of the older kind may come in the clothes of the newer one.
        let address = from.ip().to_canonical();
        let Some(guest) = Guest::admit(&guests, address, limits) else {
            continue;
        };
        let deliver = deliver.clone();
        let _ = std::thread::Builder::new()
            .name("server door".into())
            .spawn(move || {
                // Whoever is gone again already needs no answer.
                if let Ok((newcomer, room)) = greet(stream, address, guest) {
                    deliver(newcomer, room);
                }
            });
    }
    Ok(())
}

fn greet(stream: TcpStream, address: IpAddr, guest: Guest) -> io::Result<(Newcomer, Room)> {
    stream.set_nonblocking(false)?;
    stream.set_nodelay(true)?;
    stream.set_read_timeout(Some(PATIENCE))?;
    // Otherwise a client that stops reading could hold a thread forever.
    stream.set_write_timeout(Some(SILENCE))?;
    let mut reader = BufReader::new(stream.try_clone()?);
    let ClientMessage::Hello {
        version,
        name,
        room,
    } = read(&mut reader, HELLO_LIMIT)?
    else {
        return Err(io::Error::other("no hello"));
    };
    let newcomer = Newcomer {
        name,
        reader,
        stream,
        is_local: address.is_loopback(),
        guest,
    };
    if version != VERSION {
        newcomer.refuse(&format!(
            "The host plays version {VERSION}, you have {version}."
        ));
        return Err(io::Error::other("other version"));
    }
    newcomer.stream.set_read_timeout(Some(SILENCE))?;
    Ok((newcomer, room))
}
