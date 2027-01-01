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

#[test]
fn it_is_as_strong_as_the_army_around_it() {
    let hit = |followers: usize| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Paragon, 0, 40.0, 40.0);
        for i in 0..followers {
            let (x, y) = (30.0 + (i % 5) as f32 * 2.0, 34.0 + (i / 5) as f32 * 3.0);
            // Pads do not shoot, so tanks far from the target have to do.
            spawn(&mut w, Kind::Artillery, 0, x, y);
        }
        run(&mut w, 3.0);
        let charge = w.charge(0);
        let target = spawn(&mut w, Kind::Colossus, 1, 62.0, 40.0);
        w.step();
        w.cast(c, Ability::Decree, w.position(target));
        w.step();
        (charge, w.tally(0).damage[0])
    };
    let ((alone, weak), (full, strong)) = (hit(0), hit(12));
    assert!(alone == 0.0 && full > 0.9, "{alone}, {full}");
    assert!(weak > 0.0 && strong > weak * 1.45, "{weak}, {strong}");
}

#[test]
fn branded_enemies_take_more_damage() {
    let damage = |is_branded: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Paragon, 0, 40.0, 40.0);
        let kiln = w.spawn(Kind::Kiln, 1, vec2(60.0, 40.0)).unwrap();
        // It walks, so that nobody shoots.
        w.order_move(&[c], vec2(40.0, 70.0), false);
        w.step();
        if is_branded {
            w.cast(c, Ability::Decree, vec2(60.0, 40.0));
        }
        run(&mut w, 0.5);
        w.has_status(kiln, Status::Branded)
    };
    assert!(damage(true) && !damage(false));
}

#[test]
fn a_wall_of_light_stops_enemy_shots_for_a_while() {
    let health = |has_wall: bool, seconds: f32| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Paragon, 0, 40.0, 40.0);
        let pad = spawn(&mut w, Kind::RadarTower, 0, 44.0, 40.0);
        let tanks = [37.0, 40.0, 43.0].map(|y| spawn(&mut w, Kind::Tank, 1, 59.0, y));
        w.order_attack(&tanks, pad);
        if has_wall {
            w.cast(c, Ability::LightWall, vec2(51.0, 40.0));
        }
        w.order_move(&[c], vec2(20.0, 40.0), false);
        run(&mut w, seconds);
        if w.is_alive(pad) { w.health(pad) } else { 0.0 }
    };
    assert!(health(false, 4.0) < 1.0);
    assert_eq!(health(true, 4.0), 1.0);
    assert!(health(true, 9.0) < 1.0);
}

#[test]
fn paragon_returns_to_its_banner_once() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Paragon, 0, 40.0, 40.0);
    let near = spawn(&mut w, Kind::Cherub, 0, 46.0, 40.0);
    let far = spawn(&mut w, Kind::Cherub, 0, 70.0, 40.0);
    w.cast(c, Ability::Banner, Vec2::ZERO);
    run(&mut w, 0.5);
    assert!(w.is_stoked(near) && !w.is_stoked(far));
    w.order_move(&[c], vec2(64.0, 40.0), false);
    run(&mut w, 3.0);
    assert!(w.position(c).x > 50.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 42.0, 40.0);
    assert_eq!(w.cooldowns(0)[2], 0.0, "ready to return");
    w.cast(c, Ability::Banner, Vec2::ZERO);
    assert!(w.position(c).distance(vec2(40.0, 40.0)) < 1.5);
    w.step();
    assert!(w.has_status(enemy, Status::Stunned) && w.health(enemy) < 1.0);
    assert!(w.cooldowns(0)[2] > 0.0);
    run(&mut w, 1.0);
    assert!(!w.is_stoked(near), "the banner is gone");
}

#[test]
fn a_miracle_raises_its_own_fallen_and_uses_up_their_wrecks() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Paragon, 0, 20.0, 40.0);
    for i in 0..6 {
        spawn(&mut w, Kind::Bot, 0, 38.0 + i as f32, 40.0);
        spawn(&mut w, Kind::Bot, 1, 38.0 + i as f32, 44.0);
    }
    let kiln = spawn(&mut w, Kind::Kiln, 1, 60.0, 40.0);
    let count = |w: &World, team: u8| {
        let ids = w.ids().iter();
        ids.filter(|&&id| w.team(id) == team && w.kind(id) == Kind::Bot)
            .count()
    };
    let mut waited = 0;
    while count(&w, 0) > 0 {
        w.cast(kiln, Ability::Eruption, vec2(40.0, 40.0));
        w.order_move(&[c], vec2(20.0, 40.0), false);
        w.step();
        waited += 1;
        assert!(waited < 900);
    }
    let enemies = count(&w, 1);
    let metal = |w: &World| w.wrecks().iter().map(|wreck| wreck.metal).sum::<f32>();
    let before = metal(&w);
    w.cast(c, Ability::Miracle, vec2(40.0, 40.0));
    run(&mut w, 1.05);
    assert!(count(&w, 0) >= 5, "{} are back", count(&w, 0));
    assert!(count(&w, 1) <= enemies);
    assert!(metal(&w) < before);
}

#[test]
fn a_miracle_comes_too_late_for_those_who_fell_long_ago() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Paragon, 0, 20.0, 40.0);
    let bot = spawn(&mut w, Kind::Bot, 0, 38.0, 40.0);
    let kiln = spawn(&mut w, Kind::Kiln, 1, 60.0, 40.0);
    w.cast(kiln, Ability::Eruption, vec2(38.0, 40.0));
    run(&mut w, 1.5);
    assert!(!w.is_alive(bot));
    w.order_move(&[kiln], vec2(150.0, 40.0), false);
    run(&mut w, 26.0);
    w.cast(c, Ability::Miracle, vec2(38.0, 40.0));
    run(&mut w, 1.5);
    assert!(w.ids().iter().all(|&id| w.kind(id) != Kind::Bot));
}

#[test]
fn bots_play_it_and_the_raised_march_on() {
    let seats = [Kind::Paragon, Kind::Kiln].iter().enumerate();
    let seats = seats.map(|(team, &commander)| Seat {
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
        if used == [true; 4] {
            return;
        }
    }
    panic!("used {used:?}");
}
