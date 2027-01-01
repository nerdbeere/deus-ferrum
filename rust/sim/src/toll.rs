//! The commander "Toll, the Siege Bell".
//!
//! In siege mode, Toll reaches further than any tower and hits harder, above all buildings.
//! It cannot move then. On the move it is slow and weak, so it has to choose its place.

use crate::catalog::{Fact, Facts};
use crate::combat::{BELL_SHARE, BELL_SPLASH, EffectKind};
use crate::hero::{Ability, Hero, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::world::{DT, Stance, World};
use glam::Vec2;

/// Seconds from the order until the siege mode has its full effect, and until it can walk again.
const DEPLOY_SECONDS: f32 = 0.7;
const PACK_SECONDS: f32 = 0.4;
pub const SIEGE_RANGE: f32 = 0.9;
const SIEGE_POWER: f32 = 0.45;
const SIEGE_ARMOR: f32 = 0.2;
pub(crate) const AGAINST_BUILDINGS: f32 = 2.5;

pub(crate) const KNELL_DELAY: f32 = 1.0;
pub(crate) const KNELL_DAMAGE: f32 = 620.0;
const PEAL_DAMAGE: f32 = 280.0;
/// How far the first ring throws, in meters, and the second ring.
const PEAL_WAY: f32 = 5.0;
const ECHO_DELAY: f32 = 0.9;
const ECHO_STUN: f32 = 1.0;
/// The second ring reaches further.
const ECHO_RADIUS: f32 = 14.0;
/// The spades throw back who is close when they hit the ground.
const SPADE_DAMAGE: f32 = 250.0;
const SPADE_THROW: f32 = 14.0;
pub(crate) const LAST_HOUR_SECONDS: f32 = 5.0;
/// Part of the metal of a victim that flies to Toll at once, if the wreck is out of its reach.
pub(crate) const DUE: f32 = 0.4;
/// In ticks.
const SHELL_INTERVAL: u32 = 12;
const SHELL_DAMAGE: f32 = 920.0;
const SHELL_RADIUS: f32 = 5.5;

pub(crate) const FACTS: Facts = [
    &[
        Fact::new("Burst radius", BELL_SPLASH, "m"),
        Fact::share("Burst damage", BELL_SHARE),
    ],
    &[
        Fact::share("More against buildings", AGAINST_BUILDINGS - 1.0),
        Fact::share("Metal of distant victims, at once", DUE),
    ],
    &[
        Fact::new("Damage", KNELL_DAMAGE, "").grows(),
        Fact::new("Lands after", KNELL_DELAY, "s"),
    ],
    &[
        Fact::new("Damage of each ring", PEAL_DAMAGE, "").grows(),
        Fact::new("First ring: throws this far", PEAL_WAY, "m"),
        Fact::new("Second ring after", ECHO_DELAY, "s"),
        Fact::new("Second ring: stuns for", ECHO_STUN, "s"),
        Fact::new("Second ring: within", ECHO_RADIUS, "m"),
    ],
    &[
        Fact::share("Siege mode: longer range", SIEGE_RANGE),
        Fact::share("Siege mode: stronger attacks and Knell", SIEGE_POWER).grows(),
        Fact::share("Siege mode: less damage taken", SIEGE_ARMOR),
        Fact::new("Ready after", DEPLOY_SECONDS, "s"),
        Fact::new("Damage of the spades", SPADE_DAMAGE, "").grows(),
    ],
    &[
        Fact::new("Damage of each shell", SHELL_DAMAGE, "").grows(),
        Fact::new("Shell radius", SHELL_RADIUS, "m"),
        Fact::new("A shell every", SHELL_INTERVAL as f32 * DT, "s"),
        Fact::new("Lasts", LAST_HOUR_SECONDS, "s"),
    ],
];

impl Hero {
    /// Factor for the range of its attacks.
    pub fn siege_reach(&self) -> f32 {
        1.0 + SIEGE_RANGE * self.siege
    }

    pub fn siege_power(&self) -> f32 {
        1.0 + SIEGE_POWER * self.siege_strength * self.siege
    }

    pub fn siege_armor(&self) -> f32 {
        1.0 - SIEGE_ARMOR * self.siege
    }

    /// It cannot walk, and nobody can push it. That includes the time until it can walk again.
    pub fn is_rooted(&self) -> bool {
        self.is_sieging || self.siege > 0.0
    }
}

impl World {
    pub(crate) fn update_tolls(&mut self) {
        for player in 0..self.players.len() {
            if self.players[player].hero.kind != Kind::Toll {
                continue;
            }
            let commander = self.players[player].commander;
            let hero = &mut self.players[player].hero;
            hero.is_sieging &= commander.is_some();
            hero.siege = if commander.is_none() {
                0.0
            } else if hero.is_sieging {
                (hero.siege + DT / DEPLOY_SECONDS).min(1.0)
            } else {
                (hero.siege - DT / PACK_SECONDS).max(0.0)
            };
        }
    }

    /// Whether this unit is a commander in siege mode, or one that aims its lance.
    pub fn is_rooted(&self, i: usize) -> bool {
        let body = &self.bodies[i];
        if !body.kind.is_commander() {
            return false;
        }
        let hero = &self.players[body.owner as usize].hero;
        hero.lance_aim.is_some() || body.kind == Kind::Toll && hero.is_rooted()
    }

    /// What Toll destroys out of its reach pays at once, because it cannot walk to all those
    /// wrecks. Returns the part of the wreck that is gone.
    pub(crate) fn take_due(&mut self, cause: Cause, at: Vec2, victim: Kind) -> f32 {
        let player = cause.player as usize;
        let is_toll = |p: &crate::economy::Player| p.hero.kind == Kind::Toll;
        if !cause.is_commander() || !self.players.get(player).is_some_and(is_toll) {
            return 0.0;
        }
        let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
            return 0.0;
        };
        if self.position[i].distance(at) < self.reclaim_reach(player) {
            return 0.0;
        }
        self.earn_reclaimed(player, victim.wreck_metal() * DUE);
        self.reclaiming.push((player as u8, at));
        DUE
    }

    /// Start or end the siege mode.
    pub(crate) fn toggle_siege(&mut self, i: usize) {
        let (p, team, by) = (self.position[i], self.bodies[i].team, self.bodies[i].owner);
        let strength = self.ability_power(by as usize, 2);
        let hero = &mut self.players[by as usize].hero;
        hero.is_sieging = !hero.is_sieging;
        if !hero.is_sieging {
            self.effect(EffectKind::Drag, p, 0.2, 2.5, team);
            return;
        }
        hero.plan = None;
        hero.siege_strength = strength;
        // It stays with its target, but walks nowhere.
        if !matches!(self.units[i].orders.front(), Some(order) if order.stance != Stance::Pass) {
            self.units[i].orders.clear();
        }
        let radius = Ability::Siege.radius();
        let damage = SPADE_DAMAGE * strength;
        self.blast(p, radius, damage, Cause::ability(by, 2), SPADE_THROW);
        self.effect(EffectKind::Plant, p, 0.1, radius, team);
    }

    pub(crate) fn peal(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let radius = Ability::Peal.radius();
        let by = self.bodies[i].owner;
        let damage = PEAL_DAMAGE * self.ability_power(by as usize, 1);
        self.blast(p, radius, damage, Cause::ability(by, 1), 0.0);
        self.push_out(p, radius, team, PEAL_WAY, 0.4);
        self.effect(EffectKind::Peal, p, 0.2, radius, team);
        let by = (team, by);
        let mut echo = Zone::new(ZoneKind::Echo, p, ECHO_RADIUS, by, ECHO_DELAY, damage);
        echo.slot = 1;
        self.zones.push(echo);
    }

    /// The second ring of the bell.
    pub(crate) fn echo(&mut self, zone: &Zone) {
        let (at, radius) = (zone.position, zone.radius);
        self.blast(at, radius, zone.damage, zone.cause(), 0.0);
        self.stun_all(at, radius, zone.team, ECHO_STUN);
        self.effect(EffectKind::Peal, at, 0.2, radius, zone.team);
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
