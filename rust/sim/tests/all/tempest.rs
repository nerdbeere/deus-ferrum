use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::{PlayerView, WoundSource};
use hb_sim::{
    Ability, Kind, Map, MapId, Match, Mode, Seat, Setup, Skill, Status, TICK_RATE, UnitId, World,
};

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

/// Two bots play until the first one has used all abilities, except E, with which it only escapes.
fn bots_use_everything_but_the_escape(kind: Kind) {
    let seats = [kind, Kind::Kiln].into_iter().enumerate();
    let seats = seats.map(|(team, commander)| Seat {
        team: team as u8,
        commander,
        bot: Some(Skill::Hard),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.collect(),
    });
    let mut used = [false; 4];
    for _ in 0..TICK_RATE * 600 {
        game.step();
        for (used, left) in used.iter_mut().zip(game.world.cooldowns(0)) {
            *used |= left > 0.0;
        }
        if used[0] && used[1] && used[3] {
            return;
        }
    }
    panic!("used {used:?}");
}

fn hurt(w: &World, ids: &[UnitId]) -> usize {
    ids.iter()
        .filter(|&&id| !w.is_alive(id) || w.health(id) < 1.0)
        .count()
}

#[test]
fn the_ball_stays_where_it_lands_and_shocks_everyone_around_it() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
    let near = [
        spawn(&mut w, Kind::RepairPad, 1, 64.0, 37.0),
        spawn(&mut w, Kind::RepairPad, 1, 64.0, 43.0),
    ];
    w.step();
    w.cast(c, Ability::BallLightning, vec2(64.0, 40.0));
    run(&mut w, 1.5);
    let half: f32 = w.health(near[0]);
    assert!(half < 1.0 && w.health(near[1]) < 1.0);
    run(&mut w, 1.5);
    assert!(w.health(near[0]) < half, "again and again");
    run(&mut w, 2.0);
    let after = w.health(near[0]);
    run(&mut w, 1.0);
    // The pads repair each other.
    assert!(w.health(near[0]) >= after, "but only for a while");
    assert!(w.zones().is_empty());
}

#[test]
fn only_a_charged_attack_jumps() {
    let hit = |is_charged: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Tempest, 0, 60.0, 20.0);
        if is_charged {
            w.order_move(&[c], vec2(60.0, 65.0), false);
            run(&mut w, 7.0);
        } else {
            w.order_move(&[c], vec2(60.0, 21.0), false);
            run(&mut w, 1.0);
        }
        let charge = w.charge(0);
        let p = w.position(c);
        let pads: Vec<_> = (0..4)
            .map(|i| spawn(&mut w, Kind::RepairPad, 1, p.x + 14.0 + i as f32 * 6.0, p.y))
            .collect();
        w.order_attack(&[c], pads[0]);
        for _ in 0..60 {
            w.step();
            if hurt(&w, &pads) > 0 {
                break;
            }
        }
        (charge, hurt(&w, &pads))
    };
    let ((empty, one), (full, many)) = (hit(false), hit(true));
    assert!(empty < 0.1 && full > 0.95, "{empty}, {full}");
    assert!(one == 1 && many == 4, "{one}, {many}");
}

#[test]
fn the_ball_bursts_when_it_is_used_again() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 66.0, 40.0);
    w.cast(c, Ability::BallLightning, vec2(64.0, 40.0));
    assert!(
        !w.can_use_again(0, Ability::BallLightning),
        "still on its way"
    );
    run(&mut w, 1.0);
    assert!(w.can_use_again(0, Ability::BallLightning));
    let before = w.tally(0).damage[0];
    w.cast(c, Ability::BallLightning, Vec2::ZERO);
    w.step();
    assert!(w.has_status(enemy, Status::Stunned) && w.zones().is_empty());
    assert!(w.tally(0).damage[0] > before + 150.0);
    assert!(w.cooldowns(0)[0] > 0.0);
}

#[test]
fn a_chain_roots_its_victim_if_it_holds() {
    let rooted = |flees: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
        let enemy = spawn(&mut w, Kind::Shrike, 1, 56.0, 40.0);
        // An ability shows where it is.
        w.cast(enemy, Ability::Trap, vec2(70.0, 60.0));
        run(&mut w, 0.2);
        w.cast(c, Ability::Chain, vec2(56.0, 40.0));
        assert!(w.cooldowns(0)[1] > 0.0);
        if flees {
            w.cast(enemy, Ability::Pounce, vec2(76.0, 40.0));
        }
        run(&mut w, 0.5);
        assert!(w.tally(0).damage[1] > 50.0);
        run(&mut w, 1.3);
        w.has_status(enemy, Status::Rooted)
    };
    assert!(rooted(false) && !rooted(true));
}

#[test]
fn a_flicker_leaves_a_discharge_and_charges() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
    let near = spawn(&mut w, Kind::RepairPad, 1, 44.0, 40.0);
    w.cast(c, Ability::Flicker, vec2(28.0, 40.0));
    assert!(w.position(c).distance(vec2(28.0, 40.0)) < 0.5);
    assert!(w.charge(0) > 0.4);
    w.step();
    assert!(w.health(near) < 1.0);
}

#[test]
fn it_flickers_past_cliffs_but_never_into_them() {
    let is_wall = |p: Vec2| (42.0..58.0).contains(&p.x) && p.y > 10.0;
    let height = move |p: Vec2| if is_wall(p) { 6.0 } else { 0.0 };
    for x in [48.0, 54.0, 60.0] {
        let mut w = World::new(Map::new(160, 80, is_wall, height));
        let c = spawn(&mut w, Kind::Tempest, 0, 39.0, 40.0);
        w.cast(c, Ability::Flicker, vec2(x, 40.0));
        w.step();
        let p = w.position(c);
        assert!(w.map().clearance_at(p).0 > 1.0, "{x} led to {p}");
    }
}

#[test]
fn a_cliff_does_not_make_a_flicker_shorter() {
    // It ends in the last part of the cliff, far away from the near side.
    let is_wall = |p: Vec2| (42.0..57.0).contains(&p.x) && p.y > 10.0;
    let mut w = World::new(Map::new(160, 80, is_wall, |_| 0.0));
    let c = spawn(&mut w, Kind::Tempest, 0, 39.0, 40.0);
    // Also if the player points at something far away from the map.
    w.cast(c, Ability::Flicker, vec2(900.0, 40.0));
    let p = w.position(c);
    assert!(p.x > 57.0 && p.x < 61.0, "{p}");
}

#[test]
fn a_victim_sees_where_damage_comes_from_and_how_long_a_root_lasts() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 56.0, 40.0);
    run(&mut w, 0.2);
    w.cast(c, Ability::Chain, vec2(56.0, 40.0));
    let mut wounds = Vec::new();
    while !w.has_status(enemy, Status::Rooted) {
        w.step();
        wounds.extend(PlayerView::new(&w, 1).wounds);
    }
    assert!(!wounds.is_empty());
    for wound in wounds {
        assert_eq!(wound.source, WoundSource::Commander);
        assert!(wound.angle().unwrap().abs() > 3.0, "from the west");
    }
    assert!((PlayerView::new(&w, 1).condition_left - 1.1).abs() < 0.1);
    assert!(PlayerView::new(&w, 0).wounds.is_empty());
}

#[test]
fn the_storm_strikes_only_inside_of_it() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Tempest, 0, 40.0, 40.0);
    let inside = spawn(&mut w, Kind::Factory, 1, 70.0, 40.0);
    let outside = spawn(&mut w, Kind::RepairPad, 1, 70.0, 60.0);
    w.cast(c, Ability::Storm, vec2(70.0, 40.0));
    w.order_move(&[c], vec2(30.0, 40.0), false);
    run(&mut w, 6.5);
    assert!(w.health(inside) < 0.9 && w.health(outside) == 1.0);
    assert!(w.zones().is_empty());
}

#[test]
fn bots_play_it_and_use_everything() {
    bots_use_everything_but_the_escape(Kind::Tempest);
}

#[test]
fn a_full_charge_also_counts_against_a_lone_enemy() {
    let hit = |is_charged: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Tempest, 0, 60.0, 20.0);
        let y = if is_charged { 60.0 } else { 21.0 };
        w.order_move(&[c], vec2(60.0, y), false);
        run(&mut w, 6.0);
        let p = w.position(c);
        let enemy = spawn(&mut w, Kind::Colossus, 1, p.x + 16.0, p.y);
        w.order_attack(&[c], enemy);
        for _ in 0..60 {
            w.step();
            if w.health(enemy) < 1.0 {
                break;
            }
        }
        1.0 - w.health(enemy)
    };
    assert!(hit(true) > hit(false) * 1.8);
}
