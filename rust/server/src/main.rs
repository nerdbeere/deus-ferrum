//! The internet server: many matches at once, without Godot. Players get in with the code
//! of a room.
//!
//! deus-ferrum-server [--port 47810] [--rooms 16] [--admin 47811] [--handover folder]
//!                    [--reports folder]
//!
//! `--admin` opens a page to look after it, only for this computer.
//! With `--handover`, a newer version in the same folder takes over the ports, and the one
//! before ends after its last match.
//! `--reports` is where the server saves what players share about the performance of their
//! game. Without it, this is the folder that systemd provides, or nothing is saved.

use hb_net::{Options, PORT, VERSION, serve};
use std::io::ErrorKind;
use std::process::ExitCode;
use std::sync::atomic::AtomicBool;

const USAGE: &str = "Usage: deus-ferrum-server [--port 47810] [--rooms 16] [--admin 47811] \
                     [--handover folder] [--reports folder]";

fn options() -> Result<Options, String> {
    let cores = std::thread::available_parallelism().map_or(1, |n| n.get());
    let mut options = Options {
        port: PORT,
        // A late 5v5 needs about a quarter of a small core.
        rooms: cores * 4,
        admin: None,
        version: VERSION.into(),
        handover: None,
        // Older versions do not know the argument, but start with the same settings.
        reports: std::env::var_os("STATE_DIRECTORY").map(Into::into),
    };
    let mut arguments = std::env::args().skip(1);
    while let Some(name) = arguments.next() {
        let value = arguments.next().ok_or(USAGE)?;
        match name.as_str() {
            "--port" => options.port = value.parse().map_err(|_| USAGE)?,
            "--rooms" => options.rooms = value.parse().map_err(|_| USAGE)?,
            "--admin" => options.admin = Some(value.parse().map_err(|_| USAGE)?),
            "--handover" => options.handover = Some(value.into()),
            "--reports" => options.reports = Some(value.into()),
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
    let rooms = options.rooms;
    let ready = |port, admin: Option<u16>| {
        println!("Deus Ferrum {VERSION} on port {port}, up to {rooms} rooms");
        if let Some(admin) = admin {
            println!("To look after it: http://localhost:{admin}");
        }
    };
    match serve(&options, &AtomicBool::new(false), ready) {
        Ok(()) => ExitCode::SUCCESS,
        // An old version that crashed and started again is not needed any more.
        Err(error) if error.kind() == ErrorKind::AlreadyExists => {
            println!("Nothing to do: {error}");
            ExitCode::SUCCESS
        }
        Err(error) => {
            eprintln!("Cannot start: {error}");
            ExitCode::FAILURE
        }
    }
}
