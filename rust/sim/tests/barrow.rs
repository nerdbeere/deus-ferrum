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

/// Everything around Barrow is gone, and its hopper full.
fn fill(w: &mut World) {
    for i in 0..4 {
        w.add_wreck(w.position(w.commander(0).unwrap()), 80.0 + i as f32, 60.0);
    }
    let mut waited = 0;
    while w.charge(0) < 1.0 || !w.wrecks().is_empty() {
        w.step();
        waited += 1;
        assert!(waited < 600, "the hopper is only at {}", w.charge(0));
    }
}

#[test]
fn the_hook_pulls_the_first_enemy_and_ignores_allies() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    spawn(&mut w, Kind::Tank, 0, 38.0, 40.0);
    let first = spawn(&mut w, Kind::Tank, 1, 46.0, 40.0);
    let second = spawn(&mut w, Kind::Tank, 1, 51.0, 40.0);
    w.cast(c, Ability::Hook, vec2(60.0, 40.0));
    run(&mut w, 1.0);
    let distance = |id| w.position(id).distance(w.position(c));
    assert!(distance(first) < 12.0, "still {} away", distance(first));
    assert!(distance(second) > 15.0);
    assert!(w.health(first) < 1.0);
}

#[test]
fn the_hook_does_not_move_giants_and_stops_at_walls() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    let giant = spawn(&mut w, Kind::Colossus, 1, 48.0, 40.0);
    w.cast(c, Ability::Hook, vec2(60.0, 40.0));
    run(&mut w, 1.0);
    assert!(w.position(giant).x > 44.0);

    let is_wall = |p: Vec2| (39.0..41.0).contains(&p.x);
    let map = Map::new(160, 80, is_wall, |p| if is_wall(p) { 6.0 } else { 0.0 });
    let mut w = World::new(map);
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    let hidden = spawn(&mut w, Kind::Bot, 1, 46.0, 40.0);
    w.cast(c, Ability::Hook, vec2(60.0, 40.0));
    run(&mut w, 1.0);
    assert!(w.position(hidden).x > 41.0 && w.health(hidden) == 1.0);
}

#[test]
fn a_full_hopper_makes_it_tougher_and_hit_harder() {
    let fight = |is_full: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
        if is_full {
            fill(&mut w);
        }
        let prey = spawn(&mut w, Kind::Colossus, 1, 44.0, 40.0);
        run(&mut w, 4.0);
        (1.0 - w.health(c), 1.0 - w.health(prey))
    };
    let (empty_pain, empty_damage) = fight(false);
    let (full_pain, full_damage) = fight(true);
    assert!(full_pain < empty_pain * 0.8, "{full_pain} {empty_pain}");
    assert!(
        full_damage > empty_damage * 1.5,
        "{full_damage} {empty_damage}"
    );
}

#[test]
fn what_it_reclaims_repairs_it() {
    let health = |has_wreck: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
        let giant = spawn(&mut w, Kind::Colossus, 1, 48.0, 40.0);
        run(&mut w, 5.0);
        w.order_move(&[giant], vec2(155.0, 40.0), false);
        if has_wreck {
            w.add_wreck(vec2(33.0, 40.0), 60.0, 60.0);
        }
        run(&mut w, 8.0);
        assert_eq!(w.charge(0) > 0.3, has_wreck);
        w.health(c) * Kind::Barrow.stats().health
    };
    let repaired = health(true) - health(false);
    assert!(repaired > 800.0, "{repaired}");
}

#[test]
fn the_scrap_wall_stops_everyone_and_falls_apart() {
    let wall = |w: &World| {
        let ids = w.ids().iter();
        ids.filter(|&&id| w.kind(id) == Kind::Scrap).count()
    };
    let lasts = |is_full: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
        if is_full {
            fill(&mut w);
        }
        let enemy = spawn(&mut w, Kind::Kiln, 1, 60.0, 40.0);
        w.cast(c, Ability::ScrapWall, vec2(48.0, 40.0));
        assert_eq!(wall(&w), 5);
        w.order_move(&[enemy], vec2(38.0, 40.0), false);
        let direct = 12.0 / Kind::Kiln.stats().speed;
        run(&mut w, direct + 0.3);
        assert!(w.position(enemy).x > 48.0, "straight through the wall");
        let mut waited = direct + 0.3;
        while wall(&w) > 0 {
            run(&mut w, 0.1);
            waited += 0.1;
            assert!(waited < 15.0);
        }
        assert!(w.charge(0) < 0.7, "it costs scrap");
        waited
    };
    let (empty, full) = (lasts(false), lasts(true));
    assert!(
        (3.5..5.0).contains(&empty) && full > empty * 1.5,
        "{empty} {full}"
    );
}

#[test]
fn the_scrap_wall_lets_its_own_team_pass() {
    for kind in [Kind::Barrow, Kind::Kiln, Kind::Bot, Kind::Colossus] {
        let arrives = |has_wall: bool| {
            let mut w = open_field();
            let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
            let id = if kind == Kind::Barrow {
                c
            } else {
                spawn(&mut w, kind, 0, 25.0, 40.0)
            };
            if has_wall {
                w.cast(c, Ability::ScrapWall, vec2(38.0, 40.0));
            }
            w.order_move(&[id], vec2(50.0, 40.0), false);
            let mut waited = 0.0;
            while w.is_moving(id) && waited < 30.0 {
                run(&mut w, 0.1);
                waited += 0.1;
            }
            waited
        };
        let (free, walled) = (arrives(false), arrives(true));
        assert!(walled < free + 0.3, "{kind:?}: {free} s, {walled} s");
    }
}

#[test]
fn the_maw_throws_an_enemy_over_its_back_but_no_giants() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 40.0, 40.0);
    let giant = spawn(&mut w, Kind::Colossus, 1, 40.0, 45.0);
    w.step();
    w.cast(c, Ability::Maw, Vec2::ZERO);
    assert_eq!(w.cooldowns(0)[2], 0.0, "nobody to grab");
    w.order_move(&[giant], vec2(40.0, 78.0), false);
    let prey = spawn(&mut w, Kind::Kiln, 1, 44.0, 40.0);
    w.step();
    w.cast(c, Ability::Maw, Vec2::ZERO);
    w.step();
    assert!(w.health(prey) < 1.0 && w.has_status(prey, Status::Stunned));
    run(&mut w, 0.3);
    assert!(w.leap_height(1) > 2.0);
    run(&mut w, 0.5);
    let p = w.position(prey);
    assert!(p.distance(vec2(27.0, 40.0)) < 2.5, "{p}");
    assert!(w.has_status(prey, Status::Stunned));
    run(&mut w, 1.0);
    assert!(!w.has_status(prey, Status::Stunned));
}

#[test]
fn the_avalanche_uses_up_the_load() {
    let strike = |is_full: bool| {
        let mut w = open_field();
        let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
        if is_full {
            fill(&mut w);
        }
        // Too far away for attacks.
        let prey = spawn(&mut w, Kind::Colossus, 1, 63.0, 40.0);
        w.cast(c, Ability::Avalanche, vec2(63.0, 40.0));
        assert_eq!(w.charge(0), 0.0);
        run(&mut w, 1.2);
        (1.0 - w.health(prey)) * Kind::Colossus.stats().health
    };
    let (empty, full) = (strike(false), strike(true));
    assert!(empty > 300.0 && full > empty * 3.0, "{empty} {full}");
}

#[test]
fn the_avalanche_pushes_everyone_away() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    let enemy = spawn(&mut w, Kind::Kiln, 1, 62.0, 40.0);
    w.cast(c, Ability::Avalanche, vec2(60.0, 40.0));
    run(&mut w, 1.8);
    assert!(w.position(enemy).x > 67.0, "{}", w.position(enemy));
}

#[test]
fn a_dead_barrow_spills_its_load_and_comes_back_empty() {
    let mut w = open_field();
    spawn(&mut w, Kind::Barrow, 0, 60.0, 40.0);
    fill(&mut w);
    for i in 0..6 {
        spawn(&mut w, Kind::Colossus, 1, 70.0, 15.0 + 10.0 * i as f32);
    }
    while w.commander(0).is_some() {
        w.step();
    }
    let metal: f32 = w.wrecks().iter().map(|wreck| wreck.metal).sum();
    assert!((240.0..=250.0).contains(&metal), "{metal}");
    assert_eq!(w.charge(0), 0.0);
    run(&mut w, 8.0);
    assert_eq!(w.kind(w.commander(0).unwrap()), Kind::Barrow);
}

#[test]
fn commanders_cannot_use_each_others_abilities() {
    let mut w = open_field();
    let barrow = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    let kiln = spawn(&mut w, Kind::Kiln, 1, 120.0, 40.0);
    w.cast(barrow, Ability::Eruption, vec2(40.0, 40.0));
    w.cast(kiln, Ability::Avalanche, vec2(110.0, 40.0));
    assert!(w.zones().is_empty());
    assert_eq!((w.cooldowns(0), w.cooldowns(1)), ([0.0; 4], [0.0; 4]));
}

#[test]
fn bots_play_the_commander_of_their_seat() {
    let seats = [(0, Kind::Barrow), (1, Kind::Brood)];
    let seats = seats.map(|(team, commander)| Seat {
        team,
        commander,
        bot: Some(Skill::Hard),
    });
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.to_vec(),
    });
    let mut used = [false; 4];
    // It takes a while until the hopper is full enough for an avalanche.
    for _ in 0..TICK_RATE * 600 {
        game.step();
        for (used, left) in used.iter_mut().zip(game.world.cooldowns(0)) {
            *used |= left > 0.0;
        }
    }
    assert_eq!(game.world.commander_kind(0), Kind::Barrow);
    assert_eq!(game.world.commander_kind(1), Kind::Brood);
    assert_eq!(used, [true; 4], "a bot should find a use for every ability");
}
