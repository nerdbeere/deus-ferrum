//! Plays one match and writes down what happened.

use hb_sim::view::PlayerView;
use hb_sim::{DT, Kind, MapId, Match, Mode, Plan, Rules, Seat, Setup, Skill, Strength, Tally};
use serde_json::{Value, json};
use std::io::Write;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::Path;
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::Instant;

/// When to look at who is ahead.
pub const MINUTES: [usize; 4] = [4, 8, 12, 16];
/// Longer matches count as undecided. They burn out long before.
const LONGEST: usize = 50;

#[derive(Clone, Copy, Debug)]
pub struct Player {
    pub kind: Kind,
    pub skill: Skill,
    pub strength: Strength,
    pub plan: Plan,
}

impl Player {
    pub fn new(kind: Kind) -> Self {
        Self {
            kind,
            skill: Skill::Hard,
            strength: Strength::default(),
            plan: Plan::of(kind),
        }
    }
}

/// The players of the west and the east in turn.
pub struct Job {
    pub map: MapId,
    pub seed: u32,
    pub players: Vec<Player>,
    pub has_rounds: bool,
}

pub struct Outcome {
    pub job: Job,
    /// 0 for the west.
    pub winner: Option<usize>,
    pub ticks: u32,
    pub tallies: Vec<Tally>,
    /// Lead of the west in reclaimed metal and in levels, summed over the team, at `MINUTES`.
    pub leads: Vec<[f32; 2]>,
    /// Share of the match that each player was dead or at home.
    pub absent: Vec<f32>,
    /// Specialization of each player (1 to 3), and its choices.
    pub paths: Vec<(u8, [u8; 4])>,
}

impl Outcome {
    pub fn minutes(&self) -> f32 {
        self.ticks as f32 * DT / 60.0
    }

    pub fn has_won(&self, player: usize) -> bool {
        self.winner == Some(player % 2)
    }

    fn to_json(&self) -> Value {
        let players = self.job.players.iter().enumerate().map(|(i, player)| {
            let (tally, strength, plan) = (&self.tallies[i], player.strength, player.plan);
            json!({
                "commander": format!("{:?}", player.kind),
                "skill": format!("{:?}", player.skill),
                "won": self.has_won(i),
                "strength": {
                    "health": strength.health,
                    "attack": strength.attack,
                    "abilities": strength.abilities,
                    "reach": strength.reach,
                    "metal": strength.metal,
                    "dealt": strength.dealt,
                    "taken": strength.taken,
                },
                "plan": {
                    "distance": plan.distance,
                    "nerve": plan.nerve,
                    "caution": plan.caution,
                },
                "kills": tally.kills,
                "deaths": tally.deaths,
                "assists": tally.assists,
                "casts": tally.casts,
                "damage": tally.damage,
                "to_commanders": tally.to_commanders,
                "to_buildings": tally.to_buildings,
                "taken": tally.taken,
                "sleepers": tally.sleepers,
                "absent": self.absent[i],
                "specialization": self.paths[i].0,
                "choices": self.paths[i].1,
            })
        });
        json!({
            "map": format!("{:?}", self.job.map),
            "seed": self.job.seed,
            "winner": self.winner,
            "ticks": self.ticks,
            "leads": self.leads,
            "players": players.collect::<Vec<_>>(),
        })
    }
}

pub fn play(job: Job) -> Outcome {
    let seats = job.players.iter().enumerate().map(|(i, player)| Seat {
        team: i as u8 % 2,
        commander: player.kind,
        bot: Some(player.skill),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: job.map,
        fog: true,
        rules: Rules {
            has_rounds: job.has_rounds,
            ..Rules::default()
        },
        mission: None,
        seats: seats.collect(),
    });
    game.seed(job.seed);
    for (i, player) in job.players.iter().enumerate() {
        game.set_strength(i, player.strength);
        game.set_plan(i, player.plan);
    }
    let count = job.players.len();
    let per_minute = (60.0 / DT) as usize;
    let mut ticks = 0;
    let mut absent = vec![0; count];
    let mut leads = Vec::new();
    while game.winner().is_none() && ticks < LONGEST * per_minute {
        game.step();
        ticks += 1;
        // Twice per second is enough.
        if ticks % 15 == 0 {
            for (player, absent) in absent.iter_mut().enumerate() {
                let world = &game.world;
                let home = world.map().base(player % 2);
                let is_away = |id| world.position(id).distance(home) > 30.0;
                *absent += !world.commander(player).is_some_and(is_away) as usize * 15;
            }
        }
        if ticks % per_minute == 0 && MINUTES.contains(&(ticks / per_minute)) {
            let mut lead = [0.0; 2];
            for player in 0..count {
                let view = PlayerView::new(&game.world, player);
                let sign = 1.0 - 2.0 * (player % 2) as f32;
                lead[0] += sign * view.reclaimed;
                lead[1] += sign * view.progress.level as f32;
            }
            leads.push(lead);
        }
    }
    Outcome {
        winner: game.winner().map(usize::from),
        ticks: ticks as u32,
        tallies: (0..count).map(|p| *game.world.tally(p)).collect(),
        leads,
        paths: (0..count)
            .map(|p| PlayerView::new(&game.world, p))
            .map(|view| (view.specialization, view.choices))
            .collect(),
        absent: absent.iter().map(|&n| n as f32 / ticks as f32).collect(),
        job,
    }
}

/// Play all of them on all cores, and append them to `file` as lines of JSON.
pub fn play_all(jobs: Vec<Job>, file: Option<&Path>) -> Vec<Outcome> {
    let count = jobs.len();
    let jobs: Vec<Mutex<Option<Job>>> = jobs.into_iter().map(|j| Mutex::new(Some(j))).collect();
    let (next, done) = (AtomicUsize::new(0), AtomicUsize::new(0));
    let results = Mutex::new(Vec::with_capacity(count));
    let file = file.map(|path| {
        let file = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(path);
        Mutex::new(file.expect("the folder exists"))
    });
    // All cores, or as many as `RAYON_NUM_THREADS` says.
    let threads = rayon::current_num_threads();
    let start = Instant::now();
    std::thread::scope(|scope| {
        for _ in 0..threads.min(count) {
            scope.spawn(|| {
                // The simulation uses all cores for thousands of units. Here it must not
                // wait for others: one thread for each match is twice as fast.
                let pool = rayon::ThreadPoolBuilder::new().num_threads(1).build();
                pool.expect("one thread").install(|| {
                    while let Some(job) = jobs.get(next.fetch_add(1, Ordering::Relaxed)) {
                        let job = job.lock().unwrap().take().expect("taken once");
                        // A crash is a finding too, and the seed shows it again.
                        let name = format!("{:?} seed {} {:?}", job.map, job.seed, job.players);
                        let Ok(outcome) = catch_unwind(AssertUnwindSafe(|| play(job))) else {
                            eprintln!("CRASH: {name}");
                            continue;
                        };
                        if let Some(file) = &file {
                            writeln!(file.lock().unwrap(), "{}", outcome.to_json()).unwrap();
                        }
                        results.lock().unwrap().push(outcome);
                        let done = done.fetch_add(1, Ordering::Relaxed) + 1;
                        if done % 100 == 0 || done == count {
                            let minutes = start.elapsed().as_secs_f32() / 60.0;
                            eprintln!("{done} of {count} matches, {minutes:.1} minutes");
                        }
                    }
                });
            });
        }
    });
    results.into_inner().unwrap()
}
