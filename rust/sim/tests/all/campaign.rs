use hb_sim::glam::vec2;
use hb_sim::{
    Ability, Command, Company, Gift, Gifts, Kind, Match, Mission, MissionId, Mode, Status,
    TICK_RATE, UnitId,
};

fn mission(id: MissionId, gifts: &[Gift]) -> Match {
    let bits = gifts.iter().fold(0, |bits, &gift| bits | 1 << gift as u8);
    let gifts = Gifts(bits);
    let company = Company::default();
    Match::new(Mission { id, gifts, company }.setup())
}

fn run(game: &mut Match, seconds: f32) {
    for _ in 0..(seconds * TICK_RATE as f32) as u32 {
        game.step();
    }
}

fn find(game: &Match, team: u8, kind: Kind) -> Vec<UnitId> {
    let world = &game.world;
    let ids = world.ids().iter().copied();
    ids.filter(|&id| world.team(id) == team && world.kind(id) == kind)
        .collect()
}

#[test]
fn at_the_ford_the_road_protects_the_core_and_paragon_comes_late() {
    let mut game = mission(MissionId::Ford, &[]);
    assert_eq!(find(&game, 1, Kind::Bastion).len(), 2);
    run(&mut game, 1.5);
    assert!(game.world.is_core_guarded(1));
    assert!(game.world.commander(0).is_some() && game.world.commander(1).is_none());
    assert_eq!(
        find(&game, 1, Kind::Bastion).len(),
        2,
        "no guards at the Core"
    );
    run(&mut game, 60.0);
    assert!(game.world.commander(1).is_some());
}

#[test]
fn a_ford_without_bastions_leaves_the_core_open() {
    // The bot does not win every match.
    for seed in 1..=6 {
        let mut game = mission(MissionId::Ford, &[]);
        game.seed(seed);
        game.replace_by_bot(0);
        for _ in 0..15 * 60 {
            run(&mut game, 1.0);
            if find(&game, 1, Kind::Bastion).is_empty() {
                run(&mut game, 1.1);
                assert!(!game.world.is_core_guarded(1));
                return;
            }
            if game.winner().is_some() {
                break;
            }
        }
    }
    panic!("the bot never broke through");
}

#[test]
fn whoever_builds_nothing_loses_the_night() {
    let mut game = mission(MissionId::Night, &[]);
    assert_eq!(game.setup().mode, Mode::Defense);
    assert!(find(&game, 1, Kind::Core).is_empty());
    assert!((game.next_wave().unwrap() - 40.0).abs() < 0.1);
    run(&mut game, 41.0);
    assert_eq!(game.mission().unwrap().wave, 1);
    for _ in 0..10 * 60 {
        run(&mut game, 1.0);
        if let Some(winner) = game.winner() {
            assert_eq!(winner, 1);
            return;
        }
    }
    panic!("the waves never took the Core");
}

#[test]
fn turrets_can_be_built_in_the_night_but_no_factories() {
    let mut game = mission(MissionId::Night, &[]);
    let at = game.world.map().core(0) + vec2(26.0, 14.0);
    for kind in [Kind::Factory, Kind::Turret] {
        game.apply(0, Command::Build { kind, at });
    }
    run(&mut game, 12.0);
    // Two stand there from the start.
    assert_eq!(find(&game, 0, Kind::Turret).len(), 3);
    assert!(find(&game, 0, Kind::Factory).is_empty());
}

#[test]
fn the_wrecks_of_the_foundry_wait_and_an_army_is_there() {
    let mut game = mission(MissionId::Foundry, &[]);
    assert!(find(&game, 0, Kind::Bot).len() >= 10);
    let metal = |game: &Match| -> f32 { game.world.wrecks().iter().map(|w| w.metal).sum() };
    let before = metal(&game);
    assert!(before > 1000.0, "{before}");
    run(&mut game, 5.0);
    assert!(metal(&game) > before * 0.95);
}

#[test]
fn gifts_change_what_they_promise() {
    // Metal that Kiln has after some seconds among the wrecks.
    let reclaimed = |gifts: &[Gift]| {
        let mut game = mission(MissionId::Foundry, gifts);
        let me = game.world.commander(0).unwrap();
        let at = game.world.position(me);
        let start = game.world.metal(0);
        game.world.add_wreck(at + vec2(21.0, 0.0), 60.0, 100.0);
        game.world.add_wreck(at + vec2(3.0, 0.0), 60.0, 100.0);
        run(&mut game, 6.0);
        game.world.metal(0) - start
    };
    let plain = reclaimed(&[]);
    assert!(reclaimed(&[Gift::Maw]) > plain + 30.0);
    assert!(reclaimed(&[Gift::Thrift]) > plain + 10.0);

    let finished = |gifts: &[Gift]| {
        let mut game = mission(MissionId::Night, gifts);
        let at = game.world.position(game.world.commander(0).unwrap()) + vec2(30.0, 40.0);
        let kind = Kind::RepairPad;
        game.apply(0, Command::Build { kind, at });
        let mut ticks = 0;
        while find(&game, 0, kind).is_empty() {
            game.step();
        }
        let id = find(&game, 0, kind)[0];
        while game.world.build_progress(id) < 1.0 {
            game.step();
            ticks += 1;
        }
        ticks as f32 / TICK_RATE as f32
    };
    assert!((finished(&[]) - 8.0).abs() < 0.2);
    assert!((finished(&[Gift::Haste]) - 8.0 / 1.3).abs() < 0.2);
}

#[test]
fn the_children_follow_kiln_and_the_dead_ones_stay_away() {
    for id in [MissionId::Ford, MissionId::Night, MissionId::Foundry] {
        let company = Company {
            saved: 7,
            friends: 0b101,
        };
        let gifts = Gifts::default();
        let mut game = Match::new(Mission { id, gifts, company }.setup());
        let before = find(&game, 0, Kind::Bot).len();
        run(&mut game, 1.0);
        assert_eq!(find(&game, 0, Kind::Bot).len(), before + 7, "{id:?}");
        let kiln = game.world.commander(0).unwrap();
        let target = game.world.position(kiln) + vec2(30.0, 0.0);
        let ids = vec![kiln];
        game.apply(
            0,
            Command::Move {
                ids,
                target,
                queue: false,
                attack: false,
            },
        );
        run(&mut game, 8.0);
        let friends = game.mission().unwrap().friends;
        assert!(friends[1].is_none());
        for friend in [friends[0].unwrap(), friends[2].unwrap()] {
            let away = game.world.position(friend).distance(target);
            assert!(away < 16.0, "{id:?}: {away}");
        }
    }
}

#[test]
fn brood_spares_her_own_children() {
    let company = Company {
        saved: 0,
        friends: 0b111,
    };
    let (id, gifts) = (MissionId::Night, Gifts::default());
    let mut game = Match::new(Mission { id, gifts, company }.setup());
    // Nobody builds anything, and the waves reach the Core.
    while game.winner().is_none() && game.world.tick() < 400 * TICK_RATE {
        game.step();
    }
    assert_eq!(game.winner(), Some(1));
    let friends = game.mission().unwrap().friends;
    assert!(friends.iter().all(|friend| friend.is_some()), "{friends:?}");
}

#[test]
fn nothing_that_brood_does_holds_or_hurts_her_own_children() {
    let company = Company {
        saved: 0,
        friends: 0b111,
    };
    let (id, gifts) = (MissionId::Night, Gifts::default());
    let mut game = Match::new(Mission { id, gifts, company }.setup());
    game.step();
    let friends = game.mission().unwrap().friends.map(Option::unwrap);
    let kiln = game.world.commander(0).unwrap();
    let at = game.world.position(kiln);
    let brood = game.world.spawn(Kind::Brood, 1, at + vec2(14.0, 0.0));
    for _ in 0..8 {
        game.world.spawn(Kind::Drone, 1, at + vec2(11.0, 0.0));
    }
    for ability in [Ability::Web, Ability::Infest, Ability::Swarm] {
        game.world.cast(brood.unwrap(), ability, at);
    }
    let held = [
        Status::Slowed,
        Status::Rooted,
        Status::Stunned,
        Status::Infested,
    ];
    let mut suffered = [false; 4];
    for _ in 0..3 * TICK_RATE {
        game.step();
        for (suffered, status) in suffered.iter_mut().zip(held) {
            *suffered |= game.world.has_status(kiln, status);
            for friend in friends {
                assert!(!game.world.has_status(friend, status), "{status:?}");
                assert_eq!(game.world.health(friend), 1.0);
            }
        }
    }
    // Kiln stood in the same place.
    assert_eq!(suffered, [true, true, false, true]);
    assert!(game.world.health(kiln) < 1.0);
}

#[test]
fn only_the_metal_of_kiln_brings_squads_at_the_ford() {
    let mut game = mission(MissionId::Ford, &[]);
    game.apply(0, Command::Specialize(1));
    for player in [0, 1] {
        game.world.set_metal(player, 155.0);
    }
    run(&mut game, 11.0);
    // One for nothing and one for metal, and then the metal is enough for tanks.
    assert_eq!(find(&game, 0, Kind::Crucible).len(), 2);
    // One more tank is part of each full wave.
    assert_eq!(find(&game, 0, Kind::Tank).len(), 3);
    assert!(find(&game, 1, Kind::Tank).is_empty());
}
