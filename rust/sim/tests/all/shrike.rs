use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::Observer;
use hb_sim::{
    Ability, Command, Kind, Map, MapId, Match, Mode, Seat, Setup, Skill, Status, TICK_RATE, UnitId,
    World, ZoneKind,
};

fn open_field() -> World {
    World::new(Map::new(160, 80, |_| false, |_| 0.0))
}

fn walled(from: f32, to: f32) -> World {
    let is_wall = move |p: Vec2| (from..to).contains(&p.x) && p.y > 10.0;
    let height = move |p: Vec2| if is_wall(p) { 6.0 } else { 0.0 };
    World::new(Map::new(160, 80, is_wall, height))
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
fn a_patient_attack_hits_harder() {
    let first_hit = |wait: f32| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
        run(&mut w, wait);
        let target = spawn(&mut w, Kind::Core, 1, 55.0, 40.0);
        w.step();
        w.order_attack(&[c], target);
        for _ in 0..300 {
            w.step();
            if w.health(target) < 1.0 {
                break;
            }
        }
        (1.0 - w.health(target)) * Kind::Core.stats().health
    };
    let (hasty, patient) = (first_hit(0.0), first_hit(8.0));
    assert!(hasty > 300.0 && patient > hasty * 1.8, "{hasty}, {patient}");
}

#[test]
fn a_calm_shrike_hides_from_sight_and_radar_until_someone_is_close() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
    let watcher = spawn(&mut w, Kind::Kiln, 1, 60.0, 40.0);
    w.cast(c, Ability::Trap, vec2(20.0, 20.0));
    run(&mut w, 3.5);
    assert!(w.is_seen(1, c));
    run(&mut w, 1.0);
    assert!(!w.is_seen(1, c) && !w.is_on_radar(1, c));
    assert!(w.is_seen(0, c), "its own team lost it");
    // It does not give itself away with an enemy in reach, and is not shot at.
    w.order_move(&[c], vec2(37.0, 40.0), false);
    run(&mut w, 2.0);
    assert!(w.is_cloaked(c) && w.health(watcher) == 1.0 && w.health(c) == 1.0);
    w.order_move(&[c], vec2(54.0, 40.0), false);
    run(&mut w, 2.0);
    assert!(w.is_seen(1, c), "right in front of the enemy");
}

#[test]
fn attacks_abilities_and_damage_end_the_cloak() {
    let cloaked = || {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
        let enemy = spawn(&mut w, Kind::Factory, 1, 62.0, 40.0);
        run(&mut w, 0.5);
        assert!(w.is_cloaked(c));
        (w, c, enemy)
    };
    let (mut w, c, enemy) = cloaked();
    w.order_attack(&[c], enemy);
    while w.health(enemy) == 1.0 {
        w.step();
    }
    assert!(!w.is_cloaked(c));

    let (mut w, c, _) = cloaked();
    w.cast(c, Ability::Lance, vec2(60.0, 40.0));
    assert!(!w.is_cloaked(c));

    // A shell at its feet does not need to see it.
    let (mut w, c, _) = cloaked();
    let kiln = spawn(&mut w, Kind::Kiln, 1, 60.0, 50.0);
    w.cast(kiln, Ability::Eruption, w.position(c));
    run(&mut w, 1.2);
    assert!(!w.is_cloaked(c) && w.health(c) < 1.0);
}

#[test]
fn a_trap_waits_for_commanders_and_giants() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 20.0);
    let at = vec2(44.0, 30.0);
    w.cast(c, Ability::Trap, at);
    run(&mut w, 1.0);
    w.order_move(&[c], vec2(5.0, 5.0), false);
    spawn(&mut w, Kind::Sower, 1, at.x, at.y);
    run(&mut w, 0.5);
    let waits = |w: &World| w.zones().iter().any(|zone| zone.kind == ZoneKind::Trap);
    assert!(waits(&w), "not for a light unit");
    let prey = spawn(&mut w, Kind::Kiln, 1, 58.0, 30.0);
    w.order_move(&[prey], vec2(20.0, 30.0), false);
    while waits(&w) {
        w.step();
    }
    let place = w.position(prey);
    run(&mut w, 1.5);
    assert!(w.has_status(prey, Status::Rooted) && w.position(prey).distance(place) < 0.5);
    assert!(w.tally(0).damage[1] > 300.0);
    run(&mut w, 1.0);
    assert!(w.position(prey).x < place.x - 2.0);
}

#[test]
fn the_enemy_sees_a_trap_in_its_sight() {
    let seats = [Kind::Shrike, Kind::Kiln].iter().enumerate();
    let seats = seats.map(|(team, &commander)| Seat {
        team: team as u8,
        commander,
        bot: None,
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.collect(),
    });
    game.apply(0, Command::Learn(1));
    let shrike = game.world.commander(0).unwrap();
    let at = game.world.position(shrike);
    game.world.cast(shrike, Ability::Trap, at);
    let sees = |game: &Match| {
        let update = Observer::new(1).observe(game, 0.0);
        update.zones.iter().any(|zone| zone.kind == ZoneKind::Trap)
    };
    game.step();
    assert_eq!(game.world.zones().len(), 1);
    assert!(!sees(&game), "nobody is near");
    game.world
        .spawn(Kind::Tank, 1, at + vec2(8.0, 0.0))
        .unwrap();
    for _ in 0..TICK_RATE / 2 {
        game.step();
    }
    assert!(sees(&game));
}

#[test]
fn a_fourth_trap_replaces_the_oldest() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 40.0, 40.0);
    for k in 0..4 {
        w.cast(c, Ability::Trap, vec2(40.0, 30.0 + k as f32 * 5.0));
        run(&mut w, Ability::Trap.cooldown() + 0.1);
    }
    let places: Vec<f32> = w.zones().iter().map(|zone| zone.position.y).collect();
    assert_eq!(places, [35.0, 40.0, 45.0]);
}

#[test]
fn a_kill_makes_the_pounce_ready_again() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 40.0, 40.0);
    w.cast(c, Ability::Pounce, vec2(50.0, 40.0));
    run(&mut w, 1.0);
    let prey = spawn(&mut w, Kind::Kiln, 1, 66.0, 40.0);
    assert!(w.cooldowns(0)[2] > 10.0);
    w.order_attack(&[c], prey);
    let mut left = w.cooldowns(0)[2];
    while w.is_alive(prey) {
        left = w.cooldowns(0)[2];
        w.cast(c, Ability::Lance, w.position(prey));
        w.step();
        if w.cooldowns(0)[2] == 0.0 && w.is_alive(prey) {
            // It took longer than the cooldown, so leap once more.
            w.cast(c, Ability::Pounce, w.position(c));
        }
    }
    assert!(left > 0.0 && w.cooldowns(0)[2] == 0.0, "{left}");
}

#[test]
fn the_lance_goes_through_everyone_but_not_through_cliffs() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
    // Nobody but Shrike is armed here.
    let ally = spawn(&mut w, Kind::RepairPad, 0, 36.0, 40.0);
    let near = spawn(&mut w, Kind::RepairPad, 1, 45.0, 40.0);
    let far = spawn(&mut w, Kind::RepairPad, 1, 58.0, 40.0);
    let beside = spawn(&mut w, Kind::RepairPad, 1, 50.0, 48.0);
    w.cast(c, Ability::Lance, vec2(60.0, 40.0));
    run(&mut w, 0.4);
    assert!(w.health(near) == 1.0, "it aims first");
    run(&mut w, 0.7);
    let is_hurt = |id| !w.ids().contains(&id) || w.health(id) < 1.0;
    assert!(is_hurt(near) && is_hurt(far) && !is_hurt(ally) && !is_hurt(beside));

    let mut w = walled(39.0, 41.0);
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
    let hidden = spawn(&mut w, Kind::RepairPad, 1, 46.0, 40.0);
    w.cast(c, Ability::Lance, vec2(60.0, 40.0));
    run(&mut w, 1.1);
    assert!(w.health(hidden) == 1.0);
}

#[test]
fn it_leaps_over_cliffs_but_never_into_them() {
    let mut w = walled(39.0, 41.0);
    let c = spawn(&mut w, Kind::Shrike, 0, 33.0, 40.0);
    let bot = spawn(&mut w, Kind::Bot, 1, 48.0, 40.0);
    w.cast(c, Ability::Pounce, vec2(47.0, 40.0));
    run(&mut w, 0.2);
    assert!(w.leap_height(0) > 1.0);
    run(&mut w, 1.0);
    assert!(
        w.position(c).distance(vec2(47.0, 40.0)) < 1.5,
        "{}",
        w.position(c)
    );
    assert!(w.leap_height(0) == 0.0);
    assert!(!w.ids().contains(&bot) || w.health(bot) < 1.0);

    // Aimed into the middle of a thick cliff.
    let mut w = walled(38.0, 60.0);
    let c = spawn(&mut w, Kind::Shrike, 0, 33.0, 40.0);
    w.cast(c, Ability::Pounce, vec2(48.0, 40.0));
    run(&mut w, 1.5);
    assert!(
        w.map().clearance_at(w.position(c)).0 > 1.0,
        "{}",
        w.position(c)
    );
}

#[test]
fn a_verdict_without_a_victim_is_not_spent_and_cover_saves_from_it() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 40.0);
    w.cast(c, Ability::Verdict, vec2(50.0, 40.0));
    assert_eq!(w.cooldowns(0)[3], 0.0);

    // The way around the cliff is open at the bottom.
    let mut w = walled(50.0, 54.0);
    let c = spawn(&mut w, Kind::Shrike, 0, 30.0, 8.0);
    let prey = spawn(&mut w, Kind::Shrike, 1, 48.0, 8.0);
    // An ability shows where it is.
    w.cast(prey, Ability::Trap, vec2(60.0, 8.0));
    run(&mut w, 0.2);
    w.cast(c, Ability::Verdict, vec2(48.0, 8.0));
    let is_marked = |w: &World| w.zones().iter().any(|zone| zone.kind == ZoneKind::Mark);
    assert!(w.cooldowns(0)[3] > 0.0 && is_marked(&w));
    w.cast(prey, Ability::Pounce, vec2(60.0, 24.0));
    let before = w.health(prey);
    run(&mut w, 1.2);
    assert!(before - w.health(prey) < 0.1, "{} left", w.health(prey));
}

#[test]
fn bots_play_it_and_use_everything() {
    let seats = [Kind::Shrike, Kind::Brood].iter().enumerate();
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
    // The Verdict needs a wounded commander, and that can take a while.
    for _ in 0..TICK_RATE * 1200 {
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
