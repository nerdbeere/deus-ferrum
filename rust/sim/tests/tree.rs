//! Specializations: what they bring, what a change costs, and the forks of their trees.

use hb_sim::view::PlayerView;
use hb_sim::{
    Command, DT, FORKS, Kind, MapId, Match, Mode, RELIGHT_SECONDS, Rules, SQUADS, Seat, Setup,
    specializations,
};

fn game(commander: Kind, start_level: u8) -> Match {
    let seat = |team, commander| Seat {
        team,
        commander,
        bot: None,
    };
    let mut game = Match::new(Setup {
        mode: Mode::Lanes,
        map: MapId::OneLane,
        fog: false,
        rules: Rules {
            start_level,
            ..Rules::default()
        },
        mission: None,
        seats: vec![seat(0, commander), seat(1, Kind::Kiln)],
    });
    // Nothing but the basic wave.
    let (kind, count) = (Kind::Bot, 0);
    game.apply(0, Command::Order { kind, count });
    game
}

fn run(game: &mut Match, seconds: f32) {
    for _ in 0..(seconds / DT).round() as usize {
        game.step();
    }
}

/// How many units of a kind the next wave brings.
fn next_wave(game: &mut Match, kind: Kind) -> usize {
    let world = |game: &Match| {
        let world = &game.world;
        let ids = world.ids().iter().copied();
        ids.filter(|&id| world.kind(id) == kind && world.team(id) == 0)
            .collect::<Vec<_>>()
    };
    let left = game.next_wave().unwrap();
    run(game, left - 2.0 * DT);
    let before = world(game);
    run(game, 4.0 * DT);
    world(game).iter().filter(|id| !before.contains(id)).count()
}

fn squad(kind: Kind) -> usize {
    let squad = SQUADS.iter().find(|squad| squad.kind == kind).unwrap();
    squad.count as usize
}

#[test]
fn every_specialization_brings_a_free_squad_of_its_own_unit() {
    for saint in Kind::COMMANDERS {
        for (k, one) in specializations(saint).into_iter().enumerate() {
            let mut game = game(saint, 1);
            game.world.set_metal(0, 0.0);
            game.apply(0, Command::Specialize(k as u8));
            assert_eq!(PlayerView::new(&game.world, 0).specialization, k as u8 + 1);
            let size = squad(one.unit);
            assert_eq!(next_wave(&mut game, one.unit), size, "{:?}", one.unit);
            // More of them cost metal.
            let (kind, count) = (one.unit, 1);
            game.apply(0, Command::Order { kind, count });
            let income = PlayerView::new(&game.world, 0).income;
            game.world.set_metal(0, 500.0);
            assert_eq!(next_wave(&mut game, kind), 2 * size, "{kind:?}");
            assert!(game.world.metal(0) < 480.0 + 21.0 * income);
        }
    }
}

#[test]
fn a_fork_opens_with_the_level_and_takes_one_choice() {
    for (k, level) in FORKS.into_iter().enumerate() {
        let mut game = game(Kind::Kiln, level);
        let choose = |game: &mut Match, fork: usize, option| {
            let fork = fork as u8;
            game.apply(0, Command::Choose { fork, option });
            PlayerView::new(&game.world, 0).choices
        };
        assert_eq!(choose(&mut game, 0, 0), [0; 4], "without a specialization");
        game.apply(0, Command::Specialize(0));
        assert_eq!(game.world.open_fork(0), Some(0));
        let mut expected = [0; 4];
        for fork in 0..FORKS.len() {
            if fork <= k {
                expected[fork] = 2;
            }
            assert_eq!(choose(&mut game, fork, 1), expected, "level {level}");
            assert_eq!(choose(&mut game, fork, 0), expected, "once and for all");
        }
        assert_eq!(choose(&mut game, 9, 0), expected);
        assert_eq!(game.world.open_fork(0), None);
    }
}

#[test]
fn a_choice_can_bring_more_units() {
    let mut game = game(Kind::Brood, 4);
    game.apply(0, Command::Specialize(0));
    let (own, bots) = (
        next_wave(&mut game, Kind::Hatchery),
        next_wave(&mut game, Kind::Bot),
    );
    // More hatcheries, and five more bots.
    let pairs = [(0, 1), (1, 0)];
    for (fork, option) in pairs {
        game.apply(0, Command::Choose { fork, option });
    }
    assert_eq!(next_wave(&mut game, Kind::Hatchery), own + 1);
    assert!(next_wave(&mut game, Kind::Bot) >= bots + 5);
}

#[test]
fn a_change_costs_all_choices_and_a_minute_without_own_units() {
    let mut game = game(Kind::Toll, 4);
    let [first, second, _] = specializations(Kind::Toll).map(|one| one.unit);
    let order = |game: &mut Match, kind| {
        game.apply(0, Command::Order { kind, count: 1 });
        let army = PlayerView::new(&game.world, 0).army;
        let squads = SQUADS.iter().zip(army.0);
        squads
            .filter(|(squad, _)| squad.is_own)
            .map(|(_, n)| n)
            .sum::<u8>()
    };
    game.apply(0, Command::Specialize(0));
    assert_eq!(game.world.relight_seconds(0), 0.0, "the first one is free");
    let (fork, option) = (0, 0);
    game.apply(0, Command::Choose { fork, option });
    assert_eq!((order(&mut game, second), order(&mut game, first)), (0, 1));
    game.apply(0, Command::Specialize(0));
    assert_eq!(PlayerView::new(&game.world, 0).choices[0], 1, "no change");

    game.apply(0, Command::Specialize(1));
    let me = PlayerView::new(&game.world, 0);
    assert_eq!((me.specialization, me.choices), (2, [0; 4]));
    assert!((me.relight - RELIGHT_SECONDS as f32).abs() < 0.01);
    assert_eq!(order(&mut game, second), 0);
    game.apply(0, Command::Choose { fork, option });
    game.apply(0, Command::Specialize(2));
    let me = PlayerView::new(&game.world, 0);
    assert_eq!(
        (me.specialization, me.choices),
        (2, [0; 4]),
        "it has to wait"
    );
    for _ in 0..3 {
        assert_eq!(next_wave(&mut game, second), 0);
    }
    assert!(game.world.relight_seconds(0) > 0.0);
    let left = game.world.relight_seconds(0);
    run(&mut game, left + DT);
    assert_eq!(order(&mut game, second), 1);
    game.world.set_metal(0, 0.0);
    game.apply(0, Command::Choose { fork, option });
    assert_eq!(PlayerView::new(&game.world, 0).choices[0], 1);
    assert!(next_wave(&mut game, second) >= squad(second));
    assert_eq!(next_wave(&mut game, first), 0);
}
