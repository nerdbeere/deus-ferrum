//! How the end of a match goes, from the first lane without bastions until the Core falls:
//! cargo run --release -p hb-sim --example siege -- <matches> <players per team>

use hb_sim::{DT, Kind, MapId, Match, Mode, Seat, Setup, Skill};
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};

struct Siege {
    /// Minutes: a lane without bastions, a guard down, the Core open, the end.
    breach: Option<f32>,
    guard: Option<f32>,
    open: Option<f32>,
    end: f32,
    /// The Core fell to an attack instead of burning out.
    is_stormed: bool,
    /// The first team that lost a lane still won.
    is_comeback: bool,
}

fn play(k: usize, per_team: usize) -> Siege {
    // Matches with the same commanders are the same, so mix them differently each time.
    let mut kinds = Kind::COMMANDERS;
    let mut dice = k as u32 * 7919 + 17;
    for n in (1..kinds.len()).rev() {
        dice = dice.wrapping_mul(1_103_515_245).wrapping_add(12_345);
        kinds.swap(n, (dice >> 16) as usize % (n + 1));
    }
    let seats = (0..per_team * 2).map(|n| Seat {
        team: n as u8 % 2,
        commander: kinds[n % kinds.len()],
        bot: Some(Skill::Hard),
    });
    let map = if k.is_multiple_of(2) {
        MapId::OneLane
    } else {
        MapId::TwoLanes
    };
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.collect(),
    });
    game.step();
    // Bastions by team: guards of the Core, and the others by lane.
    let mut lanes: Vec<(usize, Vec<hb_sim::UnitId>)> = Vec::new();
    for team in 0..2 {
        let guards = map.layout().guards(team);
        for path in map.layout().lanes(team) {
            let near = |p: hb_sim::glam::Vec2| {
                path.windows(2).any(|ends| {
                    let along = ends[1] - ends[0];
                    let t = ((p - ends[0]).dot(along) / along.length_squared()).clamp(0.0, 1.0);
                    p.distance(ends[0] + along * t) < 16.0
                })
            };
            let ids = game.world.ids().iter().copied().filter(|&id| {
                let p = game.world.position(id);
                game.world.kind(id) == Kind::Bastion
                    && game.world.team(id) as usize == team
                    && guards.iter().all(|g| g.distance(p) > 3.0)
                    && near(p)
            });
            lanes.push((team, ids.collect()));
        }
    }
    let (mut breach, mut guard, mut open) = (None, None, None);
    let mut was_open = [false; 2];
    let minutes = |game: &Match| game.world.tick() as f32 * DT / 60.0;
    while game.winner().is_none() && minutes(&game) < 45.0 {
        was_open = [0, 1].map(|team| !game.world.is_core_guarded(team));
        game.step();
        if !game.world.tick().is_multiple_of(10) {
            continue;
        }
        let now = minutes(&game);
        for (team, ids) in &lanes {
            if ids.iter().all(|&id| !game.world.is_alive(id)) {
                breach.get_or_insert((now, *team));
            }
        }
        for team in 0..2 {
            let guards = map.layout().guards(team);
            let count = guards.iter().filter(|g| {
                game.world.ids().iter().any(|&id| {
                    game.world.kind(id) == Kind::Bastion
                        && game.world.position(id).distance(**g) < 3.0
                })
            });
            if count.count() < 2 {
                guard.get_or_insert(now);
            }
            if !game.world.is_core_guarded(team) {
                open.get_or_insert(now);
            }
        }
    }
    let loser = game.winner().map(|w| 1 - w as usize);
    Siege {
        breach: breach.map(|(at, _)| at),
        guard,
        open,
        end: minutes(&game),
        is_stormed: loser.is_some_and(|team| was_open[team]),
        is_comeback: breach.is_some_and(|(_, team)| loser.is_some_and(|l| l != team)),
    }
}

fn main() {
    let argument = |n: usize| std::env::args().nth(n).and_then(|a| a.parse().ok());
    let (count, per_team) = (argument(1).unwrap_or(40), argument(2).unwrap_or(2));
    let (next, results) = (AtomicUsize::new(0), Mutex::new(Vec::new()));
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                loop {
                    let k = next.fetch_add(1, Ordering::Relaxed);
                    if k >= count {
                        return;
                    }
                    let siege = play(k, per_team);
                    results.lock().unwrap().push(siege);
                }
            });
        }
    });
    let all = results.into_inner().unwrap();
    let print = |name: &str, mut times: Vec<f32>| {
        times.sort_by(f32::total_cmp);
        let part = |share: f32| times.get(((times.len() as f32 - 1.0) * share) as usize);
        let [half, most, last] = [0.5, 0.9, 1.0].map(|s| part(s).copied().unwrap_or(0.0));
        println!(
            "{name:26} {:3} times, half by {half:4.1} min, 9 of 10 by {most:4.1}, last {last:4.1}",
            times.len()
        );
    };
    print(
        "lane without bastions",
        all.iter().filter_map(|s| s.breach).collect(),
    );
    print(
        "guard of the Core down",
        all.iter().filter_map(|s| s.guard).collect(),
    );
    print("Core open", all.iter().filter_map(|s| s.open).collect());
    print("end", all.iter().map(|s| s.end).collect());
    let rest = all.iter().filter_map(|s| Some(s.end - s.breach?));
    print("from lost lane to the end", rest.collect());
    let mut ends: Vec<u32> = all.iter().map(|s| (s.end * 1800.0) as u32).collect();
    ends.sort();
    ends.dedup();
    println!("{} different ends", ends.len());
    println!(
        "stormed {}, comebacks {} of {}",
        all.iter().filter(|s| s.is_stormed).count(),
        all.iter().filter(|s| s.is_comeback).count(),
        all.len()
    );
}
