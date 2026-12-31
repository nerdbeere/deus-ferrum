//! How long the server needs for each tick, and for what:
//! `cargo run --release -p hb-net --example bench [scenario] [rounds]`
//!
//! Each scenario runs `rounds` times. For each tick only the fastest round counts, because
//! other programs can only make a tick slower. The checksum is the state of all units and
//! shots over the whole run: a change that only makes the game faster does not change it.

use hb_net::Packer;
use hb_sim::glam::vec2;
use hb_sim::view::{Observer, PlayerView};
use hb_sim::{Battle, Kind, Map, MapId, Match, Mode, Phase, Seat, Setup, Skill, TICK_RATE, World};
use std::time::Instant;

const PHASES: usize = Phase::ALL.len();
/// After the phases: orders of waves and bots, then the updates for both teams.
const ORDERS: usize = PHASES;
const SEND: usize = PHASES + 1;
const COLUMNS: usize = PHASES + 2;

type Tick = [f32; COLUMNS];
type Scenario = (&'static str, fn() -> Run);

struct Run {
    ticks: Vec<Tick>,
    checksum: u64,
    units: usize,
}

impl Run {
    fn new() -> Self {
        Self {
            ticks: Vec::new(),
            checksum: 0,
            units: 0,
        }
    }

    /// `total` is the whole step in milliseconds.
    fn add(&mut self, world: &World, total: f32, send: f32) {
        let mut tick = [0.0; COLUMNS];
        tick[..PHASES].copy_from_slice(world.phase_ms());
        tick[ORDERS] = (total - tick[..PHASES].iter().sum::<f32>()).max(0.0);
        tick[SEND] = send;
        self.ticks.push(tick);
        self.checksum = self.checksum.rotate_left(5) ^ world.checksum();
        self.units = self.units.max(world.len());
    }
}

fn ms(since: Instant) -> f32 {
    since.elapsed().as_secs_f32() * 1e3
}

/// 5,000 units that fight all the time.
fn battle() -> Run {
    let mut world = World::new(Map::duel());
    let mut battle = Battle::new(2500);
    let mut run = Run::new();
    for _ in 0..90 * TICK_RATE {
        let start = Instant::now();
        battle.update(&mut world);
        world.step();
        run.add(&world, ms(start), 0.0);
    }
    run
}

/// 5,000 units that walk through each other and never fight.
fn march() -> Run {
    let mut world = World::new(Map::duel());
    world.set_combat(false);
    let mut armies = [Vec::new(), Vec::new()];
    for i in 0..5000 {
        let team = i % 2;
        let kind = match i / 2 % 20 {
            0..14 => Kind::Bot,
            14..17 => Kind::AntiArmor,
            17..19 => Kind::Tank,
            _ => Kind::Artillery,
        };
        let k = i / 2;
        let offset = vec2((k % 40) as f32, (k / 40) as f32) * 1.5;
        let at = if team == 0 {
            vec2(20.0, 80.0) + offset
        } else {
            vec2(364.0, 176.0) - offset
        };
        armies[team].extend(world.spawn(kind, team as u8, at));
    }
    let mut run = Run::new();
    for tick in 0..60 * TICK_RATE {
        let start = Instant::now();
        if tick == 0 {
            world.order_move(&armies[0], vec2(330.0, 128.0), false);
            world.order_move(&armies[1], vec2(54.0, 128.0), false);
        }
        world.step();
        run.add(&world, ms(start), 0.0);
    }
    run
}

/// A match between bots, with everything the server sends to both teams.
fn game(mode: Mode, map: MapId, per_team: usize, minutes: u32) -> Run {
    let seats = (0..per_team * 2).map(|i| Seat {
        team: (i % 2) as u8,
        commander: Kind::COMMANDERS[i / 2 % Kind::COMMANDERS.len()],
        bot: Some(Skill::Hard),
    });
    let mut game = Match::new(Setup {
        mode,
        map,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.collect(),
    });
    let mut streams = [0, 1].map(|team| {
        let packer = Packer::new().expect("zstd is available");
        (Observer::new(team), packer)
    });
    let mut run = Run::new();
    for _ in 0..minutes * 60 * TICK_RATE {
        if game.is_over() {
            break;
        }
        let start = Instant::now();
        game.step();
        let total = ms(start);
        let start = Instant::now();
        for (observer, packer) in &mut streams {
            let update = observer.observe(&game, 0.0);
            let bytes = packer.pack(update).expect("an update can be packed");
            std::hint::black_box(bytes);
        }
        for player in 0..per_team * 2 {
            std::hint::black_box(PlayerView::new(&game.world, player));
        }
        run.add(&game.world, total, ms(start));
    }
    run
}

fn percentile(sorted: &[f32], share: f32) -> f32 {
    sorted[((sorted.len() - 1) as f32 * share) as usize]
}

fn report(name: &str, rounds: usize, run: impl Fn() -> Run) {
    let mut best = run();
    for _ in 1..rounds {
        let next = run();
        assert_eq!(best.checksum, next.checksum, "{name} is not reproducible");
        for (best, next) in best.ticks.iter_mut().zip(next.ticks) {
            if next.iter().sum::<f32>() < best.iter().sum::<f32>() {
                *best = next;
            }
        }
    }
    let mut totals: Vec<f32> = best.ticks.iter().map(|tick| tick.iter().sum()).collect();
    let mean = totals.iter().sum::<f32>() / totals.len() as f32;
    totals.sort_by(f32::total_cmp);
    println!(
        "{name}: {} ticks, up to {} units, checksum {:016x}",
        totals.len(),
        best.units,
        best.checksum
    );
    println!(
        "  tick     mean {mean:6.2}  median {:6.2}  99% {:6.2}  worst {:6.2} ms",
        percentile(&totals, 0.5),
        percentile(&totals, 0.99),
        percentile(&totals, 1.0)
    );
    let names = Phase::ALL.iter().map(|phase| format!("{phase:?}"));
    let names = names.chain(["Orders".into(), "Send".into()]);
    for (column, name) in names.enumerate() {
        let mut times: Vec<f32> = best.ticks.iter().map(|tick| tick[column]).collect();
        let mean = times.iter().sum::<f32>() / times.len() as f32;
        times.sort_by(f32::total_cmp);
        println!(
            "  {name:8} mean {mean:6.2}  median {:6.2}  99% {:6.2}  worst {:6.2}",
            percentile(&times, 0.5),
            percentile(&times, 0.99),
            percentile(&times, 1.0)
        );
    }
}

fn main() {
    let mut words = std::env::args().skip(1);
    let wanted = words.next().unwrap_or_else(|| "all".into());
    let rounds = words.next().map_or(3, |n| n.parse().expect("a number"));
    let scenarios: [Scenario; 4] = [
        ("battle", battle),
        ("march", march),
        ("lanes", || game(Mode::Lanes, MapId::TwoLanes, 5, 6)),
        ("rts", || game(Mode::Rts, MapId::TwoLanes, 5, 6)),
    ];
    for (name, run) in scenarios {
        if wanted == "all" || wanted == name {
            report(name, rounds, run);
        }
    }
}
