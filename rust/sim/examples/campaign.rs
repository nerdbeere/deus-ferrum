//! Plays the missions of the campaign without a person, to see how long and how hard they are:
//! cargo run --release -p hb-sim --example campaign -- <0, 1 or 2> <gifts, one bit each> <saved>
//! The three children are there, unless <saved> is missing.
//!
//! A bot plays the first one. The others have simple players of their own: one builds turrets
//! around the Core and stays close to them, the other gathers an army and attacks with all of it.

use hb_sim::glam::{Vec2, vec2};
use hb_sim::view::PlayerView;
use hb_sim::{
    Ability, Command, Company, Gifts, Kind, Match, Mission, MissionId, TICK_RATE, UnitId,
};

fn main() {
    let mut arguments = std::env::args().skip(1).filter_map(|a| a.parse().ok());
    let id = [MissionId::Ford, MissionId::Night, MissionId::Foundry]
        [arguments.next().unwrap_or(0usize).min(2)];
    let gifts = Gifts(arguments.next().unwrap_or(0) as u8);
    let saved = arguments.next();
    let company = Company {
        saved: saved.unwrap_or(0) as u8,
        friends: if saved.is_some() { 0b111 } else { 0 },
    };
    let mut game = Match::new(Mission { id, gifts, company }.setup());
    if id == MissionId::Ford {
        game.replace_by_bot(0);
    }
    let mut builder = Builder::default();
    for second in 0..20 * 60 {
        for _ in 0..TICK_RATE {
            game.step();
        }
        match id {
            MissionId::Ford => {}
            MissionId::Night => builder.act(&mut game),
            MissionId::Foundry => lead(&mut game, second),
        }
        if second % 20 == 19 || game.winner().is_some() {
            show(&game, second + 1);
        }
        if let Some(winner) = game.winner() {
            println!("team {winner} wins");
            return;
        }
    }
}

fn show(game: &Match, second: u32) {
    let world = &game.world;
    let count = |team: u8, test: &dyn Fn(Kind) -> bool| {
        let ids = world.ids().iter();
        ids.filter(|&&id| world.team(id) == team && test(world.kind(id)))
            .count()
    };
    let side = |team: u8| {
        let core = world
            .ids()
            .iter()
            .find(|&&id| world.kind(id) == Kind::Core && world.team(id) == team);
        format!(
            "core {:3.0}% units {:3} turrets {:2} bastions {} level {} metal {:4.0} deaths {}",
            core.map_or(0.0, |&id| world.health(id) * 100.0),
            count(team, &|k| k.is_mobile() && !k.is_commander()),
            count(team, &|k| k == Kind::Turret),
            count(team, &|k| k == Kind::Bastion),
            PlayerView::new(world, team as usize).progress.level,
            world.metal(team as usize),
            world.tally(team as usize).deaths,
        )
    };
    let mission = game.mission().unwrap_or_default();
    println!(
        "{}:{:02}  {}  |  {}  |  wave {}/{} saint {:.2}",
        second / 60,
        second % 60,
        side(0),
        side(1),
        mission.wave,
        mission.waves,
        mission.saint
    );
}

/// What Kiln throws at an enemy. The hammer and the breath only reach close ones.
fn casts(target: Vec2, distance: f32) -> impl Iterator<Item = Command> {
    let abilities = [
        (Ability::SlagShot, f32::INFINITY),
        (Ability::Eruption, f32::INFINITY),
        (Ability::Hammer, Ability::Hammer.range()),
        (Ability::Breath, Ability::Breath.radius()),
    ];
    abilities
        .into_iter()
        .filter(move |&(_, reach)| distance < reach)
        .map(move |(ability, _)| Command::Cast { ability, target })
}

/// Gather at the wrecks, and attack with everyone as soon as there are enough.
fn lead(game: &mut Match, second: u32) {
    const ENOUGH: usize = 60;
    let world = &game.world;
    let core = world.map().core(0);
    let own = |test: &dyn Fn(Kind) -> bool| -> Vec<UnitId> {
        let ids = world.ids().iter().copied();
        ids.filter(|&id| world.owner(id) == 0 && test(world.kind(id)))
            .collect()
    };
    let factories = own(&|kind| kind == Kind::Factory);
    let army = own(&|kind| kind.is_mobile() && !kind.is_commander());
    let queued: usize = PlayerView::new(world, 0)
        .factories
        .iter()
        .flat_map(|factory| &factory.queue)
        .map(|&(_, count)| count as usize)
        .sum();
    let me = world.commander(0);
    let is_weak = me.is_some_and(|id| world.health(id) < 0.35);
    let mut commands = Vec::new();
    if factories.len() < 3 && world.metal(0) >= 220.0 {
        let kind = Kind::Factory;
        let places = [24.0, -24.0, 34.0, -34.0].map(|y| core + vec2(6.0, y));
        let free = places.into_iter().find(|&at| world.can_build(0, kind, at));
        commands.extend(free.map(|at| Command::Build { kind, at }));
    }
    if queued < factories.len() * 4 {
        for (kind, count) in [(Kind::Bot, 5), (Kind::Tank, 2), (Kind::AntiArmor, 1)] {
            commands.push(Command::Produce {
                factory: None,
                kind,
                count,
            });
        }
    }
    let gather = world.map().size() * 0.5 + vec2(-14.0, -58.0);
    let mut order = |ids: Vec<UnitId>, target: Vec2, attack: bool| {
        commands.push(Command::Move {
            ids,
            target,
            queue: false,
            attack,
        });
    };
    let target = if army.len() >= ENOUGH {
        world.map().core(1)
    } else {
        gather
    };
    if second.is_multiple_of(6) {
        order(army, target, true);
    }
    if let Some(me) = me
        && second.is_multiple_of(2)
    {
        order(
            vec![me],
            if is_weak { world.home(0) } else { target },
            !is_weak,
        );
        let near = world.ids().iter().copied();
        let foe = near
            .filter(|&id| world.team(id) == 1 && world.is_seen(0, id))
            .map(|id| world.position(id))
            .find(|p| p.distance(world.position(me)) < 22.0);
        if let Some(target) = foe {
            let distance = target.distance(world.position(me));
            commands.extend(casts(target, distance));
        }
    }
    for command in commands {
        game.apply(0, command);
    }
}

#[derive(Default)]
struct Builder {
    turrets: usize,
}

impl Builder {
    fn act(&mut self, game: &mut Match) {
        let world = &game.world;
        let Some(me) = world.commander(0) else { return };
        let (at, core) = (world.position(me), world.map().core(0));
        let own: Vec<UnitId> = world
            .ids()
            .iter()
            .copied()
            .filter(|&id| world.kind(id) == Kind::Turret && world.team(id) == 0)
            .collect();
        let metal = world.metal(0);
        if own.len() < 12 {
            // In two groups, one for each lane.
            let side = if self.turrets.is_multiple_of(2) {
                1.0
            } else {
                -1.0
            };
            let k = (self.turrets / 2 % 6) as f32;
            let at = core
                + vec2(
                    26.0 + (k % 3.0) * 6.0,
                    side * (14.0 + (k / 3.0).floor() * 7.0),
                );
            if metal >= 100.0 {
                if world.can_build(0, Kind::Turret, at) {
                    let kind = Kind::Turret;
                    game.apply(0, Command::Build { kind, at });
                }
                self.turrets += 1;
                return;
            }
        } else if metal > 160.0
            && let Some(&weakest) = own.iter().min_by_key(|&&id| world.tier(id))
        {
            game.apply(0, Command::UpgradeBuilding(weakest));
            return;
        }
        let foes = world.ids().iter().copied();
        let foe = foes
            .filter(|&id| world.team(id) == 1 && world.is_seen(0, id))
            .map(|id| world.position(id))
            .filter(|p| p.distance(core) < 75.0)
            .min_by(|a, b| a.distance(at).total_cmp(&b.distance(at)));
        let target = foe.unwrap_or(core + Vec2::new(28.0, 0.0));
        if foe.is_some() {
            for command in casts(target, at.distance(target)) {
                game.apply(0, command);
            }
        }
        if at.distance(target) > 6.0 {
            game.apply(
                0,
                Command::Move {
                    ids: vec![me],
                    target,
                    queue: false,
                    attack: true,
                },
            );
        }
    }
}
