//! Statistics, the fountain, the way home, and what abilities and commanders may attack.

use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::{Known, Observer};
use hb_sim::{
    ATTACK, Ability, Command, DT, Kind, MapId, Match, Mode, RECALL_SECONDS, Seat, Setup, UnitId,
};

/// Without bastions, which would interfere.
fn quiet(mine: Kind, other: Kind) -> Match {
    start(Mode::Rts, mine, other)
}

fn game(mine: Kind, other: Kind) -> Match {
    start(Mode::Lanes, mine, other)
}

fn start(mode: Mode, mine: Kind, other: Kind) -> Match {
    let seat = |team, commander| Seat {
        team,
        commander,
        is_bot: false,
    };
    let mut game = Match::new(Setup {
        mode,
        map: MapId::OneLane,
        fog: false,
        rules: Default::default(),
        seats: vec![seat(0, mine), seat(1, other)],
    });
    run(&mut game, 0.1);
    game
}

fn run(game: &mut Match, seconds: f32) {
    for _ in 0..(seconds / DT) as usize {
        game.step();
    }
}

fn me(game: &Match) -> UnitId {
    game.world.commander(0).unwrap()
}

fn walk(game: &mut Match, to: Vec2) {
    let command = Command::Move {
        ids: vec![me(game)],
        target: to,
        queue: false,
        attack: false,
    };
    game.apply(0, command);
}

#[test]
fn a_recall_takes_a_commander_home_unless_something_interrupts_it() {
    let mut game = quiet(Kind::Kiln, Kind::Kiln);
    let id = me(&game);
    let fountain = game.world.home(0);
    let start = game.world.position(id);
    assert!(start.distance(fountain) > 20.0);

    game.apply(0, Command::Recall);
    run(&mut game, RECALL_SECONDS * 0.6);
    assert!(game.world.recall_seconds(0) > 0.0);
    walk(&mut game, start + vec2(8.0, 0.0));
    run(&mut game, RECALL_SECONDS);
    assert_eq!(game.world.recall_seconds(0), 0.0);
    assert!(game.world.position(id).distance(fountain) > 20.0, "walking");

    game.apply(0, Command::Recall);
    run(&mut game, 1.0);
    let at = game.world.position(id);
    game.world.cast(id, Ability::Stoke, at);
    assert_eq!(game.world.recall_seconds(0), 0.0, "an ability");

    let bot = game.world.spawn(Kind::Bot, 3, at + vec2(8.0, 0.0)).unwrap();
    run(&mut game, 7.0);
    game.apply(0, Command::Recall);
    run(&mut game, 1.0);
    assert_eq!(game.world.recall_seconds(0), 0.0, "damage");
    let remove = vec![bot];
    game.world.order_move(&remove, vec2(300.0, 88.0), false);
    run(&mut game, 6.0);

    game.apply(0, Command::Recall);
    run(&mut game, RECALL_SECONDS + 0.2);
    assert!(game.world.position(id).distance(fountain) < 6.0);
    // It can leave again.
    walk(&mut game, start);
    run(&mut game, 9.0);
    assert!(game.world.position(id).distance(start) < 2.0);
}

#[test]
fn the_fountain_heals_its_own_and_burns_enemies() {
    let mut game = game(Kind::Kiln, Kind::Kiln);
    let (id, home) = (me(&game), game.world.home(0));
    let at = game.world.position(id);
    let foes: Vec<UnitId> = (0..12)
        .map(|k| {
            let place = at + vec2(12.0, k as f32 * 2.0 - 12.0);
            game.world.spawn(Kind::Tank, 3, place).unwrap()
        })
        .collect();
    while game.world.health(id) > 0.5 {
        run(&mut game, 0.1);
    }
    game.world.order_move(&foes, vec2(300.0, 88.0), false);
    walk(&mut game, home);
    run(&mut game, 6.5);
    let before = game.world.health(id);
    run(&mut game, 1.0);
    let gained = game.world.health(id) - before;
    assert!(gained > 0.19 || game.world.health(id) == 1.0, "{gained}");
    run(&mut game, 4.0);
    assert_eq!(game.world.health(id), 1.0);
    assert!(game.world.tally(0).healed > 1000.0);

    let intruder = game.world.spawn(Kind::Colossus, 3, home).unwrap();
    walk(&mut game, home + vec2(40.0, 0.0));
    run(&mut game, 9.0);
    assert!(!game.world.is_alive(intruder));
}

#[test]
fn only_attacks_hurt_bastions() {
    for kind in Kind::COMMANDERS {
        let mut game = game(kind, Kind::Kiln);
        let id = me(&game);
        let tower = *game
            .world
            .ids()
            .iter()
            .filter(|&&id| game.world.kind(id) == Kind::Bastion && game.world.team(id) == 1)
            .min_by(|&&a, &&b| {
                let x = |id| game.world.position(id).x;
                x(a).total_cmp(&x(b))
            })
            .unwrap();
        let place = game.world.position(tower) - vec2(7.0, 0.0);
        // Get there at once.
        for ability in Ability::of(kind) {
            walk(&mut game, place);
            while game.world.position(id).distance(place) > 25.0 && game.world.is_alive(id) {
                run(&mut game, 0.2);
            }
            let target = game.world.position(tower);
            if !game.world.is_alive(id) {
                break;
            }
            game.world.cast(id, ability, target);
            run(&mut game, 0.4);
        }
        let tally = *game.world.tally(0);
        let by_abilities: f32 = tally.damage[..ATTACK as usize].iter().sum();
        assert!(
            tally.to_buildings <= tally.damage[ATTACK as usize..].iter().sum::<f32>() + 1.0,
            "{kind:?}: {by_abilities} {tally:?}"
        );
    }
    // Attacks do.
    let mut game = quiet(Kind::Toll, Kind::Kiln);
    let at = game.world.position(me(&game)) + vec2(14.0, 0.0);
    let turret = game.world.spawn(Kind::Turret, 3, at).unwrap();
    let id = me(&game);
    game.world.cast(id, Ability::Knell, at);
    run(&mut game, 1.5);
    assert_eq!(game.world.health(turret), 1.0, "an ability");
    let command = Command::Attack {
        ids: vec![id],
        target: turret,
    };
    game.apply(0, command);
    run(&mut game, 2.5);
    assert!(!game.world.is_alive(turret) || game.world.health(turret) < 1.0);
    assert!(game.world.tally(0).to_buildings > 100.0);
}

#[test]
fn a_player_decides_when_to_attack() {
    let mut game = quiet(Kind::Kiln, Kind::Kiln);
    let id = me(&game);
    let start = game.world.position(id);
    let pad = game
        .world
        .spawn(Kind::Factory, 3, start + vec2(14.0, 4.0))
        .unwrap();
    run(&mut game, 2.0);
    assert_eq!(game.world.health(pad), 1.0, "nobody told it to");
    walk(&mut game, start + vec2(1.0, 0.0));
    run(&mut game, 2.0);
    assert_eq!(game.world.health(pad), 1.0, "nor on a walk");
    let attack_move = Command::Move {
        ids: vec![id],
        target: start + vec2(2.0, 0.0),
        queue: false,
        attack: true,
    };
    game.apply(0, attack_move);
    run(&mut game, 2.0);
    let hurt = game.world.health(pad);
    assert!(hurt < 1.0);
    game.apply(0, Command::Stop { ids: vec![id] });
    run(&mut game, 0.5);
    let hurt = game.world.health(pad);
    run(&mut game, 2.0);
    assert_eq!(game.world.health(pad), hurt, "stopped");
    game.apply(0, Command::AutoAttack(true));
    run(&mut game, 2.0);
    assert!(game.world.health(pad) < hurt, "on its own if wanted");
}

#[test]
fn a_storm_spares_whoever_is_alone_in_it_and_ravages_crowds() {
    let damage = |company: usize| {
        let mut game = quiet(Kind::Tempest, Kind::Toll);
        let id = me(&game);
        let at = game.world.position(id) + vec2(20.0, 0.0);
        let mut victims = vec![game.world.spawn(Kind::Colossus, 3, at).unwrap()];
        for k in 0..company {
            let place = at + Vec2::from_angle(k as f32) * 7.0;
            victims.extend(game.world.spawn(Kind::Tank, 3, place));
        }
        // Too far away to fight each other.
        game.world.cast(id, Ability::Storm, at);
        run(&mut game, 7.0);
        game.world.tally(0).damage[3]
    };
    let (alone, crowd) = (damage(0), damage(12));
    assert!((1500.0..2600.0).contains(&alone), "{alone}");
    assert!(crowd > alone * 3.0, "{crowd}");
}

#[test]
fn statistics_tell_who_did_what() {
    let mut game = game(Kind::Shrike, Kind::Kiln);
    let id = me(&game);
    let foe = game.world.commander(1).unwrap();
    let mut seen = Observer::new(0);
    let mut known = Known::default();
    // Bring them together, and let one side win.
    let middle = game.world.map().size() * 0.5;
    walk(&mut game, middle - vec2(8.0, 0.0));
    let command = Command::Move {
        ids: vec![foe],
        target: middle + vec2(8.0, 0.0),
        queue: false,
        attack: false,
    };
    game.apply(1, command);
    run(&mut game, 14.0);
    for _ in 0..5 {
        game.world.spawn(Kind::Tank, 2, middle);
    }
    let command = Command::Attack {
        ids: vec![id],
        target: foe,
    };
    game.apply(0, command);
    let at = game.world.position(foe);
    game.world.cast(id, Ability::Lance, at);
    let mut left = 60.0;
    while game.world.is_alive(foe) && left > 0.0 {
        run(&mut game, 0.1);
        left -= 0.1;
    }
    let (mine, theirs) = (*game.world.tally(0), *game.world.tally(1));
    assert_eq!((mine.kills, theirs.deaths), (1, 1), "{mine:?}");
    assert_eq!(mine.casts, [1, 0, 0, 0]);
    assert!(mine.damage[0] > 100.0 && mine.damage[ATTACK as usize] > 100.0);
    assert!(mine.to_commanders <= theirs.taken + 1.0);

    for _ in 0..31 {
        game.step();
        known.apply(seen.observe(&game, 0.0));
    }
    assert_eq!(known.stats.len(), 2);
    assert_eq!(known.stats[0].tally.kills, 1);
}
