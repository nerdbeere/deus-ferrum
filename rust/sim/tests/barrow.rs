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
fn devour_turns_wrecks_into_repairs_and_metal() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    spawn(&mut w, Kind::Colossus, 1, 48.0, 40.0);
    run(&mut w, 5.0);
    let (health, metal) = (w.health(c), w.metal(0));
    w.add_wreck(vec2(33.0, 40.0), 100.0, 60.0);
    w.add_wreck(vec2(70.0, 40.0), 100.0, 60.0);
    w.cast(c, Ability::Devour, Vec2::ZERO);
    let left: Vec<f32> = w.wrecks().iter().map(|wreck| wreck.metal).collect();
    assert_eq!(
        left,
        [50.0, 100.0],
        "not more than it can hold, only in reach"
    );
    let repaired = (w.health(c) - health) * Kind::Barrow.stats().health;
    assert!((1000.0..1200.0).contains(&repaired), "{repaired}");
    assert!((w.metal(0) - metal - 37.5).abs() < 0.01);
    assert!(w.charge(0) > 0.3);
}

#[test]
fn stampede_is_fast_and_tramples_only_enemies() {
    let mut w = open_field();
    let c = spawn(&mut w, Kind::Barrow, 0, 30.0, 40.0);
    // Neither of them can shoot.
    let enemy = spawn(&mut w, Kind::RadarTower, 1, 42.0, 43.5);
    let ally = spawn(&mut w, Kind::RadarTower, 0, 42.0, 36.5);
    w.order_move(&[c], vec2(100.0, 40.0), false);
    w.cast(c, Ability::Stampede, Vec2::ZERO);
    run(&mut w, 2.0);
    let way = w.position(c).x - 30.0;
    assert!(way > 2.0 * 1.5 * Kind::Barrow.stats().speed, "only {way} m");
    assert!(w.health(enemy) < 0.95 && w.health(ally) == 1.0);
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
