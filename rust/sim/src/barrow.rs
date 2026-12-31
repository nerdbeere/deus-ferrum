//! The commander "Barrow, the Wreck Eater".
//!
//! Barrow lives off wrecks: whatever it reclaims also fills its hopper. A full hopper makes
//! it tougher and lets it hit harder, until it hurls everything at once or dies.

use crate::catalog::{Fact, Facts};
use crate::combat::{Beam, EffectKind, Look, Projectile, SCRAP_SHARE, SCRAP_SPLASH, ground_plane};
use crate::hero::{Ability, ERUPTION_DELAY, Hero};
use crate::kinds::{Kind, LARGE};
use crate::stats::Cause;
use crate::status::{PLATED, Status};
use crate::world::{DT, UnitId, World};
use glam::{Vec2, Vec3};

pub const FULL_LOAD: f32 = 100.0;
/// How much of the hopper one metal fills.
const LOAD_PER_METAL: f32 = 0.7;
/// With a full hopper: part of all damage that it does not feel, and extra damage it deals.
const LOADED_ARMOR: f32 = 0.2;
const LOADED_POWER: f32 = 0.6;
/// It reaches a little further than other commanders.
pub(crate) const RECLAIM_REACH: f32 = 15.0;
pub(crate) const RECLAIM_WRECKS: usize = 5;

const HOOK_SPEED: f32 = 42.0;
const HOOK_DAMAGE: f32 = 340.0;
const PULL_SPEED: f32 = 36.0;
const PULL_SECONDS: f32 = 1.0;
const DEVOUR_METAL: f32 = 250.0;
const DEVOUR_REPAIR: f32 = 535.0;
const REPAIR_PER_METAL: f32 = 11.0;
pub(crate) const STAMPEDE_SECONDS: f32 = 3.0;
pub(crate) const STAMPEDE_SPEED: f32 = 1.75;
const TRAMPLE_DAMAGE: f32 = 205.0;
/// Allies around it get plates from what it eats, for this long.
const PLATE_SECONDS: f32 = 5.0;
/// In ticks.
const TRAMPLE_INTERVAL: u32 = 9;
/// Damage of an avalanche by how full the hopper is.
pub(crate) const AVALANCHE_EMPTY: f32 = 750.0;
pub(crate) const AVALANCHE_FULL: f32 = 3200.0;

pub(crate) const FACTS: Facts = [
    &[
        Fact::new("Burst radius", SCRAP_SPLASH, "m"),
        Fact::share("Burst damage", SCRAP_SHARE),
    ],
    &[
        Fact::new("Metal for a full hopper", FULL_LOAD / LOAD_PER_METAL, ""),
        Fact::share("Full: less damage taken", LOADED_ARMOR),
        Fact::share("Full: stronger attacks", LOADED_POWER),
        Fact::new("Reclaims within", RECLAIM_REACH, "m"),
    ],
    &[Fact::new("Damage", HOOK_DAMAGE, "").grows()],
    &[
        Fact::new("Repair", DEVOUR_REPAIR, "").grows(),
        Fact::new("More repair for each metal", REPAIR_PER_METAL, "").grows(),
        Fact::new("Metal at most", DEVOUR_METAL, ""),
        Fact::share("Allies take less damage", 1.0 - PLATED),
        Fact::new("For", PLATE_SECONDS, "s").grows(),
    ],
    &[
        Fact::new("Lasts", STAMPEDE_SECONDS, "s").grows(),
        Fact::share("Faster", STAMPEDE_SPEED - 1.0),
        Fact::new("Trample damage", TRAMPLE_DAMAGE, "").grows(),
        Fact::new("Tramples every", TRAMPLE_INTERVAL as f32 * DT, "s"),
    ],
    &[
        Fact::new("Damage, empty hopper", AVALANCHE_EMPTY, "").grows(),
        Fact::new("Damage, full hopper", AVALANCHE_FULL, "").grows(),
        Fact::new("Lands after", ERUPTION_DELAY, "s"),
    ],
];

/// The claw on its chain: first it flies, then it brings back what it caught.
pub(crate) struct Hook {
    pub shot: Projectile,
    way_left: f32,
    victim: Option<UnitId>,
    pull_left: f32,
}

impl Hook {
    pub fn throw(from: Vec2, ground: f32, direction: Vec2, team: u8) -> Self {
        let velocity = Vec3::new(direction.x, 0.0, direction.y) * HOOK_SPEED;
        let position = Vec3::new(from.x, ground + 1.2, from.y);
        Self {
            shot: Projectile::plain(position, velocity, Look::Hook, team),
            way_left: Ability::Hook.range(),
            victim: None,
            pull_left: PULL_SECONDS,
        }
    }
}

impl Hero {
    /// Factor for all damage it takes.
    pub fn armor(&self) -> f32 {
        self.devoted_armor() - LOADED_ARMOR * self.load / FULL_LOAD
    }

    /// Factor for the damage of its attacks.
    pub fn power(&self) -> f32 {
        self.patient_power() * self.devoted_power() * self.anchored_power()
            + LOADED_POWER * self.load / FULL_LOAD
    }

    pub fn reclaimed(&mut self, metal: f32) {
        if self.kind == Kind::Barrow {
            self.load = (self.load + metal * LOAD_PER_METAL).min(FULL_LOAD);
        }
    }
}

impl World {
    /// Everything edible around Barrow, all at once.
    pub(crate) fn devour(&mut self, player: usize, i: usize) {
        let p = self.position[i];
        let mut metal = 0.0;
        for wreck in &mut self.wrecks {
            if wreck.position.distance(p) < Ability::Devour.radius() {
                let part = wreck.metal.min(DEVOUR_METAL - metal);
                wreck.metal -= part;
                metal += part;
            }
        }
        self.wrecks.retain(|wreck| wreck.metal > 0.0);
        self.earn_reclaimed(player, metal);
        let power = self.ability_power(player, 1);
        self.heal(i, (DEVOUR_REPAIR + REPAIR_PER_METAL * metal) * power);
        let (radius, team) = (Ability::Devour.radius(), self.bodies[i].team);
        self.bless(p, radius, team, Status::Plated, PLATE_SECONDS * power);
        self.effect(EffectKind::Devour, p, 0.4, radius, team);
    }

    pub(crate) fn update_barrows(&mut self) {
        for player in 0..self.players.len() {
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                continue;
            };
            let (p, team) = (self.position[i], self.bodies[i].team);
            if self.players[player].hero.stampede > 0.0 {
                self.effect(EffectKind::Dust, p, 0.3, 1.6, team);
                if self.tick.is_multiple_of(TRAMPLE_INTERVAL) {
                    let radius = Ability::Stampede.radius();
                    let damage = TRAMPLE_DAMAGE * self.ability_power(player, 2);
                    self.blast(p, radius, damage, Cause::ability(player as u8, 2), 4.0);
                    self.effect(EffectKind::Trample, p, 0.2, radius, team);
                }
            }
            if let Some(mut hook) = self.players[player].hero.hook.take()
                && self.move_hook(&mut hook, i)
            {
                let height = Vec3::Y * (self.level[i] + 2.2);
                self.combat.beams.push(Beam {
                    from: Vec3::new(p.x, 0.0, p.y) + height,
                    to: hook.shot.position,
                    look: Look::Hook,
                    team,
                    width: 0.16,
                    age: 1,
                });
                self.players[player].hero.hook = Some(hook);
            }
        }
    }

    /// Returns whether there still is something to do.
    fn move_hook(&mut self, hook: &mut Hook, owner: usize) -> bool {
        hook.shot.previous = hook.shot.position;
        match hook.victim {
            Some(victim) => self.pull(hook, victim, owner),
            None => self.fly_hook(hook, self.bodies[owner].owner),
        }
    }

    fn fly_hook(&mut self, hook: &mut Hook, by: u8) -> bool {
        hook.shot.position += hook.shot.velocity * DT;
        hook.way_left -= HOOK_SPEED * DT;
        let (a, b) = (
            ground_plane(hook.shot.previous),
            ground_plane(hook.shot.position),
        );
        let way = b - a;
        let caught = self
            .combat
            .near_line(a, b, Ability::Hook.radius())
            .filter(|target| target.team != hook.shot.team)
            .filter_map(|target| {
                let along = (target.position - a).dot(way) / way.length_squared().max(1e-6);
                let closest = a + way * along.clamp(0.0, 1.0);
                let reach = target.radius + Ability::Hook.radius();
                (target.position.distance(closest) < reach).then_some((along, target.unit))
            })
            .min_by(|a, b| a.0.total_cmp(&b.0));
        if let Some((_, unit)) = caught {
            let power = self.ability_power(by as usize, 0);
            self.combat
                .damage
                .push((unit, HOOK_DAMAGE * power, Cause::ability(by, 0)));
            let k = unit as usize;
            self.effect(EffectKind::Bite, self.position[k], 1.2, 1.6, hook.shot.team);
            // Giants and buildings stay where they are.
            let is_movable = self.bodies[k].kind.is_mobile() && self.bodies[k].radius <= LARGE;
            hook.victim = Some(self.ids[k]);
            return is_movable;
        }
        hook.way_left > 0.0 && !self.is_solid(hook.shot.position)
    }

    /// Drag the victim closer, as far as it fits through.
    fn pull(&mut self, hook: &mut Hook, victim: UnitId, owner: usize) -> bool {
        let Some(k) = self.find(victim) else {
            return false;
        };
        hook.pull_left -= DT;
        let q = self.position[k];
        let way = self.position[owner] - q;
        let gap = way.length() - self.bodies[owner].radius - self.bodies[k].radius - 0.6;
        if gap <= 0.0 || hook.pull_left <= 0.0 {
            return false;
        }
        let to = q + way.normalize_or_zero() * (PULL_SPEED * DT).min(gap);
        if !self.map.clear_line(q, to, self.bodies[k].radius) {
            return false;
        }
        self.position[k] = to;
        self.velocity[k] = Vec2::ZERO;
        hook.shot.position = Vec3::new(to.x, self.level[k] + 1.2, to.y);
        true
    }
}
