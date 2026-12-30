//! Plays every pair of commanders against each other and prints what decides matches:
//! cargo run --release -p hb-sim --example series

use hb_sim::view::PlayerView;
use hb_sim::{DT, Kind, MapId, Match, Mode, Seat, Setup};
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};

/// When to look at who is ahead.
const MINUTES: [usize; 4] = [4, 8, 12, 16];

struct Outcome {
    kinds: [Kind; 2],
    winner: Option<usize>,
    minutes: f32,
    /// Lead of the first player in metal reclaimed and in experience levels, at `MINUTES`.
    leads: Vec<(f32, i32)>,
    /// Damage to units that are no commanders, damage to commanders, and kills.
    clear: [f32; 2],
    duel: [f32; 2],
    kills: [u32; 2],
    sleepers: [u32; 2],
}

fn play(kinds: [Kind; 2]) -> Outcome {
    let seats = [0, 1].map(|team| Seat {
        team: team as u8,
        commander: kinds[team],
        is_bot: true,
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        seats: seats.to_vec(),
    });
    let mut leads = Vec::new();
    let per_minute = (60.0 / DT) as usize;
    let mut ticks = 0;
    while game.winner().is_none() && ticks < 35 * per_minute {
        game.step();
        ticks += 1;
        if ticks % per_minute == 0 && MINUTES.contains(&(ticks / per_minute)) {
            let [a, b] = [0, 1].map(|p| PlayerView::new(&game.world, p));
            let levels = a.progress.level as i32 - b.progress.level as i32;
            leads.push((a.reclaimed - b.reclaimed, levels));
        }
    }
    let tallies = [0, 1].map(|p| *game.world.tally(p));
    Outcome {
        kinds,
        winner: game.winner().map(|w| w as usize),
        minutes: ticks as f32 / per_minute as f32,
        leads,
        clear: tallies.map(|t| t.damage.iter().sum::<f32>() - t.to_commanders - t.to_buildings),
        duel: tallies.map(|t| t.to_commanders),
        kills: tallies.map(|t| t.kills as u32),
        sleepers: tallies.map(|t| t.sleepers as u32),
    }
}

fn main() {
    let kinds = Kind::COMMANDERS;
    let pairs = kinds
        .iter()
        .flat_map(|&a| kinds.iter().map(move |&b| [a, b]));
    let pairs: Vec<[Kind; 2]> = pairs.filter(|[a, b]| a != b).collect();
    let (next, results) = (AtomicUsize::new(0), Mutex::new(Vec::new()));
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                while let Some(&pair) = pairs.get(next.fetch_add(1, Ordering::Relaxed)) {
                    let outcome = play(pair);
                    results.lock().unwrap().push(outcome);
                }
            });
        }
    });
    let results = results.into_inner().unwrap();
    let decided: Vec<(&Outcome, usize)> = results
        .iter()
        .filter_map(|o| o.winner.map(|w| (o, w)))
        .collect();
    let share = |test: &dyn Fn(&Outcome, usize) -> Option<bool>| {
        let known: Vec<bool> = decided.iter().filter_map(|(o, w)| test(o, *w)).collect();
        let hits = known.iter().filter(|&&hit| hit).count();
        format!("{hits} of {}", known.len())
    };
    let ahead = |lead: f32, winner: usize| (lead != 0.0).then_some((lead > 0.0) == (winner == 0));
    let minutes: f32 = results.iter().map(|o| o.minutes).sum();
    println!(
        "{} matches, {} decided, {:.1} minutes on average",
        results.len(),
        decided.len(),
        minutes / results.len() as f32
    );
    for (k, minute) in MINUTES.iter().enumerate() {
        let metal = share(&|o, w| o.leads.get(k).and_then(|lead| ahead(lead.0, w)));
        let level = share(&|o, w| o.leads.get(k).and_then(|lead| ahead(lead.1 as f32, w)));
        println!(
            "minute {minute:2}: ahead in metal and wins {metal}, ahead in level and wins {level}"
        );
    }
    let first = |x: [f32; 2]| x[0] - x[1];
    println!(
        "more wave damage and wins {}",
        share(&|o, w| ahead(first(o.clear), w))
    );
    println!(
        "more duel damage and wins {}",
        share(&|o, w| ahead(first(o.duel), w))
    );
    let kills = |o: &Outcome| o.kills[0] as f32 - o.kills[1] as f32;
    println!(
        "more kills and wins       {}",
        share(&|o, w| ahead(kills(o), w))
    );
    let sleepers = |o: &Outcome| o.sleepers[0] as f32 - o.sleepers[1] as f32;
    println!(
        "woke more Sleepers and wins {}",
        share(&|o, w| ahead(sleepers(o), w))
    );
    println!("\ncommander  wins  wave damage  duel damage  kills  Sleepers");
    for kind in kinds {
        let mut row = (0, 0.0, 0.0, 0, 0, 0);
        for outcome in &results {
            for side in 0..2 {
                if outcome.kinds[side] == kind {
                    row.0 += (outcome.winner == Some(side)) as usize;
                    row.1 += outcome.clear[side];
                    row.2 += outcome.duel[side];
                    row.3 += outcome.kills[side];
                    row.4 += 1;
                    row.5 += outcome.sleepers[side];
                }
            }
        }
        let n = row.4 as f32;
        let name = format!("{kind:?}");
        println!(
            "{name:9} {:2}/{:2} {:11.0}k {:11.1}k {:6.1} {:9.1}",
            row.0,
            row.4,
            row.1 / n / 1000.0,
            row.2 / n / 1000.0,
            row.3 as f32 / n,
            row.5 as f32 / n
        );
    }
}
