use hb_sim::glam::vec2;
use hb_sim::{Battle, Kind, Map, TICK_RATE, UnitId, World};

fn open_field() -> World {
    World::new(Map::new(160, 80, |_| false, |_| 0.0))
}

/// A wall across the whole map at x = 80.
fn walled() -> World {
    World::new(Map::new(160, 80, |p| (78.0..82.0).contains(&p.x), |_| 0.0))
}

fn run(w: &mut World, seconds: f32) {
    for _ in 0..(seconds * TICK_RATE as f32) as u32 {
        w.step();
    }
}

fn spawn(w: &mut World, kind: Kind, team: u8, x: f32, y: f32) -> UnitId {
    w.spawn(kind, team, vec2(x, y)).unwrap()
}

#[test]
fn shots_need_time_to_arrive() {
    let mut w = open_field();
    spawn(&mut w, Kind::AntiArmor, 0, 40.0, 40.0);
    let tank = spawn(&mut w, Kind::RadarTower, 1, 64.0, 40.0);
    while w.projectiles().is_empty() {
        w.step();
    }
    assert_eq!(w.health(tank), 1.0);
    // 24 m at 26 m/s.
    run(&mut w, 0.6);
    assert_eq!(w.health(tank), 1.0);
    run(&mut w, 0.6);
    assert!(w.health(tank) < 1.0);
}

#[test]
fn units_hold_fire_behind_a_taller_ally() {
    let mut w = open_field();
    let shooter = spawn(&mut w, Kind::Bot, 0, 40.0, 40.0);
    spawn(&mut w, Kind::RadarTower, 0, 43.0, 40.0);
    // Harmless, and within reach of the bot.
    spawn(&mut w, Kind::RadarTower, 1, 46.5, 40.0);
    for _ in 0..15 {
        w.step();
        assert!(w.projectiles().is_empty());
    }
    // It looks for a gap instead of standing there.
    run(&mut w, 6.0);
    assert!(w.position(shooter).distance(vec2(40.0, 40.0)) > 1.0);
}

#[test]
fn tanks_fire_over_bots() {
    let mut w = open_field();
    spawn(&mut w, Kind::Tank, 0, 40.0, 40.0);
    let bot = spawn(&mut w, Kind::Bot, 0, 43.0, 40.0);
    let target = spawn(&mut w, Kind::RadarTower, 1, 57.0, 40.0);
    run(&mut w, 3.0);
    assert_eq!(w.health(bot), 1.0);
    assert!(w.health(target) < 0.95);
}

#[test]
fn a_shot_hits_an_ally_who_walks_into_it() {
    let mut w = open_field();
    for i in 0..8 {
        spawn(&mut w, Kind::AntiArmor, 0, 40.0, 33.0 + 2.0 * i as f32);
    }
    for i in 0..12 {
        spawn(&mut w, Kind::RadarTower, 1, 65.0, 18.0 + 4.0 * i as f32);
    }
    // Tall enough to be hit by shots that would fly over a tank.
    let runners: Vec<UnitId> = (0..12)
        .map(|i| {
            let x = 55.0 - 6.0 * (i % 2) as f32;
            spawn(&mut w, Kind::Kiln, 0, x, 2.0 + 4.0 * i as f32)
        })
        .collect();
    w.order_move(&runners, vec2(55.0, 70.0), false);
    let mut was_hit = false;
    for _ in 0..TICK_RATE * 10 {
        w.step();
        was_hit |= runners.iter().any(|&id| w.health(id) < 1.0);
    }
    assert!(was_hit);
}

#[test]
fn walls_block_sight_and_fire() {
    let mut w = walled();
    let commander = spawn(&mut w, Kind::Kiln, 0, 73.0, 40.0);
    let enemy = spawn(&mut w, Kind::Tank, 1, 87.0, 40.0);
    run(&mut w, 3.0);
    assert!(!w.is_seen(0, enemy) && !w.is_seen(1, commander));
    // Radar is blocked by terrain as well.
    assert!(!w.is_on_radar(0, enemy));
    assert_eq!(w.health(enemy), 1.0);
}

#[test]
fn a_new_wall_hides_what_was_visible() {
    let mut w = open_field();
    spawn(&mut w, Kind::Bot, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::RadarTower, 1, 66.0, 40.0);
    w.set_combat(false);
    run(&mut w, 0.2);
    assert!(w.is_seen(0, enemy));
    w.set_building((50, 10).into(), (54, 70).into(), true);
    run(&mut w, 0.2);
    assert!(!w.is_seen(0, enemy));
}

#[test]
fn radar_shows_what_eyes_do_not() {
    let mut w = open_field();
    spawn(&mut w, Kind::RadarTower, 0, 20.0, 40.0);
    let far = spawn(&mut w, Kind::Bot, 1, 110.0, 40.0);
    run(&mut w, 0.2);
    assert!(!w.is_seen(0, far) && w.is_on_radar(0, far));
    let error = w.radar_position(far).distance(w.position(far));
    assert!(error > 0.0 && error <= 3.0, "{error}");
}

#[test]
fn artillery_fires_at_radar_contacts() {
    let mut w = open_field();
    spawn(&mut w, Kind::RadarTower, 0, 10.0, 40.0);
    spawn(&mut w, Kind::Artillery, 0, 20.0, 40.0);
    let far = spawn(&mut w, Kind::RadarTower, 1, 68.0, 40.0);
    run(&mut w, 0.3);
    assert!(!w.is_seen(0, far));
    run(&mut w, 40.0);
    assert!(!w.is_alive(far) || w.health(far) < 1.0);
}

#[test]
fn attack_move_stops_to_fight_and_plain_move_does_not() {
    for (attack, passes) in [(true, false), (false, true)] {
        let mut w = open_field();
        let tank = spawn(&mut w, Kind::Tank, 0, 30.0, 40.0);
        spawn(&mut w, Kind::RadarTower, 1, 60.0, 46.0);
        if attack {
            w.order_attack_move(&[tank], vec2(120.0, 20.0), false);
        } else {
            w.order_move(&[tank], vec2(120.0, 20.0), false);
        }
        run(&mut w, 7.0);
        assert_eq!(
            w.is_alive(tank) && w.position(tank).x > 62.0,
            passes,
            "attack: {attack}"
        );
    }
}

#[test]
fn hunters_follow_their_target() {
    let mut w = open_field();
    let commander = spawn(&mut w, Kind::Kiln, 0, 20.0, 40.0);
    let prey = spawn(&mut w, Kind::Colossus, 1, 50.0, 40.0);
    w.set_combat(false);
    run(&mut w, 0.2);
    w.order_attack(&[commander], prey);
    w.order_move(&[prey], vec2(110.0, 40.0), false);
    run(&mut w, 12.0);
    let distance = w.position(commander).distance(w.position(prey));
    assert!(distance < 24.0, "{distance}");
}

#[test]
fn dead_units_are_gone_and_ids_stay_valid() {
    let mut w = open_field();
    let bots: Vec<UnitId> = (0..10)
        .map(|i| spawn(&mut w, Kind::Bot, 1, 50.0, 30.0 + 2.0 * i as f32))
        .collect();
    let commander = spawn(&mut w, Kind::Kiln, 0, 45.0, 40.0);
    let bystander = spawn(&mut w, Kind::RadarTower, 0, 5.0, 5.0);
    run(&mut w, 20.0);
    assert!(bots.iter().all(|&id| !w.is_alive(id)));
    assert_eq!(w.len(), 2);
    assert_eq!(w.kind(commander), Kind::Kiln);
    assert_eq!(w.position(bystander), vec2(5.0, 5.0));
}

#[test]
fn a_dead_commander_returns_to_its_base() {
    let mut w = open_field();
    let first = spawn(&mut w, Kind::Kiln, 0, 80.0, 40.0);
    for i in 0..12 {
        spawn(&mut w, Kind::Colossus, 1, 90.0, 5.0 + 6.0 * i as f32);
    }
    while w.is_alive(first) {
        w.step();
    }
    assert_eq!(w.commander(0), None);
    let wait = w.respawn_seconds(0).unwrap();
    assert!((5.9..8.0).contains(&wait), "{wait}");
    run(&mut w, wait + 0.2);
    let second = w.commander(0).unwrap();
    assert!(second != first && w.position(second).distance(w.map().base(0)) < 2.0);
}

#[test]
fn the_endless_battle_keeps_going() {
    let mut w = World::new(Map::duel());
    let mut battle = Battle::new(600);
    let mut ever = 0;
    for _ in 0..TICK_RATE * 90 {
        battle.update(&mut w);
        w.step();
        ever = ever.max(w.ids().iter().copied().max().unwrap());
    }
    assert!(ever > 1500, "only {ever} units were ever built");
    for &id in w.ids() {
        let p = w.position(id);
        let size = w.map().size();
        assert!(p.is_finite() && p.min_element() > 0.0 && (size - p).min_element() > 0.0);
        assert!(w.map().clearance_at(p).0 > w.kind(id).stats().radius - 0.5);
    }
}
