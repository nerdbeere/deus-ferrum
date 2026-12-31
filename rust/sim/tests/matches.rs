use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::{Known, Observer, PlayerView};
use hb_sim::{
    Command, Kind, Map, MapId, Match, Mode, Rules, Seat, Setup, Skill, TICK_RATE, UnitId, World,
};

fn setup(mode: Mode, map: MapId, per_team: usize, is_bot: bool) -> Setup {
    let seats = (0..per_team * 2).map(|i| Seat {
        team: (i % 2) as u8,
        commander: Kind::COMMANDERS[i / 2 % 2],
        bot: is_bot.then_some(Skill::Hard),
    });
    Setup {
        mode,
        map,
        fog: true,
        rules: Default::default(),
        mission: None,
        seats: seats.collect(),
    }
}

fn run(game: &mut Match, seconds: f32) {
    for _ in 0..(seconds * TICK_RATE as f32) as u32 {
        game.step();
    }
}

fn units(game: &Match, player: usize, kind: Kind) -> Vec<UnitId> {
    let world = &game.world;
    let ids = world.ids().iter().copied();
    ids.filter(|&id| world.owner(id) as usize == player && world.kind(id) == kind)
        .collect()
}

fn with_factory() -> (Match, UnitId) {
    let mut game = Match::new(setup(Mode::Rts, MapId::OneLane, 1, false));
    let at = game.world.map().core(0) + vec2(4.0, 24.0);
    let kind = Kind::Factory;
    game.apply(0, Command::Build { kind, at });
    run(&mut game, 15.5);
    let factory = units(&game, 0, Kind::Factory)[0];
    (game, factory)
}

// ------------------------------------------------------------------- economy

#[test]
fn factories_only_go_up_near_the_own_core() {
    let mut game = Match::new(setup(Mode::Rts, MapId::OneLane, 1, false));
    let kind = Kind::Factory;
    let middle = game.world.map().size() * 0.5;
    let foreign = game.world.map().core(1) + vec2(-4.0, 24.0);
    for at in [middle, foreign, vec2(f32::NAN, 3.0)] {
        game.apply(0, Command::Build { kind, at });
    }
    assert!(units(&game, 0, Kind::Factory).is_empty());
}

#[test]
fn production_costs_metal_bit_by_bit_and_repeats() {
    let (mut game, factory) = with_factory();
    let kind = Kind::Tank;
    game.world.set_metal(0, 100.0);
    let factory = Some(factory);
    let count = 1;
    let repeat = true;
    game.apply(0, Command::Repeat { factory, repeat });
    game.apply(
        0,
        Command::Produce {
            factory,
            kind,
            count,
        },
    );
    run(&mut game, 2.0);
    // Half a tank paid, and 8 metal per second earned.
    let metal = game.world.metal(0);
    assert!((metal - (100.0 - 20.0 + 16.0)).abs() < 2.0, "{metal}");
    run(&mut game, 6.5);
    assert_eq!(units(&game, 0, Kind::Tank).len(), 2);
}

#[test]
fn production_slows_down_without_metal_and_canceling_pays_back() {
    let (mut game, factory) = with_factory();
    let factory = Some(factory);
    let kind = Kind::Tank;
    game.world.set_metal(0, 0.0);
    let count = 2;
    let order = Command::Produce {
        factory,
        kind,
        count,
    };
    game.apply(0, order);
    run(&mut game, 4.5);
    assert!(units(&game, 0, Kind::Tank).is_empty());
    run(&mut game, 1.0);
    assert_eq!(units(&game, 0, Kind::Tank).len(), 1);
    run(&mut game, 1.0);
    let before = game.world.metal(0);
    let cancel = Command::Cancel {
        factory,
        kind,
        count,
    };
    game.apply(0, cancel);
    assert!(game.world.metal(0) > before + 5.0);
    let me = PlayerView::new(&game.world, 0);
    assert!(me.factories[0].queue.is_empty());
}

#[test]
fn new_units_go_to_the_rally_point() {
    let (mut game, factory) = with_factory();
    let at = game.world.map().base(0) + vec2(20.0, -20.0);
    let rally = Command::Rally {
        factories: vec![factory],
        at,
        attack: false,
    };
    game.apply(0, rally);
    let produce = Command::Produce {
        factory: None,
        kind: Kind::Bot,
        count: 3,
    };
    game.apply(0, produce);
    run(&mut game, 14.0);
    let bots = units(&game, 0, Kind::Bot);
    assert_eq!(bots.len(), 3);
    assert!(
        bots.iter()
            .all(|&id| game.world.position(id).distance(at) < 4.0)
    );
}

#[test]
fn commanders_reclaim_wrecks_and_share_with_the_team() {
    let mut w = World::with_players(Map::new(160, 80, |_| false, |_| 0.0), &[0, 0, 1]);
    for player in 0..3 {
        w.set_metal(player, 0.0);
    }
    w.spawn(Kind::Kiln, 0, vec2(40.0, 40.0));
    w.spawn(Kind::Kiln, 1, vec2(44.0, 40.0));
    let far = w.spawn(Kind::Tank, 2, vec2(120.0, 40.0)).unwrap();
    w.add_wreck(vec2(42.0, 44.0), 80.0, f32::INFINITY);
    w.add_wreck(vec2(100.0, 44.0), 80.0, f32::INFINITY);
    let seconds = 5.0;
    for _ in 0..(seconds * TICK_RATE as f32) as u32 {
        w.step();
    }
    // 75% of 40 each, on top of the income.
    for player in 0..2 {
        let metal = w.metal(player) - 8.0 * seconds;
        assert!((metal - 30.0).abs() < 1.0, "{metal}");
    }
    assert!((w.bank(0) - 20.0 - 2.0 * seconds).abs() < 1.0);
    assert_eq!(w.wrecks().len(), 1, "too far away");
    assert!(w.is_alive(far));
}

#[test]
fn dead_units_leave_wrecks_that_decay() {
    let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
    let tank = w.spawn(Kind::Tank, 1, vec2(60.0, 40.0)).unwrap();
    for i in 0..12 {
        w.spawn(Kind::Tank, 0, vec2(44.0, 26.0 + 2.4 * i as f32));
    }
    while w.is_alive(tank) {
        w.step();
    }
    assert_eq!(w.wrecks().len(), 1);
    assert!((w.wrecks()[0].metal - 16.0).abs() < 0.1);
    for _ in 0..TICK_RATE * 46 {
        w.step();
    }
    assert!(w.wrecks().is_empty());
}

#[test]
fn core_upgrades_raise_everyones_income_and_can_be_canceled() {
    let mut game = Match::new(setup(Mode::Rts, MapId::TwoLanes, 2, false));
    game.apply(0, Command::Upgrade);
    run(&mut game, 1.0);
    let bank = |game: &Match| PlayerView::new(&game.world, 0).bank;
    assert!(
        PlayerView::new(&game.world, 0).upgrade.is_none(),
        "too poor"
    );
    // 250 per player from the trickle alone.
    run(&mut game, 251.0);
    let before = bank(&game);
    game.apply(0, Command::Upgrade);
    assert!(bank(&game) < 10.0);
    // Player 2 is the teammate.
    game.apply(2, Command::CancelUpgrade);
    assert!((bank(&game) - before).abs() < 0.1);
    game.apply(2, Command::Upgrade);
    run(&mut game, 5.5);
    game.apply(0, Command::CancelUpgrade);
    for (player, income) in [(0, 11.0), (2, 11.0), (1, 8.0)] {
        assert_eq!(PlayerView::new(&game.world, player).income, income);
    }
}

// ------------------------------------------------------------------- players

#[test]
fn players_only_command_their_own_units() {
    let mut game = Match::new(setup(Mode::Rts, MapId::TwoLanes, 2, false));
    let ally = game.world.commander(2).unwrap();
    let mine = game.world.commander(0).unwrap();
    let target = game.world.map().size() * 0.5;
    let ids = vec![ally, mine, mine, 4_000_000];
    let order = Command::Move {
        ids,
        target,
        queue: false,
        attack: false,
    };
    game.apply(0, order);
    game.step();
    assert!(game.world.is_moving(mine) && !game.world.is_moving(ally));
}

#[test]
fn ten_commanders_start_apart_from_each_other() {
    for map in MapId::ALL {
        let mut game = Match::new(setup(Mode::Rts, map, 5, false));
        run(&mut game, 1.0);
        let places: Vec<Vec2> = (0..10)
            .map(|p| game.world.position(game.world.commander(p).unwrap()))
            .collect();
        for (i, a) in places.iter().enumerate() {
            assert!(places[..i].iter().all(|b| a.distance(*b) > 3.0));
        }
    }
}

// ---------------------------------------------------------------------- maps

#[test]
fn maps_are_fair_connected_and_have_room_for_everything() {
    for id in MapId::ALL {
        let layout = id.layout();
        let map = layout.build();
        let size = map.size();
        for cell in 0..map.width * map.height {
            let twin = map.cell_at(size - map.cell_center(cell));
            assert_eq!(map.is_blocked(cell), map.is_blocked(twin), "{id:?}");
        }
        for team in 0..2 {
            let area = |p: Vec2| map.component(3, map.cell_at(p));
            let home = area(map.base(team));
            assert_ne!(home, 0);
            for lane in layout.lanes(team) {
                assert!(lane[0].distance(map.base(team)) < 1.0);
                assert_eq!(*lane.last().unwrap(), map.core(1 - team));
                for pair in lane[..lane.len() - 1].windows(2) {
                    assert!(
                        map.clear_line(pair[0], pair[1], 2.0),
                        "{id:?}: {pair:?} is blocked"
                    );
                }
            }
            for at in layout.bastions(team).into_iter().chain(layout.guards(team)) {
                assert_eq!(area(at), home, "{id:?}: no room for a bastion at {at}");
            }
        }
    }
}

// --------------------------------------------------------------------- modes

/// Bots play for a while. Everybody has to reclaim, and nobody may win right away.
fn play(mode: Mode, map: MapId, per_team: usize, minutes: f32) -> Match {
    let mut game = Match::new(setup(mode, map, per_team, true));
    run(&mut game, minutes * 60.0);
    assert_eq!(game.winner(), None);
    for team in 0..2 {
        let players = (0..per_team * 2).filter(|p| p % 2 == team);
        let reclaimed = players.map(|p| PlayerView::new(&game.world, p).reclaimed);
        let reclaimed: f32 = reclaimed.sum();
        assert!(reclaimed > 100.0, "team {team} reclaimed only {reclaimed}");
    }
    game
}

#[test]
fn bots_build_and_fight_in_factory_mode() {
    let mut game = play(Mode::Rts, MapId::OneLane, 1, 6.0);
    // An army can be dead at any moment, but the factories make a new one.
    let mut most = [0; 2];
    for _ in 0..60 {
        run(&mut game, 1.0);
        for (player, most) in most.iter_mut().enumerate() {
            *most = units(&game, player, Kind::Bot).len().max(*most);
        }
    }
    for (player, most) in most.into_iter().enumerate() {
        assert!(!units(&game, player, Kind::Factory).is_empty());
        assert!(most > 3, "player {player} has only {most} bots");
    }
}

/// In about one of 40 matches, all bastions still stand after this time. Three such matches in a
/// row are no accident.
#[test]
fn waves_wear_down_the_fortifications() {
    let holds = |seed: u32| {
        let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, true));
        game.seed(seed);
        let ends = 12 * 60 * TICK_RATE;
        while game.winner().is_none() && game.world.tick() < ends {
            game.step();
        }
        let ids = game.world.ids().iter();
        let left = ids.filter(|&&id| game.world.kind(id) == Kind::Bastion);
        game.winner().is_none() && left.count() == 8
    };
    assert!(!(1..4).all(holds), "all bastions still stand");
}

#[test]
fn six_bots_play_on_two_lanes() {
    play(Mode::Lanes, MapId::TwoLanes, 3, 5.0);
    play(Mode::Rts, MapId::TwoLanes, 3, 5.0);
}

#[test]
fn losing_the_core_ends_the_match() {
    let mut game = Match::new(setup(Mode::Rts, MapId::OneLane, 1, false));
    let core = game.world.map().core(1);
    for i in 0..60 {
        let at = core + vec2(-14.0 - (i / 10) as f32 * 2.2, (i % 10) as f32 * 2.2 - 10.0);
        game.world.spawn(Kind::Tank, 0, at);
    }
    let ids = units(&game, 0, Kind::Tank);
    let order = Command::Move {
        ids,
        target: core,
        queue: false,
        attack: true,
    };
    game.apply(0, order);
    run(&mut game, 60.0);
    assert_eq!(game.winner(), Some(0));
    // Behind the result, everything stands still.
    let end = game.world.tick();
    assert!(game.is_over());
    run(&mut game, 5.0);
    assert_eq!(game.world.tick(), end);
}

/// Destroys all bastions of the eastern team that are at most `reach` away from its Core.
fn raze_bastions(game: &mut Match, reach: f32) {
    let core = game.world.map().core(1);
    for id in units(game, 3, Kind::Bastion) {
        let at = game.world.position(id);
        if at.distance(core) > reach {
            continue;
        }
        while game.world.is_alive(id) {
            game.world.spawn(Kind::Colossus, 0, at + vec2(-12.0, 0.0));
            run(game, 4.0);
        }
    }
    for id in units(game, 0, Kind::Colossus) {
        let home = game.world.map().base(0);
        let command = Command::Move {
            ids: vec![id],
            target: home,
            queue: false,
            attack: false,
        };
        game.apply(0, command);
    }
}

#[test]
fn a_core_is_safe_until_its_guards_fall_and_only_they_return() {
    let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, false));
    run(&mut game, 0.1);
    let core = units(&game, 3, Kind::Core)[0];
    let place = game.world.position(core);
    let all = units(&game, 3, Kind::Bastion).len();
    assert!(game.world.is_core_guarded(1));
    // Right next to the Core, but only its guards get hurt.
    let tank = game
        .world
        .spawn(Kind::Tank, 0, place + vec2(-10.0, 0.0))
        .unwrap();
    let order = Command::Attack {
        ids: vec![tank],
        target: core,
    };
    game.apply(0, order);
    run(&mut game, 3.0);
    assert_eq!(game.world.health(core), 1.0);

    raze_bastions(&mut game, 30.0);
    run(&mut game, 0.1);
    assert!(!game.world.is_core_guarded(1) && game.world.is_core_guarded(0));
    assert_eq!(units(&game, 3, Kind::Bastion).len(), all - 2);
    let left = game.guard_return(1).unwrap();
    assert!((60.0..120.1).contains(&left), "{left}");
    game.world.spawn(Kind::Tank, 0, place + vec2(-10.0, 3.0));
    run(&mut game, 5.0);
    assert!(game.world.health(core) < 1.0, "open now");
}

#[test]
fn the_guards_of_the_core_return_while_the_lanes_hold() {
    let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, false));
    game.apply(1, Command::AutoAttack(true));
    run(&mut game, 0.1);
    let core = game.world.map().core(1);
    raze_bastions(&mut game, 30.0);
    // Out of the way, not along the lane, or they break the bastions there as well.
    let ids = units(&game, 0, Kind::Colossus);
    let command = Command::Move {
        ids,
        target: vec2(core.x, 8.0),
        queue: false,
        attack: false,
    };
    game.apply(0, command);
    // Not while anyone is left to keep them down.
    let place = MapId::OneLane.layout().guards(1)[0];
    let mut keeper = game.world.spawn(Kind::Bot, 0, place).unwrap();
    for _ in 0..3600 {
        if !game.world.is_alive(keeper) {
            keeper = game.world.spawn(Kind::Bot, 0, place).unwrap();
        }
        game.step();
        assert!(!game.world.is_core_guarded(1), "guarded");
        assert_eq!(game.winner(), None);
    }
    assert!(!game.world.is_broken(1), "its lane still stands");
    // Defenders drive them away.
    for k in 0..14 {
        let at = place + Vec2::from_angle(k as f32 * 0.45) * 12.0;
        game.world.spawn(Kind::Colossus, 3, at);
    }
    for _ in 0..125 {
        run(&mut game, 1.0);
        if game.world.is_core_guarded(1) {
            break;
        }
    }
    assert!(game.world.is_core_guarded(1));
    let back = units(&game, 3, Kind::Bastion);
    let near = |id: &UnitId| game.world.position(*id).distance(core) < 20.0;
    assert!(back.iter().any(near));
}

#[test]
fn reclaimed_metal_makes_the_next_wave_bigger() {
    let wave = |metal: f32| {
        let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, false));
        let me = game.world.commander(0).unwrap();
        let at = game.world.position(me);
        for i in 0..4 {
            game.world
                .add_wreck(at + vec2(3.0, i as f32), metal, f32::INFINITY);
        }
        run(&mut game, 10.5);
        // The extra players after the two real ones own the waves.
        units(&game, 2, Kind::Bot).len()
    };
    assert!(wave(110.0) > wave(1.0));
}

// ---------------------------------------------------------------------- view

#[test]
fn updates_add_up_to_what_the_team_sees() {
    let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, true));
    let mut observer = Observer::new(0);
    let mut known = Known::default();
    let mut hidden = 0;
    for tick in 0..TICK_RATE * 90 {
        game.step();
        known.apply(observer.observe(&game, 0.0));
        if tick % 45 != 0 {
            continue;
        }
        let world = &game.world;
        let mut seen: Vec<UnitId> = world.ids().to_vec();
        seen.retain(|&id| world.is_seen(0, id));
        hidden += world.len() - seen.len();
        assert_eq!(seen.len(), known.units.len());
        for id in seen {
            let unit = known.unit(id).expect("visible units are known");
            assert!(unit.position.get().distance(world.position(id)) < 0.02);
            assert_eq!((unit.kind, unit.team), (world.kind(id), world.team(id)));
            assert!((unit.health() - world.health(id)).abs() < 0.01);
        }
    }
    assert!(hidden > 0, "the fog hides something");
}

#[test]
fn rules_decide_what_can_be_built() {
    for (turrets, repair_pads) in [(true, true), (false, true), (true, false)] {
        let mut setup = setup(Mode::Rts, MapId::OneLane, 1, false);
        setup.rules = Rules {
            turrets,
            repair_pads,
            ..Rules::default()
        };
        let mut game = Match::new(setup);
        run(&mut game, 0.1);
        game.world.set_metal(0, 1000.0);
        let at = game.world.map().base(0) + vec2(6.0, 14.0);
        assert_eq!(game.world.can_build(0, Kind::Turret, at), turrets);
        assert_eq!(game.world.can_build(0, Kind::RepairPad, at), repair_pads);
        assert!(game.world.can_build(0, Kind::RadarTower, at));
    }
}

#[test]
fn a_broken_lane_brings_the_end() {
    let mut game = Match::new(setup(Mode::Lanes, MapId::OneLane, 1, false));
    game.apply(1, Command::AutoAttack(true));
    run(&mut game, 0.1);
    assert!(!game.world.is_broken(1));
    raze_bastions(&mut game, 500.0);
    run(&mut game, 1.1);
    assert!(game.world.is_broken(1) && !game.world.is_broken(0));
    raze_bastions(&mut game, 30.0);
    // The attackers have left, and still nothing returns.
    for _ in 0..130 {
        assert!(!game.world.is_core_guarded(1));
        assert_eq!(game.guard_return(1), None);
        run(&mut game, 1.0);
        if game.winner().is_some() {
            return;
        }
    }
    assert!(units(&game, 3, Kind::Bastion).is_empty());
    // The attackers get a Colossus with every wave.
    let crew = 2;
    let giants = units(&game, crew, Kind::Colossus).len();
    assert!(giants >= 2, "{giants}");
}
