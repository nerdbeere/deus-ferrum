use hb_sim::glam::{Vec2, vec2};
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

/// Two bots play until the first one has used all abilities. Now and then it has no use for one
/// of them in a whole match, so there are some more.
fn bots_use_everything(kind: Kind) {
    let mut used = [false; 4];
    for seed in 1..4 {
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
        game.seed(seed);
        while !game.is_over() {
            game.step();
            for (used, left) in used.iter_mut().zip(game.world.cooldowns(0)) {
                *used |= left > 0.0;
            }
            if used == [true; 4] {
                return;
            }
        }
    }
    panic!("used {used:?}");
}

#[test]
fn siege_mode_reaches_far_but_does_not_walk() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    // Out of its normal range, within that of the siege mode.
    let target = spawn(&mut w, Kind::Core, 1, 80.0, 40.0);
    run(&mut w, 3.0);
    assert!(w.charge(0) == 0.0 && w.health(target) == 1.0);
    w.cast(c, Ability::Siege, Vec2::ZERO);
    run(&mut w, 3.0);
    assert!(w.charge(0) == 1.0 && w.health(target) < 1.0);
    let place = w.position(c);
    w.order_move(&[c], vec2(20.0, 40.0), false);
    run(&mut w, 1.0);
    assert!(w.position(c).distance(place) < 0.1, "it walked");

    // The same key ends it. Then it is as weak and as fast as before.
    w.cast(c, Ability::Siege, Vec2::ZERO);
    run(&mut w, 0.6);
    assert_eq!(w.charge(0), 0.0);
    w.order_move(&[c], vec2(20.0, 40.0), false);
    run(&mut w, 1.0);
    assert!(w.position(c).x < place.x - 3.0);
}

#[test]
fn siege_mode_shakes_off_who_is_close_and_nobody_can_push_it() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Toll, 1, 44.0, 40.0);
    let before = w.position(enemy);
    w.cast(c, Ability::Siege, Vec2::ZERO);
    run(&mut w, 0.6);
    assert!(w.position(enemy).x > before.x + 1.0 && w.health(enemy) < 1.0);
    let place = w.position(c);
    w.cast(enemy, Ability::Peal, Vec2::ZERO);
    run(&mut w, 0.6);
    assert!(w.position(c).distance(place) < 0.2);
}

#[test]
fn siege_mode_ends_with_death() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    w.cast(c, Ability::Siege, Vec2::ZERO);
    run(&mut w, 1.0);
    assert_eq!(w.charge(0), 1.0);
    for y in 0..6 {
        spawn(&mut w, Kind::Colossus, 1, 60.0, 15.0 + 10.0 * y as f32);
    }
    run(&mut w, 12.0);
    assert!(w.commander(0) != Some(c));
    assert_eq!(w.charge(0), 0.0);
}

#[test]
fn the_bell_throws_enemies_back_and_then_stuns_them() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 44.0, 40.0);
    let outside = spawn(&mut w, Kind::Kiln, 1, 40.0, 54.0);
    w.cast(c, Ability::Peal, Vec2::ZERO);
    run(&mut w, 0.7);
    assert!(w.position(enemy).x > 48.0 && w.position(outside).y == 54.0);
    let once = w.tally(0).damage[1];
    assert!(once > 0.0 && !w.has_status(enemy, Status::Stunned));
    run(&mut w, 0.3);
    // The second ring reaches further.
    assert!(w.has_status(enemy, Status::Stunned) && w.has_status(outside, Status::Stunned));
    assert!(w.tally(0).damage[1] > once * 1.5);
    run(&mut w, 1.2);
    assert!(!w.has_status(enemy, Status::Stunned));
}

#[test]
fn the_knell_lands_after_a_while() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 30.0, 40.0);
    let pad = spawn(&mut w, Kind::RepairPad, 1, 72.0, 40.0);
    w.cast(c, Ability::Knell, vec2(72.0, 40.0));
    run(&mut w, 0.9);
    assert_eq!(w.health(pad), 1.0);
    run(&mut w, 0.3);
    assert!(!w.is_alive(pad) || w.health(pad) < 1.0);
}

#[test]
fn the_last_hour_reaches_very_far_and_ends() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 30.0, 40.0);
    let target = spawn(&mut w, Kind::Colossus, 1, 100.0, 40.0);
    w.cast(c, Ability::LastHour, vec2(100.0, 40.0));
    run(&mut w, 7.0);
    assert!(w.health(target) < 1.0 && w.zones().is_empty());
}

#[test]
fn bots_play_it_and_use_everything() {
    bots_use_everything(Kind::Toll);
}

/// The map is symmetric, and commanders start right behind their Core: both ways around it are
/// equally long.
#[test]
fn it_finds_a_way_around_its_own_core() {
    let seat = |team, commander| Seat {
        team,
        commander,
        bot: None,
    };
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: vec![seat(0, Kind::Toll), seat(1, Kind::Kiln)],
    });
    let toll = game.world.commander(0).unwrap();
    let (own, other) = (game.world.map().core(0), game.world.map().core(1));
    let target = own.lerp(other, 0.4);
    game.world.order_move(&[toll], target, false);
    run(&mut game.world, 8.0);
    assert!(game.world.position(toll).x > own.x + 10.0);
}
