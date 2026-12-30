//! Endless battle for the tech demo: both teams keep getting reinforcements that attack
//! the other base. Team 1 is fully played by this; of team 0 it only sends new units.
//! Player 0 has to be in team 0 and player 1 in team 1.

use crate::bot::fight_as_commander;
use crate::kinds::Kind;
use crate::world::{TICK_RATE, UnitId, World};
use glam::Vec2;

const WAVE_INTERVAL: u32 = TICK_RATE * 2;
const WAVE_SIZE: usize = 260;

pub struct Battle {
    pub units_per_team: usize,
    started: bool,
}

/// Every group of 40 has the same mix.
fn mix(i: usize) -> Kind {
    match i % 40 {
        0..27 => Kind::Bot,
        27..34 => Kind::AntiArmor,
        34..38 => Kind::Tank,
        _ => Kind::Artillery,
    }
}

impl Battle {
    pub fn new(units_per_team: usize) -> Self {
        Self {
            units_per_team,
            started: false,
        }
    }

    pub fn update(&mut self, world: &mut World) {
        if !self.started {
            self.started = true;
            for team in 0..2 {
                self.open(world, team);
            }
        }
        if world.tick().is_multiple_of(WAVE_INTERVAL) {
            for team in 0..2 {
                self.reinforce(world, team);
            }
            self.command_enemy(world);
        }
        fight_as_commander(world, 1);
    }

    /// First armies, already on their way in several columns.
    fn open(&self, world: &mut World, team: usize) {
        let missing = self.units_per_team.saturating_sub(count(world, team));
        let columns = [40.0, 85.0, 171.0, 216.0];
        for y in columns {
            let ids = place(world, team, y, 62.0, missing / columns.len());
            attack(world, team, &ids);
        }
        let ids: Vec<UnitId> = (0..2)
            .filter_map(|i| {
                let at = mirrored(world, team, Vec2::new(70.0, 100.0 + 56.0 * i as f32));
                world.spawn(Kind::Colossus, team as u8, at)
            })
            .collect();
        attack(world, team, &ids);
    }

    fn reinforce(&self, world: &mut World, team: usize) {
        let missing = self.units_per_team.saturating_sub(count(world, team));
        if missing == 0 {
            return;
        }
        let mut ids = place(world, team, 128.0, 38.0, missing.min(WAVE_SIZE));
        let giants = of_team(world, team)
            .filter(|&id| world.kind(id) == Kind::Colossus)
            .count();
        if giants < 2 {
            let at = mirrored(world, team, Vec2::new(20.0, 105.0));
            ids.extend(world.spawn(Kind::Colossus, team as u8, at));
        }
        attack(world, team, &ids);
    }

    /// Units that lost their way or finished a fight go on.
    fn command_enemy(&self, world: &mut World) {
        let idle: Vec<UnitId> = of_team(world, 1)
            .filter(|&id| !world.is_moving(id) && world.kind(id).is_mobile())
            .collect();
        attack(world, 1, &idle);
    }
}

fn of_team(world: &World, team: usize) -> impl Iterator<Item = UnitId> {
    let ids = world.ids().iter().copied();
    ids.filter(move |&id| world.team(id) as usize == team)
}

fn count(world: &World, team: usize) -> usize {
    of_team(world, team).count()
}

/// Team 1 gets the same places, seen from the other side.
fn mirrored(world: &World, team: usize, p: Vec2) -> Vec2 {
    if team == 0 { p } else { world.map().size() - p }
}

/// A block of units, `y` in the middle and starting `x` meters from the team's edge.
fn place(world: &mut World, team: usize, y: f32, x: f32, count: usize) -> Vec<UnitId> {
    let rows = (count as f32).sqrt().ceil() as usize;
    (0..count)
        .filter_map(|i| {
            let offset = Vec2::new((i / rows) as f32, (i % rows) as f32 - rows as f32 * 0.5) * 1.4;
            let at = mirrored(world, team, Vec2::new(x, y) + offset);
            world.spawn(mix(i * 7), team as u8, at)
        })
        .collect()
}

/// Artillery follows on its own, so that it does not slow down everyone else.
fn attack(world: &mut World, team: usize, ids: &[UnitId]) {
    let target = world.map().base(1 - team);
    let (slow, fast): (Vec<_>, Vec<_>) = ids
        .iter()
        .partition(|&&id| matches!(world.kind(id), Kind::Artillery | Kind::Colossus));
    world.order_attack_move(&fast, target, false);
    world.order_attack_move(&slow, target, false);
}
