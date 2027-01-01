use hb_sim::glam::{IVec2, Vec2, vec2};
use hb_sim::{Kind, Map, TICK_RATE, UnitId, World};
use std::f32::consts::{PI, TAU};

fn world(width: usize, height: usize, blocked: impl Fn(Vec2) -> bool) -> World {
    World::new(Map::new(width, height, blocked, |_| 0.0))
}

fn block(world: &mut World, kind: Kind, team: u8, center: Vec2, count: usize) -> Vec<UnitId> {
    let spacing = kind.stats().radius * 2.0 + 0.1;
    let side = (count as f32).sqrt().ceil() as usize;
    (0..count)
        .map(|i| {
            let cell = vec2((i % side) as f32, (i / side) as f32) - side as f32 * 0.5;
            world.spawn(kind, team, center + cell * spacing).unwrap()
        })
        .collect()
}

/// Step until all units are idle; returns the seconds taken. Checks walls throughout.
fn run_until_idle(world: &mut World, ids: &[UnitId], limit: f32) -> f32 {
    for tick in 0..(limit * TICK_RATE as f32) as u32 {
        world.step();
        for id in 0..world.len() as UnitId {
            let room = world.map().clearance_at(world.position(id)).0;
            let radius = world.kind(id).stats().radius;
            assert!(
                room > radius - 0.35,
                "unit {id} is {} m inside a wall",
                radius - room
            );
        }
        if ids.iter().all(|&id| !world.is_moving(id)) {
            return tick as f32 / TICK_RATE as f32;
        }
    }
    let late = ids.iter().filter(|&&id| world.is_moving(id)).count();
    panic!("{late} of {} units still moving after {limit} s", ids.len());
}

fn assert_no_overlap(world: &World) {
    for a in 0..world.len() as UnitId {
        for b in a + 1..world.len() as UnitId {
            let reach = world.kind(a).stats().radius + world.kind(b).stats().radius;
            let distance = world.position(a).distance(world.position(b));
            assert!(
                distance > reach * 0.85,
                "{a} and {b} overlap: {distance} of {reach}"
            );
        }
    }
}

#[test]
fn commander_stops_exactly_where_clicked() {
    let mut w = world(64, 64, |_| false);
    let id = w.spawn(Kind::Kiln, 0, vec2(10.0, 10.0)).unwrap();
    let target = vec2(50.3, 41.7);
    w.order_move(&[id], target, false);
    let time = run_until_idle(&mut w, &[id], 20.0);
    assert!(w.position(id).distance(target) < 0.15);
    let ideal = vec2(10.0, 10.0).distance(target) / Kind::Kiln.stats().speed;
    assert!(time < ideal + 0.5, "took {time} s instead of {ideal} s");
}

#[test]
fn path_around_a_wall_is_close_to_the_shortest() {
    // A wall from the top edge down to y = 50.
    let mut w = world(80, 80, |p| (38.0..42.0).contains(&p.x) && p.y < 50.0);
    let (start, end) = (vec2(20.0, 20.0), vec2(60.0, 20.0));
    let id = w.spawn(Kind::Kiln, 0, start).unwrap();
    w.order_move(&[id], end, false);
    let time = run_until_idle(&mut w, &[id], 40.0);
    assert!(w.position(id).distance(end) < 0.15);
    let r = 1.4;
    let corners = [vec2(38.0 - r, 50.0 + r), vec2(42.0 + r, 50.0 + r)];
    let length =
        start.distance(corners[0]) + corners[0].distance(corners[1]) + corners[1].distance(end);
    let ideal = length / Kind::Kiln.stats().speed;
    assert!(
        time < ideal * 1.08 + 0.5,
        "took {time} s, shortest is {ideal} s"
    );
}

#[test]
fn mixed_army_passes_a_choke_and_settles() {
    let mut w = world(160, 100, |p| {
        (76.0..84.0).contains(&p.x) && !(43.0..57.0).contains(&p.y)
    });
    let mut ids = block(&mut w, Kind::Bot, 0, vec2(30.0, 30.0), 300);
    ids.extend(block(&mut w, Kind::Tank, 0, vec2(30.0, 65.0), 60));
    ids.extend(block(&mut w, Kind::Artillery, 0, vec2(55.0, 65.0), 20));
    ids.extend(block(&mut w, Kind::Kiln, 0, vec2(55.0, 45.0), 1));
    w.order_move(&ids, vec2(125.0, 50.0), false);
    run_until_idle(&mut w, &ids, 60.0);
    for &id in &ids {
        let off = w.position(id).distance(vec2(125.0, 50.0));
        assert!(off < 27.0, "{off}");
    }
    for _ in 0..TICK_RATE * 3 {
        w.step();
    }
    assert_no_overlap(&w);
    let before: Vec<Vec2> = ids.iter().map(|&id| w.position(id)).collect();
    for _ in 0..TICK_RATE {
        w.step();
    }
    let jitter = ids
        .iter()
        .zip(before)
        .map(|(&id, p)| w.position(id).distance(p))
        .fold(0.0, f32::max);
    assert!(jitter < 0.1, "settled army still moves by {jitter} m");
}

#[test]
fn opposing_groups_pass_through_the_same_choke() {
    let mut w = world(160, 80, |p| {
        (70.0..90.0).contains(&p.x) && !(33.0..47.0).contains(&p.y)
    });
    let left = block(&mut w, Kind::Bot, 0, vec2(35.0, 40.0), 200);
    let right = block(&mut w, Kind::Bot, 0, vec2(125.0, 40.0), 200);
    w.order_move(&left, vec2(125.0, 40.0), false);
    w.order_move(&right, vec2(35.0, 40.0), false);
    let all: Vec<UnitId> = left.iter().chain(&right).copied().collect();
    run_until_idle(&mut w, &all, 60.0);
    assert!(left.iter().all(|&id| w.position(id).x > 100.0));
    assert!(right.iter().all(|&id| w.position(id).x < 60.0));
}

#[test]
fn idle_allies_make_way_and_return() {
    let mut w = world(100, 60, |_| false);
    let idle = block(&mut w, Kind::Bot, 0, vec2(50.0, 30.0), 200);
    let before: Vec<Vec2> = idle.iter().map(|&id| w.position(id)).collect();
    let commander = w.spawn(Kind::Kiln, 0, vec2(15.0, 30.0)).unwrap();
    w.order_move(&[commander], vec2(85.0, 30.0), false);
    let time = run_until_idle(&mut w, &[commander], 20.0);
    assert!(time < 13.0, "crowd slowed the commander down to {time} s");
    for _ in 0..TICK_RATE * 5 {
        w.step();
    }
    let displaced = idle
        .iter()
        .zip(before)
        .filter(|(id, p)| w.position(**id).distance(*p) > 1.5)
        .count();
    assert!(displaced < 20, "{displaced} of 200 units did not return");
}

#[test]
fn enemies_block_a_choke() {
    let mut w = world(80, 40, |p| {
        (38.0..42.0).contains(&p.x) && !(17.0..23.0).contains(&p.y)
    });
    w.set_combat(false);
    let wall: Vec<UnitId> = (0..3)
        .map(|i| {
            w.spawn(Kind::Tank, 1, vec2(40.0, 18.0 + 2.0 * i as f32))
                .unwrap()
        })
        .collect();
    let id = w.spawn(Kind::Tank, 0, vec2(15.0, 20.0)).unwrap();
    // The blockers first make room between each other and the walls.
    (0..TICK_RATE).for_each(|_| w.step());
    let before: Vec<Vec2> = wall.iter().map(|&id| w.position(id)).collect();
    w.order_move(&[id], vec2(65.0, 20.0), false);
    (0..TICK_RATE * 15).for_each(|_| w.step());
    assert!(w.position(id).x < 40.0);
    for (id, before) in wall.into_iter().zip(before) {
        assert!(w.position(id).distance(before) < 0.1);
    }
}

#[test]
fn click_inside_an_obstacle_goes_to_its_edge() {
    let mut w = world(80, 40, |p| p.distance(vec2(50.0, 20.0)) < 8.0);
    let id = w.spawn(Kind::Kiln, 0, vec2(10.0, 20.0)).unwrap();
    w.order_move(&[id], vec2(46.0, 20.0), false);
    run_until_idle(&mut w, &[id], 20.0);
    assert!(
        w.position(id).distance(vec2(40.6, 20.0)) < 1.5,
        "{}",
        w.position(id)
    );
}

#[test]
fn unreachable_target_stops_at_the_closest_point() {
    // Sealed off on the right.
    let mut w = world(80, 40, |p| (40.0..44.0).contains(&p.x));
    let id = w.spawn(Kind::Bot, 0, vec2(10.0, 20.0)).unwrap();
    w.order_move(&[id], vec2(60.0, 20.0), false);
    run_until_idle(&mut w, &[id], 20.0);
    assert!(
        w.position(id).distance(vec2(39.5, 20.0)) < 1.0,
        "{}",
        w.position(id)
    );
}

#[test]
fn large_units_take_the_wide_gap() {
    // A 3 m gap on the direct way, a 10 m gap far below.
    let blocked = |p: Vec2| {
        (38.0..42.0).contains(&p.x) && !(18.0..21.0).contains(&p.y) && !(60.0..70.0).contains(&p.y)
    };
    let mut w = world(80, 80, blocked);
    let bot = w.spawn(Kind::Bot, 0, vec2(20.0, 19.0)).unwrap();
    let giant = w.spawn(Kind::Colossus, 0, vec2(20.0, 25.0)).unwrap();
    w.order_move(&[bot, giant], vec2(60.0, 20.0), false);
    let mut lowest = [0.0f32; 2];
    for _ in 0..TICK_RATE * 60 {
        w.step();
        lowest[0] = lowest[0].max(w.position(bot).y);
        lowest[1] = lowest[1].max(w.position(giant).y);
    }
    assert!(lowest[0] < 30.0 && lowest[1] > 60.0, "{lowest:?}");
    assert!(w.position(bot).x > 50.0 && w.position(giant).x > 50.0);
}

#[test]
fn a_new_building_reroutes_moving_units() {
    let mut w = world(80, 80, |p| {
        (38.0..42.0).contains(&p.x) && !(15.0..25.0).contains(&p.y) && !(60.0..70.0).contains(&p.y)
    });
    let ids = block(&mut w, Kind::Bot, 0, vec2(15.0, 20.0), 50);
    w.order_move(&ids, vec2(60.0, 20.0), false);
    for _ in 0..TICK_RATE {
        w.step();
    }
    w.set_building(IVec2::new(36, 13), IVec2::new(44, 27), true);
    run_until_idle(&mut w, &ids, 40.0);
    assert!(ids.iter().all(|&id| w.position(id).x > 45.0));
}

#[test]
fn a_unit_that_walks_straight_finds_a_way_once_it_is_blocked() {
    // Two gaps in a wall. The unit sees its goal through the first one.
    let mut w = world(80, 80, |p| {
        (38.0..42.0).contains(&p.x) && !(15.0..25.0).contains(&p.y) && !(60.0..70.0).contains(&p.y)
    });
    let id = w.spawn(Kind::Kiln, 0, vec2(15.0, 20.0)).unwrap();
    let goal = vec2(60.0, 20.0);
    w.order_move(&[id], goal, false);
    for _ in 0..TICK_RATE {
        w.step();
    }
    w.set_building(IVec2::new(36, 13), IVec2::new(44, 27), true);
    let step = Kind::Kiln.stats().speed / TICK_RATE as f32;
    for _ in 0..TICK_RATE {
        let before = w.position(id);
        w.step();
        let moved = w.position(id).distance(before);
        assert!(moved > step * 0.8, "it waits for its path");
    }
    run_until_idle(&mut w, &[id], 40.0);
    assert!(w.position(id).distance(goal) < 0.15);
}

#[test]
fn units_with_the_same_goal_arrive_whether_they_see_it_or_not() {
    let goal = vec2(60.0, 20.0);
    for order in [[0, 1], [1, 0]] {
        let mut w = world(120, 80, |p| (38.0..42.0).contains(&p.x) && p.y < 60.0);
        let ids = [vec2(110.0, 20.0), vec2(10.0, 10.0)]
            .map(|start| w.spawn(Kind::Kiln, 0, start).unwrap());
        for k in order {
            w.order_move(&[ids[k]], goal, false);
        }
        run_until_idle(&mut w, &ids, 40.0);
        for id in ids {
            let off = w.position(id).distance(goal);
            assert!(off < 4.0, "{id} stops {off} m away, order {order:?}");
        }
    }
}

#[test]
fn queued_moves_run_in_order() {
    let mut w = world(80, 80, |_| false);
    let id = w.spawn(Kind::Kiln, 0, vec2(10.0, 10.0)).unwrap();
    w.order_move(&[id], vec2(60.0, 10.0), false);
    w.order_move(&[id], vec2(60.0, 60.0), true);
    let mut corner = f32::INFINITY;
    while w.is_moving(id) {
        w.step();
        corner = corner.min(w.position(id).distance(vec2(60.0, 10.0)));
    }
    assert!(corner < 2.1);
    assert!(w.position(id).distance(vec2(60.0, 60.0)) < 0.15);
}

#[test]
fn stop_and_new_orders_take_effect_at_once() {
    let mut w = world(80, 80, |_| false);
    let id = w.spawn(Kind::Kiln, 0, vec2(40.0, 40.0)).unwrap();
    w.order_move(&[id], vec2(70.0, 40.0), false);
    (0..10).for_each(|_| w.step());
    let turn = w.position(id);
    w.order_move(&[id], vec2(10.0, 40.0), false);
    (0..5).for_each(|_| w.step());
    assert!(w.position(id).x < turn.x);
    w.order_stop(&[id]);
    let stopped = w.position(id);
    (0..20).for_each(|_| w.step());
    assert!(w.position(id).distance(stopped) < 0.01);
}

#[test]
fn duel_map_is_fair_and_connected() {
    let map = Map::duel();
    let cells = map.width * map.height;
    assert!((0..cells).all(|c| map.is_blocked(c) == map.is_blocked(cells - 1 - c)));
    for class in 0..4 {
        let areas: std::collections::HashSet<u16> = [
            vec2(40.0, 128.0),
            vec2(344.0, 128.0),
            vec2(192.0, 70.0),
            vec2(192.0, 186.0),
        ]
        .map(|p| map.component(class, map.nearest_passable(class, p, None).unwrap()))
        .into();
        assert_eq!(areas.len(), 1);
    }
}

#[test]
fn a_passing_army_does_not_move_the_idle_commander() {
    let mut w = world(120, 60, |_| false);
    let post = vec2(60.0, 30.0);
    let commander = w.spawn(Kind::Kiln, 0, post).unwrap();
    let mut army = block(&mut w, Kind::Bot, 0, vec2(25.0, 30.0), 150);
    army.extend(block(&mut w, Kind::Tank, 0, vec2(40.0, 30.0), 20));
    w.order_move(&army, vec2(100.0, 30.0), false);
    run_until_idle(&mut w, &army, 40.0);
    assert!(w.position(commander).distance(post) < 0.01);
    assert!(army.iter().all(|&id| w.position(id).x > 75.0));
}

#[test]
fn armies_line_up_with_tanks_in_front_of_artillery() {
    let mut w = world(160, 100, |_| false);
    let artillery = block(&mut w, Kind::Artillery, 0, vec2(40.0, 50.0), 8);
    let bots = block(&mut w, Kind::Bot, 0, vec2(30.0, 50.0), 60);
    let tanks = block(&mut w, Kind::Tank, 0, vec2(20.0, 50.0), 12);
    let all = [artillery.clone(), bots.clone(), tanks.clone()].concat();
    w.order_move(&all, vec2(120.0, 50.0), false);
    run_until_idle(&mut w, &all, 60.0);
    let mean =
        |ids: &[UnitId]| ids.iter().map(|&id| w.position(id).x).sum::<f32>() / ids.len() as f32;
    assert!(mean(&tanks) > mean(&bots) + 2.0);
    assert!(mean(&bots) > mean(&artillery) + 2.0);
}

/// Average turning (rad/s) and speed change (m/s²) while a crowd marches.
fn roughness(w: &mut World, ids: &[UnitId], seconds: u32) -> (f32, f32) {
    let rate = TICK_RATE as f32;
    let (mut turning, mut jolts) = (0.0, 0.0);
    let mut last: Vec<Vec2> = ids.iter().map(|_| Vec2::ZERO).collect();
    let ticks = seconds * TICK_RATE;
    for tick in 0..ticks {
        w.step();
        for (&id, last) in ids.iter().zip(&mut last) {
            let (p, h) = w.previous(id);
            let turn = (w.heading(id) - h + PI).rem_euclid(TAU) - PI;
            let v = (w.position(id) - p) * rate;
            if tick > 0 {
                turning += turn.abs() * rate;
                jolts += (v - *last).length() * rate;
            }
            *last = v;
        }
    }
    let samples = (ids.len() as u32 * (ticks - 1)) as f32;
    (turning / samples, jolts / samples)
}

#[test]
fn marching_and_jamming_look_calm() {
    let mut w = world(240, 100, |p| {
        (118.0..126.0).contains(&p.x) && !(44.0..56.0).contains(&p.y)
    });
    let ids = block(&mut w, Kind::Bot, 0, vec2(30.0, 50.0), 500);
    w.order_move(&ids, vec2(210.0, 50.0), false);
    (0..TICK_RATE).for_each(|_| w.step());
    let march = roughness(&mut w, &ids, 5);
    (0..TICK_RATE * 3).for_each(|_| w.step());
    let choke = roughness(&mut w, &ids, 6);
    println!("march: {march:?}, choke: {choke:?}");
    assert!(march.0 < 0.15 && march.1 < 3.0, "march {march:?}");
    assert!(choke.0 < 1.0 && choke.1 < 30.0, "choke {choke:?}");
}

#[test]
fn everyone_travels_at_full_speed_in_a_mixed_group() {
    let mut w = world(260, 80, |_| false);
    let bots = block(&mut w, Kind::Bot, 0, vec2(20.0, 40.0), 30);
    let artillery = block(&mut w, Kind::Artillery, 0, vec2(20.0, 65.0), 4);
    let all = [bots.clone(), artillery.clone()].concat();
    w.order_move(&all, vec2(230.0, 40.0), false);
    (0..TICK_RATE * 3).for_each(|_| w.step());
    for id in all {
        let speed = (w.position(id) - w.previous(id).0).length() * TICK_RATE as f32;
        let top = w.kind(id).stats().speed;
        assert!(speed > top * 0.97, "{:?} at {speed} of {top}", w.kind(id));
    }
}

#[test]
fn a_large_army_uses_both_chokes() {
    let mut w = World::new(Map::duel());
    let ids = block(&mut w, Kind::Bot, 0, vec2(110.0, 118.0), 2000);
    w.order_move(&ids, vec2(330.0, 118.0), false);
    let mut crossed = [0, 0];
    let mut last: Vec<f32> = ids.iter().map(|&id| w.position(id).x).collect();
    for _ in 0..TICK_RATE * 50 {
        w.step();
        for (&id, last) in ids.iter().zip(&mut last) {
            let p = w.position(id);
            if *last < 192.0 && p.x >= 192.0 {
                crossed[(p.y > 128.0) as usize] += 1;
            }
            *last = p.x;
        }
    }
    println!("crossed: {crossed:?}");
    assert!(crossed[0] + crossed[1] > 1900, "{crossed:?}");
    // The longer way around; without the jam at the closer choke nobody would take it.
    assert!(crossed[1] > 100, "{crossed:?}");
}

#[test]
fn the_commander_gets_through_his_own_marching_army() {
    let mut w = world(200, 60, |_| false);
    let mut army = block(&mut w, Kind::Bot, 0, vec2(60.0, 30.0), 300);
    army.extend(block(&mut w, Kind::Tank, 0, vec2(85.0, 30.0), 60));
    let commander = w.spawn(Kind::Kiln, 0, vec2(35.0, 30.0)).unwrap();
    // Slow traffic: everyone wants to the same place just ahead.
    w.order_move(&army, vec2(95.0, 30.0), false);
    w.order_move(&[commander], vec2(140.0, 30.0), false);
    let time = run_until_idle(&mut w, &[commander], 40.0);
    let ideal = 105.0 / Kind::Kiln.stats().speed;
    println!("commander through army: {time} s, {ideal} s when free");
    assert!(time < ideal * 1.3, "{time} s");
}

#[test]
fn a_crowd_pushes_nobody_off_the_map() {
    let size = vec2(160.0, 80.0);
    let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
    let ids: Vec<UnitId> = (0..400)
        .filter_map(|k| {
            let at = vec2(110.0 + (k % 40) as f32, 62.0 + (k / 40) as f32 * 1.4);
            // Small ones, which the edge of the map hardly notices.
            let kind = if k % 40 == 0 { Kind::Tank } else { Kind::Bot };
            w.spawn(kind, 0, at)
        })
        .collect();
    for corner in [size, vec2(140.0, 80.0), vec2(160.0, 60.0)] {
        for &id in &ids {
            w.order_move(&[id], corner, false);
        }
        for _ in 0..400 {
            w.step();
            for &id in &ids {
                let p = w.position(id);
                assert!(p.cmpge(Vec2::ZERO).all() && p.cmplt(size).all(), "{p}");
            }
        }
    }
}
