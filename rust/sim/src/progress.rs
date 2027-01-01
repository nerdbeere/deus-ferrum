//! Levels of the commanders in Lanes matches: experience from everyone who dies nearby,
//! more strength with every level, a point for an ability, and a choice in the tree at some of
//! them. A team learns together, so all its players always have the same level.

use crate::combat::EffectKind;
use crate::kinds::Kind;
use crate::world::{UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

pub const MAX_LEVEL: u8 = 12;
/// Highest rank of the abilities on Q, W, E and R.
pub const MAX_RANKS: [u8; 4] = [4, 4, 4, 3];
/// Levels at which the ultimate can get its first, second and third rank.
pub const ULTIMATE_LEVELS: [u8; 3] = [6, 9, 12];

/// Per level, as a part of the first level's value.
const HEALTH_PER_LEVEL: f32 = 0.07;
const DAMAGE_PER_LEVEL: f32 = 0.06;
/// Less damage from units, per level.
const GRIT_PER_LEVEL: f32 = 0.04;
/// Per rank after the first.
const POWER_PER_RANK: f32 = 0.22;
const COOLDOWN_PER_RANK: f32 = 0.08;

/// The next rank of the abilities on Q, W and E needs so many more levels.
pub const LEVELS_PER_RANK: u8 = 2;

const XP_RADIUS: f32 = 42.0;
/// A team with more players meets more enemies, so each of them gets less.
const XP_COMPANY: f32 = 0.7;
/// Extra experience per level that a player is behind.
const UNDERDOG_XP: f32 = 0.15;
const COMMANDER_XP: f32 = 140.0;
const COMMANDER_XP_PER_LEVEL: f32 = 35.0;
/// For everyone in the team, wherever they are.
const BASTION_XP: f32 = 140.0;

/// The level that an ability with this rank needs for the next one. `None` at its highest rank.
pub fn level_for(slot: usize, rank: u8) -> Option<u8> {
    let level = match slot {
        3 => ULTIMATE_LEVELS.get(rank as usize).copied(),
        _ => Some(1 + LEVELS_PER_RANK * rank),
    };
    level.filter(|_| rank < MAX_RANKS[slot])
}

/// Experience from this level to the next.
fn needed(level: u8) -> f32 {
    220.0 + 230.0 * level as f32
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Progress {
    pub level: u8,
    /// Since the last level.
    pub xp: f32,
    /// 0 means that the player has not learned the ability yet.
    pub ranks: [u8; 4],
    /// For abilities, not spent yet.
    pub points: u8,
}

/// Without levels, a commander knows all abilities.
impl Default for Progress {
    fn default() -> Self {
        Self {
            level: 1,
            xp: 0.0,
            ranks: [1; 4],
            points: 0,
        }
    }
}

impl Progress {
    /// With levels, it starts without abilities. Each level gives one point, also the first.
    pub fn at_level(level: u8) -> Self {
        let level = level.clamp(1, MAX_LEVEL);
        Self {
            level,
            xp: 0.0,
            ranks: [0; 4],
            points: level,
        }
    }

    pub fn can_learn(&self, slot: usize) -> bool {
        self.points > 0 && level_for(slot, self.ranks[slot]).is_some_and(|from| self.level >= from)
    }

    /// How far it is to the next level, from 0 to 1.
    pub fn share(&self) -> f32 {
        if self.level >= MAX_LEVEL {
            1.0
        } else {
            self.xp / needed(self.level)
        }
    }

    /// Factors on what the commander has at level 1.
    pub fn health(&self) -> f32 {
        1.0 + HEALTH_PER_LEVEL * (self.level - 1) as f32
    }

    pub fn damage(&self) -> f32 {
        1.0 + DAMAGE_PER_LEVEL * (self.level - 1) as f32
    }

    /// Factor on the damage that the units of a wave do to the commander.
    pub fn against_units(&self) -> f32 {
        1.0 - GRIT_PER_LEVEL * (self.level - 1) as f32
    }

    /// Factors on what an ability does and on its cooldown.
    pub fn power(&self, slot: usize) -> f32 {
        1.0 + POWER_PER_RANK * self.ranks[slot].saturating_sub(1) as f32
    }

    pub fn cooldown(&self, slot: usize) -> f32 {
        1.0 - COOLDOWN_PER_RANK * self.ranks[slot].saturating_sub(1) as f32
    }

    /// Returns how many levels that was.
    fn gain(&mut self, xp: f32) -> u8 {
        let before = self.level;
        self.xp += xp;
        while self.level < MAX_LEVEL && self.xp >= needed(self.level) {
            self.xp -= needed(self.level);
            self.level += 1;
        }
        self.points += self.level - before;
        self.level - before
    }
}

impl World {
    pub fn progress(&self, player: usize) -> &Progress {
        &self.players[player].progress
    }

    /// Spend a point on an ability.
    pub fn learn(&mut self, player: usize, slot: usize) {
        let progress = &mut self.players[player].progress;
        if slot < MAX_RANKS.len() && progress.can_learn(slot) {
            progress.points -= 1;
            progress.ranks[slot] += 1;
        }
    }

    /// Factor on the damage, healing or duration of an ability; 1 at its first rank.
    pub fn ability_power(&self, player: usize, slot: usize) -> f32 {
        let player = &self.players[player];
        player.progress.power(slot) * player.strength.abilities[slot]
    }

    /// Health that this unit can have at most.
    pub(crate) fn full_health(&self, i: usize) -> f32 {
        let body = &self.bodies[i];
        let health = body.kind.stats().health;
        if body.kind.is_commander() {
            let owner = &self.players[body.owner as usize];
            health * owner.progress.health() * owner.strength.health
        } else {
            health * self.tier_bonus(i, crate::works::TIER_HEALTH)
        }
    }

    /// Someone of `team` died. The commanders of the other team learn from it.
    pub(crate) fn award(&mut self, kind: Kind, owner: u8, at: Vec2) {
        if !self.is_lanes {
            return;
        }
        let team = self.players[owner as usize].team;
        let xp = if kind.is_commander() {
            let level = self.players[owner as usize].progress.level;
            COMMANDER_XP + COMMANDER_XP_PER_LEVEL * level as f32
        } else if kind == Kind::Bastion {
            BASTION_XP
        } else {
            let cost = kind.production().or(kind.structure());
            cost.map_or(0.0, |cost| cost.metal.min(300.0))
        };
        let is_near = |id: UnitId| {
            let i = self.find(id);
            kind == Kind::Bastion || i.is_some_and(|i| self.position[i].distance(at) < XP_RADIUS)
        };
        let mut others = self.players.iter().filter(|player| player.team != team);
        if others.any(|player| player.commander.is_some_and(is_near)) {
            self.teach(1 - team, xp);
        }
    }

    /// Give experience to everyone in a team.
    pub(crate) fn teach(&mut self, team: u8, xp: f32) {
        let plays = |k: &usize| {
            let player = &self.players[*k];
            player.team == team && (player.commander.is_some() || player.respawn.is_some())
        };
        let students: Vec<usize> = (0..self.players.len()).filter(plays).collect();
        let each = xp / (1.0 + XP_COMPANY * (students.len() as f32 - 1.0).max(0.0));
        for player in students {
            self.learn_from(player, each);
        }
    }

    /// Give experience to a player. Those behind the average of their enemies learn faster.
    fn learn_from(&mut self, player: usize, xp: f32) {
        let me = &self.players[player];
        let enemies = self.players.iter().filter(|p| p.team != me.team);
        // The players without a commander stay at the first level.
        let enemies = enemies.filter(|p| p.commander.is_some() || p.progress.level > 1);
        let (sum, count) = enemies.fold((0.0, 0.0), |(sum, count), p| {
            (sum + p.progress.level as f32, count + 1.0)
        });
        let behind = sum / f32::max(count, 1.0) - me.progress.level as f32;
        let bonus = 1.0 + (UNDERDOG_XP * behind).clamp(0.0, 0.6);
        let before = me.progress.health();
        if self.players[player].progress.gain(xp * bonus) == 0 {
            return;
        }
        let gained = self.players[player].progress.health() - before;
        let commander = self.players[player].commander;
        if let Some(i) = commander.and_then(|id| self.find(id))
            && self.units[i].health > 0.0
        {
            let strength = self.players[player].strength.health;
            self.units[i].health += gained * self.bodies[i].kind.stats().health * strength;
            let (p, team) = (self.position[i], self.bodies[i].team);
            self.effect(EffectKind::Stoke, p, 0.4, 6.0, team);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hero::Ability;

    #[test]
    fn a_player_learns_one_ability_with_each_level_and_the_ultimate_from_level_6() {
        let mut w = World::new(crate::map::Map::new(40, 40, |_| false, |_| 0.0));
        w.players[0].progress = Progress::at_level(1);
        let learn = |w: &mut World, slot: usize| {
            let before = w.players[0].progress.ranks[slot];
            w.learn(0, slot);
            w.players[0].progress.ranks[slot] > before
        };
        assert!(learn(&mut w, 1));
        assert!(!(0..4).any(|slot| learn(&mut w, slot)), "one point");
        let next = |w: &mut World| {
            let progress = &mut w.players[0].progress;
            assert_eq!(progress.gain(needed(progress.level)), 1);
        };
        next(&mut w);
        assert!(!learn(&mut w, 1), "the second rank needs level 3");
        assert!(learn(&mut w, 0));
        for _ in 3..=5 {
            next(&mut w);
        }
        assert!(!learn(&mut w, 3), "too early");
        assert!(learn(&mut w, 2) && learn(&mut w, 1) && learn(&mut w, 1));
        next(&mut w);
        assert!(learn(&mut w, 3) && !learn(&mut w, 3));
        // Not enough for everything, so the player has to decide.
        w.players[0].progress.gain(1e6);
        let mut spent = 0;
        while let Some(slot) = (0..4).find(|&slot| w.players[0].progress.can_learn(slot)) {
            w.learn(0, slot);
            spent += 1;
        }
        let progress = w.players[0].progress;
        assert_eq!((spent, progress.points, progress.level), (6, 0, MAX_LEVEL));
        assert!(progress.ranks.iter().sum::<u8>() < MAX_RANKS.iter().sum());
        w.learn(0, 9);
    }

    #[test]
    fn ranks_improve_every_ability() {
        use crate::map::Map;
        // What each ability does within six seconds, on its first or its highest rank.
        let effect = |kind: Kind, slot: usize, is_best: bool| {
            let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
            let c = w.spawn(kind, 0, Vec2::new(40.0, 40.0)).unwrap();
            // Barrow cannot grab a giant.
            let victim = match (kind, slot) {
                (Kind::Barrow, 2) => Kind::Rampart,
                _ => Kind::Colossus,
            };
            let prey = w.spawn(victim, 1, Vec2::new(46.5, 40.0)).unwrap();
            // Unfinished, so it does not fight back.
            let k = w.slot(prey);
            w.units[k].build_left = 100.0;
            if is_best {
                w.players[0].progress.ranks[slot] = MAX_RANKS[slot];
            }
            w.step();
            let ability = Ability::of(kind)[slot];
            w.cast(c, ability, Vec2::new(46.5, 40.0));
            if ability == Ability::Banner {
                w.cast(c, ability, Vec2::ZERO);
            }
            let mut lasts = 0;
            for _ in 0..180 {
                w.step();
                lasts += (ability == Ability::LightWall && !w.zones().is_empty()) as u32;
                lasts += w.ids().iter().any(|&id| w.kind(id) == Kind::Scrap) as u32;
            }
            let drones = w.ids().iter().filter(|&&id| w.kind(id) == Kind::Drone);
            let made = if ability == Ability::Hive { 100 } else { 0 };
            w.tally(0).damage[slot] + (lasts + made * drones.count() as u32) as f32
        };
        for kind in Kind::COMMANDERS {
            for slot in 0..4 {
                // Nobody fell here that a miracle could bring back, or that is infested.
                if [(Kind::Paragon, 3), (Kind::Brood, 2)].contains(&(kind, slot)) {
                    continue;
                }
                let (first, last) = (effect(kind, slot, false), effect(kind, slot, true));
                assert!(
                    first > 0.0 && last > first * 1.1,
                    "{kind:?} {slot}: {first}, {last}"
                );
            }
        }
    }
}
