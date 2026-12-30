//! Bastions follow the rules of towers in League of Legends, and attack move goes for
//! the enemy closest to the cursor.

use hb_sim::glam::{Vec2, vec2};
use hb_sim::{Ability, DT, Kind, Lock, Map, UnitId, World};

const TOWER: Vec2 = vec2(100.0, 40.0);

fn world() -> (World, UnitId) {
    let mut w = World::new(Map::new(200, 80, |_| false, |_| 0.0));
    let tower = w.spawn(Kind::Bastion, 1, TOWER).unwrap();
    (w, tower)
}

fn run(w: &mut World, seconds: f32) {
    for _ in 0..(seconds / DT) as usize {
        w.step();
    }
}

fn lock(w: &World) -> Option<Lock> {
    w.locks().next()
}

#[test]
fn whoever_comes_alone_gets_shot_and_cannot_dodge() {
    let (mut w, _) = world();
    let kiln = w.spawn(Kind::Kiln, 0, TOWER - vec2(28.0, 0.0)).unwrap();
    for step in 0..20 {
        let side = if step % 2 == 0 { 12.0 } else { -12.0 };
        w.order_move(&[kiln], TOWER + vec2(-24.0, side), false);
        run(&mut w, 0.2);
    }
    assert_eq!(lock(&w).unwrap().victim, kiln);
    assert!(w.health(kiln) < 0.8, "{}", w.health(kiln));
    w.order_move(&[kiln], TOWER - vec2(60.0, 0.0), false);
    run(&mut w, 5.0);
    assert_eq!(lock(&w), None, "out of reach");
}

#[test]
fn the_wave_is_shot_before_the_commander() {
    let (mut w, _) = world();
    let kiln = w.spawn(Kind::Kiln, 0, TOWER - vec2(20.0, 0.0)).unwrap();
    let tank = w.spawn(Kind::Tank, 0, TOWER - vec2(27.0, 4.0)).unwrap();
    w.order_move(&[kiln], TOWER - vec2(20.0, 1.0), false);
    run(&mut w, 2.5);
    assert_eq!(w.health(kiln), 1.0);
    assert!(w.health(tank) < 1.0);
    // Once the wave is gone, the commander is next, and stays it when more arrive.
    while w.is_alive(tank) {
        w.step();
    }
    run(&mut w, 0.2);
    assert_eq!(lock(&w).unwrap().victim, kiln);
    w.spawn(Kind::Tank, 0, TOWER - vec2(15.0, 4.0));
    run(&mut w, 1.0);
    assert_eq!(lock(&w).unwrap().victim, kiln);
}

#[test]
fn hurting_a_commander_calls_its_bastion() {
    let (mut w, _) = world();
    let kiln = w.spawn(Kind::Kiln, 0, TOWER - vec2(22.0, 0.0)).unwrap();
    let friend = w.spawn(Kind::Barrow, 1, TOWER - vec2(8.0, 0.0)).unwrap();
    for k in 0..4 {
        w.spawn(Kind::Tank, 0, TOWER - vec2(26.0, 6.0 + 3.0 * k as f32));
    }
    w.order_move(&[friend], TOWER - vec2(8.0, 0.5), false);
    w.order_move(&[kiln], TOWER - vec2(22.0, 0.5), false);
    run(&mut w, 0.5);
    assert_eq!(lock(&w), None);
    w.order_attack(&[kiln], friend);
    run(&mut w, 1.2);
    assert_eq!(lock(&w).map(|lock| lock.victim), Some(kiln));
}

#[test]
fn abilities_call_the_bastion_as_well() {
    let (mut w, _) = world();
    let kiln = w.spawn(Kind::Kiln, 0, TOWER - vec2(24.0, 0.0)).unwrap();
    let friend = w.spawn(Kind::Shrike, 1, TOWER - vec2(6.0, 0.0)).unwrap();
    for k in 0..3 {
        w.spawn(Kind::Colossus, 0, TOWER - vec2(28.0, 8.0 + 6.0 * k as f32));
    }
    w.order_move(&[friend], TOWER - vec2(6.0, 0.5), false);
    w.cast(kiln, Ability::SlagShot, TOWER - vec2(6.0, 0.0));
    w.order_move(&[kiln], TOWER - vec2(24.0, 0.5), false);
    run(&mut w, 1.5);
    assert_eq!(lock(&w).map(|lock| lock.victim), Some(kiln));
}

#[test]
fn every_shot_at_a_commander_is_stronger_until_it_cools_down() {
    let (mut w, _) = world();
    let kiln = w.spawn(Kind::Kiln, 0, TOWER - vec2(28.0, 0.0)).unwrap();
    let mut hits = Vec::new();
    let mut health = 1.0;
    while hits.len() < 5 {
        w.order_move(&[kiln], TOWER - vec2(28.0, 0.0), false);
        w.step();
        if w.health(kiln) < health - 0.01 {
            hits.push(health - w.health(kiln));
        }
        health = w.health(kiln);
    }
    for (hit, factor) in hits.iter().zip([1.0, 1.5, 2.0, 2.5, 2.5]) {
        assert!((hit / hits[0] - factor).abs() < 0.03, "{hits:?}");
    }
    assert_eq!(lock(&w).unwrap().warmth, 3);
    w.order_move(&[kiln], TOWER - vec2(50.0, 0.0), false);
    run(&mut w, 9.0);
    w.order_move(&[kiln], TOWER - vec2(29.0, 0.0), false);
    while lock(&w).is_none() {
        w.step();
    }
    assert!(lock(&w).unwrap().warmth <= 1, "cooled down");
}

#[test]
fn a_dive_without_a_wave_is_deadly() {
    for kind in [Kind::Kiln, Kind::Barrow, Kind::Shrike] {
        let (mut w, _) = world();
        let diver = w.spawn(kind, 0, TOWER - vec2(15.0, 0.0)).unwrap();
        w.order_move(&[diver], TOWER - vec2(15.0, 1.0), false);
        run(&mut w, 4.0);
        assert!(w.is_alive(diver), "{kind:?} has time to turn around");
        run(&mut w, 7.0);
        assert!(!w.is_alive(diver), "{kind:?} should be dead");
    }
}

#[test]
fn attack_move_takes_the_enemy_closest_to_the_cursor() {
    let mut w = World::new(Map::new(200, 80, |_| false, |_| 0.0));
    let kiln = w.spawn(Kind::Kiln, 0, vec2(60.0, 40.0)).unwrap();
    let near = w.spawn(Kind::RadarTower, 1, vec2(66.0, 40.0)).unwrap();
    let aimed = w.spawn(Kind::RadarTower, 1, vec2(74.0, 50.0)).unwrap();
    let far = w.spawn(Kind::RadarTower, 1, vec2(110.0, 58.0)).unwrap();
    // Walking, or it would attack someone right away.
    w.order_move(&[kiln], vec2(60.0, 41.0), false);
    run(&mut w, 0.1);
    let cursor = vec2(80.0, 55.0);
    w.order_attack_at(&[kiln], cursor, false);
    run(&mut w, 1.5);
    assert!(w.health(aimed) < 1.0);
    assert_eq!((w.health(near), w.health(far)), (1.0, 1.0));
    // Afterwards it goes on to where the cursor was, and fights on the way.
    run(&mut w, 12.0);
    assert!(!w.is_alive(aimed) && !w.is_alive(near));
    assert!(w.position(kiln).distance(cursor) < 3.0);
    assert_eq!(w.health(far), 1.0);
}

#[test]
fn attack_move_without_anyone_in_reach_just_goes() {
    let mut w = World::new(Map::new(200, 80, |_| false, |_| 0.0));
    let kiln = w.spawn(Kind::Kiln, 0, vec2(30.0, 40.0)).unwrap();
    let pad = w.spawn(Kind::RadarTower, 1, vec2(80.0, 40.0)).unwrap();
    run(&mut w, 0.1);
    w.order_attack_at(&[kiln], vec2(80.0, 42.0), false);
    run(&mut w, 1.0);
    assert!(w.position(kiln).x > 34.0);
    assert_eq!(w.health(pad), 1.0);
    run(&mut w, 9.0);
    assert!(!w.is_alive(pad) || w.health(pad) < 1.0);
}
