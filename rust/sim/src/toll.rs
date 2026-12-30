//! The commander "Toll, the Siege Bell".
//!
//! Standing still, Toll digs in: it then reaches further than any tower and hits harder,
//! above all buildings. On the move it is slow and weak, so it has to choose its place.

use crate::catalog::{Fact, Facts};
use crate::combat::{BELL_SHARE, BELL_SPLASH, EffectKind};
use crate::hero::{Ability, Hero, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::status::{PLATED, SLOWED_SPEED, Status};
use crate::world::{DT, World};
use glam::Vec2;

/// Seconds without moving until it stands firm.
const ANCHOR_SECONDS: f32 = 1.8;
pub const ANCHORED_RANGE: f32 = 0.6;
const ANCHORED_POWER: f32 = 0.3;
pub(crate) const AGAINST_BUILDINGS: f32 = 2.5;

pub(crate) const KNELL_DELAY: f32 = 1.0;
pub(crate) const KNELL_DAMAGE: f32 = 740.0;
const PEAL_DAMAGE: f32 = 280.0;
const PEAL_THROW: f32 = 18.0;
const PEAL_SECONDS: f32 = 2.0;
const COURAGE_SECONDS: f32 = 5.0;
pub(crate) const HAUL_DAMAGE: f32 = 250.0;
pub(crate) const LAST_HOUR_SECONDS: f32 = 5.0;
/// In ticks.
const SHELL_INTERVAL: u32 = 12;
const SHELL_DAMAGE: f32 = 920.0;
const SHELL_RADIUS: f32 = 5.5;

pub(crate) const FACTS: Facts = [
    &[
        Fact::new("Burst radius", BELL_SPLASH, "m"),
        Fact::share("Burst damage", BELL_SHARE),
        Fact::share("More against buildings", AGAINST_BUILDINGS - 1.0),
    ],
    &[
        Fact::new("Dug in after", ANCHOR_SECONDS, "s"),
        Fact::share("Dug in: longer range", ANCHORED_RANGE),
        Fact::share("Dug in: stronger attacks and Knell", ANCHORED_POWER),
    ],
    &[
        Fact::new("Damage", KNELL_DAMAGE, "").grows(),
        Fact::new("Lands after", KNELL_DELAY, "s"),
    ],
    &[
        Fact::new("Damage", PEAL_DAMAGE, "").grows(),
        Fact::share("Enemies move slower", 1.0 - SLOWED_SPEED),
        Fact::new("For", PEAL_SECONDS, "s"),
        Fact::share("Allies take less damage", 1.0 - PLATED),
        Fact::new("For", COURAGE_SECONDS, "s").grows(),
    ],
    &[Fact::new("Damage", HAUL_DAMAGE, "").grows()],
    &[
        Fact::new("Damage of each shell", SHELL_DAMAGE, "").grows(),
        Fact::new("Shell radius", SHELL_RADIUS, "m"),
        Fact::new("A shell every", SHELL_INTERVAL as f32 * DT, "s"),
        Fact::new("Lasts", LAST_HOUR_SECONDS, "s"),
    ],
];

impl Hero {
    /// Factor for the range of its attacks.
    pub fn anchored_reach(&self) -> f32 {
        1.0 + ANCHORED_RANGE * self.anchor
    }

    pub fn anchored_power(&self) -> f32 {
        1.0 + ANCHORED_POWER * self.anchor
    }
}

impl World {
    pub(crate) fn update_tolls(&mut self) {
        for player in 0..self.players.len() {
            if self.players[player].hero.kind != Kind::Toll {
                continue;
            }
            let commander = self.players[player].commander.and_then(|id| self.find(id));
            // Being pushed around, or hauled, is not walking.
            let is_firm = commander
                .is_some_and(|i| self.units[i].orders.is_empty() || self.desired[i] == Vec2::ZERO);
            let hero = &mut self.players[player].hero;
            let before = hero.anchor;
            hero.anchor = if is_firm {
                (before + DT / ANCHOR_SECONDS).min(1.0)
            } else {
                0.0
            };
            if before < 1.0
                && hero.anchor >= 1.0
                && let Some(i) = commander
            {
                // The spades hit the ground.
                let (p, team) = (self.position[i], self.bodies[i].team);
                self.effect(EffectKind::Crash, p, 0.1, 2.6, team);
            }
        }
    }

    pub(crate) fn peal(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let radius = Ability::Peal.radius();
        let by = self.bodies[i].owner;
        let damage = PEAL_DAMAGE * self.ability_power(by as usize, 1);
        self.blast(p, radius, damage, Cause::ability(by, 1), PEAL_THROW);
        self.bless(p, radius, 1 - team, Status::Slowed, PEAL_SECONDS);
        // Whoever stands with the bell stands firm.
        let power = self.ability_power(by as usize, 1);
        self.bless(p, radius, team, Status::Plated, COURAGE_SECONDS * power);
        self.effect(EffectKind::Stoke, p, 0.4, radius, team);
    }

    /// One shell after the other comes down somewhere in the zone.
    pub(crate) fn last_hour(&mut self, zone: &Zone) -> Option<Zone> {
        if !self.tick.is_multiple_of(SHELL_INTERVAL) {
            return None;
        }
        let angle = self.combat.random() * std::f32::consts::PI;
        let distance = (self.combat.random() * 0.5 + 0.5).sqrt() * (zone.radius - 2.0);
        Some(Zone {
            kind: ZoneKind::Falling,
            position: zone.position + Vec2::from_angle(angle) * distance,
            radius: SHELL_RADIUS,
            age: 0.0,
            duration: 0.7,
            damage: SHELL_DAMAGE * self.ability_power(zone.owner as usize, 3),
            ..*zone
        })
    }
}
