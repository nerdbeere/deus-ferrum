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

const XP_RADIUS: f32 = 42.0;
/// With company, everyone gets less, but together they get more.
const XP_COMPANY: f32 = 0.3;
/// Extra experience per level that a player is behind.
const UNDERDOG_XP: f32 = 0.15;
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
    /// 0 means that the ability is not learned yet.
    pub ranks: [u8; 4],
}

/// Without levels, a commander knows all abilities.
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
    /// With levels, it starts without abilities. Each level gives one point, also the first.
    pub fn at_level(level: u8) -> Self {
        Self {
            level: level.clamp(1, MAX_LEVEL),
            xp: 0.0,
            ranks: [0; 4],
        }
    }

    /// Points that are not spent yet.
    pub fn points(&self) -> u8 {
        self.level.saturating_sub(self.ranks.iter().sum())
    }

    pub fn can_learn(&self, slot: usize) -> bool {
        let rank = self.ranks[slot];
        self.points() > 0
            && rank < MAX_RANKS[slot]
            && (slot < 3 || self.level >= ULTIMATE_LEVELS[rank as usize])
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
        self.level - before
    }
}

impl World {
    pub fn progress(&self, player: usize) -> &Progress {
        &self.players[player].progress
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
            self.learn_from(player, id, each);
        }
    }

    /// Give experience to a player. Those behind the average of their enemies learn faster.
    pub(crate) fn learn_from(&mut self, player: usize, id: UnitId, xp: f32) {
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
        if let Some(i) = self.find(id)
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
    fn it_starts_with_one_ability_and_gets_the_ultimate_at_level_6() {
        let mut progress = Progress::at_level(1);
        assert_eq!(progress.points(), 1);
        assert!((0..3).all(|slot| progress.can_learn(slot)));
        assert!(!progress.can_learn(3));
        progress.ranks[1] = 1;
        assert!(!(0..4).any(|slot| progress.can_learn(slot)));
        while progress.level < 5 {
            progress.gain(needed(progress.level));
        }
        assert_eq!(progress.points(), 4);
        assert!(!progress.can_learn(3), "too early");
        progress.gain(needed(5));
        assert!(progress.can_learn(3));
        progress.ranks[3] = 1;
        assert!(!progress.can_learn(3), "the next rank comes later");
        progress.gain(1e6);
        for _ in 0..2 {
            assert!(progress.can_learn(3));
            progress.ranks[3] += 1;
        }
        assert!(!progress.can_learn(3));
        assert_eq!((progress.level, progress.points()), (MAX_LEVEL, 8));
    }

    #[test]
    fn ranks_improve_every_ability_of_the_newer_commanders() {
        use crate::map::Map;
        use crate::status::Status;
        // What each ability does within three seconds, on its first or its highest rank.
        let effect = |kind: Kind, slot: usize, is_learned: bool| {
            let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
            let c = w.spawn(kind, 0, Vec2::new(40.0, 40.0)).unwrap();
            let giant = w.spawn(Kind::Colossus, 1, Vec2::new(46.5, 40.0)).unwrap();
            let ally = w.spawn(Kind::RepairPad, 0, Vec2::new(40.0, 48.0)).unwrap();
            // Unfinished, so it does not fight back.
            let k = w.slot(giant);
            w.units[k].build_left = 100.0;
            if is_learned {
                w.players[0].progress.ranks[slot] = MAX_RANKS[slot];
            }
            let ability = Ability::of(kind)[slot];
            if slot == 0 && kind == Kind::Brood {
                w.cast(c, Ability::Clutch, Vec2::ZERO);
            }
            w.cast(c, ability, Vec2::new(46.5, 40.0));
            // Walking away, it does not shoot.
            w.order_move(&[c], Vec2::new(4.0, 40.0), false);
            let mut protected = 0;
            for _ in 0..180 {
                w.step();
                let has = |status| w.has_status(ally, status) as u32;
                protected += has(Status::Walled) + has(Status::Hastened);
            }
            let drones = w.ids().iter().filter(|&&id| w.kind(id) == Kind::Drone);
            let damage = (1.0 - w.health(giant)) * Kind::Colossus.stats().health;
            // More drones are all that this one is about.
            let damage = if ability == Ability::Clutch {
                0.0
            } else {
                damage
            };
            damage + (protected + 100 * drones.count() as u32) as f32
        };
        for kind in [Kind::Paragon, Kind::Tempest, Kind::Toll, Kind::Brood] {
            for slot in 0..4 {
                // Nobody fell here that a miracle could bring back.
                if (kind, slot) == (Kind::Paragon, 3) {
                    continue;
                }
                let (first, last) = (effect(kind, slot, false), effect(kind, slot, true));
                assert!(last > first * 1.1, "{kind:?} {slot}: {first}, {last}");
            }
        }
    }
}
