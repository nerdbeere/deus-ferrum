//! Shows in the Discord profile of the player what they do at the moment.
//!
//! The Discord app on the same computer listens at a local socket. Every message is JSON
//! behind a header of eight bytes: the kind of message and its length. All of it happens in
//! a thread of its own, because the game must never wait for another program.

use godot::prelude::*;
use serde_json::{Value, json};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::sync::mpsc::{Receiver, RecvTimeoutError, Sender, channel};
use std::time::{Duration, Instant};

/// Public, not a secret: https://discord.com/developers/applications
const APPLICATION: &str = "1588146714450329653";
/// Discord ignores those that send more often.
const PAUSE: Duration = Duration::from_secs(15);
/// The same state again, to find out whether Discord was started anew.
const REPEAT: Duration = Duration::from_secs(60);
/// Several Discord apps can run at once.
const SOCKETS: usize = 10;
const LONGEST_ANSWER: usize = 1 << 16;

const HANDSHAKE: u32 = 0;
const FRAME: u32 = 1;
const PING: u32 = 3;
const PONG: u32 = 4;

trait Stream: Read + Write {}
impl<T: Read + Write> Stream for T {}

/// Tells Discord what the player does. Without Discord, nothing happens.
#[derive(GodotClass)]
#[class(init, base = RefCounted)]
struct Discord {
    thread: Option<Sender<Option<Value>>>,
}

#[godot_api]
impl Discord {
    /// Two lines, the Unix time since when (0 for no clock), and a crest with its text, or
    /// empty.
    #[func]
    fn show(
        &mut self,
        first: GString,
        second: GString,
        since: i64,
        crest: GString,
        crest_text: GString,
    ) {
        let mut activity = json!({
            "details": first.to_string(),
            "assets": { "large_image": "emblem", "large_text": "Deus Ferrum" },
        });
        // Discord does not accept empty texts.
        if !second.is_empty() {
            activity["state"] = second.to_string().into();
        }
        if since > 0 {
            activity["timestamps"] = json!({ "start": since });
        }
        if !crest.is_empty() {
            activity["assets"]["small_image"] = crest.to_string().into();
            activity["assets"]["small_text"] = crest_text.to_string().into();
        }
        self.send(Some(activity));
    }

    #[func]
    fn hide(&mut self) {
        if self.thread.is_some() {
            self.send(None);
        }
    }

    /// The thread ends with this object, and Discord forgets the game when its socket closes.
    fn send(&mut self, activity: Option<Value>) {
        let thread = self.thread.get_or_insert_with(|| {
            let (sender, receiver) = channel();
            std::thread::spawn(move || run(&receiver, &sockets(), PAUSE, REPEAT));
            sender
        });
        // It only fails if the thread is gone, and then there is nobody to tell.
        let _ = thread.send(activity);
    }
}

#[cfg(unix)]
fn sockets() -> Vec<PathBuf> {
    let folder = ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"]
        .iter()
        .find_map(std::env::var_os)
        .map_or_else(|| PathBuf::from("/tmp"), PathBuf::from);
    (0..SOCKETS)
        .map(|i| folder.join(format!("discord-ipc-{i}")))
        .collect()
}

#[cfg(windows)]
fn sockets() -> Vec<PathBuf> {
    (0..SOCKETS)
        .map(|i| PathBuf::from(format!(r"\\.\pipe\discord-ipc-{i}")))
        .collect()
}

#[cfg(unix)]
fn open(path: &Path) -> io::Result<impl Stream + use<>> {
    let stream = std::os::unix::net::UnixStream::connect(path)?;
    stream.set_read_timeout(Some(Duration::from_secs(5)))?;
    stream.set_write_timeout(Some(Duration::from_secs(5)))?;
    Ok(stream)
}

#[cfg(windows)]
fn open(path: &Path) -> io::Result<impl Stream + use<>> {
    std::fs::OpenOptions::new()
        .read(true)
        .write(true)
        .open(path)
}

/// Until the sender is gone. Only the newest state counts, and between two messages there is
/// always a `pause`.
fn run(orders: &Receiver<Option<Value>>, sockets: &[PathBuf], pause: Duration, repeat: Duration) {
    let mut wanted: Option<Value> = None;
    let mut discord = None;
    let mut is_shown = false;
    let mut last: Option<Instant> = None;
    loop {
        let order = if wanted.is_some() {
            let next = last.map(|last| last + if is_shown { repeat } else { pause });
            let wait = next.map_or(Duration::ZERO, |next| {
                next.saturating_duration_since(Instant::now())
            });
            orders.recv_timeout(wait)
        } else {
            orders.recv().map_err(|_| RecvTimeoutError::Disconnected)
        };
        match order {
            Ok(order) => {
                wanted = order;
                is_shown = false;
                if wanted.is_none() {
                    // That alone removes the status.
                    discord = None;
                }
                continue;
            }
            Err(RecvTimeoutError::Disconnected) => return,
            Err(RecvTimeoutError::Timeout) => {}
        }
        let Some(activity) = &wanted else { continue };
        if discord.is_none() {
            discord = sockets.iter().find_map(|path| connect(path).ok());
        }
        is_shown = discord
            .as_mut()
            .is_some_and(|stream| show(stream, activity).is_ok());
        if !is_shown {
            discord = None;
        }
        last = Some(Instant::now());
    }
}

fn connect(path: &Path) -> io::Result<impl Stream + use<>> {
    let mut stream = open(path)?;
    write(
        &mut stream,
        HANDSHAKE,
        &json!({ "v": 1, "client_id": APPLICATION }),
    )?;
    read_answer(&mut stream)?;
    Ok(stream)
}

fn show(stream: &mut impl Stream, activity: &Value) -> io::Result<()> {
    let message = json!({
        "cmd": "SET_ACTIVITY",
        "args": { "pid": std::process::id(), "activity": activity },
        "nonce": "0",
    });
    write(stream, FRAME, &message)?;
    read_answer(stream)
}

fn write(stream: &mut impl Stream, kind: u32, message: &Value) -> io::Result<()> {
    let text = message.to_string();
    let mut bytes = Vec::with_capacity(8 + text.len());
    bytes.extend(kind.to_le_bytes());
    bytes.extend((text.len() as u32).to_le_bytes());
    bytes.extend(text.as_bytes());
    // In one piece: a pipe on Windows keeps the borders between messages.
    stream.write_all(&bytes)
}

fn read(stream: &mut impl Stream) -> io::Result<(u32, Value)> {
    let mut number = [0; 4];
    stream.read_exact(&mut number)?;
    let kind = u32::from_le_bytes(number);
    stream.read_exact(&mut number)?;
    let length = u32::from_le_bytes(number) as usize;
    if length > LONGEST_ANSWER {
        return Err(io::ErrorKind::InvalidData.into());
    }
    let mut text = vec![0; length];
    stream.read_exact(&mut text)?;
    Ok((kind, serde_json::from_slice(&text)?))
}

/// Every message gets an answer. What it says does not matter, except that Discord may
/// close the connection.
fn read_answer(stream: &mut impl Stream) -> io::Result<()> {
    loop {
        match read(stream)? {
            (FRAME, _) => return Ok(()),
            (PING, message) => write(stream, PONG, &message)?,
            _ => return Err(io::ErrorKind::ConnectionAborted.into()),
        }
    }
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;
    use std::os::unix::net::{UnixListener, UnixStream};

    const SHORT: Duration = Duration::from_millis(150);
    const LONG: Duration = Duration::from_secs(20);

    struct FakeDiscord {
        path: PathBuf,
        stream: Option<UnixStream>,
    }

    impl FakeDiscord {
        fn new(name: &str) -> Self {
            let path = std::env::temp_dir().join(format!("hb-{}-{name}", std::process::id()));
            Self { path, stream: None }
        }

        /// Starts to listen, and waits for the game.
        fn accept(&mut self) {
            let _ = std::fs::remove_file(&self.path);
            let listener = UnixListener::bind(&self.path).unwrap();
            let mut stream = listener.accept().unwrap().0;
            stream.set_read_timeout(Some(LONG)).unwrap();
            let (kind, hello) = read(&mut stream).unwrap();
            assert_eq!(
                (kind, &hello["client_id"]),
                (HANDSHAKE, &APPLICATION.into())
            );
            write(&mut stream, FRAME, &json!({ "evt": "READY" })).unwrap();
            self.stream = Some(stream);
        }

        /// What the profile shows after the next message.
        fn shown(&mut self) -> Value {
            let stream = self.stream.as_mut().unwrap();
            let (kind, mut message) = read(stream).unwrap();
            assert_eq!((kind, &message["cmd"]), (FRAME, &"SET_ACTIVITY".into()));
            write(stream, PING, &json!({})).unwrap();
            assert_eq!(read(stream).unwrap().0, PONG);
            write(stream, FRAME, &json!({})).unwrap();
            message["args"]["activity"].take()
        }

        fn is_closed(&mut self) -> bool {
            read(self.stream.as_mut().unwrap())
                .is_err_and(|error| error.kind() == io::ErrorKind::UnexpectedEof)
        }
    }

    fn start(discord: &FakeDiscord, repeat: Duration) -> Sender<Option<Value>> {
        let (sender, receiver) = channel();
        let sockets = [discord.path.clone()];
        std::thread::spawn(move || run(&receiver, &sockets, SHORT, repeat));
        sender
    }

    #[test]
    fn only_the_newest_state_is_shown_after_a_pause() {
        let mut discord = FakeDiscord::new("newest");
        let game = start(&discord, LONG);
        game.send(Some(json!("menu"))).unwrap();
        discord.accept();
        assert_eq!(discord.shown(), "menu");
        let before = Instant::now();
        for state in ["lobby", "loading", "match"] {
            game.send(Some(json!(state))).unwrap();
        }
        assert_eq!(discord.shown(), "match");
        assert!(before.elapsed() > SHORT / 2);
    }

    #[test]
    fn the_status_goes_away_when_it_is_switched_off_or_the_game_closes() {
        let mut discord = FakeDiscord::new("off");
        let game = start(&discord, LONG);
        game.send(Some(json!("menu"))).unwrap();
        discord.accept();
        discord.shown();
        game.send(None).unwrap();
        assert!(discord.is_closed());

        game.send(Some(json!("menu"))).unwrap();
        discord.accept();
        discord.shown();
        drop(game);
        assert!(discord.is_closed());
    }

    #[test]
    fn it_connects_when_discord_starts_later_or_anew() {
        let mut discord = FakeDiscord::new("later");
        let game = start(&discord, SHORT);
        game.send(Some(json!("match"))).unwrap();
        std::thread::sleep(SHORT * 2);
        for _ in 0..2 {
            discord.accept();
            assert_eq!(discord.shown(), "match");
            discord.stream = None;
        }
        drop(game);
        let _ = std::fs::remove_file(&discord.path);
    }
}
