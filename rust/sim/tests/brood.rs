use hb_sim::glam::vec2;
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
fn the_swarm_goes_where_it_is_sent_dives_and_comes_back() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 30.0, 40.0);
    run(&mut w, 20.0);
    let sent = drones(&w);
    assert!(sent.len() >= 5);
    let pad = spawn(&mut w, Kind::RepairPad, 1, 65.0, 44.0);
    w.cast(c, Ability::Swarm, vec2(65.0, 40.0));
    run(&mut w, 1.0);
    assert!(w.tally(0).damage[0] > 100.0);
    run(&mut w, 3.0);
    // They get into each other's way, so not all of them have to survive.
    let all = |w: &World, test: &dyn Fn(f32) -> bool| {
        let mut alive = sent.iter().filter(|&&id| w.is_alive(id)).peekable();
        alive.peek().is_some() && alive.all(|&id| test(w.position(id).x))
    };
    assert!(all(&w, &|x| x > 50.0));
    while w.is_alive(pad) {
        w.step();
    }
    run(&mut w, 12.0);
    assert!(all(&w, &|x| x < 45.0));
}

#[test]
fn a_web_slows_and_then_closes() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 62.0, 40.0);
    let quick = spawn(&mut w, Kind::Kiln, 1, 62.0, 46.0);
    w.cast(c, Ability::Web, vec2(62.0, 40.0));
    w.order_move(&[quick], vec2(62.0, 75.0), false);
    run(&mut w, 1.0);
    assert!(w.has_status(enemy, Status::Slowed) && !w.has_status(enemy, Status::Rooted));
    assert_eq!(w.tally(0).damage[1], 0.0);
    run(&mut w, 0.5);
    assert!(w.has_status(enemy, Status::Rooted) && w.tally(0).damage[1] > 100.0);
    assert!(!w.has_status(quick, Status::Rooted), "it got out in time");
    run(&mut w, 2.5);
    assert!(!w.has_status(enemy, Status::Rooted) && w.zones().is_empty());
}

#[test]
fn infested_enemies_lose_health_and_burst_into_drones() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 40.0, 40.0);
    let bots: Vec<UnitId> = (0..8)
        .map(|k| spawn(&mut w, Kind::Bot, 1, 64.0 + (k % 4) as f32, 38.0 + k as f32))
        .collect();
    w.cast(c, Ability::Infest, vec2(65.0, 41.0));
    let hosts = bots
        .iter()
        .filter(|&&id| w.has_status(id, Status::Infested));
    assert_eq!(hosts.count(), 6, "not more than it can");
    w.order_move(&bots, vec2(155.0, 40.0), false);
    run(&mut w, 2.0);
    assert!(w.tally(0).damage[2] > 100.0);
    // Something else kills them.
    for k in 0..6 {
        spawn(&mut w, Kind::Tank, 0, 75.0 + k as f32 * 3.0, 50.0);
    }
    run(&mut w, 5.0);
    let young = drones(&w).into_iter().filter(|&id| w.position(id).x > 60.0);
    assert!(young.count() >= 2);
}

#[test]
fn a_hive_exceeds_the_limit_only_for_a_while() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Brood, 0, 30.0, 40.0);
    run(&mut w, 40.0);
    assert_eq!(drones(&w).len(), 8);
    w.cast(c, Ability::Hive, vec2(45.0, 40.0));
    run(&mut w, 8.0);
    assert!(drones(&w).len() > 16, "{}", drones(&w).len());
    run(&mut w, 25.0);
    assert_eq!(drones(&w).len(), 14);
}

#[test]
fn bots_play_it_and_use_everything() {
    bots_use_everything_but_the_escape(Kind::Brood);
}
