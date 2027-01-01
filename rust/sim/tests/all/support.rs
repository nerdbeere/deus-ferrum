//! Most commanders clear waves without its ultimate.

use hb_sim::glam::vec2;
use hb_sim::{Ability, Kind, Map, TICK_RATE, UnitId, World};

fn open_field() -> World {
    World::with_players(Map::new(160, 80, |_| false, |_| 0.0), &[0, 1, 0, 1])
}

fn run(w: &mut World, seconds: f32) {
    for _ in 0..(seconds * TICK_RATE as f32) as u32 {
        w.step();
    }
}

fn spawn(w: &mut World, kind: Kind, player: u8, x: f32, y: f32) -> UnitId {
    w.spawn(kind, player, vec2(x, y)).unwrap()
}

/// The abilities that clear waves. Barrow and Paragon do not have
/// one: they take enemies one by one.
const CLEAR: [(Kind, Ability); 5] = [
    (Kind::Kiln, Ability::SlagShot),
    (Kind::Shrike, Ability::Lance),
    (Kind::Tempest, Ability::BallLightning),
    (Kind::Toll, Ability::Knell),
    (Kind::Brood, Ability::Swarm),
];

#[test]
fn most_commanders_can_clear_a_wave_without_their_ultimate() {
    for (kind, ability) in CLEAR {
        assert!(ability.cooldown() < 15.0, "{kind:?}: often");
        let mut w = open_field();
        let c = spawn(&mut w, kind, 0, 40.0, 40.0);
        // A group of bots as in a wave, which nobody shoots at.
        let wave: Vec<UnitId> = (0..12)
            .map(|k| {
                let place = vec2(50.0 + (k / 4) as f32 * 1.6, 37.6 + (k % 4) as f32 * 1.6);
                w.spawn(Kind::Bot, 1, place).unwrap()
            })
            .collect();
        w.step();
        w.order_move(&wave, vec2(52.0, 40.0), false);
        w.cast(c, ability, vec2(52.0, 40.0));
        let tally = |w: &World| {
            let slot = Ability::of(kind)
                .iter()
                .position(|&a| a == ability)
                .unwrap();
            w.tally(0).damage[slot]
        };
        run(&mut w, 3.0);
        let bots = tally(&w) / Kind::Bot.stats().health;
        assert!(bots >= 2.5, "{kind:?} only did the damage of {bots} bots");
    }
}
