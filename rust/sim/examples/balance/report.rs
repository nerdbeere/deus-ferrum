//! Prints what the matches of an experiment say.

use crate::play::{MINUTES, Outcome, Player};
use crate::stats::{Model, SURE, logistic, median, share};
use hb_sim::{Kind, MapId, Plan, Skill, specializations};
use std::collections::BTreeSet;

const KINDS: [Kind; 7] = Kind::COMMANDERS;
/// The west has its own weight, then every commander.
const FIRST: usize = 1 + KINDS.len();
/// What we expect before the first match: commanders differ by about 1, on the scale of the
/// model. That is 73% against 50%.
const KIND_RIDGE: f64 = 1.0;

fn place(kind: Kind) -> usize {
    let place = KINDS.iter().position(|&other| other == kind);
    place.expect("only commanders play")
}

fn name(kind: Kind) -> String {
    format!("{kind:?}")
}

/// A row of a model for each decided match. `extra` adds the features of one player, as
/// (index, value); those of the east count negative.
fn rows(
    outcomes: &[Outcome],
    width: usize,
    extra: impl Fn(&Player) -> Vec<(usize, f64)>,
) -> Vec<(Vec<f64>, bool)> {
    let decided = outcomes.iter().filter(|o| o.winner.is_some());
    let row = |outcome: &Outcome| {
        let mut x = vec![0.0; FIRST + width];
        x[0] = 1.0;
        for (i, player) in outcome.job.players.iter().enumerate() {
            let sign = if i % 2 == 0 { 1.0 } else { -1.0 };
            x[1 + place(player.kind)] += sign;
            for (feature, value) in extra(player) {
                x[FIRST + feature] += sign * value;
            }
        }
        (x, outcome.winner == Some(0))
    };
    decided.map(row).collect()
}

fn ridge(extra: &[f64]) -> Vec<f64> {
    let mut ridge = vec![0.01];
    ridge.extend([KIND_RIDGE; KINDS.len()]);
    ridge.extend(extra);
    ridge
}

/// How much stronger than the average of the others a commander is, on the scale of the
/// model, with its error.
fn rating(model: &Model, kind: usize) -> (f64, f64) {
    let mut factors = vec![0.0; model.weights.len()];
    let others = KINDS.len() as f64 - 1.0;
    factors[1..FIRST].fill(-1.0 / others);
    factors[1 + kind] = 1.0;
    model.combine(&factors)
}

/// Chance against the average of the others, with its error, in percent.
fn percent((value, error): (f64, f64)) -> String {
    let [low, middle, high] =
        [value - SURE * error, value, value + SURE * error].map(|x| logistic(x) * 100.0);
    format!("{middle:3.0}% ({low:2.0} to {high:2.0})")
}

/// Percent points of wins around 50%, with the error, and a star if it is sure.
fn points((value, error): (f64, f64)) -> String {
    let star = if value.abs() > SURE * error { "*" } else { " " };
    format!("{:+5.1}±{:.1}{star}", value * 25.0, SURE * error * 25.0)
}

fn print_ratings(model: &Model) {
    let mut order: Vec<usize> = (0..KINDS.len()).collect();
    order.sort_by(|&a, &b| model.weights[1 + b].total_cmp(&model.weights[1 + a]));
    for kind in order {
        println!("{:9} {}", name(KINDS[kind]), percent(rating(model, kind)));
    }
}

/// Is the experiment sound, and how do matches go?
pub fn facts(outcomes: &[Outcome]) {
    let count = outcomes.len();
    let decided = outcomes.iter().filter(|o| o.winner.is_some()).count();
    let west = outcomes.iter().filter(|o| o.winner == Some(0)).count();
    // Equal matches would only look like more knowledge.
    let courses: BTreeSet<_> = outcomes
        .iter()
        .map(|o| (o.ticks, o.tallies[0].damage.map(f32::to_bits)))
        .collect();
    println!(
        "{count} matches, {} of them different, {} undecided",
        courses.len(),
        count - decided
    );
    println!("the west wins {}", share(west, decided));
    let mut minutes: Vec<f32> = outcomes.iter().map(Outcome::minutes).collect();
    let middle = median(&mut minutes);
    println!(
        "a match takes {middle:.1} minutes, 8 of 10 take {:.1} to {:.1}",
        minutes[count / 10],
        minutes[count * 9 / 10]
    );
    for (what, name) in ["metal", "levels"].iter().enumerate() {
        let cells = MINUTES.iter().enumerate().map(|(k, minute)| {
            let known = outcomes.iter().filter_map(|o| {
                let lead = o.leads.get(k)?[what];
                (lead != 0.0 && o.winner.is_some()).then_some((lead > 0.0) == (o.winner == Some(0)))
            });
            let known: Vec<bool> = known.collect();
            let hits = known.iter().filter(|&&hit| hit).count();
            format!("minute {minute}: {}", share(hits, known.len()))
        });
        let cells: Vec<String> = cells.collect();
        println!("ahead in {name} and wins, {}", cells.join(", "));
    }
    println!();
}

/// Specializations of each commander, and choices at each fork.
const PATHS: usize = 3;
const FORKS: usize = 4;

/// Bots take a specialization, and choose at each fork, by chance. So this is a fair experiment.
pub fn paths(outcomes: &[Outcome]) {
    let first_fork = KINDS.len() * PATHS;
    let mut data = rows(outcomes, first_fork * (1 + FORKS), |_| vec![]);
    let decided = outcomes.iter().filter(|o| o.winner.is_some());
    for ((x, _), outcome) in data.iter_mut().zip(decided) {
        for (i, (player, (path, choices))) in
            outcome.job.players.iter().zip(&outcome.paths).enumerate()
        {
            let sign = if i % 2 == 0 { 1.0 } else { -1.0 };
            let Some(path) = path.checked_sub(1) else {
                continue;
            };
            let here = place(player.kind) * PATHS + path as usize;
            x[FIRST + here] += sign;
            for (fork, &choice) in choices.iter().enumerate() {
                if choice > 0 {
                    let side = if choice == 2 { 0.5 } else { -0.5 };
                    x[FIRST + first_fork + here * FORKS + fork] += sign * side;
                }
            }
        }
    }
    let mut held = vec![4.0; first_fork];
    held.extend(vec![2.5; first_fork * FORKS]);
    let model = Model::fit(&data, &ridge(&held));
    println!("\nspecializations: chance against the other two of the same commander");
    println!(
        "forks: percent points of wins of the second choice against the first, * if surely not 0"
    );
    for (k, kind) in KINDS.iter().enumerate() {
        for (path, one) in specializations(*kind).iter().enumerate() {
            let mut factors = vec![0.0; model.weights.len()];
            let own = FIRST + k * PATHS;
            factors[own..own + PATHS].fill(-1.0 / (PATHS as f64 - 1.0));
            factors[own + path] = 1.0;
            let forks = (0..FORKS).map(|fork| {
                let mut factors = vec![0.0; model.weights.len()];
                factors[FIRST + first_fork + (k * PATHS + path) * FORKS + fork] = 1.0;
                format!("{:>12}", points(model.combine(&factors)))
            });
            let forks: Vec<String> = forks.collect();
            println!(
                "{:8} {:12} {}  {}",
                name(*kind),
                format!("{:?}", one.unit),
                percent(model.combine(&factors)),
                forks.join("")
            );
        }
    }
}

pub fn duels(outcomes: &[Outcome]) {
    let model = Model::fit(&rows(outcomes, 0, |_| vec![]), &ridge(&[]));
    println!("chance against the average of the others");
    print_ratings(&model);

    println!("\nwins of the row against the column in percent, * if surely not even");
    let names = KINDS.map(|kind| format!("{:>9}", name(kind)));
    println!("{:9}{}", "", names.join(""));
    let mut surprises = Vec::new();
    for (a, kind) in KINDS.iter().enumerate() {
        let cells = (0..KINDS.len()).map(|b| {
            if a == b {
                return format!("{:>9}", "-");
            }
            let (mut wins, mut n) = (0, 0);
            for o in outcomes.iter().filter(|o| o.winner.is_some()) {
                let [x, y] = [0, 1].map(|i| place(o.job.players[i].kind));
                if (x, y) == (a, b) || (x, y) == (b, a) {
                    n += 1;
                    wins += o.has_won((x == b) as usize) as usize;
                }
            }
            let known = share(wins, n);
            let expected = logistic(model.weights[1 + a] - model.weights[1 + b]);
            let error = (expected * (1.0 - expected) / n.max(1) as f64).sqrt();
            if a < b && (known.middle - expected).abs() > 2.6 * error {
                surprises.push((a, b, known.middle, expected));
            }
            let star = if known.low > 0.5 || known.high < 0.5 {
                "*"
            } else {
                " "
            };
            format!("{:>8.0}{star}", known.middle * 100.0)
        });
        let cells: Vec<String> = cells.collect();
        println!("{:9}{}", name(*kind), cells.join(""));
    }
    for (a, b, wins, expected) in surprises {
        println!(
            "counter: {:?} wins {:.0}% against {:?}, its strength alone would give {:.0}%",
            KINDS[a],
            wins * 100.0,
            KINDS[b],
            expected * 100.0
        );
    }

    println!("\nby map");
    let maps = MapId::ALL.map(|map| {
        let here = |o: &&Outcome| o.job.map == map && o.winner.is_some();
        let here: Vec<&Outcome> = outcomes.iter().filter(here).collect();
        KINDS.map(|kind| wins_of(here.iter().copied(), kind))
    });
    println!(
        "{:9} {}",
        "",
        MapId::ALL.map(|m| format!("{m:?}")).join("  ")
    );
    for (k, kind) in KINDS.iter().enumerate() {
        let cells = maps.each_ref().map(|map| map[k].to_string());
        println!("{:9} {}", name(*kind), cells.join("  "));
    }
    players(outcomes);
}

/// Against other commanders.
fn wins_of<'a>(outcomes: impl Iterator<Item = &'a Outcome>, kind: Kind) -> crate::stats::Share {
    let (mut wins, mut n) = (0, 0);
    for outcome in outcomes {
        let kinds = [0, 1].map(|i| outcome.job.players[i].kind);
        if kinds[0] != kinds[1]
            && let Some(i) = kinds.iter().position(|&other| other == kind)
        {
            n += 1;
            wins += outcome.has_won(i) as usize;
        }
    }
    share(wins, n)
}

/// Average lead in metal over the enemy team at minute 8, against other commanders.
fn metal_lead(outcomes: &[Outcome], kind: Kind) -> f32 {
    let (mut sum, mut n) = (0.0, 0.0);
    for outcome in outcomes {
        let Some(lead) = outcome.leads.get(1) else {
            continue;
        };
        for (i, player) in outcome.job.players.iter().enumerate() {
            if player.kind == kind {
                sum += if i % 2 == 0 { lead[0] } else { -lead[0] };
                n += 1.0;
            }
        }
    }
    sum / f32::max(n, 1.0)
}

/// What each commander does in an average match.
fn players(outcomes: &[Outcome]) {
    println!("\nin a match; shares of the damage by Q, W, E, R, attack, drones");
    println!(
        "{:9} metal lead at 8  kills deaths  absent  to commanders  to others  shares of the damage",
        ""
    );
    for kind in KINDS {
        let mut n = 0.0;
        let mut sum = [0.0; 5];
        let mut parts = [0.0; 6];
        for o in outcomes {
            for (i, player) in o.job.players.iter().enumerate() {
                if player.kind == kind {
                    let tally = &o.tallies[i];
                    n += 1.0;
                    sum[0] += tally.kills as f32;
                    sum[1] += tally.deaths as f32;
                    sum[2] += o.absent[i];
                    sum[3] += tally.to_commanders;
                    sum[4] += tally.total() - tally.to_commanders;
                    parts
                        .iter_mut()
                        .zip(tally.damage)
                        .for_each(|(p, d)| *p += d);
                }
            }
        }
        let [kills, deaths, absent, duel, clear] = sum.map(|x| x / n);
        let total: f32 = parts.iter().sum();
        let parts = parts.map(|part| format!("{:3.0}%", part * 100.0 / total));
        println!(
            "{:9} {:+15.0}  {kills:5.1} {deaths:6.1} {:6.0}% {:13.0}k {:9.0}k  {}",
            name(kind),
            metal_lead(outcomes, kind),
            absent * 100.0,
            duel / 1000.0,
            clear / 1000.0,
            parts.join(" ")
        );
    }
}

const LEVERS: [&str; 10] = [
    "health", "attack", "Q", "W", "E", "R", "reach", "metal", "dealt", "taken",
];

fn levers_of(player: &Player) -> [f64; LEVERS.len()] {
    let s = player.strength;
    let [q, w, e, r] = s.abilities;
    let factors = [
        s.health, s.attack, q, w, e, r, s.reach, s.metal, s.dealt, s.taken,
    ];
    factors.map(|factor| (factor as f64).ln())
}

pub fn levers(outcomes: &[Outcome]) {
    // Not every experiment moves all of them.
    let players = || outcomes.iter().flat_map(|outcome| &outcome.job.players);
    let used: Vec<usize> = (0..LEVERS.len())
        .filter(|&k| players().any(|player| levers_of(player)[k] != 0.0))
        .collect();
    // First with the same effects for everyone, which many matches know well.
    let all = |player: &Player| levers_of(player).into_iter().enumerate().collect();
    let common = Model::fit(
        &rows(outcomes, LEVERS.len(), all),
        &ridge(&[0.05; LEVERS.len()]),
    );
    let ten = 1.1f64.ln();
    let effect = |model: &Model, k: usize| {
        let mut factors = vec![0.0; model.weights.len()];
        factors[FIRST + k] = ten;
        model.combine(&factors)
    };
    println!("percent points of wins for 10% more, * if surely not 0");
    let titles = used.iter().map(|&k| format!("{:>12}", LEVERS[k]));
    println!("{:9}{}", "", titles.collect::<String>());
    let cells = |model: &Model, from: usize| {
        let cells = used
            .iter()
            .map(|k| format!("{:>12}", points(effect(model, from + k))));
        cells.collect::<String>()
    };
    println!("{:9}{}", "all", cells(&common, 0));

    let width = KINDS.len() * LEVERS.len();
    let own = |player: &Player| {
        let from = place(player.kind) * LEVERS.len();
        let levers = levers_of(player).into_iter().enumerate();
        levers.map(|(k, x)| (from + k, x)).collect()
    };
    let model = Model::fit(&rows(outcomes, width, own), &ridge(&vec![0.05; width]));
    for (k, kind) in KINDS.iter().enumerate() {
        println!("{:9}{}", name(*kind), cells(&model, k * LEVERS.len()));
    }

    let what = if used.contains(&7) { 7 } else { 8 };
    println!(
        "\nchance against the average of the others, and how much more {} makes it even",
        LEVERS[what]
    );
    let weight = common.weights[FIRST + what];
    let mut order: Vec<usize> = (0..KINDS.len()).collect();
    order.sort_by(|&a, &b| model.weights[1 + b].total_cmp(&model.weights[1 + a]));
    for kind in order {
        let (value, error) = rating(&common, kind);
        let change = |x: f64| ((-x / weight).exp() - 1.0) * 100.0;
        println!(
            "{:9} {}  {:+4.0}% ({:+.0} to {:+.0})",
            name(KINDS[kind]),
            percent((value, error)),
            change(value),
            change(value + SURE * error),
            change(value - SURE * error)
        );
    }
}

/// Every choice of a plan; the first of each group is what bots do by default.
const CHOICES: [&[&str]; 3] = [
    &["usual distance", "closer", "further"],
    &["usual nerve", "timid", "bold"],
    &["usual caution", "stays longer", "leaves earlier"],
];

fn choices_of(player: &Player) -> [usize; CHOICES.len()] {
    let plan = &player.plan;
    let level = |x: f32| if x == 1.0 { 0 } else { 1 + (x > 1.0) as usize };
    [level(plan.distance), level(plan.nerve), level(plan.caution)]
}

pub fn plans(outcomes: &[Outcome]) {
    let count: usize = CHOICES.iter().map(|group| group.len() - 1).sum();
    let features = |player: &Player, from: usize| {
        let mut out = Vec::new();
        let mut at = from;
        for (group, chosen) in CHOICES.iter().zip(choices_of(player)) {
            if chosen > 0 {
                out.push((at + chosen - 1, 1.0));
            }
            at += group.len() - 1;
        }
        out
    };
    // Most choices should not matter much.
    let common = Model::fit(
        &rows(outcomes, count, |player| features(player, 0)),
        &ridge(&vec![2.0; count]),
    );
    let width = count * KINDS.len();
    let own = |player: &Player| features(player, place(player.kind) * count);
    let model = Model::fit(&rows(outcomes, width, own), &ridge(&vec![2.0; width]));
    println!("percent points of wins against the first of each group, * if surely not 0");
    println!(
        "{:16}{:>12}{}",
        "",
        "all",
        KINDS.map(|k| format!("{:>12}", name(k))).join("")
    );
    let mut at = 0;
    for group in CHOICES {
        println!("({})", group[0]);
        for choice in &group[1..] {
            let cell = |model: &Model, k: usize| {
                let mut factors = vec![0.0; model.weights.len()];
                factors[FIRST + k] = 1.0;
                format!("{:>12}", points(model.combine(&factors)))
            };
            let own = (0..KINDS.len()).map(|kind| cell(&model, kind * count + at));
            let own: Vec<String> = own.collect();
            println!("{choice:16}{}{}", cell(&common, at), own.join(""));
            at += 1;
        }
    }
    println!("\nchance against the average of the others, over all plans");
    print_ratings(&common);
}

pub fn teams(outcomes: &[Outcome]) {
    // Who fits together: a feature for each pair in the same team.
    let pairs: Vec<(usize, usize)> = (0..KINDS.len())
        .flat_map(|a| (a + 1..KINDS.len()).map(move |b| (a, b)))
        .collect();
    let mut with_pairs = rows(outcomes, pairs.len(), |_| vec![]);
    let decided = outcomes.iter().filter(|o| o.winner.is_some());
    for ((x, _), outcome) in with_pairs.iter_mut().zip(decided) {
        let players = &outcome.job.players;
        for (k, &(a, b)) in pairs.iter().enumerate() {
            for (side, sign) in [(0, 1.0), (1, -1.0)] {
                let team = players.iter().skip(side).step_by(2);
                let team: Vec<usize> = team.map(|p| place(p.kind)).collect();
                if team.contains(&a) && team.contains(&b) {
                    x[FIRST + k] += sign;
                }
            }
        }
    }
    let alone = Model::fit(&rows(outcomes, 0, |_| vec![]), &ridge(&[]));
    println!("chance of a team with this commander instead of an average one");
    print_ratings(&alone);
    let model = Model::fit(&with_pairs, &ridge(&vec![10.0; pairs.len()]));
    println!("\npairs that win surely more or less often than their members");
    let mut found = false;
    for (k, (a, b)) in pairs.into_iter().enumerate() {
        let mut factors = vec![0.0; model.weights.len()];
        factors[FIRST + k] = 1.0;
        let (value, error) = model.combine(&factors);
        // With 21 pairs, one of them would pass the usual limit by chance.
        if value.abs() > 2.6 * error {
            found = true;
            println!(
                "{:?} and {:?} {}",
                KINDS[a],
                KINDS[b],
                points((value, error))
            );
        }
    }
    if !found {
        println!("none");
    }
    players(outcomes);
}

pub fn levels(outcomes: &[Outcome]) {
    println!("wins against others, when both bots play equally well");
    println!(
        "{:9} {}",
        "",
        Skill::ALL.map(|s| format!("{s:17?}")).join("")
    );
    for kind in KINDS {
        let cells = Skill::ALL.map(|skill| {
            let here = |o: &&Outcome| o.job.players[0].skill == skill && o.winner.is_some();
            format!(
                "{:17}",
                wins_of(outcomes.iter().filter(here), kind).to_string()
            )
        });
        println!("{:9} {}", name(kind), cells.join(""));
    }
}

pub fn tuned(outcomes: &[Outcome]) {
    println!("wins of the plan for this commander against the usual one");
    let count = |is_here: &dyn Fn(Kind) -> bool| {
        let (mut wins, mut n) = (0, 0);
        for o in outcomes.iter().filter(|o| o.winner.is_some()) {
            let players = &o.job.players;
            if is_here(players[0].kind) && players[0].plan != players[1].plan {
                n += 1;
                wins += o.has_won((players[0].plan == Plan::default()) as usize) as usize;
            }
        }
        share(wins, n)
    };
    println!("{:9} {}", "all", count(&|_| true));
    for kind in KINDS
        .into_iter()
        .filter(|&k| Plan::of(k) != Plan::default())
    {
        println!("{:9} {}", name(kind), count(&|other| other == kind));
    }
}

pub fn skills(outcomes: &[Outcome]) {
    for (worse, better) in [
        (Skill::Easy, Skill::Normal),
        (Skill::Normal, Skill::Hard),
        (Skill::Easy, Skill::Hard),
    ] {
        let count = |kind: Option<Kind>| {
            let (mut wins, mut n) = (0, 0);
            for o in outcomes.iter().filter(|o| o.winner.is_some()) {
                let players = &o.job.players;
                let skills = [players[0].skill, players[1].skill];
                let is_here = kind.is_none_or(|kind| players[0].kind == kind);
                if is_here && (skills == [worse, better] || skills == [better, worse]) {
                    n += 1;
                    wins += o.has_won((skills[1] == better) as usize) as usize;
                }
            }
            share(wins, n)
        };
        println!("{better:?} beats {worse:?}: {}", count(None));
        for kind in KINDS {
            println!("  {:9} {}", name(kind), count(Some(kind)));
        }
    }
}
