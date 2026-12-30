//! 5,000 units in an endless battle: `cargo run --release -p hb-sim --example battle`

use hb_sim::{Battle, Map, TICK_RATE, World};
use std::time::Instant;

fn main() {
    let start = Instant::now();
    let mut world = World::new(Map::duel());
    println!(
        "world ready in {:.0} ms",
        start.elapsed().as_secs_f64() * 1e3
    );
    let mut battle = Battle::new(2500);
    let mut times = Vec::new();
    for second in 1..=90 {
        for _ in 0..TICK_RATE {
            let start = Instant::now();
            battle.update(&mut world);
            world.step();
            times.push(start.elapsed().as_secs_f64() * 1e3);
        }
        if second % 15 == 0 {
            let mut recent = times[times.len() - 15 * TICK_RATE as usize..].to_vec();
            recent.sort_by(f64::total_cmp);
            println!(
                "{second:3} s: {} units, {} built so far, {} shots in the air, {} effects | tick median {:.1} ms, worst {:.1} ms",
                world.len(),
                world.ids().iter().max().unwrap(),
                world.projectiles().len(),
                world.effects().len(),
                recent[recent.len() / 2],
                recent.last().unwrap(),
            );
        }
    }
}
