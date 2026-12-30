//! The internet server: many matches at once, without Godot. Players get in with the code
//! of a room.
//!
//! deus-ferrum-server [--port 47810] [--rooms 16] [--admin 47811]
//!
//! `--admin` opens a page to look after it, only for this computer.

use hb_net::{Options, PORT, serve};
use std::process::ExitCode;
use std::sync::atomic::AtomicBool;

const USAGE: &str = "Usage: deus-ferrum-server [--port 47810] [--rooms 16] [--admin 47811]";

fn options() -> Result<Options, String> {
    let cores = std::thread::available_parallelism().map_or(1, |n| n.get());
    let mut options = Options {
        port: PORT,
        // A late 5v5 needs about a quarter of a small core.
        rooms: cores * 4,
        admin: None,
    };
    let mut arguments = std::env::args().skip(1);
    while let Some(name) = arguments.next() {
        let value = arguments.next().ok_or(USAGE)?;
        match name.as_str() {
            "--port" => options.port = value.parse().map_err(|_| USAGE)?,
            "--rooms" => options.rooms = value.parse().map_err(|_| USAGE)?,
            "--admin" => options.admin = Some(value.parse().map_err(|_| USAGE)?),
            _ => return Err(USAGE.into()),
        }
    }
    Ok(options)
}

fn main() -> ExitCode {
    let options = match options() {
        Ok(options) => options,
        Err(usage) => {
            eprintln!("{usage}");
            return ExitCode::from(2);
        }
    };
    let version = env!("CARGO_PKG_VERSION");
    let rooms = options.rooms;
    let ready = |port, admin: Option<u16>| {
        println!("Deus Ferrum {version} on port {port}, up to {rooms} rooms");
        if let Some(admin) = admin {
            println!("To look after it: http://localhost:{admin}");
        }
    };
    match serve(&options, &AtomicBool::new(false), ready) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("Cannot use the port: {error}");
            ExitCode::FAILURE
        }
    }
}
