//! Updates without an interruption: a new version takes over the port while the old one
//! finishes its matches. Every running version has a socket in a folder that they share,
//! named after it. There, others can ask for its port, pass on connections that need that
//! version, and look after its rooms.
//!
//! Each request is one byte, on a connection of its own. Versions years apart have to
//! understand each other, so do not change what exists.

use std::io;
use std::net::{TcpListener, TcpStream};

/// "Give me your port." The answer is one byte, with the port and the page if it still has
/// them. `LEAVE` on the same connection makes it final.
const TAKE: u8 = b'T';
const LEAVE: u8 = b'L';
/// A connection for that version comes along, followed by what was already read from it.
/// The answer is 1 as soon as it has arrived.
const GUEST: u8 = b'G';
/// "Which rooms are left?" The answer is a list in JSON.
const ROOMS: u8 = b'S';
/// Followed by an order of the page. The answer is 1 if there was something to do.
const ORDER: u8 = b'O';

/// Where a version lets people in.
pub(crate) struct Doors {
    pub matches: TcpListener,
    pub admin: Option<TcpListener>,
}

impl Doors {
    pub fn try_clone(&self) -> io::Result<Self> {
        Ok(Self {
            matches: self.matches.try_clone()?,
            admin: self.admin.as_ref().map(|a| a.try_clone()).transpose()?,
        })
    }
}

/// What a version does for the others.
pub(crate) trait Host: Send + Sync + 'static {
    /// The doors, unless they already belong to a newer version.
    fn doors(&self) -> Option<Doors>;
    /// From now on, only finish what is running.
    fn leave(&self);
    fn receive(&self, stream: TcpStream, hello: Vec<u8>);
    fn rooms(&self) -> Vec<u8>;
    fn obey(&self, path: &str) -> bool;
}

/// "1.2.3" as numbers. Strangers send versions too, and they become names of files.
pub(crate) fn number(version: &str) -> Option<[u32; 3]> {
    let mut parts = version.split('.').map(|part| {
        let is_plain = !part.is_empty() && part.bytes().all(|b| b.is_ascii_digit());
        part.parse().ok().filter(|_| is_plain)
    });
    let number = [parts.next()??, parts.next()??, parts.next()??];
    parts.next().is_none().then_some(number)
}

#[cfg(unix)]
pub(crate) use unix::Siblings;

#[cfg(unix)]
mod unix {
    use super::*;
    use rustix::net::{
        RecvAncillaryBuffer, RecvAncillaryMessage, RecvFlags, SendAncillaryBuffer,
        SendAncillaryMessage, SendFlags, recvmsg, sendmsg,
    };
    use std::io::{IoSlice, IoSliceMut, Read, Write};
    use std::mem::MaybeUninit;
    use std::net::Shutdown;
    use std::os::fd::{AsFd, BorrowedFd, OwnedFd};
    use std::os::unix::net::{UnixListener, UnixStream};
    use std::path::{Path, PathBuf};
    use std::sync::Arc;
    use std::time::Duration;

    const PATIENCE: Duration = Duration::from_secs(2);
    /// A new version may take a moment to get ready after it asked for the port.
    const LONG_PATIENCE: Duration = Duration::from_secs(30);
    const PAUSE: Duration = Duration::from_millis(20);
    const LONGEST_REQUEST: u64 = 4096;
    const LONGEST_ANSWER: u64 = 1 << 20;

    #[derive(Clone)]
    pub(crate) struct Siblings {
        folder: PathBuf,
        version: String,
    }

    /// The doors of the version before, which keeps them until `finish`.
    pub(crate) struct Takeover {
        pub doors: Option<Doors>,
        before: Vec<UnixStream>,
    }

    impl Takeover {
        /// We are ready: the others only finish their matches from now on.
        pub fn finish(self) {
            for mut stream in self.before {
                let _ = stream.write_all(&[LEAVE]);
            }
        }
    }

    impl Siblings {
        pub fn new(folder: &Path, version: &str) -> Self {
            Self {
                folder: folder.into(),
                version: version.into(),
            }
        }

        fn path(&self, version: &str) -> PathBuf {
            self.folder.join(format!("{version}.sock"))
        }

        /// The versions that are running besides this one.
        fn others(&self) -> Vec<(String, UnixStream)> {
            let Ok(files) = std::fs::read_dir(&self.folder) else {
                return Vec::new();
            };
            let version = |file: std::fs::DirEntry| {
                let name = file.file_name().into_string().ok()?;
                let version = name.strip_suffix(".sock")?;
                number(version)?;
                (version != self.version).then(|| version.to_string())
            };
            let versions = files.flatten().filter_map(version);
            versions
                .filter_map(|version| Some((version.clone(), self.reach(&version)?)))
                .collect()
        }

        fn reach(&self, version: &str) -> Option<UnixStream> {
            let stream = UnixStream::connect(self.path(version)).ok()?;
            stream.set_read_timeout(Some(PATIENCE)).ok()?;
            stream.set_write_timeout(Some(PATIENCE)).ok()?;
            Some(stream)
        }

        /// Asks all others for their doors. They keep them until `Takeover::finish`.
        pub fn take_over(&self) -> io::Result<Takeover> {
            let mut takeover = Takeover {
                doors: None,
                before: Vec::new(),
            };
            let others = self.others();
            let own = self.reach(&self.version).map(|_| self.version.clone());
            let newer = others.iter().map(|(version, _)| version.clone());
            let newer = newer.filter(|other| number(other) > number(&self.version));
            if let Some(version) = own.into_iter().chain(newer).next() {
                let reason = format!("version {version} is already running");
                return Err(io::Error::new(io::ErrorKind::AlreadyExists, reason));
            }
            for (_, mut stream) in others {
                stream.write_all(&[TAKE])?;
                let (_, doors) = receive(&stream)?;
                let mut doors = doors.into_iter().map(TcpListener::from);
                if let Some(matches) = doors.next() {
                    let admin = doors.next();
                    takeover.doors = Some(Doors { matches, admin });
                }
                takeover.before.push(stream);
            }
            Ok(takeover)
        }

        /// Gives a connection to the version that it is for. Whether that one is running.
        pub fn pass_on(&self, version: &str, stream: &TcpStream, hello: &[u8]) -> bool {
            let is_other = number(version).is_some() && version != self.version;
            let Some(mut other) = is_other.then(|| self.reach(version)).flatten() else {
                return false;
            };
            send(&other, GUEST, &[stream.as_fd()]).is_ok()
                && other.write_all(hello).is_ok()
                && other.shutdown(Shutdown::Write).is_ok()
                // Closing our side earlier could close the connection for both.
                && other.read_exact(&mut [0]).is_ok()
        }

        /// The rooms of all other versions, each list in JSON.
        pub fn rooms(&self) -> Vec<Vec<u8>> {
            let ask = |(_, stream)| ask(stream, ROOMS, b"").ok();
            self.others().into_iter().filter_map(ask).collect()
        }

        /// Whether another version had something to do.
        pub fn order(&self, path: &str) -> bool {
            let mut others = self.others().into_iter();
            others.any(|(_, stream)| {
                ask(stream, ORDER, path.as_bytes()).is_ok_and(|answer| answer == [1])
            })
        }

        /// Where the others find us.
        pub fn open(&self) -> io::Result<UnixListener> {
            let path = self.path(&self.version);
            // Left behind by a crash; `take_over` made sure that nobody uses it.
            let _ = std::fs::remove_file(&path);
            let listener = UnixListener::bind(path)?;
            listener.set_nonblocking(true)?;
            Ok(listener)
        }

        /// Serves the others until `is_over`.
        pub fn answer(
            &self,
            listener: &UnixListener,
            host: &Arc<impl Host>,
            is_over: impl Fn() -> bool,
        ) {
            while !is_over() {
                let Ok((stream, _)) = listener.accept() else {
                    std::thread::sleep(PAUSE);
                    continue;
                };
                let host = host.clone();
                let _ = std::thread::Builder::new()
                    .name("handover".into())
                    .spawn(move || serve(stream, &*host));
            }
            let _ = std::fs::remove_file(self.path(&self.version));
        }
    }

    fn ask(mut stream: UnixStream, request: u8, more: &[u8]) -> io::Result<Vec<u8>> {
        stream.write_all(&[request])?;
        stream.write_all(more)?;
        stream.shutdown(Shutdown::Write)?;
        let mut answer = Vec::new();
        stream.take(LONGEST_ANSWER).read_to_end(&mut answer)?;
        Ok(answer)
    }

    fn serve(mut stream: UnixStream, host: &impl Host) -> io::Result<()> {
        stream.set_nonblocking(false)?;
        stream.set_read_timeout(Some(LONG_PATIENCE))?;
        stream.set_write_timeout(Some(PATIENCE))?;
        let (request, sockets) = receive(&stream)?;
        let mut more = Vec::new();
        if request != TAKE {
            (&stream).take(LONGEST_REQUEST).read_to_end(&mut more)?;
        }
        match request {
            TAKE => {
                let doors = host.doors();
                let mut sockets = Vec::new();
                if let Some(doors) = &doors {
                    sockets.push(doors.matches.as_fd());
                    sockets.extend(doors.admin.as_ref().map(|admin| admin.as_fd()));
                }
                send(&stream, TAKE, &sockets)?;
                drop(doors);
                let mut word = [0];
                // If the new version dies before it is ready, everything stays as it is.
                stream.read_exact(&mut word)?;
                if word == [LEAVE] {
                    host.leave();
                }
            }
            GUEST => {
                if let Some(socket) = sockets.into_iter().next() {
                    stream.write_all(&[1])?;
                    host.receive(socket.into(), more);
                }
            }
            ROOMS => stream.write_all(&host.rooms())?,
            ORDER => {
                let is_done = std::str::from_utf8(&more).is_ok_and(|path| host.obey(path));
                stream.write_all(&[is_done as u8])?;
            }
            _ => {}
        }
        Ok(())
    }

    /// One byte, with open sockets for the other process.
    fn send(stream: &UnixStream, byte: u8, sockets: &[BorrowedFd]) -> io::Result<()> {
        let mut space = [MaybeUninit::uninit(); rustix::cmsg_space!(ScmRights(2))];
        let mut extra = SendAncillaryBuffer::new(&mut space);
        if !sockets.is_empty() && !extra.push(SendAncillaryMessage::ScmRights(sockets)) {
            return Err(io::Error::other("too many sockets"));
        }
        sendmsg(
            stream,
            &[IoSlice::new(&[byte])],
            &mut extra,
            SendFlags::empty(),
        )?;
        Ok(())
    }

    fn receive(stream: &UnixStream) -> io::Result<(u8, Vec<OwnedFd>)> {
        let mut space = [MaybeUninit::uninit(); rustix::cmsg_space!(ScmRights(2))];
        let mut extra = RecvAncillaryBuffer::new(&mut space);
        let mut byte = [0];
        let message = recvmsg(
            stream,
            &mut [IoSliceMut::new(&mut byte)],
            &mut extra,
            RecvFlags::empty(),
        )?;
        if message.bytes == 0 {
            return Err(io::ErrorKind::UnexpectedEof.into());
        }
        let mut sockets = Vec::new();
        for message in extra.drain() {
            if let RecvAncillaryMessage::ScmRights(more) = message {
                sockets.extend(more);
            }
        }
        Ok((byte[0], sockets))
    }
}

/// Windows has no internet server that could be updated, only one for a match at home.
#[cfg(not(unix))]
pub(crate) use other::Siblings;

#[cfg(not(unix))]
mod other {
    use super::*;
    use std::path::Path;
    use std::sync::Arc;

    #[derive(Clone)]
    pub(crate) struct Siblings;

    pub(crate) struct Takeover {
        pub doors: Option<Doors>,
    }

    impl Takeover {
        pub fn finish(self) {}
    }

    impl Siblings {
        pub fn new(_: &Path, _: &str) -> Self {
            Self
        }

        pub fn take_over(&self) -> io::Result<Takeover> {
            Err(io::ErrorKind::Unsupported.into())
        }

        pub fn pass_on(&self, _: &str, _: &TcpStream, _: &[u8]) -> bool {
            false
        }

        pub fn rooms(&self) -> Vec<Vec<u8>> {
            Vec::new()
        }

        pub fn order(&self, _: &str) -> bool {
            false
        }

        pub fn open(&self) -> io::Result<()> {
            Ok(())
        }

        pub fn answer(&self, _: &(), _: &Arc<impl Host>, _: impl Fn() -> bool) {}
    }
}
