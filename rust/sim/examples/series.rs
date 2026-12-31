//! Plays every pair of commanders against each other and prints what decides matches:
//! cargo run --release -p hb-sim --example series -- <rounds> [commander]
//!
//! `-- <rounds> skills` lets every commander play itself, on two levels of the bots.
//! `-- <matches> teams` plays three against three instead.
//! `-- <rounds> metal <share>` gives one of two equal commanders this much more metal.
//!
//! Every round starts a little differently, so more of them say more.

use hb_sim::glam::Vec2;
use hb_sim::view::PlayerView;
use hb_sim::{DT, Kind, MapId, Match, Mode, Seat, Setup, Skill, Tally};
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
    tallies: [Tally; 2],
    /// Part of the match that each spent at home or dead.
    absent: [f32; 2],
}

fn play(kinds: [Kind; 2], skills: [Skill; 2], round: u32) -> Outcome {
    let seats = [0, 1].map(|team| Seat {
        team: team as u8,
        commander: kinds[team],
        bot: Some(skills[team]),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.to_vec(),
    });
    for player in 0..2 {
        // The first steps differ, and with them everything after.
        let commander = game.world.commander(player).expect("just started");
        let way = Vec2::from_angle(round as f32 * 2.4 + player as f32) * round as f32 * 2.0;
        let target = game.world.position(commander) + way;
        game.world.order_move(&[commander], target, false);
    }
    let mut leads = Vec::new();
    let per_minute = (60.0 / DT) as usize;
    let mut ticks = 0;
    let mut absent = [0; 2];
    while game.winner().is_none() && ticks < 35 * per_minute {
        game.step();
        ticks += 1;
        for (player, absent) in absent.iter_mut().enumerate() {
            let home = game.world.map().base(player);
            let is_away = |id| game.world.position(id).distance(home) > 30.0;
            *absent += !game.world.commander(player).is_some_and(is_away) as usize;
        }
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
        tallies,
        absent: absent.map(|n| n as f32 / ticks as f32),
    }
}

/// Two equal commanders, but one finds more wrecks. Returns whether that one wins, and the
/// length of the match in ticks.
fn play_rich(kind: Kind, round: u32, share: f32) -> (bool, u32) {
    let rich = round as usize % 2;
    let seats = [0, 1].map(|team| Seat {
        team,
        commander: kind,
        bot: Some(Skill::Hard),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.to_vec(),
    });
    // Bots replace the first order at once. Units in the way change all that follows.
    for player in 0..2u8 {
        let base = game.world.map().base(player as usize);
        for k in 0..1 + round / 2 % 6 {
            let angle = (round * 7 + k * 3 + player as u32) as f32;
            let at = base + Vec2::from_angle(angle) * (4.0 + k as f32);
            game.world.spawn(Kind::Bot, player, at);
        }
    }
    let (mut found, mut given) = (0.0, 0.0);
    while game.winner().is_none() && game.world.tick() < 35 * 60 * 30 {
        game.step();
        if game.world.tick().is_multiple_of(150)
            && let Some(id) = game.world.commander(rich)
        {
            // Without the metal that was only a gift.
            found = (PlayerView::new(&game.world, rich).reclaimed - given).max(found);
            let gift = found * share - given;
            if gift > 0.0 {
                let at = game.world.position(id);
                game.world.add_wreck(at, gift, 20.0);
                given += gift;
            }
        }
    }
    (game.winner() == Some(rich as u8), game.world.tick())
}

/// How much does metal decide?
fn compare_metal(rounds: u32, share: f32) {
    let kinds = Kind::COMMANDERS;
    let next = AtomicUsize::new(0);
    let results = Mutex::new(Vec::new());
    let count = rounds as usize * kinds.len();
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                loop {
                    let k = next.fetch_add(1, Ordering::Relaxed);
                    if k >= count {
                        return;
                    }
                    let (kind, round) = (kinds[k % kinds.len()], (k / kinds.len()) as u32);
                    let result = play_rich(kind, round, share);
                    results.lock().unwrap().push(result);
                }
            });
        }
    });
    let results = results.into_inner().unwrap();
    let wins = results.iter().filter(|(won, _)| *won).count();
    let ticks: f32 = results.iter().map(|(_, ticks)| *ticks as f32).sum();
    // Equal lengths show that rounds repeat the same match.
    let mut lengths: Vec<u32> = results.iter().map(|(_, ticks)| *ticks).collect();
    lengths.sort_unstable();
    lengths.dedup();
    println!(
        "{:.0}% more metal wins {wins} of {count}, {:.0}%, exact to {:.0}. {} different matches, {:.1} minutes",
        share * 100.0,
        wins as f32 * 100.0 / count as f32,
        196.0 * (0.25 / count as f32).sqrt(),
        lengths.len(),
        ticks * DT / 60.0 / count as f32
    );
}

/// How often the better bot wins, with the same commander on both sides.
fn play_skills(rounds: u32) {
    for skills in [
        [Skill::Easy, Skill::Normal],
        [Skill::Normal, Skill::Hard],
        [Skill::Easy, Skill::Hard],
    ] {
        let matches = Kind::COMMANDERS.map(|kind| (0..rounds).map(move |round| (kind, round)));
        let matches: Vec<(Kind, u32)> = matches.into_iter().flatten().collect();
        let (next, wins) = (AtomicUsize::new(0), AtomicUsize::new(0));
        let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
        std::thread::scope(|scope| {
            for _ in 0..threads {
                scope.spawn(|| {
                    while let Some(&(kind, round)) =
                        matches.get(next.fetch_add(1, Ordering::Relaxed))
                    {
                        // Both sides in turn.
                        let side = round as usize % 2;
                        let seats = [skills[side], skills[1 - side]];
                        let is_won = play([kind; 2], seats, round).winner == Some(1 - side);
                        wins.fetch_add(is_won as usize, Ordering::Relaxed);
                    }
                });
            }
        });
        let wins = wins.into_inner();
        println!(
            "{:?} beats {:?}: {wins} of {}",
            skills[1],
            skills[0],
            matches.len()
        );
    }
}

/// Three against three with mixed teams: who helps a team most?
fn play_teams(count: u32) {
    let kinds = Kind::COMMANDERS;
    let next = AtomicUsize::new(0);
    let results = Mutex::new(Vec::new());
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                loop {
                    let k = next.fetch_add(1, Ordering::Relaxed);
                    if k >= count as usize {
                        return;
                    }
                    // Six different ones, another mix every time; one sits out.
                    let mut order: Vec<usize> = (0..kinds.len()).collect();
                    let mut dice = k as u32 * 7919 + 17;
                    for n in (1..order.len()).rev() {
                        dice = dice.wrapping_mul(1_103_515_245).wrapping_add(12_345);
                        order.swap(n, (dice >> 16) as usize % (n + 1));
                    }
                    let seats = (0..6).map(|n| Seat {
                        team: n as u8 % 2,
                        commander: kinds[order[n]],
                        bot: Some(Skill::Hard),
                    });
                    let mut game = Match::new(Setup {
                        mode: Mode::Lanes,
                        map: MapId::TwoLanes,
                        fog: true,
                        rules: Default::default(),
                        mission: None,
                        seats: seats.collect(),
                    });
                    while game.winner().is_none() && game.world.tick() < 35 * 60 * 30 {
                        game.step();
                    }
                    let winner = game.winner();
                    results.lock().unwrap().push((order, winner));
                }
            });
        }
    });
    let results = results.into_inner().unwrap();
    println!(
        "three against three, {} matches\ncommander  wins",
        results.len()
    );
    for (k, kind) in kinds.iter().enumerate() {
        let sides = results.iter().filter_map(|(order, winner)| {
            let place = order[..6].iter().position(|&other| other == k)?;
            Some(*winner == Some(place as u8 % 2))
        });
        let sides: Vec<bool> = sides.collect();
        let wins = sides.iter().filter(|&&won| won).count();
        let share = wins as f32 * 100.0 / sides.len().max(1) as f32;
        println!(
            "{:9} {wins:3} of {:3}  {share:3.0}%",
            format!("{kind:?}"),
            sides.len()
        );
    }
}

fn main() {
    if std::env::args().nth(2).as_deref() == Some("teams") {
        let count = std::env::args().nth(1).and_then(|n| n.parse().ok());
        return play_teams(count.unwrap_or(40));
    }
    if std::env::args().nth(2).as_deref() == Some("metal") {
        let number = |n| std::env::args().nth(n).and_then(|n| n.parse::<f32>().ok());
        return compare_metal(number(1).unwrap_or(6.0) as u32, number(3).unwrap_or(0.5));
    }
    if std::env::args().nth(2).as_deref() == Some("skills") {
        let rounds = std::env::args().nth(1).and_then(|n| n.parse().ok());
        return play_skills(rounds.unwrap_or(4));
    }
    let kinds = Kind::COMMANDERS;
    let pairs = kinds
        .iter()
        .flat_map(|&a| kinds.iter().map(move |&b| [a, b]));
    let pairs: Vec<[Kind; 2]> = pairs.filter(|[a, b]| a != b).collect();
    // Only the matches of one commander, to try something out.
    let only = std::env::args().nth(2);
    let is_wanted = |kind: &Kind| {
        only.as_ref()
            .is_none_or(|only| *only == format!("{kind:?}"))
    };
    let pairs: Vec<[Kind; 2]> = pairs
        .into_iter()
        .filter(|pair| pair.iter().any(is_wanted))
        .collect();
    let rounds = std::env::args().nth(1).and_then(|n| n.parse().ok());
    let matches: Vec<([Kind; 2], u32)> = (0..rounds.unwrap_or(1))
        .flat_map(|round| pairs.iter().map(move |&pair| (pair, round)))
        .collect();
    let (next, results) = (AtomicUsize::new(0), Mutex::new(Vec::new()));
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                while let Some(&(pair, round)) = matches.get(next.fetch_add(1, Ordering::Relaxed)) {
                    let outcome = play(pair, [Skill::Hard; 2], round);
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

    // With this many matches, the real share is within this distance 19 times out of 20.
    let each = results.len() as f32 * 2.0 / kinds.len() as f32;
    let west = decided.iter().filter(|(_, w)| *w == 0).count();
    println!(
        "\nwest wins {west} of {}, shares are exact to {:.0} percent points",
        decided.len(),
        196.0 * (0.25 / each).sqrt()
    );
    println!("\nwins in percent of the row against the column");
    let names = kinds.map(|kind| format!("{:>8}", format!("{kind:?}")));
    println!("{:9}{}", "", names.join(""));
    for a in kinds {
        let cells = kinds.map(|b| {
            let sides = [[a, b], [b, a]];
            let (mut n, mut wins) = (0, 0);
            for outcome in results.iter().filter(|_| a != b) {
                if let Some(side) = sides.iter().position(|pair| *pair == outcome.kinds) {
                    n += 1;
                    wins += (outcome.winner == Some(side)) as u32;
                }
            }
            if n == 0 {
                format!("{:>8}", "-")
            } else {
                format!("{:8.0}", wins as f32 * 100.0 / n as f32)
            }
        });
        println!("{:9}{}", format!("{a:?}"), cells.join(""));
    }

    println!(
        "\ncommander  deaths  taken  absent   damage by Q W E R attack drones   casts Q W E R"
    );
    for kind in kinds {
        let mut n = 0.0;
        let (mut deaths, mut taken, mut absent) = (0.0, 0.0, 0.0);
        let (mut damage, mut casts) = ([0.0; 6], [0.0; 4]);
        for outcome in &results {
            for side in (0..2).filter(|&side| outcome.kinds[side] == kind) {
                let tally = &outcome.tallies[side];
                n += 1.0;
                deaths += tally.deaths as f32;
                taken += tally.taken;
                absent += outcome.absent[side];
                for (sum, part) in damage.iter_mut().zip(tally.damage) {
                    *sum += part;
                }
                for (sum, part) in casts.iter_mut().zip(tally.casts) {
                    *sum += part as f32;
                }
            }
        }
        let name = format!("{kind:?}");
        println!(
            "{name:9} {:7.1} {:5.0}k {:6.0}%   {:4.0?}k   {:3.0?}",
            deaths / n,
            taken / n / 1000.0,
            absent / n * 100.0,
            damage.map(|d| d / n / 1000.0),
            casts.map(|c| c / n)
        );
    }
}
