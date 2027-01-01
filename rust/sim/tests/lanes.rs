//! Levels, works and aircraft of Lanes matches.

use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::PlayerView;
use hb_sim::{
    ARMY, Ability, Command, DT, Kind, MapId, Match, Mode, Seat, Setup, Skill, UnitId, WORKS, World,
    max_tier,
};

fn game(mode: Mode, is_bot: bool) -> Match {
    let seat = |team| Seat {
        team,
        commander: Kind::Kiln,
        bot: is_bot.then_some(Skill::Hard),
    };
    let mut game = Match::new(Setup {
        mode,
        map: MapId::OneLane,
        fog: false,
        rules: Default::default(),
        mission: None,
        seats: vec![seat(0), seat(1)],
    });
    game.apply(0, Command::AutoAttack(true));
    run(&mut game, 0.1);
    go_to_base(&mut game);
    game
}

/// From the sanctuary to the front of the Core, where these tests take place.
fn go_to_base(game: &mut Match) {
    for player in 0..2 {
        let Some(id) = game.world.commander(player) else {
            continue;
        };
        let base = game.world.map().base(player);
        game.world.order_move(&[id], base, false);
    }
    run(game, 7.0);
}

fn run(game: &mut Match, seconds: f32) {
    for _ in 0..(seconds / DT) as usize {
        game.step();
    }
}

fn units(world: &World, kind: Kind, team: u8) -> Vec<UnitId> {
    let ids = world.ids().iter().copied();
    ids.filter(|&id| world.kind(id) == kind && world.team(id) == team)
        .collect()
}

/// Lets an enemy die next to the commander of player 0.
fn kill_near(game: &mut Match, kind: Kind) {
    let me = game.world.commander(0).unwrap();
    let at = game.world.position(me) + vec2(14.0, 16.0);
    let victim = game.world.spawn(kind, 3, at).unwrap();
    for k in 0..12 {
        game.world
            .spawn(Kind::Tank, 2, at + Vec2::from_angle(k as f32 * 0.52) * 7.0);
    }
    while game.world.is_alive(victim) {
        run(game, 0.1);
    }
    for id in units(&game.world, Kind::Tank, 0) {
        game.world.order_stop(&[id]);
    }
}

#[test]
fn enemies_that_die_nearby_make_a_commander_stronger() {
    let mut game = game(Mode::Lanes, false);
    let me = game.world.commander(0).unwrap();
    let before = PlayerView::new(&game.world, 0);
    while game.world.progress(0).level < 2 {
        kill_near(&mut game, Kind::RadarTower);
    }
    let after = PlayerView::new(&game.world, 0);
    assert!(after.full_health > before.full_health * 1.05);
    assert!(
        game.world.health(me) > 0.99,
        "the new health is there at once"
    );
    assert_eq!(game.world.progress(1).level, 1, "far away");

    assert_eq!(after.progress.points(), 2, "one from the start");
    let at = game.world.position(me) + vec2(10.0, 0.0);
    game.world.cast(me, Ability::SlagShot, at);
    assert_eq!(game.world.cooldowns(0)[0], 0.0, "not learned yet");
    game.apply(0, Command::Learn { slot: 3 });
    assert_eq!(game.world.progress(0).ranks, [0; 4], "too early");
    game.apply(0, Command::Learn { slot: 0 });
    game.apply(0, Command::Learn { slot: 0 });
    game.apply(0, Command::Learn { slot: 200 });
    assert_eq!(game.world.progress(0).ranks, [2, 0, 0, 0]);
    game.world.cast(me, Ability::SlagShot, at);
    assert!(game.world.cooldowns(0)[0] < Ability::SlagShot.cooldown());
}

#[test]
fn a_better_rank_hurts_more() {
    let damage = |rank: usize| {
        let mut game = game(Mode::Lanes, false);
        while game.world.progress(0).level < rank as u8 {
            kill_near(&mut game, Kind::Colossus);
        }
        for _ in 1..rank {
            game.apply(0, Command::Learn { slot: 0 });
        }
        for id in units(&game.world, Kind::Tank, 0) {
            game.world.order_move(&[id], vec2(41.0, 5.0), false);
        }
        run(&mut game, 6.0);
        let me = game.world.commander(0).unwrap();
        let p = game.world.position(me);
        let target = game
            .world
            .spawn(Kind::Colossus, 3, p + vec2(26.0, 0.0))
            .unwrap();
        game.world.order_move(&[me], p + vec2(0.0, 0.1), false);
        let before = game.world.tally(0).damage[0];
        game.world.cast(me, Ability::SlagShot, p + vec2(26.0, 0.0));
        run(&mut game, 0.7);
        // Bastions and waves shoot at it as well.
        assert!(game.world.is_alive(target));
        game.world.tally(0).damage[0] - before
    };
    let (first, third) = (damage(1), damage(3));
    assert!(third > first * 1.2, "{first} {third}");
}

#[test]
fn there_are_no_levels_and_works_with_factories() {
    let mut game = game(Mode::Rts, false);
    kill_near(&mut game, Kind::Colossus);
    kill_near(&mut game, Kind::Colossus);
    assert_eq!(game.world.progress(0).level, 1);
    game.world.set_metal(0, 1000.0);
    let base = game.world.map().base(0);
    assert!(
        !game
            .world
            .can_build(0, Kind::BotWorks, base + vec2(0.0, 12.0))
    );
}

/// Has the commander build at the first free place next to its base.
fn build(game: &mut Match, kind: Kind) -> UnitId {
    let known = units(&game.world, kind, 0);
    let base = game.world.map().base(0);
    let places = (0..200).map(|k| base + Vec2::from_angle(k as f32 * 0.7) * (8.0 + k as f32 * 0.1));
    let at = places
        .into_iter()
        .find(|&at| game.world.can_build(0, kind, at))
        .expect("there is room");
    game.apply(0, Command::Build { kind, at });
    run(game, 3.0);
    let new = units(&game.world, kind, 0);
    *new.iter().find(|id| !known.contains(id)).expect("built")
}

fn works(game: &Match, player: usize, kind: Kind) -> UnitId {
    let mut own = game.world.works_of(player);
    own.find(|&id| game.world.kind(id) == kind).unwrap()
}

#[test]
fn everyone_starts_with_cold_works_and_nothing_can_be_built() {
    for map in [MapId::OneLane, MapId::TwoLanes, MapId::Duel] {
        let seat = |i: u8| Seat {
            team: i % 2,
            commander: Kind::Kiln,
            bot: None,
        };
        let mut game = Match::new(Setup {
            mode: Mode::Lanes,
            map,
            fog: false,
            rules: Default::default(),
            mission: None,
            seats: (0..10).map(seat).collect(),
        });
        run(&mut game, 0.1);
        game.world.set_metal(0, 5000.0);
        for player in 0..10 {
            for kind in WORKS {
                assert_eq!(game.world.tier(works(&game, player, kind)), 0);
            }
        }
        let base = game.world.map().base(0);
        for k in 0..100 {
            let at = base + Vec2::from_angle(k as f32 * 0.7) * (8.0 + k as f32 * 0.1);
            for kind in [Kind::Turret, Kind::RadarTower, Kind::BotWorks] {
                assert!(!game.world.can_build(0, kind, at));
            }
        }
    }
}

#[test]
fn works_add_their_units_to_every_wave() {
    let mut game = game(Mode::Lanes, false);
    game.world.set_metal(0, 1000.0);
    let tanks = works(&game, 0, Kind::TankWorks);
    let air = works(&game, 0, Kind::AirWorks);
    let first = game.world.upgrade_price(air).unwrap();
    game.apply(0, Command::UpgradeBuilding(tanks));
    assert!(game.world.upgrade_price(air).unwrap() > first);
    game.apply(0, Command::UpgradeBuilding(air));
    // The first wave leaves before they are finished.
    run(&mut game, 11.0);
    assert!(units(&game.world, Kind::Tank, 0).is_empty());
    run(&mut game, 20.0);
    assert_eq!(units(&game.world, Kind::Tank, 0).len(), 3);
    assert_eq!(units(&game.world, Kind::Wasp, 0).len(), 4);
    assert!(units(&game.world, Kind::Tank, 1).is_empty());
    assert_eq!(PlayerView::new(&game.world, 0).works, [0, 1, 1]);
}

#[test]
fn works_cannot_be_destroyed() {
    let mut game = game(Mode::Lanes, false);
    let mine = works(&game, 0, Kind::TankWorks);
    let at = game.world.position(mine);
    for k in 0..30 {
        let place = at + Vec2::from_angle(k as f32 * 0.2) * 9.0;
        game.world.spawn(Kind::Artillery, 3, place);
    }
    run(&mut game, 8.0);
    assert!(game.world.is_alive(mine) && game.world.health(mine) == 1.0);
}

#[test]
fn aircraft_go_over_walls_and_only_some_can_hit_them() {
    use hb_sim::Map;
    let world = || World::new(Map::new(120, 60, |p| (58.0..62.0).contains(&p.x), |_| 0.0));
    let mut w = world();
    let wasp = w.spawn(Kind::Wasp, 0, vec2(20.0, 30.0)).unwrap();
    w.order_move(&[wasp], vec2(100.0, 30.0), false);
    for _ in 0..(12.0 / DT) as usize {
        w.step();
    }
    assert!(w.position(wasp).distance(vec2(100.0, 30.0)) < 2.0);

    let fight = |kind: Kind, count: usize| {
        let mut w = world();
        let wasp = w.spawn(Kind::Wasp, 0, vec2(30.0, 30.0)).unwrap();
        for k in 0..count {
            w.spawn(kind, 1, vec2(42.0, 24.0 + k as f32 * 2.5));
        }
        let mut lowest = 1.0f32;
        for _ in 0..(8.0 / DT) as usize {
            w.step();
            if !w.is_alive(wasp) {
                return 0.0;
            }
            lowest = lowest.min(w.health(wasp));
        }
        lowest
    };
    assert_eq!(fight(Kind::Tank, 1), 1.0, "tanks cannot look up");
    assert_eq!(fight(Kind::Bot, 6), 0.0, "bots can");
    assert_eq!(fight(Kind::Bastion, 1), 0.0);
}

#[test]
fn bots_build_works_and_gain_levels() {
    let mut game = game(Mode::Lanes, true);
    run(&mut game, 60.0 * 8.0);
    for player in 0..2 {
        let me = PlayerView::new(&game.world, player);
        println!(
            "player {player}: level {} ranks {:?} works {:?} metal {} reclaimed {}",
            me.progress.level, me.progress.ranks, me.works, me.metal, me.reclaimed
        );
        assert!(me.progress.level >= 3, "level {}", me.progress.level);
        assert_eq!(me.progress.points(), 0);
        assert!(me.works.iter().sum::<u8>() >= 2, "{:?}", me.works);
    }
}

#[test]
fn works_can_be_upgraded() {
    let mut game = game(Mode::Lanes, false);
    game.world.set_metal(0, 50_000.0);
    let tanks = works(&game, 0, Kind::TankWorks);
    game.apply(1, Command::UpgradeBuilding(tanks));
    assert_eq!(game.world.tier(tanks), 0, "not theirs");
    game.apply(0, Command::UpgradeBuilding(tanks));
    game.apply(0, Command::UpgradeBuilding(tanks));
    assert_eq!(game.world.tier(tanks), 1, "still busy with the first");
    run(&mut game, 13.0);
    for tier in 2..=3 {
        game.apply(0, Command::UpgradeBuilding(tanks));
        run(&mut game, 13.0);
        assert_eq!(game.world.tier(tanks), tier);
    }
    let before = units(&game.world, Kind::Tank, 0);
    run(&mut game, 20.0);
    let mut new = units(&game.world, Kind::Tank, 0);
    new.retain(|id| !before.contains(id));
    assert_eq!(new.len(), 9, "three times the crew");
    for _ in 0..10 {
        game.apply(0, Command::UpgradeBuilding(tanks));
        run(&mut game, 13.0);
    }
    assert_eq!(game.world.tier(tanks), max_tier(Kind::TankWorks));
    assert_eq!(game.world.upgrade_price(tanks), None);

    // Only one of them gets to the last step.
    let bots = works(&game, 0, Kind::BotWorks);
    for _ in 0..6 {
        // It may have walked off to fight.
        go_to_base(&mut game);
        game.apply(0, Command::UpgradeBuilding(bots));
        run(&mut game, 13.0);
    }
    assert_eq!(game.world.tier(bots), 3);
    assert_eq!(game.world.upgrade_price(bots), None);
}

#[test]
fn works_are_only_improved_at_home() {
    let mut game = game(Mode::Lanes, false);
    game.world.set_metal(0, 50_000.0);
    let bots = works(&game, 0, Kind::BotWorks);
    let commander = game.world.commander(0).unwrap();
    let away = game.world.map().size() * 0.5;
    game.apply(
        0,
        Command::Move {
            ids: vec![commander],
            target: away,
            queue: false,
            attack: false,
        },
    );
    run(&mut game, 9.0);
    game.apply(0, Command::UpgradeBuilding(bots));
    assert_eq!(game.world.tier(bots), 0, "too far away");
    game.apply(0, Command::Recall);
    run(&mut game, 7.0);
    game.apply(0, Command::UpgradeBuilding(bots));
    assert_eq!(game.world.tier(bots), 1);
}

#[test]
fn an_upgraded_turret_is_stronger_and_costs_metal() {
    let damage = |upgrades: usize| {
        // Without bastions and waves, which would interfere.
        let mut game = game(Mode::Rts, false);
        game.world.set_metal(0, 5000.0);
        let turret = build(&mut game, Kind::Turret);
        run(&mut game, 9.0);
        for _ in 0..upgrades {
            let (metal, price) = (game.world.metal(0), game.world.upgrade_price(turret));
            game.apply(0, Command::UpgradeBuilding(turret));
            assert!(game.world.metal(0) <= metal - price.unwrap());
            run(&mut game, 9.0);
        }
        assert_eq!(game.world.health(turret), 1.0);
        game.apply(0, Command::AutoAttack(false));
        let place = game.world.position(turret) + Vec2::X * 20.0;
        game.world.spawn(Kind::Colossus, 1, place).unwrap();
        let before = game.world.tally(0).damage[ARMY as usize];
        run(&mut game, 3.0);
        game.world.tally(0).damage[ARMY as usize] - before
    };
    let (first, best) = (damage(0), damage(2));
    assert!(first > 0.0 && best > first * 1.5, "{first} {best}");
}

#[test]
fn a_player_without_metal_cannot_upgrade() {
    let mut game = game(Mode::Rts, false);
    game.world.set_metal(0, 5000.0);
    let turret = build(&mut game, Kind::Turret);
    run(&mut game, 9.0);
    game.world.set_metal(0, 10.0);
    game.apply(0, Command::UpgradeBuilding(turret));
    assert_eq!(game.world.tier(turret), 1);
}

fn go(game: &mut Match, player: usize, to: Vec2) {
    let id = game.world.commander(player).unwrap();
    let command = Command::Move {
        ids: vec![id],
        target: to,
        queue: false,
        attack: false,
    };
    game.apply(player, command);
}

#[test]
fn a_commander_wakes_the_sleeper_unless_an_enemy_stands_there() {
    let mut game = game(Mode::Lanes, false);
    game.apply(0, Command::AutoAttack(false));
    let place = game.world.sleeper().unwrap().position;
    let lane = game.world.map().size().y * 0.5;
    assert!((place.y - lane).abs() > 50.0, "away from the lane");
    let id = game.world.commander(0).unwrap();
    go(&mut game, 0, place);
    run(&mut game, 60.0);
    assert!(game.world.position(id).distance(place) < 3.0, "reachable");
    assert_eq!(game.world.sleeper().unwrap().claim, 0.0, "still asleep");
    go(&mut game, 1, place + vec2(4.0, 0.0));
    run(&mut game, 125.0);
    assert_eq!(game.world.sleeper().unwrap().claim, 0.0, "contested");
    assert_eq!(game.world.sleeper().unwrap().wait, 0.0);

    let far = game.world.map().base(1);
    go(&mut game, 1, far);
    run(&mut game, 6.0);
    let sleeper = game.world.sleeper().unwrap();
    assert!(sleeper.claim > 0.1 && sleeper.team == 0);
    let metal = game.world.metal(0);
    run(&mut game, 6.0);
    let next = game.world.sleeper().unwrap();
    assert!(next.wait > 100.0 && next.position != place, "it moves on");
    assert!(game.world.metal(0) > metal + 50.0);
    assert_eq!(game.world.tally(0).sleepers, 1);
    let giants = units(&game.world, Kind::Colossus, 0);
    assert_eq!(giants.len(), 1);
    // It joins the waves on the lane.
    run(&mut game, 40.0);
    if game.world.is_alive(giants[0]) {
        let y = game.world.position(giants[0]).y;
        assert!((y - lane).abs() < 40.0, "{y}");
    }
}

#[test]
fn kills_pay_and_more_so_against_the_strong() {
    let bounty = |victim_xp: usize| {
        let mut game = game(Mode::Lanes, false);
        for _ in 0..victim_xp {
            let at = game.world.position(game.world.commander(1).unwrap());
            let prey = game
                .world
                .spawn(Kind::Colossus, 2, at + vec2(9.0, 5.0))
                .unwrap();
            while game.world.is_alive(prey) {
                game.world.spawn(Kind::Tank, 3, at + vec2(4.0, 6.0));
                run(&mut game, 0.5);
            }
        }
        // Everyone else out of the way.
        let mut ids: Vec<UnitId> = game.world.ids().to_vec();
        ids.retain(|&id| game.world.kind(id).is_mobile());
        let (me, foe) = (
            game.world.commander(0).unwrap(),
            game.world.commander(1).unwrap(),
        );
        for id in ids {
            if id != me && id != foe {
                game.world.order_move(&[id], vec2(346.0, 170.0), false);
            }
        }
        let place = game.world.map().size() * vec2(0.5, 0.5);
        go(&mut game, 0, place - vec2(20.0, 0.0));
        go(&mut game, 1, place - vec2(10.0, 0.0));
        run(&mut game, 14.0);
        for k in 0..8 {
            game.world
                .spawn(Kind::Tank, 2, place + vec2(-20.0, k as f32 * 2.0));
        }
        let attack = Command::Attack {
            ids: vec![me],
            target: foe,
        };
        game.apply(0, attack);
        let mut metal = game.world.metal(0);
        for _ in 0..4000 {
            let before = game.world.tally(0).kills;
            let now = game.world.metal(0);
            game.step();
            if game.world.tally(0).kills > before {
                metal = game.world.metal(0) - now;
                break;
            }
        }
        assert_eq!(game.world.tally(0).kills, 1);
        metal
    };
    let (weak, strong) = (bounty(0), bounty(3));
    assert!(weak > 50.0 && strong > weak * 1.3, "{weak} {strong}");
}

#[test]
fn metal_is_worth_more_to_the_team_that_is_behind() {
    let mut game = game(Mode::Lanes, false);
    assert_eq!(game.world.underdog_bonus(0), 1.0);
    let at = game.world.position(game.world.commander(1).unwrap());
    for k in 0..12 {
        game.world
            .add_wreck(at + vec2(3.0, k as f32 - 6.0), 60.0, f32::INFINITY);
    }
    run(&mut game, 30.0);
    // A little, so that a lead still counts.
    let bonus = game.world.underdog_bonus(0);
    assert!(bonus > 1.1 && bonus < 1.3, "{bonus}");
    assert_eq!(game.world.underdog_bonus(1), 1.0);
}

#[test]
fn long_matches_end_for_whoever_got_further() {
    let mut game = game(Mode::Lanes, false);
    let core = game.world.map().core(1);
    let far = units(&game.world, Kind::Bastion, 1)
        .into_iter()
        .max_by(|&a, &b| {
            let distance = |id| game.world.position(id).distance(core);
            distance(a).total_cmp(&distance(b))
        })
        .unwrap();
    while game.world.is_alive(far) {
        let at = game.world.position(far) - vec2(14.0, 0.0);
        game.world.spawn(Kind::Colossus, 0, at);
        run(&mut game, 5.0);
    }
    for id in units(&game.world, Kind::Colossus, 0) {
        game.world.order_move(&[id], vec2(41.0, 5.0), false);
    }
    while game.winner().is_none() {
        run(&mut game, 10.0);
        assert!(game.world.tick() < 40 * 60 * hb_sim::TICK_RATE, "endless");
    }
    let minutes = game.world.tick() / (60 * hb_sim::TICK_RATE);
    println!("over after {minutes} minutes");
}

#[test]
fn everyone_finds_the_way_around_buildings() {
    use hb_sim::Map;
    for kind in [
        Kind::Kiln,
        Kind::Toll,
        Kind::Bot,
        Kind::Tank,
        Kind::Colossus,
    ] {
        for offset in [0.0, 0.01, -0.6, 1.5] {
            let mut w = World::new(Map::new(140, 80, |_| false, |_| 0.0));
            // One right in the way, and a row with gaps behind it.
            w.spawn(Kind::AirWorks, 0, vec2(50.0, 40.0));
            for k in 0..5 {
                w.spawn(Kind::BotWorks, 0, vec2(70.0, 21.0 + k as f32 * 9.5));
            }
            let unit = w.spawn(kind, 0, vec2(30.0, 40.0 + offset)).unwrap();
            let goal = vec2(100.0, 40.0);
            w.order_move(&[unit], goal, false);
            let direct = 70.0 / kind.stats().speed;
            for _ in 0..(direct * 1.6 / DT) as usize {
                w.step();
            }
            let left = w.position(unit).distance(goal);
            assert!(left < 1.5, "{kind:?} from {offset}: {left} m left");
        }
    }
}

#[test]
fn an_experimental_comes_once_with_the_next_wave() {
    let mut game = game(Mode::Lanes, false);
    game.world.set_metal(0, 1000.0);
    game.apply(0, Command::SendGiant(Kind::Breaker));
    game.apply(0, Command::SendGiant(Kind::Warden));
    assert_eq!(PlayerView::new(&game.world, 0).sent, Some(Kind::Breaker));
    assert_eq!(game.world.metal(0).round(), 780.0, "one at a time");
    run(&mut game, 11.0);
    assert_eq!(units(&game.world, Kind::Breaker, 0).len(), 1);
    assert_eq!(PlayerView::new(&game.world, 0).sent, None);
    run(&mut game, 20.0);
    assert!(units(&game.world, Kind::Breaker, 0).len() <= 1);
}
