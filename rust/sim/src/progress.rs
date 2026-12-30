//! Levels of the commanders in Lanes matches: experience from everyone who dies nearby,
//! more strength with every level, and a point each time to improve one ability.

use crate::combat::EffectKind;
use crate::kinds::Kind;
use crate::world::{UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

pub const MAX_LEVEL: u8 = 12;
/// Highest rank of the abilities on Q, W, E and R.
pub const MAX_RANKS: [u8; 4] = [4, 4, 4, 3];
/// Levels at which the ultimate can get its second and third rank.
pub const ULTIMATE_LEVELS: [u8; 2] = [6, 11];

/// Per level, as a part of the first level's value.
const HEALTH_PER_LEVEL: f32 = 0.07;
const DAMAGE_PER_LEVEL: f32 = 0.06;
/// Per rank after the first.
const POWER_PER_RANK: f32 = 0.22;
const COOLDOWN_PER_RANK: f32 = 0.08;

const XP_RADIUS: f32 = 42.0;
/// With company, everyone gets less, but together they get more.
const XP_COMPANY: f32 = 0.3;
const COMMANDER_XP: f32 = 140.0;
const COMMANDER_XP_PER_LEVEL: f32 = 35.0;
/// For everyone in the team, wherever they are.
const BASTION_XP: f32 = 140.0;

/// Experience from this level to the next.
fn needed(level: u8) -> f32 {
    150.0 + 100.0 * level as f32
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Progress {
    pub level: u8,
    /// Since the last level.
    pub xp: f32,
    pub ranks: [u8; 4],
}

impl Default for Progress {
    fn default() -> Self {
        Self {
            level: 1,
            xp: 0.0,
            ranks: [1; 4],
        }
    }
}

impl Progress {
    /// Points that are not spent yet.
    pub fn points(&self) -> u8 {
        self.level - 1 - self.ranks.iter().map(|rank| rank - 1).sum::<u8>()
    }

    pub fn can_learn(&self, slot: usize) -> bool {
        let rank = self.ranks[slot];
        self.points() > 0
            && rank < MAX_RANKS[slot]
            && (slot < 3 || self.level >= ULTIMATE_LEVELS[rank as usize - 1])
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

    /// Factors on what an ability does and on its cooldown.
    pub fn power(&self, slot: usize) -> f32 {
        1.0 + POWER_PER_RANK * (self.ranks[slot] - 1) as f32
    }

    pub fn cooldown(&self, slot: usize) -> f32 {
        1.0 - COOLDOWN_PER_RANK * (self.ranks[slot] - 1) as f32
    }

    /// Returns how many levels that was.
    fn gain(&mut self, xp: f32) -> u8 {
        let before = self.level;
        self.xp += xp;
        while self.level < MAX_LEVEL && self.xp >= needed(self.level) {
            self.xp -= needed(self.level);
            self.level += 1;
        }
        self.level - before
    }
}

impl World {
    pub fn progress(&self, player: usize) -> &Progress {
        &self.players[player].progress
    }

    /// Factor on the damage, healing or duration of an ability; 1 at its first rank.
    pub fn ability_power(&self, player: usize, slot: usize) -> f32 {
        self.players[player].progress.power(slot)
    }

    /// Health that this unit can have at most.
    pub(crate) fn full_health(&self, i: usize) -> f32 {
        let body = &self.bodies[i];
        let health = body.kind.stats().health;
        if body.kind.is_commander() {
            health * self.players[body.owner as usize].progress.health()
        } else {
            health
        }
    }

    /// Spend a point on an ability.
    pub fn learn(&mut self, player: usize, slot: usize) {
        let progress = &mut self.players[player].progress;
        if slot < 4 && progress.can_learn(slot) {
            progress.ranks[slot] += 1;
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
        let students: Vec<(usize, UnitId)> = self
            .players
            .iter()
            .enumerate()
            .filter(|(_, player)| player.team != team)
            .filter_map(|(k, player)| Some((k, player.commander?)))
            .filter(|&(_, id)| {
                kind == Kind::Bastion
                    || self
                        .find(id)
                        .is_some_and(|i| self.position[i].distance(at) < XP_RADIUS)
            })
            .collect();
        let count = students.len() as f32;
        let each = if kind == Kind::Bastion {
            xp
        } else {
            xp * (1.0 + XP_COMPANY * (count - 1.0)) / count
        };
        for (player, id) in students {
            let before = self.players[player].progress.health();
            if self.players[player].progress.gain(each) == 0 {
                continue;
            }
            let gained = self.players[player].progress.health() - before;
            if let Some(i) = self.find(id)
                && self.units[i].health > 0.0
            {
                self.units[i].health += gained * self.bodies[i].kind.stats().health;
                let (p, team) = (self.position[i], self.bodies[i].team);
                self.effect(EffectKind::Stoke, p, 0.4, 6.0, team);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_level_gives_a_point_and_the_last_ones_fill_all_ranks() {
        let mut progress = Progress::default();
        assert!(!progress.can_learn(0));
        assert_eq!(progress.gain(needed(1) + 1.0), 1);
        assert_eq!(progress.points(), 1);
        assert!(progress.can_learn(0) && !progress.can_learn(3), "too early");
        progress.gain(1e6);
        assert_eq!((progress.level, progress.points()), (MAX_LEVEL, 11));
        for (slot, most) in MAX_RANKS.into_iter().enumerate() {
            while progress.can_learn(slot) {
                progress.ranks[slot] += 1;
            }
            assert_eq!(progress.ranks[slot], most);
        }
        assert_eq!(progress.points(), 0);
    }
}
