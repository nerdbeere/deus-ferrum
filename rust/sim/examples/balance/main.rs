//! Measures the balance with matches between bots:
//! cargo run --release -p hb-sim --example balance -- <experiment> <matches> [seed]
//!
//! - `duels`: every commander against every other, on all maps. Who is too strong, and
//!   against whom? How do matches go?
//! - `levers`: duels in which health, attack, each ability, the reach for wrecks and metal of both sides are a bit
//!   stronger or weaker by chance. What does a change of a number do?
//! - `team-levers`: the same three against three. What decides there?
//! - `rules`: three against three in which each commander does and takes more or less damage by
//!   chance. How has `TeamRule::of` to change?
//! - `plans`: duels in which the bots play in different ways by chance. Is a commander weak,
//!   or does its bot not know how to play it?
//! - `tuned`: the same commander on both sides, one with the plan of its bot, the other with
//!   the plan that all bots have in common. Are the plans in `Plan::of` right?
//! - `teams`, `pairs`: three against three and two against two, with mixed teams. Who helps
//!   a team, and who fits together?
//! - `levels`: duels between bots of the same level. Is a commander strong only in the hands
//!   of good players?
//! - `skills`: the same commander on both sides, but one bot is better.
//!
//! Every match has its own seed. The same call gives the same matches; another seed at the end
//! gives new ones. All of them are also in `target/balance/<experiment>.jsonl`.

mod play;
mod report;
mod stats;

use hb_sim::{Kind, MapId, Plan, Skill, Strength};
use play::{Job, Player};
use stats::Dice;
use std::path::Path;

/// How much stronger or weaker a lever makes something.
const NUDGE: f32 = 0.25;

const NAMES: [&str; 10] = [
    "duels",
    "levers",
    "team-levers",
    "rules",
    "plans",
    "tuned",
    "teams",
    "pairs",
    "levels",
    "skills",
];

fn main() {
    let arguments: Vec<String> = std::env::args().skip(1).collect();
    let number = |i: usize| arguments.get(i).and_then(|n| n.parse::<u64>().ok());
    let name = arguments.first().map_or("", |name| name.as_str());
    let (true, Some(count)) = (NAMES.contains(&name), number(1)) else {
        println!("balance -- <{}> <matches> [seed]", NAMES.join(", "));
        return;
    };
    let seed = number(2).unwrap_or(1);
    let jobs = (0..count as usize).map(|k| {
        // Each match has its own dice, so more matches do not change the first ones.
        let mut dice = Dice::new(seed << 32 | k as u64);
        let players = players(name, k, &mut dice);
        let map = if name.starts_with("team") || name == "rules" {
            MapId::TwoLanes
        } else {
            MapId::ALL[k / 2 % 3]
        };
        let seed = (dice.roll() * u32::MAX as f64) as u32;
        Job { map, seed, players }
    });
    let folder = Path::new(env!("CARGO_MANIFEST_DIR")).join("../target/balance");
    std::fs::create_dir_all(&folder).expect("the target folder is there");
    let file = folder.join(format!("{name}.jsonl"));
    let _ = std::fs::remove_file(&file);
    let outcomes = play::play_all(jobs.collect(), Some(&file));
    report::facts(&outcomes);
    match name {
        "duels" => report::duels(&outcomes),
        "levers" | "team-levers" | "rules" => report::levers(&outcomes),
        "plans" => report::plans(&outcomes),
        "tuned" => report::tuned(&outcomes),
        "teams" | "pairs" => report::teams(&outcomes),
        "levels" => report::levels(&outcomes),
        _ => report::skills(&outcomes),
    }
}

fn players(name: &str, k: usize, dice: &mut Dice) -> Vec<Player> {
    let kinds = Kind::COMMANDERS;
    if ["teams", "team-levers", "rules", "pairs"].contains(&name) {
        // All different; the rest sits out.
        let mut kinds = kinds.to_vec();
        dice.shuffle(&mut kinds);
        let count = if name == "pairs" { 4 } else { 6 };
        let mut players: Vec<_> = kinds[..count].iter().map(|&k| Player::new(k)).collect();
        if name == "team-levers" {
            for player in &mut players {
                player.strength = some_strength(dice);
            }
        }
        if name == "rules" {
            for player in &mut players {
                player.strength.dealt = nudge(dice);
                player.strength.taken = nudge(dice);
            }
        }
        return players;
    }
    if name == "tuned" {
        let mut pair = [Player::new(kinds[k / 2 % kinds.len()]); 2];
        pair[k % 2].plan = Plan::default();
        return pair.to_vec();
    }
    if name == "skills" {
        let kind = kinds[k / 2 % kinds.len()];
        let mut pair = [Player::new(kind); 2];
        let better = k % 2;
        let step = k / 14 % 3;
        pair[better].skill = [Skill::Normal, Skill::Hard, Skill::Hard][step];
        pair[1 - better].skill = [Skill::Easy, Skill::Normal, Skill::Easy][step];
        return pair.to_vec();
    }
    // Every pair in turn, and each on both sides. Every seventh match is a mirror, which
    // shows whether both sides of the map are fair.
    let first = k % kinds.len();
    let second = (first + k / kinds.len()) % kinds.len();
    let mut players = [Player::new(kinds[first]), Player::new(kinds[second])];
    let skill = Skill::ALL[k / 49 % 3];
    for player in &mut players {
        match name {
            "levers" => player.strength = some_strength(dice),
            "plans" => player.plan = some_plan(dice),
            "levels" => player.skill = skill,
            _ => {}
        }
    }
    players.to_vec()
}

fn nudge(dice: &mut Dice) -> f32 {
    dice.pick(&[1.0 + NUDGE, 1.0 / (1.0 + NUDGE)])
}

fn some_strength(dice: &mut Dice) -> Strength {
    let mut nudge = || nudge(dice);
    Strength {
        health: nudge(),
        attack: nudge(),
        abilities: [nudge(), nudge(), nudge(), nudge()],
        reach: nudge(),
        metal: nudge(),
        ..Strength::default()
    }
}

/// Orders of works that bots try.
const WORKS: [[Kind; 4]; 4] = [
    [
        Kind::BotWorks,
        Kind::TankWorks,
        Kind::AirWorks,
        Kind::TankWorks,
    ],
    [Kind::BotWorks; 4],
    [Kind::TankWorks; 4],
    [Kind::AirWorks; 4],
];

fn some_plan(dice: &mut Dice) -> Plan {
    Plan {
        first: dice.below(3),
        is_focused: dice.roll() < 0.5,
        works: dice.pick(&WORKS),
        distance: dice.pick(&[0.6, 1.0, 1.6]),
        nerve: dice.pick(&[0.7, 1.0, 1.4]),
        caution: dice.pick(&[0.6, 1.0, 1.5]),
    }
}
