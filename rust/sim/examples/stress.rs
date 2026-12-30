//! 5,000 units cross the duel map in opposite directions: `cargo run --release --example stress`

use hb_sim::glam::vec2;
use hb_sim::{Kind, Map, TICK_RATE, UnitId, World};
use std::time::Instant;

fn main() {
    let mut world = World::new(Map::duel());
    world.set_combat(false);
    let commander = world.spawn(Kind::Commander, 0, vec2(120.0, 128.0)).unwrap();
    for (name, target) in [
        ("20 m", vec2(120.0, 148.0)),
        ("across the map", vec2(330.0, 128.0)),
    ] {
        let start = Instant::now();
        world.order_move(&[commander], target, false);
        println!(
            "commander click {name}: {:.2} ms",
            start.elapsed().as_secs_f64() * 1e3
        );
    }
    let mut armies: [Vec<UnitId>; 2] = Default::default();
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
        armies[team].push(world.spawn(kind, team as u8, at).unwrap());
    }
    let start = Instant::now();
    world.order_move(&armies[0], vec2(330.0, 128.0), false);
    world.order_move(&armies[1], vec2(54.0, 128.0), false);
    println!(
        "orders for 2 x 2500 units: {:.2} ms",
        start.elapsed().as_secs_f64() * 1e3
    );

    let mut times = Vec::new();
    for second in 1..=90 {
        for _ in 0..TICK_RATE {
            let start = Instant::now();
            world.step();
            times.push(start.elapsed().as_secs_f64() * 1e3);
        }
        if second % 15 == 0 {
            let moving = (0..world.len() as UnitId)
                .filter(|&id| world.is_moving(id))
                .count();
            println!("{second:3} s: {moving} units still moving");
        }
    }
    times.sort_by(f64::total_cmp);
    let at = |q: f64| times[((times.len() - 1) as f64 * q) as usize];
    println!(
        "tick: median {:.2} ms, 99% {:.2} ms, worst {:.2} ms",
        at(0.5),
        at(0.99),
        at(1.0)
    );
}
