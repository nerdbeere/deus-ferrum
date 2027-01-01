//! Lane upgrades: what each saint adds to the works, and with them to the waves of its team.
//!
//! Each works has four steps, and each step adds a crew. The second and the fourth also bring
//! something of the saint, and only one of the three works of a player can reach the fourth.
//! Nothing here makes a commander stronger.

use crate::combat::{Beam, EffectKind, Look};
use crate::hero::BASE_RADIUS;
use crate::kinds::Kind;
use crate::stats::{ARMY, Cause};
use crate::status::Status;
use crate::works::WORKS;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::{Vec2, Vec3};

/// What a lane upgrade does. The number next to it says how much.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
#[repr(u8)]
pub enum Boon {
    /// More damage.
    Might,
    /// Less damage from everything.
    Armor,
    /// Less damage from commanders and their abilities.
    Resist,
    /// Less damage from bastions.
    Bulwark,
    /// More damage to buildings.
    Siege,
    /// More damage to commanders and giants.
    Trophy,
    /// Faster.
    Haste,
    /// More range.
    Range,
    /// Part of the health that comes back per second, out of a fight.
    Mend,
    /// Damage around a unit that falls.
    Ember,
    /// Chance to rise once after the fall.
    Rise,
    /// Part of the price of each victim that goes to the bank.
    Bounty,
    /// Chance that a hit jumps to two more enemies.
    Spark,
    /// More damage with the first shot after a break.
    Opening,
    /// Seconds for which a victim is slow.
    Slow,
    /// Chance that a wasp comes out of a unit that falls.
    Hatch,
    /// More units of this kind in each wave.
    Extra(Kind),
}

pub const BOONS: usize = 16;
/// For `Cause::branch`.
const BREAKER: u8 = 100;
/// The places of two of them, for loops over all units.
pub(crate) const HASTE: usize = 6;
const MEND: usize = 8;

impl Boon {
    fn index(self) -> Option<usize> {
        Some(match self {
            Boon::Might => 0,
            Boon::Armor => 1,
            Boon::Resist => 2,
            Boon::Bulwark => 3,
            Boon::Siege => 4,
            Boon::Trophy => 5,
            Boon::Haste => 6,
            Boon::Range => 7,
            Boon::Mend => 8,
            Boon::Ember => 9,
            Boon::Rise => 10,
            Boon::Bounty => 11,
            Boon::Spark => 12,
            Boon::Opening => 13,
            Boon::Slow => 14,
            Boon::Hatch => 15,
            Boon::Extra(_) => return None,
        })
    }

    /// Its number outside of Rust. `Extra` comes last.
    pub fn number(self) -> usize {
        self.index().unwrap_or(BOONS)
    }
}

pub type Tech = &'static [(Boon, f32)];

/// The second and the fourth step of each works, in the order of `WORKS`.
pub fn techs(saint: Kind) -> [[Tech; 2]; 3] {
    use Boon::*;
    match saint {
        Kind::Kiln => [
            [&[(Ember, 90.0)], &[(Bulwark, 0.35), (Siege, 0.5)]],
            [&[(Might, 0.2)], &[(Armor, 0.25), (Extra(Kind::Tank), 2.0)]],
            [&[(Ember, 120.0)], &[(Might, 0.4), (Siege, 0.5)]],
        ],
        Kind::Barrow => [
            [&[(Rise, 0.25)], &[(Rise, 0.3), (Mend, 0.02)]],
            [&[(Armor, 0.15)], &[(Bounty, 0.4), (Armor, 0.15)]],
            [&[(Bounty, 0.4)], &[(Rise, 0.35), (Extra(Kind::Wasp), 3.0)]],
        ],
        Kind::Shrike => [
            [&[(Opening, 1.0)], &[(Haste, 0.2), (Opening, 1.0)]],
            [&[(Trophy, 0.4)], &[(Range, 0.2), (Trophy, 0.4)]],
            [&[(Opening, 1.0)], &[(Might, 0.3), (Trophy, 0.6)]],
        ],
        Kind::Paragon => [
            [&[(Resist, 0.25)], &[(Armor, 0.2), (Mend, 0.03)]],
            [&[(Bulwark, 0.25)], &[(Extra(Kind::Colossus), 0.2)]],
            [&[(Armor, 0.2)], &[(Mend, 0.04), (Might, 0.25)]],
        ],
        Kind::Tempest => [
            [&[(Spark, 0.15)], &[(Spark, 0.15), (Haste, 0.15)]],
            [&[(Slow, 0.6)], &[(Spark, 0.35), (Resist, 0.2)]],
            [&[(Haste, 0.25)], &[(Spark, 0.35), (Might, 0.15)]],
        ],
        Kind::Toll => [
            [&[(Siege, 0.5)], &[(Siege, 0.5), (Bulwark, 0.3)]],
            [
                &[(Extra(Kind::Artillery), 1.0)],
                &[(Range, 0.2), (Extra(Kind::Artillery), 1.0)],
            ],
            [&[(Siege, 0.7)], &[(Slow, 0.8), (Ember, 140.0)]],
        ],
        Kind::Brood => [
            [
                &[(Extra(Kind::Bot), 4.0)],
                &[(Extra(Kind::Bot), 6.0), (Haste, 0.1)],
            ],
            [&[(Hatch, 0.35)], &[(Hatch, 0.65), (Mend, 0.03)]],
            [
                &[(Extra(Kind::Wasp), 2.0)],
                &[(Extra(Kind::Wasp), 3.0), (Armor, 0.2)],
            ],
        ],
        _ => [[&[], &[]]; 3],
    }
}

/// The step of a works at which a tech comes.
pub fn tech_step(tech: usize) -> u8 {
    2 * (tech as u8 + 1)
}

/// For each works and boon, how much of it a team has.
pub(crate) type Blessings = [[f32; BOONS]; 3];

/// Enemies around a unit that falls with `Boon::Ember`.
const EMBER_RADIUS: f32 = 3.5;
const RISEN_HEALTH: f32 = 0.5;
const SPARK_REACH: f32 = 6.0;
const SPARK_JUMPS: usize = 2;
const SPARK_DAMAGE: f32 = 0.6;
const MEND_TICKS: u32 = 3 * TICK_RATE;

/// A unit that comes back where another one fell.
pub(crate) struct Rising {
    pub kind: Kind,
    pub owner: u8,
    pub at: Vec2,
    pub health: f32,
}

/// From which works the units of this kind come. Giants count as tanks.
pub(crate) fn branch(kind: Kind) -> Option<usize> {
    match kind {
        Kind::Bot | Kind::AntiArmor => Some(0),
        Kind::Tank | Kind::Artillery | Kind::Colossus => Some(1),
        Kind::Wasp => Some(2),
        _ => None,
    }
}

impl World {
    /// Whether a player can improve its works now: its commander is in the base, or dead.
    pub fn can_forge(&self, player: usize) -> bool {
        let team = self.players[player].team as usize;
        self.players[player]
            .commander
            .and_then(|id| self.find(id))
            .is_none_or(|i| self.position[i].distance(self.map.core(team)) < BASE_RADIUS)
    }

    /// The techs of a player that work, with their works.
    fn own_techs(&self, player: usize) -> impl Iterator<Item = (usize, UnitId, Tech)> {
        let all = techs(self.players[player].hero.kind);
        self.works_of(player).flat_map(move |id| {
            let i = self.slot(id);
            let is_busy = self.units[i].build_left > 0.0;
            let tier = self.units[i].tier - u8::from(is_busy && self.units[i].tier > 0);
            let k = WORKS.iter().position(|&kind| kind == self.bodies[i].kind);
            let k = k.expect("these are works");
            (0..2)
                .filter(move |&tech| tier >= tech_step(tech))
                .map(move |tech| (k, id, all[k][tech]))
        })
    }

    /// What all players of a team bring. More players bring more, but each of them less.
    pub(crate) fn measure_blessings(&self) -> [Blessings; 2] {
        let mut sum = [Blessings::default(); 2];
        let mut count = [0.0f32; 2];
        for (p, player) in self.players.iter().enumerate() {
            if self.works_of(p).next().is_none() {
                continue;
            }
            count[player.team as usize] += 1.0;
            for (k, _, tech) in self.own_techs(p) {
                for &(boon, amount) in tech {
                    if let Some(b) = boon.index() {
                        sum[player.team as usize][k][b] += amount;
                    }
                }
            }
        }
        for (team, count) in sum.iter_mut().zip(count) {
            for value in team.iter_mut().flatten() {
                *value /= count.max(1.0).sqrt();
            }
        }
        sum
    }

    /// Units that techs add to wave number `wave`: where from, and what.
    pub(crate) fn extra_crews(&self, team: usize, wave: u32) -> Vec<(UnitId, Vec<Kind>)> {
        let mut crews = Vec::new();
        for player in 0..self.players.len() {
            if self.players[player].team as usize != team {
                continue;
            }
            for (_, works, tech) in self.own_techs(player) {
                for &(boon, amount) in tech {
                    if let Boon::Extra(kind) = boon {
                        let until = |wave: u32| (wave as f32 * amount + 0.01).floor() as usize;
                        let count = until(wave + 1) - until(wave);
                        crews.push((works, vec![kind; count]));
                    }
                }
            }
        }
        crews
    }

    fn blessing(&self, team: u8, branch: usize, boon: Boon) -> f32 {
        boon.index()
            .map_or(0.0, |b| self.blessings[team as usize][branch][b])
    }

    /// How much of a boon this unit has. Only units of waves have any.
    pub(crate) fn boon(&self, i: usize, boon: Boon) -> f32 {
        let body = &self.bodies[i];
        match branch(body.kind) {
            Some(k) if self.is_lanes => self.blessing(body.team, k, boon),
            _ => 0.0,
        }
    }

    /// Factor for the damage of a shot of a unit.
    pub(crate) fn blessed_power(&self, i: usize) -> f32 {
        let opening = if self.units[i].gun.is_rested {
            self.boon(i, Boon::Opening)
        } else {
            0.0
        };
        1.0 + self.boon(i, Boon::Might) + opening
    }

    /// Factor for damage to a unit of a wave, and for damage that such a unit does.
    pub(crate) fn blessed_damage(&self, unit: usize, cause: Cause) -> f32 {
        if !self.is_lanes {
            return 1.0;
        }
        let giant = (cause.branch == BREAKER).then_some(Kind::Breaker);
        let mut factor = self.breaking(unit, giant, cause.is_bastion);
        factor *= 1.0 - self.boon(unit, Boon::Armor).min(0.6);
        if cause.is_commander() {
            factor *= 1.0 - self.boon(unit, Boon::Resist).min(0.6);
        } else if cause.is_bastion {
            factor *= 1.0 - self.boon(unit, Boon::Bulwark).min(0.6);
        }
        let kind = self.bodies[unit].kind;
        if let Some((team, k)) = self.sender(cause) {
            if kind.is_commander() || kind.is_giant() {
                factor *= 1.0 + self.blessing(team, k, Boon::Trophy);
            } else if !kind.is_mobile() {
                factor *= 1.0 + self.blessing(team, k, Boon::Siege);
            }
        }
        factor
    }

    /// Team and works of the unit of a wave that did damage.
    fn sender(&self, cause: Cause) -> Option<(u8, usize)> {
        let player = self.players.get(cause.player as usize)?;
        let k = cause.branch as usize;
        (k < WORKS.len()).then_some((player.team, k))
    }

    /// What a hit of a unit does besides the damage.
    pub(crate) fn blessed_hit(&mut self, unit: usize, amount: f32, cause: Cause) {
        let Some((team, k)) = self.sender(cause) else {
            return;
        };
        let slow = self.blessing(team, k, Boon::Slow);
        let kind = self.bodies[unit].kind;
        if slow > 0.0 && kind.is_mobile() && !kind.is_commander() {
            let until = self.tick + (slow / DT) as u32;
            self.units[unit].status.give(Status::Slowed, until);
        }
        let spark = self.blessing(team, k, Boon::Spark);
        if spark <= 0.0 || cause.is_burst || !self.is_lucky(spark) {
            return;
        }
        let p = self.position[unit];
        let mut near: Vec<(f32, u32)> = self
            .combat
            .near_line(p, p, SPARK_REACH)
            .filter(|other| other.team != team && other.unit as usize != unit)
            .map(|other| (other.position.distance(p), other.unit))
            .filter(|&(distance, _)| distance < SPARK_REACH)
            .collect();
        near.sort_by(|a, b| a.0.total_cmp(&b.0));
        let from = Vec3::new(p.x, self.level[unit] + 1.2, p.y);
        for &(_, other) in near.iter().take(SPARK_JUMPS) {
            // A burst does not jump again.
            let cause = Cause {
                is_burst: true,
                ..cause
            };
            let id = self.ids[other as usize];
            self.combat.sparks.push((id, amount * SPARK_DAMAGE, cause));
            let q = self.position[other as usize];
            self.combat.beams.push(Beam {
                from,
                to: Vec3::new(q.x, self.level[other as usize] + 1.2, q.y),
                look: Look::Spark,
                team,
                width: 0.14,
                age: 0,
            });
        }
    }

    fn is_lucky(&mut self, chance: f32) -> bool {
        self.combat.random() * 0.5 + 0.5 < chance
    }

    /// What happens when a unit of a wave falls. Returns whether it rises again, and then it
    /// leaves no wreck.
    pub(crate) fn blessed_death(&mut self, i: usize, cause: Cause) -> bool {
        let (p, body) = (self.position[i], self.bodies[i]);
        let worth = body.kind.production().map_or(0.0, |cost| cost.metal);
        if let Some((team, k)) = self.sender(cause) {
            let bounty = self.blessing(team, k, Boon::Bounty);
            if bounty > 0.0 && body.kind.is_mobile() && !body.kind.is_commander() {
                self.teams[team as usize].bank += worth * bounty;
            }
        }
        if !self.is_wave_unit(i) {
            return false;
        }
        let ember = self.boon(i, Boon::Ember);
        if ember > 0.0 {
            let cause = Cause {
                player: body.owner,
                is_burst: true,
                ..Cause::NOBODY
            };
            self.ember_blasts.push((p, ember, cause));
        }
        let hatch = self.boon(i, Boon::Hatch);
        if body.kind != Kind::Wasp && hatch > 0.0 && self.is_lucky(hatch) {
            self.risings.push(Rising {
                kind: Kind::Wasp,
                owner: body.owner,
                at: p,
                health: 1.0,
            });
        }
        let rise = self.boon(i, Boon::Rise);
        let rises = !self.units[i].is_risen && rise > 0.0 && self.is_lucky(rise);
        if rises {
            self.risings.push(Rising {
                kind: body.kind,
                owner: body.owner,
                at: p,
                health: RISEN_HEALTH,
            });
        }
        rises
    }

    /// After all deaths of a tick.
    pub(crate) fn settle_blessings(&mut self) {
        for (at, damage, cause) in std::mem::take(&mut self.ember_blasts) {
            let team = self.players[cause.player as usize].team;
            self.blast(at, EMBER_RADIUS, damage, cause, 0.0);
            self.effect(EffectKind::Explosion, at, 0.4, EMBER_RADIUS * 0.7, team);
        }
        for (id, damage, cause) in std::mem::take(&mut self.combat.sparks) {
            if let Some(i) = self.find(id) {
                self.combat.damage.push((i as u32, damage, cause));
            }
        }
        for rising in std::mem::take(&mut self.risings) {
            let Some(id) = self.spawn(rising.kind, rising.owner, rising.at) else {
                continue;
            };
            let i = self.slot(id);
            self.units[i].is_risen = true;
            self.units[i].health *= rising.health;
            let team = self.bodies[i].team;
            self.effect(EffectKind::Raise, rising.at, 0.2, 1.4, team);
            self.raised.push(id);
        }
        if self.is_lanes && self.tick.is_multiple_of(TICK_RATE) {
            self.mend();
        }
    }

    fn mend(&mut self) {
        let has_any = |team: &Blessings| team.iter().any(|boons| boons[MEND] > 0.0);
        if !self.blessings.iter().any(has_any) {
            return;
        }
        for i in 0..self.units.len() {
            let share = self.boon(i, Boon::Mend);
            if share > 0.0 && self.tick >= self.units[i].last_hit + MEND_TICKS {
                let full = self.full_health(i);
                self.heal(i, full * share);
            }
        }
    }
}

/// The works that the units of a kind come from, for `Cause`.
pub(crate) fn branch_of_cause(part: u8, kind: Kind) -> u8 {
    match branch(kind) {
        Some(k) if part == ARMY => k as u8,
        _ if kind == Kind::Breaker => BREAKER,
        _ => u8::MAX,
    }
}
