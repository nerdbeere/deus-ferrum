use hb_sim::glam::{Vec2, vec2};
use hb_sim::{Ability, DT, Kind, Map, Spot, Status, TICK_RATE, Terrain, UnitId, World, along_line};

fn open_field() -> World {
    World::new(Map::new(160, 80, |_| false, |_| 0.0))
}

fn run(w: &mut World, seconds: f32) {
    for _ in 0..(seconds * TICK_RATE as f32).round() as u32 {
        w.step();
    }
}

fn spawn(w: &mut World, kind: Kind, team: u8, x: f32, y: f32) -> UnitId {
    w.spawn(kind, team, vec2(x, y)).unwrap()
}

fn commander(w: &mut World, x: f32, y: f32) -> UnitId {
    spawn(w, Kind::Kiln, 0, x, y)
}

// ------------------------------------------------------------------- movement

#[test]
fn turning_around_takes_one_tick() {
    let mut w = open_field();
    let c = commander(&mut w, 60.0, 40.0);
    w.order_move(&[c], vec2(100.0, 40.0), false);
    run(&mut w, 0.5);
    let step = Kind::Kiln.stats().speed * DT;
    let before = w.position(c);
    w.order_move(&[c], vec2(20.0, 40.0), false);
    w.step();
    assert!(
        (before.x - w.position(c).x - step).abs() < 0.01,
        "full speed at once"
    );
    assert!(w.heading(c).cos() < -0.99, "facing the new way at once");
}

#[test]
fn walks_a_straight_line_through_allies() {
    let mut w = open_field();
    let c = commander(&mut w, 30.0, 40.0);
    for i in 0..60 {
        spawn(
            &mut w,
            Kind::Bot,
            0,
            50.0 + (i % 10) as f32,
            37.0 + (i / 10) as f32,
        );
    }
    w.order_move(&[c], vec2(90.0, 40.0), false);
    let mut drift = 0.0f32;
    while w.is_moving(c) {
        w.step();
        drift = drift.max((w.position(c).y - 40.0).abs());
    }
    assert!(drift < 0.3, "{drift} m off the line");
}

// --------------------------------------------------------------- auto-attacks

#[test]
fn attacks_when_standing_but_not_while_walking() {
    let mut w = open_field();
    let c = commander(&mut w, 40.0, 40.0);
    let tower = spawn(&mut w, Kind::RadarTower, 1, 52.0, 40.0);
    w.order_move(&[c], vec2(40.0, 60.0), false);
    for _ in 0..TICK_RATE {
        w.step();
        assert!(w.projectiles().is_empty());
    }
    w.order_attack(&[c], tower);
    run(&mut w, 1.0);
    assert!(w.health(tower) < 1.0);
}

#[test]
fn attacks_follow_a_fleeing_target() {
    let mut w = open_field();
    commander(&mut w, 40.0, 40.0);
    let bot = spawn(&mut w, Kind::Bot, 1, 55.0, 40.0);
    w.order_move(&[bot], vec2(55.0, 75.0), false);
    while w.projectiles().is_empty() {
        w.step();
    }
    run(&mut w, 0.6);
    assert!(!w.is_alive(bot) || w.health(bot) < 1.0);
}

// ----------------------------------------------------------------------- kit

#[test]
fn slag_shot_pierces_light_units_and_bursts_on_heavy_ones() {
    let mut w = open_field();
    let c = commander(&mut w, 30.0, 40.0);
    let bots: Vec<UnitId> = (0..4)
        .map(|i| spawn(&mut w, Kind::Bot, 1, 42.0 + 2.0 * i as f32, 40.0))
        .collect();
    let ally = spawn(&mut w, Kind::Bot, 0, 38.0, 40.0);
    let tank = spawn(&mut w, Kind::Tank, 1, 52.0, 40.0);
    let behind = spawn(&mut w, Kind::RadarTower, 1, 59.5, 40.0);
    w.step();
    w.cast(c, Ability::SlagShot, vec2(60.0, 40.0));
    run(&mut w, 0.6);
    // All the way through: nobody took the shot for those behind.
    let is_hit = |&id: &UnitId| !w.is_alive(id) || w.health(id) < 0.2;
    assert!(bots.iter().all(is_hit));
    assert!(w.is_alive(ally));
    assert!(w.health(tank) < 1.0);
    assert_eq!(w.health(behind), 1.0);
}

#[test]
fn the_furnace_breath_burns_whoever_is_ahead() {
    let mut w = open_field();
    let c = commander(&mut w, 40.0, 40.0);
    let ahead = spawn(&mut w, Kind::Factory, 1, 48.0, 40.0);
    run(&mut w, 0.2);
    w.order_attack(&[c], ahead);
    let behind = spawn(&mut w, Kind::RadarTower, 1, 32.0, 40.0);
    w.cast(c, Ability::Breath, Vec2::ZERO);
    assert!(w.shield(0) > 1000.0);
    run(&mut w, 1.0);
    assert!(w.tally(0).damage[1] > 250.0);
    assert!(w.has_status(ahead, Status::Slowed) && w.health(behind) == 1.0);
    run(&mut w, 2.5);
    assert_eq!(w.shield(0), 0.0);
    let burnt = w.tally(0).damage[1];
    run(&mut w, 1.0);
    assert_eq!(w.tally(0).damage[1], burnt);
}

#[test]
fn the_hammer_stuns_and_heat_makes_it_larger() {
    // For how many ticks an enemy close by is stunned, and one further away.
    let stunned = |is_hot: bool| {
        let mut w = open_field();
        let c = commander(&mut w, 40.0, 40.0);
        if is_hot {
            let target = spawn(&mut w, Kind::Core, 1, 53.0, 40.0);
            w.order_attack(&[c], target);
            while !w.is_melting_down(0) {
                w.step();
            }
        }
        let p = w.position(c);
        let prey = [6.0, 14.0].map(|y| spawn(&mut w, Kind::Kiln, 1, p.x, p.y + y));
        w.cast(c, Ability::Hammer, p + vec2(0.0, 6.0));
        let mut ticks = [0; 2];
        for _ in 0..3 * TICK_RATE {
            w.step();
            for (ticks, &id) in ticks.iter_mut().zip(&prey) {
                *ticks += w.has_status(id, Status::Stunned) as u32;
            }
        }
        assert!(w.tally(0).damage[2] > 200.0);
        ticks
    };
    let ([cold, far], [hot, hot_far]) = (stunned(false), stunned(true));
    assert!((20..=25).contains(&cold) && hot > cold + 10, "{cold} {hot}");
    assert!(far == 0 && hot_far > 0, "{far} {hot_far}");
}

#[test]
fn an_eruption_throws_everyone_up() {
    let mut w = open_field();
    let c = commander(&mut w, 30.0, 40.0);
    let enemy = spawn(&mut w, Kind::Toll, 1, 62.0, 40.0);
    w.cast(c, Ability::Eruption, vec2(62.0, 40.0));
    run(&mut w, 1.4);
    assert!(w.has_status(enemy, Status::Stunned) && w.leap_height(1) > 1.0);
    run(&mut w, 1.0);
    assert!(!w.has_status(enemy, Status::Stunned) && w.leap_height(1) == 0.0);
}

#[test]
fn eruption_can_be_escaped_during_its_warning() {
    let mut w = open_field();
    let c = commander(&mut w, 30.0, 40.0);
    w.set_combat(true);
    let slow = spawn(&mut w, Kind::RadarTower, 1, 62.0, 40.0);
    let quick = spawn(&mut w, Kind::Bot, 1, 62.0, 47.0);
    w.step();
    w.cast(c, Ability::Eruption, vec2(62.0, 40.0));
    w.order_move(&[quick], vec2(62.0, 75.0), false);
    run(&mut w, 0.7);
    assert_eq!(w.health(slow), 1.0);
    run(&mut w, 0.4);
    assert!(!w.is_alive(slow));
    assert_eq!(w.health(quick), 1.0);
}

#[test]
fn heat_builds_up_to_a_meltdown_and_cools_down_again() {
    let mut w = open_field();
    let c = commander(&mut w, 40.0, 40.0);
    // Tough enough to be hit for a while, and too slow to matter.
    let target = spawn(&mut w, Kind::Colossus, 1, 58.0, 40.0);
    let mut waited = 0.0;
    while !w.is_melting_down(0) {
        w.step();
        waited += DT;
        assert!(waited < 20.0, "heat is only {}", w.heat(0));
        assert!(w.is_alive(c));
    }
    assert!(waited > 5.0);
    let _ = target;
    run(&mut w, 6.5);
    assert!(!w.is_melting_down(0) && w.heat(0) < 50.0);
}

#[test]
fn abilities_need_time() {
    let mut w = open_field();
    let c = commander(&mut w, 40.0, 40.0);
    w.cast(c, Ability::SlagShot, vec2(60.0, 40.0));
    w.cast(c, Ability::SlagShot, vec2(60.0, 40.0));
    assert_eq!(w.ability_shots().count(), 1);
    run(&mut w, Ability::SlagShot.cooldown() + 0.1);
    assert_eq!(w.cooldowns(0)[0], 0.0);
}

// ------------------------------------------------------------------ building

#[test]
fn the_commander_walks_over_builds_and_pays() {
    let mut w = open_field();
    let c = commander(&mut w, 20.0, 40.0);
    let metal = w.metal(0);
    w.build(0, Kind::Turret, vec2(70.0, 40.0));
    w.step();
    assert_eq!(w.len(), 1);
    run(&mut w, 6.0);
    assert_eq!(w.len(), 2);
    assert!(w.metal(0) < metal);
    assert!(w.position(c).x < 60.0, "stops once in reach");
    let turret = *w.ids().iter().find(|&&id| id != c).unwrap();
    assert!(w.build_progress(turret) < 1.0);
    let enemy = spawn(&mut w, Kind::RadarTower, 1, 90.0, 40.0);
    run(&mut w, 1.0);
    assert_eq!(w.health(enemy), 1.0, "does not fire before it is finished");
    run(&mut w, 9.0);
    assert_eq!(w.build_progress(turret), 1.0);
    assert!(!w.is_alive(enemy) || w.health(enemy) < 1.0);
}

#[test]
fn building_needs_free_ground_and_metal() {
    let mut w = World::new(Map::new(160, 80, |p| p.x > 100.0, |_| 0.0));
    commander(&mut w, 90.0, 40.0);
    assert!(!w.can_build(0, Kind::Turret, vec2(101.0, 40.0)));
    assert!(!w.can_build(0, Kind::Tank, vec2(80.0, 40.0)));
    for i in 0..10 {
        w.build(0, Kind::RepairPad, vec2(80.0, 20.0 + 5.0 * i as f32));
        w.step();
    }
    assert!(w.len() < 6, "ran out of metal");
    assert!(w.metal(0) >= 0.0);
}

#[test]
fn repair_pads_heal_allies_nearby() {
    let mut w = open_field();
    commander(&mut w, 40.0, 40.0);
    w.build(0, Kind::RepairPad, vec2(46.0, 40.0));
    let tank = spawn(&mut w, Kind::Tank, 0, 50.0, 40.0);
    let enemy = spawn(&mut w, Kind::Bot, 1, 60.0, 40.0);
    while w.health(tank) == 1.0 {
        w.step();
    }
    while w.is_alive(enemy) {
        w.step();
    }
    let hurt = w.health(tank);
    run(&mut w, 20.0);
    assert!(hurt < 1.0 && w.health(tank) == 1.0);
}

// -------------------------------------------------------------- unit commands

#[test]
fn area_attacks_ignore_everything_outside() {
    let mut w = open_field();
    let tank = spawn(&mut w, Kind::Tank, 0, 40.0, 40.0);
    let outside = spawn(&mut w, Kind::RadarTower, 1, 50.0, 52.0);
    let inside = spawn(&mut w, Kind::RadarTower, 1, 85.0, 40.0);
    w.order_attack_area(&[tank], vec2(85.0, 40.0), 8.0);
    run(&mut w, 14.0);
    assert!(!w.is_alive(inside) || w.health(inside) < 1.0);
    assert_eq!(w.health(outside), 1.0);
}

#[test]
fn artillery_shells_an_area_without_seeing_anything() {
    let mut w = open_field();
    let gun = spawn(&mut w, Kind::Artillery, 0, 20.0, 40.0);
    w.order_attack_area(&[gun], vec2(80.0, 40.0), 8.0);
    let mut landed = Vec::new();
    for _ in 0..TICK_RATE * 40 {
        let before: Vec<_> = w.projectiles().to_vec();
        w.step();
        if w.projectiles().len() < before.len() {
            landed.push(before[0].position);
        }
    }
    assert!(landed.len() >= 4);
    for p in landed {
        assert!(vec2(p.x, p.z).distance(vec2(80.0, 40.0)) < 11.0, "{p}");
    }
}

#[test]
fn units_spread_along_a_drawn_line() {
    let mut w = open_field();
    let ids: Vec<UnitId> = (0..12)
        .map(|i| {
            spawn(
                &mut w,
                Kind::Bot,
                0,
                20.0 + (i % 4) as f32,
                38.0 + (i / 4) as f32,
            )
        })
        .collect();
    w.order_line(&ids, &[vec2(80.0, 20.0), vec2(80.0, 60.0)], false, false);
    run(&mut w, 14.0);
    let mut ys: Vec<f32> = ids.iter().map(|&id| w.position(id).y).collect();
    ys.sort_by(f32::total_cmp);
    assert!(ids.iter().all(|&id| (w.position(id).x - 80.0).abs() < 0.5));
    for pair in ys.windows(2) {
        assert!((pair[1] - pair[0] - 40.0 / 11.0).abs() < 0.8, "{ys:?}");
    }
    assert!(
        ids.iter().all(|&id| w.heading(id).cos() > 0.9),
        "facing away from the start"
    );
}

#[test]
fn short_lines_get_several_rows_with_tanks_in_front() {
    let map = Map::new(160, 80, |_| false, |_| 0.0);
    let units: Vec<(Kind, Vec2)> = (0..20)
        .map(|i| {
            let kind = if i < 5 { Kind::Artillery } else { Kind::Tank };
            (kind, vec2(10.0, 20.0 + i as f32))
        })
        .collect();
    let spots = along_line(&map, &[vec2(50.0, 20.0), vec2(50.0, 40.0)], &units);
    assert!(spots.iter().all(|s| s.facing.x > 0.99));
    let front = spots[5..]
        .iter()
        .map(|s| s.place.x)
        .fold(f32::MIN, f32::max);
    assert!(spots[..5].iter().all(|s| s.place.x < front - 1.5));
    assert_apart(&units, &spots);
}

fn assert_apart(units: &[(Kind, Vec2)], spots: &[Spot]) {
    for (i, a) in spots.iter().enumerate() {
        for (k, b) in spots.iter().enumerate().skip(i + 1) {
            let reach = units[i].0.stats().radius + units[k].0.stats().radius;
            let distance = a.place.distance(b.place);
            assert!(
                distance > reach * 0.97,
                "{i} and {k}: {distance} of {reach}"
            );
        }
    }
}

#[test]
fn large_units_get_more_room_on_a_line() {
    let map = Map::new(160, 80, |_| false, |_| 0.0);
    let mut units = vec![(Kind::Colossus, vec2(10.0, 40.0))];
    units.extend((0..20).map(|i| (Kind::Bot, vec2(10.0, 25.0 + 1.5 * i as f32))));
    let spots = along_line(&map, &[vec2(60.0, 20.0), vec2(60.0, 60.0)], &units);
    assert_apart(&units, &spots);
    let ys = spots.iter().map(|s| s.place.y);
    assert!(ys.clone().fold(f32::MAX, f32::min) < 20.1 && ys.fold(f32::MIN, f32::max) > 59.9);
}

#[test]
fn curved_lines_bend_all_rows_and_turn_the_units() {
    let map = Map::new(160, 120, |_| false, |_| 0.0);
    let units: Vec<_> = (0..90)
        .map(|i| (Kind::Bot, vec2(20.0, 30.0 + 0.6 * i as f32)))
        .collect();
    // A quarter of a circle.
    let arc: Vec<Vec2> = (0..=20)
        .map(|i| vec2(60.0, 60.0) + Vec2::from_angle(-0.785 + 1.57 * i as f32 / 20.0) * 30.0)
        .collect();
    for spot in along_line(&map, &arc, &units) {
        let outward = (spot.place - vec2(60.0, 60.0)).normalize();
        assert!(spot.facing.dot(outward) > 0.97);
        let radius = spot.place.distance(vec2(60.0, 60.0));
        assert!((25.0..30.5).contains(&radius), "{radius}");
    }
}

#[test]
fn a_line_across_an_obstacle_uses_the_ground_around_it() {
    let rock = |p: Vec2| p.distance(vec2(80.0, 40.0)) < 9.0;
    let mut w = World::new(Map::new(160, 80, rock, |_| 0.0));
    let ids: Vec<UnitId> = (0..40)
        .map(|i| {
            spawn(
                &mut w,
                Kind::Bot,
                0,
                20.0 + (i % 5) as f32,
                36.0 + (i / 5) as f32,
            )
        })
        .collect();
    let units: Vec<_> = ids.iter().map(|&id| (Kind::Bot, w.position(id))).collect();
    let line = [vec2(80.0, 15.0), vec2(80.0, 65.0)];
    let spots = along_line(w.map(), &line, &units);
    assert_apart(&units, &spots);
    assert!(
        spots
            .iter()
            .all(|s| s.place.distance(vec2(80.0, 40.0)) > 9.0)
    );
    w.order_line(&ids, &line, false, false);
    run(&mut w, 16.0);
    for (&id, spot) in ids.iter().zip(spots) {
        let off = w.position(id).distance(spot.place);
        assert!(off < 0.8, "{off} m from the place in the preview");
    }
}

// ----------------------------------------------------------------------- map

#[test]
fn water_stops_walking_but_not_seeing() {
    let kind = |p: Vec2| {
        if (78.0..82.0).contains(&p.x) {
            Terrain::Water
        } else {
            Terrain::Open
        }
    };
    let mut w = World::new(Map::with_terrain(160, 80, kind, |_| 0.0));
    let bot = spawn(&mut w, Kind::Bot, 0, 70.0, 40.0);
    let enemy = spawn(&mut w, Kind::RadarTower, 1, 86.0, 40.0);
    w.order_attack_move(&[bot], vec2(100.0, 40.0), false);
    run(&mut w, 5.0);
    assert!(w.is_seen(0, enemy) && w.health(enemy) < 1.0);
    assert!(w.position(bot).x < 78.0);
}

#[test]
fn some_recover_faster_in_their_own_way() {
    // Health that a wounded commander gains in four seconds.
    let gain = |kind: Kind, prepare: &dyn Fn(&mut World, UnitId)| {
        let mut w = open_field();
        let c = w.spawn(kind, 0, vec2(40.0, 40.0)).unwrap();
        prepare(&mut w, c);
        let kiln = w.spawn(Kind::Kiln, 1, vec2(70.0, 40.0)).unwrap();
        w.cast(kiln, Ability::Eruption, vec2(40.0, 40.0));
        run(&mut w, 1.2);
        w.order_move(&[kiln], vec2(150.0, 40.0), false);
        // Until the lava is cold.
        run(&mut w, 5.0);
        let before = w.health(c);
        assert!(before < 0.95, "{kind:?} is hardly hurt");
        run(&mut w, 4.0);
        (w.health(c) - before) * kind.stats().health
    };
    let usual = gain(Kind::Kiln, &|_, _| {});
    let patient = gain(Kind::Shrike, &|_, _| {});
    let nursed = gain(Kind::Brood, &|w, _| run(w, 20.0));
    assert!(patient > usual * 2.0, "{patient} instead of {usual}");
    assert!(nursed > usual * 1.2, "{nursed} instead of {usual}");
}

#[test]
fn a_move_does_not_cancel_an_attack_that_has_started() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Kiln, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::RepairPad, 1, 52.0, 40.0);
    w.order_attack(&[c], enemy);
    while w.windup(0) == 0.0 {
        w.step();
    }
    w.order_move(&[c], vec2(20.0, 40.0), false);
    run(&mut w, 0.6);
    assert!(w.health(enemy) < 1.0, "the shot never left");
    assert!(w.position(c).x < 39.0, "it did not walk on");
}

#[test]
fn a_quick_move_after_an_attack_order_does_not_cancel_the_attack() {
    // So many ticks are between the two clicks.
    for ticks in 0..4 {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Kiln, 0, 40.0, 40.0);
        let enemy = spawn(&mut w, Kind::RepairPad, 1, 52.0, 40.0);
        w.order_move(&[c], vec2(20.0, 40.0), false);
        run(&mut w, 0.5);
        w.order_attack(&[c], enemy);
        for _ in 0..ticks {
            w.step();
        }
        for _ in 0..8 {
            // The player holds the button, so the order comes again and again.
            w.finish_attack_first(c);
            w.order_move(&[c], vec2(20.0, 40.0), false);
            w.step();
        }
        run(&mut w, 0.5);
        assert!(w.health(enemy) < 1.0, "canceled after {ticks} ticks");
        assert!(w.position(c).x < 37.0, "it did not walk on");
        let health = w.health(enemy);
        run(&mut w, 1.0);
        assert!(w.health(enemy) >= health, "only one attack");
    }
}
