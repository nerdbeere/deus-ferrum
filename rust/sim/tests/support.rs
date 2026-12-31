//! Every commander strengthens its lane and teammates, and clears waves without its ultimate.

use hb_sim::glam::{Vec2, vec2};
use hb_sim::{Ability, Kind, Map, Status, TICK_RATE, UnitId, World};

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

/// The abilities that help allies, and what they give.
const HELP: [(Kind, Ability, Status); 7] = [
    (Kind::Kiln, Ability::Stoke, Status::Stoked),
    (Kind::Barrow, Ability::Devour, Status::Plated),
    (Kind::Shrike, Ability::Cloak, Status::Stoked),
    (Kind::Paragon, Ability::ShieldWall, Status::Walled),
    (Kind::Tempest, Ability::StaticField, Status::Stoked),
    (Kind::Toll, Ability::Peal, Status::Plated),
    (Kind::Brood, Ability::Clutch, Status::Nursed),
];

#[test]
fn every_commander_helps_its_lane_and_teammates_but_not_enemies() {
    for (kind, ability, status) in HELP {
        let mut w = open_field();
        let c = spawn(&mut w, kind, 0, 40.0, 40.0);
        let unit = spawn(&mut w, Kind::Tank, 0, 46.0, 40.0);
        let teammate = spawn(&mut w, Kind::Kiln, 2, 40.0, 47.0);
        let far = spawn(&mut w, Kind::Tank, 0, 90.0, 40.0);
        let enemy = spawn(&mut w, Kind::Tank, 1, 40.0, 32.0);
        w.set_combat(false);
        w.step();
        w.cast(c, ability, Vec2::ZERO);
        assert!(w.has_status(unit, status), "{kind:?}: its units");
        assert!(w.has_status(teammate, status), "{kind:?}: its teammates");
        assert!(!w.has_status(far, status), "{kind:?}: too far");
        assert!(!w.has_status(enemy, status), "{kind:?}: not enemies");
        run(&mut w, 9.0);
        assert!(!w.has_status(unit, status), "{kind:?}: for a while");
    }
}

#[test]
fn plates_take_a_part_of_the_damage_and_care_repairs() {
    let left = |plated: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
        let unit = spawn(&mut w, Kind::Colossus, 0, 46.0, 40.0);
        spawn(&mut w, Kind::Tank, 1, 62.0, 40.0);
        w.step();
        if plated {
            w.cast(c, Ability::Peal, Vec2::ZERO);
        }
        run(&mut w, 3.0);
        w.health(unit)
    };
    let (bare, plated) = (1.0 - left(false), 1.0 - left(true));
    assert!(bare > 0.0 && plated < bare * 0.85, "{bare} {plated}");

    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 40.0, 40.0);
    let unit = spawn(&mut w, Kind::Colossus, 0, 46.0, 40.0);
    let foes: Vec<UnitId> = (0..6)
        .map(|k| spawn(&mut w, Kind::Tank, 1, 60.0, 34.0 + 2.0 * k as f32))
        .collect();
    run(&mut w, 3.0);
    w.order_move(&foes, vec2(155.0, 40.0), false);
    run(&mut w, 9.0);
    let before = w.health(unit);
    assert!(before < 1.0);
    w.cast(c, Ability::Clutch, Vec2::ZERO);
    run(&mut w, 4.0);
    assert!(
        w.health(unit) > before + 0.05,
        "{before} {}",
        w.health(unit)
    );
}

/// The abilities that clear waves.
const CLEAR: [(Kind, Ability); 7] = [
    (Kind::Kiln, Ability::SlagShot),
    (Kind::Barrow, Ability::Stampede),
    (Kind::Shrike, Ability::Lance),
    (Kind::Paragon, Ability::Decree),
    (Kind::Tempest, Ability::BallLightning),
    (Kind::Toll, Ability::Knell),
    (Kind::Brood, Ability::Swarm),
];

#[test]
fn every_commander_can_clear_a_wave_without_its_ultimate() {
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
        if ability == Ability::Stampede {
            w.order_move(&[c], vec2(60.0, 40.0), false);
        }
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
