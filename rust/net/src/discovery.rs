//! Finding matches in the local network: clients ask everyone, hosts answer.

use crate::protocol::{PORT, VERSION};
use serde::{Deserialize, Serialize};
use std::io;
use std::net::{IpAddr, Ipv4Addr, SocketAddr, UdpSocket};
use std::time::{Duration, Instant};

const MAGIC: &[u8] = b"hb-lan-match?";
const ASK_INTERVAL: Duration = Duration::from_secs(1);
const FORGET: Duration = Duration::from_millis(3500);

/// What a host says about its match.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub(crate) struct Answer {
    pub version: String,
    pub port: u16,
    pub host: String,
    pub players: u8,
    pub mode: hb_sim::Mode,
    pub is_playing: bool,
}

/// The host's side.
pub(crate) struct Beacon(UdpSocket);

impl Beacon {
    pub fn new() -> io::Result<Self> {
        let socket = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, PORT))?;
        socket.set_nonblocking(true)?;
        Ok(Self(socket))
    }

    pub fn answer(&self, answer: impl Fn() -> Answer) {
        let mut buffer = [0; 64];
        while let Ok((length, from)) = self.0.recv_from(&mut buffer) {
            if &buffer[..length] == MAGIC
                && let Ok(bytes) = postcard::to_stdvec(&answer())
            {
                // If it gets lost, the next question comes in a second.
                let _ = self.0.send_to(&bytes, from);
            }
        }
    }
}

#[derive(Clone, Debug)]
pub struct Found {
    pub address: SocketAddr,
    pub host: String,
    pub players: usize,
    pub mode: hb_sim::Mode,
    pub is_playing: bool,
    /// Whether it is the same version of the game.
    pub fits: bool,
    seen: Instant,
}

/// The client's side.
pub struct Search {
    socket: UdpSocket,
    next: Instant,
    found: Vec<Found>,
}

impl Search {
    pub fn new() -> io::Result<Self> {
        let socket = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0))?;
        socket.set_broadcast(true)?;
        socket.set_nonblocking(true)?;
        Ok(Self {
            socket,
            next: Instant::now(),
            found: Vec::new(),
        })
    }

    /// Call this regularly. Returns the matches that answered lately.
    pub fn poll(&mut self) -> &[Found] {
        let now = Instant::now();
        if now >= self.next {
            self.next = now + ASK_INTERVAL;
            // Networks may block broadcasts; then only the address helps.
            for to in [Ipv4Addr::BROADCAST, Ipv4Addr::LOCALHOST] {
                let _ = self.socket.send_to(MAGIC, (to, PORT));
            }
        }
        let mut buffer = [0; 512];
        while let Ok((length, from)) = self.socket.recv_from(&mut buffer) {
            let Ok(answer) = postcard::from_bytes::<Answer>(&buffer[..length]) else {
                continue;
            };
            let found = Found {
                address: SocketAddr::new(from.ip(), answer.port),
                host: answer.host,
                players: answer.players as usize,
                mode: answer.mode,
                is_playing: answer.is_playing,
                fits: answer.version == VERSION,
                seen: now,
            };
            let same = |f: &&mut Found| {
                // A match on this machine answers twice, from two addresses.
                f.address == found.address
                    || f.host == found.host
                        && f.address.port() == found.address.port()
                        && (f.address.ip().is_loopback() || found.address.ip().is_loopback())
            };
            match self.found.iter_mut().find(same) {
                Some(known) => {
                    let address = if found.address.ip() == IpAddr::from(Ipv4Addr::LOCALHOST) {
                        known.address
                    } else {
                        found.address
                    };
                    *known = Found { address, ..found };
                }
                None => self.found.push(found),
            }
        }
        self.found.retain(|found| now - found.seen < FORGET);
        &self.found
    }
}
