//! Plays Lanes matches between bots and prints how they develop:
//! cargo run --release -p hb-sim --example lanes -- <players per team> <minutes> <idle players> <rounds>
//!
//! Idle players are in the eastern team and do nothing. With 1 for the rounds, a wave waits
//! until the fight of the last one is over.

use hb_sim::view::PlayerView;
use hb_sim::{DT, Kind, MapId, Match, Mode, Rules, Seat, Setup, Skill};
use std::time::Instant;

/// Units of each team that march along the lanes.
fn soldiers(game: &Match) -> [usize; 2] {
    let world = &game.world;
    [0, 1].map(|team| {
        let ids = world.ids().iter().filter(|&&id| world.team(id) == team);
        let kinds = ids.map(|&id| world.kind(id));
        kinds.filter(|k| k.is_mobile() && !k.is_commander()).count()
    })
}

fn main() {
    let mut arguments = std::env::args()
        .skip(1)
        .filter_map(|a| a.parse::<f32>().ok());
    let per_team = arguments.next().unwrap_or(1.0) as usize;
    let minutes = arguments.next().unwrap_or(15.0) as usize;
    let idle = arguments.next().unwrap_or(0.0) as usize;
    let has_rounds = arguments.next().unwrap_or(0.0) > 0.0;
    let seats = (0..per_team * 2).map(|i| Seat {
        team: (i % 2) as u8,
        commander: Kind::COMMANDERS[(i / 2 + i % 2) % Kind::COMMANDERS.len()],
        bot: (i % 2 == 0 || i / 2 >= idle).then_some(Skill::Hard),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: if per_team > 2 {
            MapId::TwoLanes
        } else {
            MapId::OneLane
        },
        fog: true,
        rules: Rules {
            has_rounds,
            ..Rules::default()
        },
        mission: None,
        seats: seats.collect(),
    });
    // When each wave set out, and how many units of each team were still there.
    let mut waves: Vec<(f32, [usize; 2], [usize; 2])> = Vec::new();
    for minute in 1..=minutes {
        let (start, mut slowest) = (Instant::now(), 0.0f64);
        let steps = (60.0 / DT) as usize;
        for _ in 0..steps {
            let is_wave = game.next_wave() == Some(0.0);
            let before = soldiers(&game);
            let step = Instant::now();
            game.step();
            slowest = slowest.max(step.elapsed().as_secs_f64());
            if is_wave {
                waves.push((game.world.tick() as f32 * DT, before, soldiers(&game)));
            }
        }
        let ms = start.elapsed().as_secs_f64() * 1000.0 / steps as f64;
        let world = &game.world;
        let count = |team: u8, test: &dyn Fn(Kind) -> bool| {
            let ids = world.ids().iter();
            ids.filter(|&&id| world.team(id) == team && test(world.kind(id)))
                .count()
        };
        let side = |team: u8| {
            let players = (0..per_team * 2).filter(|p| p % 2 == team as usize);
            let views: Vec<PlayerView> = players.map(|p| PlayerView::new(world, p)).collect();
            let levels: Vec<u8> = views.iter().map(|v| v.progress.level).collect();
            let metal: f32 = views.iter().map(|v| v.metal).sum();
            format!(
                "units {:3} wasps {:2} bastions {} levels {levels:?} metal {metal:4.0}",
                count(team, &|k| k.is_mobile() && !k.is_commander()),
                count(team, &|k| k == Kind::Wasp),
                count(team, &|k| k == Kind::Bastion),
            )
        };
        println!(
            "{minute:2} min  {}  |  {}  |  {ms:.2} ms, slowest {:.1}",
            side(0),
            side(1),
            slowest * 1000.0
        );
        if let Some(winner) = game.winner() {
            println!("team {winner} wins");
            break;
        }
    }
    println!("\nwave   at  seconds  still there  after it");
    let mut last = 0.0;
    for (k, (at, before, after)) in waves.iter().enumerate() {
        println!(
            "{:4}  {at:4.0}  {:4.0}  {before:3?}  {after:3?}",
            k + 1,
            at - last
        );
        last = *at;
    }
    println!("\ncommander  level  K/D/A      damage by Q, W, E, R, attack, drones, army");
    for player in 0..per_team * 2 {
        let tally = game.world.tally(player);
        let level = PlayerView::new(&game.world, player).progress.level;
        let score = format!("{}/{}/{}", tally.kills, tally.deaths, tally.assists);
        let kind = format!(
            "{:?}",
            Kind::COMMANDERS[(player / 2 + player % 2) % Kind::COMMANDERS.len()]
        );
        println!(
            "{kind:9}  {level:5}  {score:9}  {:.0?}  casts {:?}",
            tally.damage, tally.casts
        );
    }
}
