//! The commander "Brood, the Machine Mother".
//!
//! Brood builds drones all the time. They escort it, and it sends them ahead; without them
//! it is almost harmless, and when it dies they die with it.

use crate::catalog::{Fact, Facts};
use crate::combat::EffectKind;
use crate::hero::{Ability, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::status::{HASTENED_SPEED, Status};
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;

/// How many drones it makes on its own, and how many can stay with it.
const ESCORT: usize = 8;
const SWARM: usize = 14;
const BUILD_SECONDS: f32 = 3.5;
const CLUTCH: usize = 5;
/// In ticks.
const RECALL_INTERVAL: u32 = 15;
const LEASH: f32 = 9.0;
/// Drones that were sent somewhere come back after this many seconds.
const SWARM_SECONDS: f32 = 7.0;
/// Meanwhile, they run faster for this long.
const SWARM_HASTE_SECONDS: f32 = 3.0;
/// Part of its health that every drone beyond `SWARM` loses per second.
const DECAY: f32 = 0.12;
/// Health per second that a full swarm repairs.
pub(crate) const NURSED_RECOVERY: f32 = 95.0;
/// Allies around a clutch are repaired: part of their health per second. Commanders have
/// much more of it, so they get less.
const NURSE_SECONDS: f32 = 5.0;
const NURSE_RATE: f32 = 0.03;
const NURSE_COMMANDERS: f32 = 0.01;
/// The swarm dives onto the place it is sent to.
const DIVE_DELAY: f32 = 0.8;
const DIVE_DAMAGE: f32 = 140.0;
/// Where it lands after a jump.
pub(crate) const SKITTER_DAMAGE: f32 = 200.0;
const HIVE_INTERVAL: u32 = 18;
pub(crate) const HIVE_SECONDS: f32 = 9.0;

pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::new("A drone every", BUILD_SECONDS, "s"),
        Fact::new("On its own up to", ESCORT as f32, "drones"),
        Fact::new("At most", SWARM as f32, "drones"),
        Fact::new("Full swarm: health per second", NURSED_RECOVERY, ""),
    ],
    &[
        Fact::new("Dive damage", DIVE_DAMAGE, "").grows(),
        Fact::new("Dives after", DIVE_DELAY, "s"),
        Fact::share("Fire rate of the drones", 1.0).grows(),
        Fact::share("Drones move faster", HASTENED_SPEED - 1.0),
        Fact::new("For", SWARM_HASTE_SECONDS, "s"),
        Fact::new("Back after", SWARM_SECONDS, "s"),
    ],
    &[
        Fact::new("New drones", CLUTCH as f32, "drones").grows(),
        Fact::new("At most in all", SWARM as f32, "drones").grows(),
        Fact::share("Allies: health repaired per second", NURSE_RATE),
        Fact::share("Commanders: health repaired per second", NURSE_COMMANDERS),
        Fact::new("Repairs for", NURSE_SECONDS, "s").grows(),
    ],
    &[Fact::new("Landing damage", SKITTER_DAMAGE, "").grows()],
    &[
        Fact::new("Lasts", HIVE_SECONDS, "s"),
        Fact::new(
            "Drones made, about",
            HIVE_SECONDS / (HIVE_INTERVAL as f32 * DT),
            "drones",
        )
        .grows(),
        Fact::share("Health lost per second by those too many", DECAY),
    ],
];

impl World {
    fn drones(&self, player: usize) -> Vec<UnitId> {
        let bodies = self.bodies.iter().zip(&self.ids);
        bodies
            .filter(|(body, _)| body.owner as usize == player && body.kind == Kind::Drone)
            .map(|(_, &id)| id)
            .collect()
    }

    pub(crate) fn update_broods(&mut self) {
        self.nurse();
        for player in 0..self.players.len() {
            if self.players[player].hero.kind != Kind::Brood {
                continue;
            }
            let drones = self.drones(player);
            let most = self.most_drones(player);
            let hero = &mut self.players[player].hero;
            hero.swarm = (drones.len() as f32 / most as f32).min(1.0);
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                for id in drones {
                    let k = self.slot(id) as u32;
                    self.combat.damage.push((k, f32::MAX, Cause::NOBODY));
                }
                continue;
            };
            let p = self.position[i];
            let hero = &mut self.players[player].hero;
            hero.swarming = (hero.swarming - DT).max(0.0);
            hero.assembly += DT / BUILD_SECONDS;
            if hero.assembly >= 1.0 {
                hero.assembly = 0.0;
                if drones.len() < ESCORT {
                    self.hatch(player, p, 1);
                }
            }
            for &id in drones.iter().skip(self.most_drones(player)) {
                let k = self.slot(id);
                let loss = self.bodies[k].kind.stats().health * DECAY * DT;
                self.combat.damage.push((k as u32, loss, Cause::NOBODY));
            }
            let is_swarming = self.players[player].hero.swarming > 0.0;
            if self.tick.is_multiple_of(RECALL_INTERVAL) && !is_swarming {
                self.recall(player, &drones, p);
            }
        }
    }

    /// Those that are idle and far away return to their mother.
    fn recall(&mut self, player: usize, drones: &[UnitId], to: Vec2) {
        let hives: Vec<Vec2> = self
            .zones
            .iter()
            .filter(|zone| zone.kind == crate::hero::ZoneKind::Hive && zone.owner == player as u8)
            .map(|zone| zone.position)
            .collect();
        let lost: Vec<UnitId> = drones
            .iter()
            .copied()
            .filter(|&id| {
                let unit = &self.units[self.slot(id)];
                let q = self.position(id);
                unit.orders.is_empty()
                    && unit.gun.target.is_none()
                    && q.distance(to) > LEASH
                    && hives.iter().all(|hive| hive.distance(q) > 14.0)
            })
            .collect();
        if !lost.is_empty() {
            self.order_attack_move(&lost, to, false);
        }
    }

    pub(crate) fn hatch(&mut self, player: usize, at: Vec2, count: usize) {
        let team = self.players[player].team;
        for n in 0..count {
            let angle = (self.tick + n as u32 * 5) as f32 * 1.3;
            let place = at + Vec2::from_angle(angle) * 2.6;
            self.spawn(Kind::Drone, player as u8, place);
        }
        self.effect(EffectKind::Repair, at, 0.4, 2.8, team);
    }

    /// How many can stay with it. Every rank of `Clutch` makes room for more.
    fn most_drones(&self, player: usize) -> usize {
        (SWARM as f32 * self.ability_power(player, 1)).round() as usize
    }

    /// How fast its drones shoot: the level counts, and `Swarm` while they are sent out.
    pub(crate) fn drone_rate(&self, player: usize) -> f32 {
        let is_swarming = self.players[player].hero.swarming > 0.0;
        let swarm = if is_swarming {
            self.ability_power(player, 0)
        } else {
            1.0
        };
        self.progress(player).damage() * swarm
    }

    pub(crate) fn clutch(&mut self, player: usize, i: usize) {
        let room = self
            .most_drones(player)
            .saturating_sub(self.drones(player).len());
        let count = (CLUTCH as f32 * self.ability_power(player, 1)).round() as usize;
        let (p, team) = (self.position[i], self.bodies[i].team);
        self.hatch(player, p, count.min(room));
        let seconds = NURSE_SECONDS * self.ability_power(player, 1);
        self.bless(p, Ability::Clutch.radius(), team, Status::Nursed, seconds);
        self.effect(EffectKind::Repair, p, 0.4, Ability::Clutch.radius(), team);
    }

    /// Send all drones at something.
    pub(crate) fn swarm(&mut self, player: usize, to: Vec2, seconds: f32) {
        let drones = self.drones(player);
        if drones.is_empty() {
            return;
        }
        let until = self.tick + (SWARM_HASTE_SECONDS * TICK_RATE as f32) as u32;
        for &id in &drones {
            let k = self.slot(id);
            self.units[k].status.give(Status::Hastened, until);
        }
        self.order_attack_move(&drones, to, false);
        self.players[player].hero.swarming = seconds;
    }

    pub(crate) fn send_swarm(&mut self, player: usize, to: Vec2) {
        self.swarm(player, to, SWARM_SECONDS);
        let (radius, team) = (Ability::Swarm.radius(), self.players[player].team);
        self.effect(EffectKind::Stoke, to, 0.4, radius, team);
        self.zones.push(Zone {
            kind: ZoneKind::Falling,
            position: to,
            radius,
            team,
            owner: player as u8,
            slot: 0,
            victim: None,
            age: 0.0,
            duration: DIVE_DELAY,
            damage: DIVE_DAMAGE * self.ability_power(player, 0),
        });
    }

    /// Everyone under the care of a machine mother.
    fn nurse(&mut self) {
        for i in 0..self.units.len() {
            if self.units[i].status.has(Status::Nursed, self.tick) {
                let rate = if self.bodies[i].kind.is_commander() {
                    NURSE_COMMANDERS
                } else {
                    NURSE_RATE
                };
                self.heal(i, rate * self.full_health(i) * DT);
            }
        }
    }

    pub(crate) fn run_hive(&mut self, zone: &Zone) {
        let power = self.ability_power(zone.owner as usize, 3);
        if self
            .tick
            .is_multiple_of((HIVE_INTERVAL as f32 / power) as u32)
        {
            self.hatch(zone.owner as usize, zone.position, 1);
        }
    }
}
