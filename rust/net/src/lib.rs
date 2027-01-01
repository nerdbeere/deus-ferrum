//! Playing together: a server that runs the match, and clients that show it. The host's
//! own game is a client like all others, and so is playing alone.

mod admin;
mod client;
mod discovery;
mod door;
#[cfg_attr(not(unix), allow(dead_code))]
mod handover;
mod pack;
mod performance;
mod protocol;
mod rooms;
mod server;

pub use client::{Answer, Playout, Receiver, Sender, connect, list_rooms};
pub use discovery::{Found, Search};
pub use pack::Packer;
pub use protocol::{
    Channel, ChatLine, ClientMessage, Lobby, LobbyChange, MAX_CHAT, MAX_PER_TEAM, PORT, Pause,
    Performance, Room, RoomInfo, RoomList, ServerMessage, Slot, Start, VERSION,
};
pub use rooms::{Options, serve};
pub use server::Server;
