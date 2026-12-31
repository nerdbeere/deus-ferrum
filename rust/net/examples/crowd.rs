//! Fills an internet server with matches and tells how well it keeps up:
//! cargo run --release -p hb-net --example crowd -- <address> <rooms> <players per team> <minutes>
//!
//! One player per room is real, the others are bots, which cost the server more.

use hb_net::{ClientMessage, LobbyChange, Room, ServerMessage, connect};
use hb_sim::{MapId, Mode, Skill};
use std::net::{SocketAddr, ToSocketAddrs};
use std::time::{Duration, Instant};

#[derive(Default)]
struct Report {
    updates: usize,
    /// Longest pause between two updates of each minute, in milliseconds.
    pauses: Vec<f32>,
    step_ms: f32,
    units: usize,
    end: String,
}

fn play(address: SocketAddr, per_team: usize, time: Duration) -> Report {
    let mut report = Report::default();
    let room = Room::New { is_open: false };
    let (sender, mut receiver) = match connect(address, "Crowd", room) {
        Ok(connection) => connection,
        Err(error) => {
            report.end = error.to_string();
            return report;
        }
    };
    let change = |change| sender.send(&ClientMessage::Lobby(change));
    change(LobbyChange::Mode(Mode::Lanes));
    change(LobbyChange::Map(MapId::TwoLanes));
    for i in 1..per_team * 2 {
        change(LobbyChange::AddBot {
            team: (i % 2) as u8,
            skill: Skill::Hard,
        });
    }
    change(LobbyChange::StartNow);
    let start = Instant::now();
    let mut last = Instant::now();
    let mut steps = 0.0;
    while start.elapsed() < time {
        match receiver.receive() {
            Ok(ServerMessage::Team(update)) => {
                let minute = start.elapsed().as_secs() as usize / 60;
                report.pauses.resize(minute + 1, 0.0);
                let pause = last.elapsed().as_secs_f32() * 1e3;
                if report.updates > 30 {
                    report.pauses[minute] = report.pauses[minute].max(pause);
                }
                last = Instant::now();
                report.updates += 1;
                steps += update.step_ms;
                report.step_ms = steps / report.updates as f32;
                report.units = report.units.max(update.units.len());
            }
            Ok(ServerMessage::Refused(reason)) => {
                report.end = reason;
                break;
            }
            Ok(_) => {}
            Err(error) => {
                report.end = error.to_string();
                break;
            }
        }
    }
    report
}

fn main() {
    let mut arguments = std::env::args().skip(1);
    let address = arguments.next().unwrap_or("127.0.0.1:47810".into());
    let mut number = |or: usize| arguments.next().and_then(|a| a.parse().ok()).unwrap_or(or);
    let (rooms, per_team, minutes) = (number(4), number(3), number(2));
    let address = address
        .to_socket_addrs()
        .expect("a valid address")
        .next()
        .expect("a known computer");
    let time = Duration::from_secs(minutes as u64 * 60);
    let players = (0..rooms).map(|_| std::thread::spawn(move || play(address, per_team, time)));
    let players: Vec<_> = players.collect();
    for (room, player) in players.into_iter().enumerate() {
        let report = player.join().expect("no crash");
        let seconds = time.as_secs_f32();
        println!(
            "room {room:2}: {:.1} updates/s, {:.2} ms per step, longest pause per minute {:.0?} ms {}",
            report.updates as f32 / seconds,
            report.step_ms,
            report.pauses,
            report.end
        );
    }
}
