//! Specializations: each saint has three, and a player picks one of them. It brings a unit that
//! only this saint has, which comes with every wave from then on, and a tree of its own. At
//! each fork of the tree the player takes one of two choices: some change that unit, and the
//! others change all units of the team. Nothing here makes a commander stronger.

use crate::army::SQUADS;
use crate::combat::{Beam, EffectKind, Look};
use crate::kinds::Kind;
use crate::saint_units::STALK_POWER;
use crate::stats::{ARMY, Cause};
use crate::status::Status;
use crate::world::{DT, TICK_RATE, World};
use glam::{Vec2, Vec3};

/// What a choice does to units. The number next to it says how much.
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
    /// Part of the price of each victim that the team gets.
    Bounty,
    /// Chance that a hit jumps to two more enemies.
    Spark,
    /// More damage with the first shot after a break.
    Opening,
    /// Seconds for which a victim is slow.
    Slow,
    /// Chance that a wasp comes out of a unit that falls.
    Hatch,
    /// More damage to enemies who are slow, rooted, stunned or marked, whoever did that.
    Prey,
    /// More damage close to a commander of the team.
    Zeal,
    /// The unit of the specialization gets better at what only it can do.
    Skill,
    /// Grapnels also pull commanders.
    Poach,
    /// More units of this kind in each wave.
    Extra(Kind),
}

pub const BOONS: usize = 20;
/// For `Cause::branch`, units with an attack of their own.
const BREAKER: u8 = 100;
pub(crate) const CRUCIBLE: u8 = 101;
const COIL: u8 = 102;
const WEAVER: u8 = 103;
const SAPPER: u8 = 104;
const FALCON: u8 = 105;
const THUNDERHEAD: u8 = 106;
const SMITH: u8 = 107;
const ZEPHYR: u8 = 108;
const SERAPH: u8 = 109;
const BOMBARD: u8 = 110;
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
            Boon::Haste => HASTE,
            Boon::Range => 7,
            Boon::Mend => MEND,
            Boon::Ember => 9,
            Boon::Rise => 10,
            Boon::Bounty => 11,
            Boon::Spark => 12,
            Boon::Opening => 13,
            Boon::Slow => 14,
            Boon::Hatch => 15,
            Boon::Prey => 16,
            Boon::Zeal => 17,
            Boon::Skill => 18,
            Boon::Poach => 19,
            Boon::Extra(_) => return None,
        })
    }

    /// Its number outside of Rust. `Extra` comes last.
    pub fn number(self) -> usize {
        self.index().unwrap_or(BOONS)
    }
}

/// One of two at a fork of the tree.
#[derive(Clone, Copy, Debug)]
pub struct Choice {
    /// Only for the unit of the specialization, and not for the whole team.
    pub is_own: bool,
    pub boons: &'static [(Boon, f32)],
}

const fn own(boons: &'static [(Boon, f32)]) -> Choice {
    Choice {
        is_own: true,
        boons,
    }
}

const fn team(boons: &'static [(Boon, f32)]) -> Choice {
    Choice {
        is_own: false,
        boons,
    }
}

/// Levels of the team at which a player chooses.
pub const FORKS: [u8; 4] = [2, 4, 7, 10];
/// Who changes the specialization gets no units of it, and cannot choose, for so long.
pub const RELIGHT_SECONDS: u32 = 60;
/// More of the own units in each wave, as a part of a squad. At least one.
const EXTRA: f32 = 0.5;

#[derive(Clone, Copy, Debug)]
pub struct Specialization {
    /// Comes with every wave, and more of it for metal.
    pub unit: Kind,
    pub forks: [[Choice; 2]; FORKS.len()],
}

const fn spec(unit: Kind, forks: [[Choice; 2]; FORKS.len()]) -> Specialization {
    Specialization { unit, forks }
}

pub fn specializations(saint: Kind) -> [Specialization; 3] {
    use Boon::*;
    match saint {
        Kind::Barrow => [
            spec(
                Kind::Ghoul,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Ghoul), EXTRA)])],
                    [team(&[(Bounty, 0.35)]), team(&[(Armor, 0.18)])],
                    [own(&[(Might, 0.6)]), own(&[(Armor, 0.3)])],
                    [team(&[(Rise, 0.45)]), team(&[(Armor, 0.25), (Bounty, 0.4)])],
                ],
            ),
            spec(
                Kind::Gravedigger,
                [
                    [
                        own(&[(Skill, 1.0)]),
                        own(&[(Extra(Kind::Gravedigger), EXTRA)]),
                    ],
                    [team(&[(Rise, 0.25)]), team(&[(Resist, 0.3)])],
                    [own(&[(Armor, 0.35)]), own(&[(Haste, 0.25)])],
                    [team(&[(Rise, 0.45)]), team(&[(Armor, 0.25), (Bounty, 0.4)])],
                ],
            ),
            spec(
                Kind::Grapnel,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Grapnel), EXTRA)])],
                    [team(&[(Prey, 0.5)]), team(&[(Mend, 0.04)])],
                    [own(&[(Armor, 0.35)]), own(&[(Poach, 1.0)])],
                    [team(&[(Rise, 0.45)]), team(&[(Armor, 0.25), (Bounty, 0.4)])],
                ],
            ),
        ],
        Kind::Shrike => [
            spec(
                Kind::Stalker,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Stalker), EXTRA)])],
                    [team(&[(Opening, 1.0)]), team(&[(Haste, 0.2)])],
                    [own(&[(Trophy, 0.8)]), own(&[(Siege, 1.0)])],
                    [
                        team(&[(Opening, 1.5), (Might, 0.15)]),
                        team(&[(Range, 0.25), (Trophy, 0.5)]),
                    ],
                ],
            ),
            spec(
                Kind::Falcon,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Falcon), EXTRA)])],
                    [team(&[(Trophy, 0.5)]), team(&[(Range, 0.15)])],
                    [own(&[(Trophy, 0.6)]), own(&[(Armor, 0.35)])],
                    [
                        team(&[(Opening, 1.5), (Might, 0.15)]),
                        team(&[(Range, 0.25), (Trophy, 0.5)]),
                    ],
                ],
            ),
            spec(
                Kind::Sower,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Sower), EXTRA)])],
                    [team(&[(Prey, 0.6)]), team(&[(Slow, 0.6)])],
                    [own(&[(Might, 0.5)]), own(&[(Haste, 0.25)])],
                    [
                        team(&[(Opening, 1.5), (Might, 0.15)]),
                        team(&[(Range, 0.25), (Trophy, 0.5)]),
                    ],
                ],
            ),
        ],
        Kind::Paragon => [
            spec(
                Kind::Cherub,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Cherub), EXTRA)])],
                    [team(&[(Mend, 0.04)]), team(&[(Resist, 0.3)])],
                    [own(&[(Armor, 0.4)]), own(&[(Haste, 0.3)])],
                    [
                        team(&[(Extra(Kind::Warden), 0.5)]),
                        team(&[(Armor, 0.25), (Rise, 0.2)]),
                    ],
                ],
            ),
            spec(
                Kind::Templar,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Templar), EXTRA)])],
                    [team(&[(Zeal, 0.35)]), team(&[(Bulwark, 0.35)])],
                    [own(&[(Might, 0.6)]), own(&[(Mend, 0.06)])],
                    [
                        team(&[(Extra(Kind::Warden), 0.5)]),
                        team(&[(Armor, 0.25), (Rise, 0.2)]),
                    ],
                ],
            ),
            spec(
                Kind::Seraph,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Seraph), EXTRA)])],
                    [team(&[(Prey, 0.5)]), team(&[(Haste, 0.18)])],
                    [own(&[(Siege, 0.8)]), own(&[(Armor, 0.35)])],
                    [
                        team(&[(Extra(Kind::Warden), 0.5)]),
                        team(&[(Armor, 0.25), (Rise, 0.2)]),
                    ],
                ],
            ),
        ],
        Kind::Tempest => [
            spec(
                Kind::Coil,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Coil), EXTRA)])],
                    [team(&[(Spark, 0.2)]), team(&[(Range, 0.15)])],
                    [own(&[(Might, 0.4)]), own(&[(Range, 0.3)])],
                    [team(&[(Spark, 0.5)]), team(&[(Haste, 0.2), (Might, 0.25)])],
                ],
            ),
            spec(
                Kind::Thunderhead,
                [
                    [
                        own(&[(Skill, 1.0)]),
                        own(&[(Extra(Kind::Thunderhead), EXTRA)]),
                    ],
                    [team(&[(Slow, 0.6)]), team(&[(Haste, 0.2)])],
                    [own(&[(Armor, 0.35)]), own(&[(Haste, 0.35)])],
                    [team(&[(Spark, 0.5)]), team(&[(Haste, 0.2), (Might, 0.25)])],
                ],
            ),
            spec(
                Kind::Zephyr,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Zephyr), EXTRA)])],
                    [team(&[(Prey, 0.5)]), team(&[(Opening, 0.8)])],
                    [own(&[(Might, 0.5)]), own(&[(Armor, 0.35)])],
                    [team(&[(Spark, 0.5)]), team(&[(Haste, 0.2), (Might, 0.25)])],
                ],
            ),
        ],
        Kind::Toll => [
            spec(
                Kind::Bombard,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Bombard), EXTRA)])],
                    [team(&[(Range, 0.18)]), team(&[(Siege, 0.5)])],
                    [own(&[(Range, 0.25)]), own(&[(Might, 0.35)])],
                    [
                        team(&[(Extra(Kind::Artillery), 3.0)]),
                        team(&[(Ember, 130.0), (Slow, 0.8)]),
                    ],
                ],
            ),
            spec(
                Kind::Sapper,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Sapper), EXTRA)])],
                    [team(&[(Siege, 0.6)]), team(&[(Bulwark, 0.35)])],
                    [own(&[(Haste, 0.3)]), own(&[(Armor, 0.35)])],
                    [
                        team(&[(Extra(Kind::Artillery), 3.0)]),
                        team(&[(Ember, 130.0), (Slow, 0.8)]),
                    ],
                ],
            ),
            spec(
                Kind::Rampart,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Rampart), EXTRA)])],
                    [team(&[(Armor, 0.18)]), team(&[(Slow, 0.6)])],
                    [own(&[(Armor, 0.35)]), own(&[(Haste, 0.3)])],
                    [
                        team(&[(Extra(Kind::Artillery), 3.0)]),
                        team(&[(Ember, 130.0), (Slow, 0.8)]),
                    ],
                ],
            ),
        ],
        Kind::Brood => [
            spec(
                Kind::Hatchery,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Hatchery), EXTRA)])],
                    [team(&[(Extra(Kind::Bot), 5.0)]), team(&[(Hatch, 0.3)])],
                    [own(&[(Armor, 0.35)]), own(&[(Might, 1.0)])],
                    [team(&[(Extra(Kind::Tank), 5.0)]), team(&[(Hatch, 0.7)])],
                ],
            ),
            spec(
                Kind::Weaver,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Weaver), EXTRA)])],
                    [team(&[(Prey, 0.5)]), team(&[(Armor, 0.15)])],
                    [own(&[(Range, 0.3)]), own(&[(Might, 0.8)])],
                    [team(&[(Extra(Kind::Tank), 5.0)]), team(&[(Hatch, 0.7)])],
                ],
            ),
            spec(
                Kind::Leech,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Leech), EXTRA)])],
                    [team(&[(Mend, 0.04)]), team(&[(Haste, 0.18)])],
                    [own(&[(Might, 0.5)]), own(&[(Haste, 0.3)])],
                    [team(&[(Extra(Kind::Tank), 5.0)]), team(&[(Hatch, 0.7)])],
                ],
            ),
        ],
        _ => [
            spec(
                Kind::Stoker,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Stoker), EXTRA)])],
                    [team(&[(Ember, 80.0)]), team(&[(Armor, 0.18)])],
                    [own(&[(Might, 0.5)]), own(&[(Haste, 0.3)])],
                    [
                        team(&[(Might, 0.3), (Ember, 100.0)]),
                        team(&[(Extra(Kind::Colossus), 0.34)]),
                    ],
                ],
            ),
            spec(
                Kind::Crucible,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Crucible), EXTRA)])],
                    [team(&[(Siege, 0.5)]), team(&[(Bulwark, 0.3), (Haste, 0.1)])],
                    [own(&[(Might, 0.4)]), own(&[(Range, 0.3)])],
                    [
                        team(&[(Might, 0.3), (Ember, 100.0)]),
                        team(&[(Extra(Kind::Colossus), 0.34)]),
                    ],
                ],
            ),
            spec(
                Kind::Smith,
                [
                    [own(&[(Skill, 1.0)]), own(&[(Extra(Kind::Smith), EXTRA)])],
                    [team(&[(Prey, 0.5)]), team(&[(Zeal, 0.3)])],
                    [own(&[(Armor, 0.3)]), own(&[(Might, 0.5)])],
                    [
                        team(&[(Might, 0.3), (Ember, 100.0)]),
                        team(&[(Extra(Kind::Colossus), 0.34)]),
                    ],
                ],
            ),
        ],
    }
}

/// What a player has picked.
#[derive(Clone, Copy, Default)]
pub(crate) struct Path {
    /// 0 for none yet, then 1 to 3.
    pub specialization: u8,
    /// At each fork: 0 as long as it is open, then 1 or 2.
    pub choices: [u8; FORKS.len()],
    /// Tick until which the fires are out after a change.
    pub cold_until: u32,
    /// What the choices do to the own unit.
    pub own: Blessings,
}

/// How much of each boon a team has.
pub(crate) type Blessings = [f32; BOONS];

/// Enemies around a unit that falls with `Boon::Ember`.
const EMBER_RADIUS: f32 = 3.5;
/// How close a commander has to be for `Boon::Zeal`.
const ZEAL_REACH: f32 = 18.0;
const RISEN_HEALTH: f32 = 0.5;
const SPARK_REACH: f32 = 6.0;
const SPARK_JUMPS: usize = 2;
const SPARK_DAMAGE: f32 = 0.6;
const MEND_TICKS: u32 = 3 * TICK_RATE;

/// A unit that comes back where another one fell.
#[derive(Clone, Copy)]
pub(crate) struct Rising {
    pub kind: Kind,
    pub owner: u8,
    pub at: Vec2,
    pub health: f32,
    pub patron: u8,
}

impl World {
    pub(crate) fn specialization(&self, player: usize) -> Option<Specialization> {
        let me = &self.players[player];
        let picked = me.path.specialization.checked_sub(1)?;
        specializations(me.hero.kind).get(picked as usize).copied()
    }

    /// Seconds until a new specialization works.
    pub fn relight_seconds(&self, player: usize) -> f32 {
        let until = self.players[player].path.cold_until;
        until.saturating_sub(self.tick) as f32 * DT
    }

    /// Pick a specialization (0 to 2), or change it. The first one is free. Later the player
    /// loses all choices of the old one, and waits until the new one works.
    pub fn specialize(&mut self, player: usize, picked: u8) {
        let before = self.players[player].path.specialization;
        let is_possible = self.is_lanes && picked < 3 && picked + 1 != before;
        if !is_possible || self.relight_seconds(player) > 0.0 {
            return;
        }
        let wait = if before == 0 {
            0
        } else {
            RELIGHT_SECONDS * TICK_RATE
        };
        self.players[player].path = Path {
            specialization: picked + 1,
            cold_until: self.tick + wait,
            ..Path::default()
        };
        self.blessings = self.measure_blessings();
    }

    /// Forks that are open for a player and not decided yet: the first of them.
    pub fn open_fork(&self, player: usize) -> Option<usize> {
        let (me, level) = (
            &self.players[player].path,
            self.players[player].progress.level,
        );
        if !self.is_lanes || me.specialization == 0 || self.relight_seconds(player) > 0.0 {
            return None;
        }
        (0..FORKS.len()).find(|&k| me.choices[k] == 0 && level >= FORKS[k])
    }

    /// Take the first or the second choice at a fork.
    pub fn choose(&mut self, player: usize, fork: usize, option: u8) {
        let is_open = self.open_fork(player).is_some_and(|open| fork >= open)
            && fork < FORKS.len()
            && self.players[player].progress.level >= FORKS[fork]
            && self.players[player].path.choices[fork] == 0;
        if !is_open || option > 1 {
            return;
        }
        self.players[player].path.choices[fork] = option + 1;
        let mut own = Blessings::default();
        for choice in self.chosen(player).filter(|choice| choice.is_own) {
            for &(boon, amount) in choice.boons {
                if let Some(b) = boon.index() {
                    own[b] += amount;
                }
            }
        }
        self.players[player].path.own = own;
        self.blessings = self.measure_blessings();
    }

    /// The choices that a player has taken.
    fn chosen(&self, player: usize) -> impl Iterator<Item = Choice> + use<> {
        let choices = self.players[player].path.choices;
        let forks = self.specialization(player).map(|one| one.forks);
        let taken = forks.into_iter().flatten().zip(choices);
        taken
            .filter(|(_, choice)| *choice > 0)
            .map(|(fork, choice)| fork[choice as usize - 1])
    }

    pub(crate) fn has_unlocked(&self, player: usize, kind: Kind) -> bool {
        self.specialization(player)
            .is_some_and(|one| one.unit == kind)
    }

    /// What all players of a team bring. More players bring more, but each of them less.
    pub(crate) fn measure_blessings(&self) -> [Blessings; 2] {
        let mut sum = [Blessings::default(); 2];
        let mut count = [0.0f32; 2];
        for (p, player) in self.players.iter().enumerate() {
            count[player.team as usize] += f32::from(player.commander.is_some());
            for choice in self.chosen(p).filter(|choice| !choice.is_own) {
                for &(boon, amount) in choice.boons {
                    if let Some(b) = boon.index() {
                        sum[player.team as usize][b] += amount;
                    }
                }
            }
        }
        for (team, count) in sum.iter_mut().zip(count) {
            for value in team {
                *value /= count.max(1.0).sqrt();
            }
        }
        sum
    }

    /// Units that come with wave number `wave` for nothing, because of the specialization.
    pub(crate) fn extra_units(&self, player: usize, wave: u32) -> Vec<Kind> {
        let mut units = Vec::new();
        if self.relight_seconds(player) > 0.0 {
            return units;
        }
        let squad = |kind: Kind| {
            let squad = SQUADS.iter().find(|squad| squad.kind == kind);
            squad.map_or(1, |squad| squad.count as usize)
        };
        if let Some(one) = self.specialization(player) {
            units.extend(std::iter::repeat_n(one.unit, squad(one.unit)));
        }
        for choice in self.chosen(player) {
            for &(boon, amount) in choice.boons {
                let Boon::Extra(kind) = boon else { continue };
                let count = if choice.is_own {
                    (squad(kind) as f32 * amount).ceil() as usize
                } else {
                    let until = |wave: u32| (wave as f32 * amount + 0.01).floor() as usize;
                    until(wave + 1) - until(wave)
                };
                units.extend(std::iter::repeat_n(kind, count));
            }
        }
        units
    }

    /// The player whose specialization this unit belongs to.
    fn master(&self, i: usize) -> u8 {
        let patron = self.units[i].patron;
        let is_own = (patron as usize) < self.players.len()
            && self.has_unlocked(patron as usize, self.bodies[i].kind);
        if is_own { patron } else { u8::MAX }
    }

    /// Put a unit into the army of a player, or of nobody.
    pub(crate) fn enlist(&mut self, i: usize, patron: u8) {
        self.units[i].patron = patron;
        self.bodies[i].master = self.master(i);
    }

    /// The same for the unit that did damage.
    pub(crate) fn is_trained(&self, cause: Cause) -> bool {
        self.own_boon(cause.master, Boon::Skill) > 0.0
    }

    pub(crate) fn own_boon(&self, master: u8, boon: Boon) -> f32 {
        let master = self.players.get(master as usize);
        let own = master.zip(boon.index());
        own.map_or(0.0, |(player, b)| player.path.own[b])
    }

    /// Whether this unit has learned to do better what only it can do.
    pub(crate) fn is_skilled(&self, i: usize) -> bool {
        self.own_boon(self.bodies[i].master, Boon::Skill) > 0.0
    }

    fn blessing(&self, team: u8, boon: Boon) -> f32 {
        boon.index()
            .map_or(0.0, |b| self.blessings[team as usize][b])
    }

    /// How much of a boon this unit has. Only units of waves have any.
    pub(crate) fn boon(&self, i: usize, boon: Boon) -> f32 {
        if self.is_wave_unit(i) {
            self.blessing(self.bodies[i].team, boon) + self.own_boon(self.bodies[i].master, boon)
        } else {
            0.0
        }
    }

    /// Slow, rooted, stunned or marked.
    fn is_bound(&self, i: usize) -> bool {
        let status = &self.units[i].status;
        [
            Status::Slowed,
            Status::Rooted,
            Status::Stunned,
            Status::Branded,
        ]
        .into_iter()
        .any(|one| status.has(one, self.tick))
    }

    /// Factor for the damage of a shot of a unit.
    pub(crate) fn blessed_power(&self, i: usize) -> f32 {
        let opening = if self.units[i].gun.is_rested {
            self.boon(i, Boon::Opening)
        } else {
            0.0
        };
        let zeal = self.boon(i, Boon::Zeal);
        let zeal = if zeal > 0.0 && self.has_leader(i) {
            zeal
        } else {
            0.0
        };
        let hidden = if self.units[i].gun.is_hidden {
            STALK_POWER
        } else {
            1.0
        };
        (1.0 + self.boon(i, Boon::Might) + opening + zeal) * hidden
    }

    /// A commander of its team is close.
    fn has_leader(&self, i: usize) -> bool {
        let (p, team) = (self.position[i], self.bodies[i].team);
        self.players.iter().any(|player| {
            let leader = player.commander.and_then(|id| self.find(id));
            player.team == team && leader.is_some_and(|k| self.position[k].distance(p) < ZEAL_REACH)
        })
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
        factor *= match cause.branch {
            SAPPER if !kind.is_mobile() => 4.0,
            FALCON if kind.is_commander() || kind.is_giant() => 1.5,
            _ => 1.0,
        };
        if kind == Kind::Sapper && cause.is_bastion {
            factor *= if self.is_skilled(unit) { 0.1 } else { 0.4 };
        }
        if let Some(team) = self.sender(cause) {
            let sent = |boon| self.blessing(team, boon) + self.own_boon(cause.master, boon);
            if kind.is_commander() || kind.is_giant() {
                factor *= 1.0 + sent(Boon::Trophy);
            } else if !kind.is_mobile() {
                factor *= 1.0 + sent(Boon::Siege);
            }
            let prey = self.blessing(team, Boon::Prey);
            if prey > 0.0 && self.is_bound(unit) {
                factor *= 1.0 + prey;
            }
        }
        factor
    }

    /// Team of the unit of a wave that did damage.
    fn sender(&self, cause: Cause) -> Option<u8> {
        let player = self.players.get(cause.player as usize)?;
        (cause.branch != u8::MAX).then_some(player.team)
    }

    /// What a hit of a unit does besides the damage.
    pub(crate) fn blessed_hit(&mut self, unit: usize, amount: f32, cause: Cause) {
        let Some(team) = self.sender(cause) else {
            return;
        };
        let slow = self.blessing(team, Boon::Slow);
        let kind = self.bodies[unit].kind;
        if slow > 0.0 && kind.is_mobile() && !kind.is_commander() {
            let until = self.tick + (slow / DT) as u32;
            self.units[unit].status.give(Status::Slowed, until);
        }
        let is_skilled = self.own_boon(cause.master, Boon::Skill) > 0.0;
        let long = if is_skilled { 2.0 } else { 1.0 };
        if kind.is_mobile() && !cause.is_burst {
            let great = if kind.is_commander() { 0.4 } else { 1.0 };
            match cause.branch {
                WEAVER => self.root(unit, 0.9 * great * long),
                SMITH => self.stun(unit, 0.7 * great * long),
                ZEPHYR => self.stun(unit, 0.35 * great * long),
                SERAPH if is_skilled => self.stun(unit, 0.6 * great),
                BOMBARD if is_skilled => self.stun(unit, 0.8 * great),
                THUNDERHEAD => {
                    let until = self.tick + TICK_RATE / 2;
                    self.units[unit].status.give(Status::Slowed, until);
                    if is_skilled {
                        self.stun(unit, 0.3 * great);
                    }
                }
                FALCON if is_skilled => {
                    let until = self.tick + 3 * TICK_RATE;
                    self.units[unit].status.give(Status::Branded, until);
                }
                _ => {}
            }
        }
        let spark = if cause.branch == COIL {
            1.0
        } else {
            self.blessing(team, Boon::Spark)
        };
        let jumps = if cause.branch == COIL && is_skilled {
            SPARK_JUMPS * 2
        } else {
            SPARK_JUMPS
        };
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
        for &(_, other) in near.iter().take(jumps) {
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
        if let Some(team) = self.sender(cause) {
            let bounty = self.blessing(team, Boon::Bounty);
            if bounty > 0.0 && body.kind.is_mobile() && !body.kind.is_commander() {
                self.share_metal(team, worth * bounty);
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
        // Whoever came out of a fallen unit leaves nobody behind.
        if !self.units[i].is_risen && hatch > 0.0 && self.is_lucky(hatch) {
            let bot = Rising {
                kind: Kind::Bot,
                owner: body.owner,
                at: p,
                health: 1.0,
                patron: self.units[i].patron,
            };
            self.risings.extend([bot; 2]);
        }
        let rise = self.boon(i, Boon::Rise);
        let rises = !self.units[i].is_risen && rise > 0.0 && self.is_lucky(rise);
        if rises {
            self.risings.push(Rising {
                kind: body.kind,
                owner: body.owner,
                at: p,
                health: RISEN_HEALTH,
                patron: self.units[i].patron,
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
            self.enlist(i, rising.patron);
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
        let own = self.players.iter().map(|player| &player.path.own);
        if !self.blessings.iter().chain(own).any(|all| all[MEND] > 0.0) {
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

/// What `Cause` remembers of the unit of a wave that shot.
pub(crate) fn branch_of_cause(part: u8, kind: Kind) -> u8 {
    match kind {
        _ if part != ARMY || !kind.is_wave_unit() => u8::MAX,
        Kind::Breaker => BREAKER,
        Kind::Crucible => CRUCIBLE,
        Kind::Coil => COIL,
        Kind::Weaver => WEAVER,
        Kind::Sapper => SAPPER,
        Kind::Falcon => FALCON,
        Kind::Thunderhead => THUNDERHEAD,
        Kind::Smith => SMITH,
        Kind::Zephyr => ZEPHYR,
        Kind::Seraph => SERAPH,
        Kind::Bombard => BOMBARD,
        _ => 0,
    }
}
