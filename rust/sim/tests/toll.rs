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

#[test]
fn it_reaches_further_only_while_it_stands() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    // Out of its normal range, within that of a firm stand.
    let target = spawn(&mut w, Kind::Core, 1, 77.0, 40.0);
    w.order_move(&[c], vec2(40.0, 41.0), false);
    run(&mut w, 0.5);
    assert!(w.charge(0) < 0.9 && w.health(target) == 1.0);
    run(&mut w, 5.0);
    assert!(w.charge(0) == 1.0 && w.health(target) < 1.0);
    w.order_move(&[c], vec2(20.0, 40.0), false);
    run(&mut w, 0.3);
    assert!(w.charge(0) == 0.0);
}

#[test]
fn hauling_makes_it_stand_firm_at_once() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    w.cast(c, Ability::Haul, vec2(55.0, 40.0));
    run(&mut w, 0.8);
    assert!(w.position(c).x > 53.0 && w.charge(0) > 0.95);
}

#[test]
fn the_bell_throws_enemies_back() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Toll, 0, 40.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 44.0, 40.0);
    let before = w.position(enemy);
    w.cast(c, Ability::Peal, Vec2::ZERO);
    run(&mut w, 0.6);
    assert!(w.position(enemy).x > before.x + 1.0);
    assert!(w.has_status(enemy, Status::Slowed));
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
    bots_use_everything_but_the_escape(Kind::Toll);
}
