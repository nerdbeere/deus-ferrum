//! What server and clients tell each other. Every message is a length (4 bytes, little
//! endian) and its content in postcard format.

use hb_sim::view::{PlayerView, TeamUpdate};
use hb_sim::{Command, Kind, MapId, Mission, Mode, Rules, Setup, Skill};
use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use std::io::{self, Read};

/// For matches (TCP) and for finding them (UDP).
pub const PORT: u16 = 47810;
/// Only equal versions play together, because messages and rules may differ.
pub const VERSION: &str = env!("CARGO_PKG_VERSION");
pub const MAX_PER_TEAM: usize = 5;
const MAX_NAME: usize = 20;
/// Letters in one line of the chat.
pub const MAX_CHAT: usize = 120;
/// The first message comes from strangers.
pub(crate) const HELLO_LIMIT: usize = 512;

/// Which match somebody wants to get into.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub enum Room {
    /// The only one there is: somebody's own server.
    Any,
    /// Only ask which rooms are open, and hang up.
    List,
    New {
        /// Whether strangers find it in the list.
        is_open: bool,
    },
    Code(String),
    /// Return to a match after the connection was lost.
    Back {
        code: String,
        key: u64,
    },
}

/// A room that everybody may see.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct RoomInfo {
    pub code: String,
    pub host: String,
    pub people: u8,
    pub bots: u8,
    pub map: MapId,
    pub is_open: bool,
    pub is_playing: bool,
    /// Length of the match so far.
    pub seconds: u32,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct RoomList {
    pub rooms: Vec<RoomInfo>,
    /// Everybody on the server, also in rooms that are not in the list.
    pub people: u16,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Slot {
    pub name: String,
    pub team: u8,
    pub commander: Kind,
    /// Which connection plays here; `None` for a bot.
    pub client: Option<u32>,
    /// How well a bot plays here.
    pub skill: Skill,
    /// The choice of the commander is final.
    pub is_locked: bool,
}

/// What is agreed on before a match.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Lobby {
    pub mode: Mode,
    pub map: MapId,
    pub fog: bool,
    pub rules: Rules,
    pub slots: Vec<Slot>,
    /// The connection that may change things.
    pub host: u32,
    pub is_playing: bool,
    /// Between the start and the match: everybody chooses a commander.
    pub is_choosing: bool,
    /// Seconds left for that when this was sent. `None` if there is no limit.
    pub seconds_left: Option<f32>,
    /// On an internet server: whether strangers find it in the list.
    pub is_open: bool,
    /// Set in the campaign.
    pub mission: Option<Mission>,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub enum LobbyChange {
    /// Everybody may change their own team, and later their own commander. The rest is up to
    /// the host, also the commanders of the bots.
    Team {
        slot: u8,
        team: u8,
    },
    Commander {
        slot: u8,
        commander: Kind,
    },
    Mode(Mode),
    Map(MapId),
    Fog(bool),
    Turrets(bool),
    RepairPads(bool),
    StartLevel(u8),
    Rounds(bool),
    /// Prepare a mission of the campaign, for one person alone.
    Mission(Mission),
    Open(bool),
    AddBot {
        team: u8,
        skill: Skill,
    },
    Skill {
        slot: u8,
        skill: Skill,
    },
    Remove(u8),
    /// Let everybody choose a commander. Then the match starts, after a countdown.
    Start,
    /// The own commander is final. The match starts once everybody has done this.
    Lock,
    /// Start with the commanders as they are and without a countdown, for films and tests.
    StartNow,
    /// The same, but the match only goes on with `Step`. Then a film shows each tick for the same
    /// time, however long its pictures take. Not on the internet.
    StartStepped,
    /// So many ticks.
    Step(u16),
    /// End the match, or the choice of commanders, for everyone.
    BackToLobby,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub enum ClientMessage {
    Hello {
        version: String,
        name: String,
        room: Room,
    },
    /// The answer to a ping.
    Pong,
    Lobby(LobbyChange),
    Command(Command),
    /// An update came so late that the picture stood still, for so many milliseconds.
    Stalled(u32),
    /// How well the game runs, from the start of the match until now. Only if the player has
    /// agreed to share it. `None` takes it back.
    Performance(Option<Box<Performance>>),
    /// Stop the match for a moment, or go on. Everyone in it may do both.
    Pause(bool),
    /// Write to the other people in the match.
    Chat {
        channel: Channel,
        text: String,
    },
}

/// Who can read a line of the chat.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub enum Channel {
    Team,
    All,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct ChatLine {
    /// The player who wrote it.
    pub by: u8,
    pub channel: Channel,
    pub text: String,
}

/// Nothing in here says who the player is. If you add something, also add it to the question
/// in `game/menu/share_prompt.gd` and to `site/privacy.html`.
#[derive(Clone, PartialEq, Debug, Default, Serialize, Deserialize)]
pub struct Performance {
    /// Seconds with the game in front.
    pub seconds: f32,
    /// Milliseconds for a usual picture, and for the slowest of a hundred.
    pub frame_usual: f32,
    pub frame_slow: f32,
    /// Pictures that took longer than 50 ms.
    pub hitches: u32,
    /// How much later updates were shown on average, in milliseconds.
    pub buffer: f32,
    pub processor: String,
    pub graphics: String,
    /// In megabytes.
    pub memory: u32,
    pub system: String,
    pub width: u16,
    pub height: u16,
    pub is_fullscreen: bool,
    pub render_scale: f32,
    pub antialiasing: u8,
    pub shadows: u8,
    /// Pictures per second, or 0.
    pub frame_limit: u16,
    pub has_vsync: bool,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Start {
    pub setup: Setup,
    pub names: Vec<String>,
    /// Index of the receiving player.
    pub you: u8,
    /// Seconds from the first update until the match begins.
    pub countdown: f32,
    /// See `LobbyChange::StartStepped`.
    pub is_stepped: bool,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub enum ServerMessage {
    Welcome {
        /// The connection's own number.
        you: u32,
        /// What friends need to join; empty in a local network.
        code: String,
        /// Whoever knows it may continue for this player.
        key: u64,
    },
    /// The answer to `Room::List`.
    Rooms(RoomList),
    /// Is anybody there? With the milliseconds that the previous ping needed there and back.
    Ping(Option<u32>),
    /// Why there is no connection.
    Refused(String),
    Lobby(Lobby),
    Start(Start),
    /// Always followed by the `Team` message of the same tick.
    Player(PlayerView),
    Team(Box<TeamUpdate>),
    /// The same, as it travels. The receiver unpacks it.
    Packed(Vec<u8>),
    /// The match stands still. `None` when it goes on.
    Paused(Option<Pause>),
    /// Also goes back to the one who wrote it.
    Chat(ChatLine),
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Pause {
    /// The player who wanted it.
    pub by: u8,
    /// Until it goes on by itself. `None` if it waits for the player, who is alone.
    pub seconds: Option<f32>,
}

/// For players of a version that only finishes its matches.
pub(crate) const OUTDATED: &str = "A new version is out. Restart the game to update it.";

/// Why two versions cannot play together, and what to do about it.
pub(crate) fn mismatch(ours: &str, theirs: &str) -> String {
    let number = |version: &str| -> Vec<u32> {
        let parts = version.split('.');
        parts.map(|part| part.parse().unwrap_or(0)).collect()
    };
    // What strangers send does not have to be a version.
    let theirs: String = theirs.chars().take(12).collect();
    if number(&theirs) < number(ours) {
        format!("This needs version {ours}, you have {theirs}. Restart the game to update it.")
    } else {
        format!("The server still has version {ours}, you have {theirs}. Try again later.")
    }
}

pub fn encode(message: &impl Serialize) -> Vec<u8> {
    // Space for the length, which is only known afterwards.
    let mut bytes = postcard::to_extend(message, vec![0; 4]).expect("messages are plain data");
    let length = bytes.len() as u32 - 4;
    bytes[..4].copy_from_slice(&length.to_le_bytes());
    bytes
}

/// The version in a `Hello`. Its first fields never change, so this works for every one.
pub(crate) fn version_of(hello: &[u8]) -> Option<String> {
    let ((kind, version), _) = postcard::take_from_bytes::<(u8, String)>(hello).ok()?;
    (kind == 0).then_some(version)
}

pub fn read<T: DeserializeOwned>(from: &mut impl Read, limit: usize) -> io::Result<T> {
    postcard::from_bytes(&read_bytes(from, limit)?).map_err(io::Error::other)
}

/// The content of a message.
pub(crate) fn read_bytes(from: &mut impl Read, limit: usize) -> io::Result<Vec<u8>> {
    let mut length = [0; 4];
    from.read_exact(&mut length)?;
    let length = u32::from_le_bytes(length) as usize;
    if length > limit {
        return Err(io::Error::other("message too long"));
    }
    let mut bytes = vec![0; length];
    from.read_exact(&mut bytes)?;
    Ok(bytes)
}

/// One line without anything invisible around it, cut off at `length`.
fn clean(text: &str, length: usize) -> String {
    let text: String = text.chars().filter(|c| !c.is_control()).collect();
    text.trim().chars().take(length).collect()
}

/// Empty if there is nothing to read in it.
pub(crate) fn clean_chat(text: &str) -> String {
    clean(text, MAX_CHAT)
}

pub fn clean_name(name: &str) -> String {
    let name = clean(name, MAX_NAME);
    if name.is_empty() {
        "Player".into()
    } else {
        name
    }
}
