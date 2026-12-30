//! Playing together: a server that runs the match, and clients that show it. The host's
//! own game is a client like all others, and so is playing alone.

mod client;
mod discovery;
mod protocol;
mod server;

pub use client::{Playout, Receiver, Sender, connect};
pub use discovery::{Found, Search};
pub use protocol::{
    ClientMessage, Lobby, LobbyChange, MAX_PER_TEAM, PORT, ServerMessage, Slot, Start,
};
pub use server::Server;
