use hb_sim::glam::{Vec2, vec2};
use hb_sim::{
    Ability, Kind, Map, MapId, Match, Mode, Seat, Setup, Skill, TICK_RATE, UnitId, World,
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

fn drones(w: &World) -> Vec<UnitId> {
    let ids = w.ids().iter().copied();
    ids.filter(|&id| w.kind(id) == Kind::Drone).collect()
}

#[test]
fn it_builds_an_escort_that_follows_and_dies_with_it() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 30.0, 40.0);
    run(&mut w, 40.0);
    assert_eq!(drones(&w).len(), 8);
    w.order_move(&[c], vec2(90.0, 40.0), false);
    run(&mut w, 14.0);
    let p = w.position(c);
    for id in drones(&w) {
        assert!(w.position(id).distance(p) < 14.0, "{}", w.position(id));
    }
    let kiln = spawn(&mut w, Kind::Kiln, 1, 100.0, 40.0);
    let mut waited = 0;
    while w.is_alive(c) {
        w.cast(kiln, Ability::Eruption, p);
        w.cast(kiln, Ability::SlagShot, p);
        w.step();
        waited += 1;
        assert!(waited < 3600);
    }
    w.step();
    w.step();
    assert!(drones(&w).is_empty());
}

#[test]
fn the_swarm_goes_where_it_is_sent_and_comes_back() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 30.0, 40.0);
    w.cast(c, Ability::Clutch, Vec2::ZERO);
    assert_eq!(drones(&w).len(), 5);
    w.cast(c, Ability::Swarm, vec2(65.0, 40.0));
    run(&mut w, 4.0);
    assert!(drones(&w).iter().take(5).all(|&id| w.position(id).x > 55.0));
    run(&mut w, 10.0);
    assert!(drones(&w).iter().all(|&id| w.position(id).x < 45.0));
}

#[test]
fn a_clutch_never_exceeds_the_limit_and_a_hive_does_only_for_a_while() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 30.0, 40.0);
    for _ in 0..4 {
        w.cast(c, Ability::Clutch, Vec2::ZERO);
        run(&mut w, 14.2);
    }
    assert_eq!(drones(&w).len(), 14);
    w.cast(c, Ability::Hive, vec2(45.0, 40.0));
    run(&mut w, 6.0);
    assert!(drones(&w).len() > 18);
    run(&mut w, 25.0);
    assert_eq!(drones(&w).len(), 14);
}

#[test]
fn bots_play_it_and_use_everything() {
    bots_use_everything_but_the_escape(Kind::Brood);
}
