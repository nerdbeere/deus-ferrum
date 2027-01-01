//! The commander "Barrow, the Wreck Eater".
//!
//! Barrow lives off wrecks: whatever it reclaims also fills its hopper. A full hopper makes
//! it tougher and lets it hit harder, until it hurls everything at once or dies.

use crate::catalog::{Fact, Facts};
use crate::combat::{Beam, EffectKind, Look, Projectile, SCRAP_SHARE, SCRAP_SPLASH, ground_plane};
use crate::hero::{Ability, ERUPTION_DELAY, Hero};
use crate::kinds::{Kind, LARGE};
use crate::stats::Cause;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::{Vec2, Vec3};

pub const FULL_LOAD: f32 = 100.0;
/// How much of the hopper one metal fills.
const LOAD_PER_METAL: f32 = 0.7;
/// With a full hopper: part of all damage that it does not feel, and extra damage it deals.
const LOADED_ARMOR: f32 = 0.2;
const LOADED_POWER: f32 = 0.6;

const HOOK_SPEED: f32 = 42.0;
const HOOK_DAMAGE: f32 = 340.0;
const PULL_SPEED: f32 = 36.0;
const PULL_SECONDS: f32 = 1.0;
const PULL_STUN: f32 = 0.6;
/// Health for each metal that it eats.
const REPAIR_PER_METAL: f32 = 17.0;
/// Pieces of the wall and the way between two of them. The load that it costs at most makes
/// it last longer.
const WALL_PIECES: i32 = 5;
const WALL_STEP: f32 = 2.9;
const WALL_SECONDS: f32 = 4.0;
const WALL_LOAD: f32 = 40.0;
const WALL_LOADED_SECONDS: f32 = 4.0;
const MAW_DAMAGE: f32 = 420.0;
const MAW_WAY: f32 = 13.0;
const MAW_FLIGHT: f32 = 0.55;
const MAW_STUN: f32 = 1.0;
/// How far an avalanche pushes, in meters.
pub(crate) const AVALANCHE_WAY: f32 = 7.0;
/// Damage of an avalanche by how full the hopper is.
pub(crate) const AVALANCHE_EMPTY: f32 = 750.0;
pub(crate) const AVALANCHE_FULL: f32 = 2500.0;

pub(crate) const FACTS: Facts = [
    &[
        Fact::new("Burst radius", SCRAP_SPLASH, "m"),
        Fact::share("Burst damage", SCRAP_SHARE),
    ],
    &[
        Fact::new("Metal for a full hopper", FULL_LOAD / LOAD_PER_METAL, ""),
        Fact::share("Full: less damage taken", LOADED_ARMOR),
        Fact::share("Full: stronger attacks", LOADED_POWER),
        Fact::new("Repair for each metal it eats", REPAIR_PER_METAL, ""),
    ],
    &[Fact::new("Damage", HOOK_DAMAGE, "").grows()],
    &[
        Fact::new("Lasts", WALL_SECONDS, "s").grows(),
        Fact::new("Longer with enough scrap", WALL_LOADED_SECONDS, "s").grows(),
        Fact::share("Scrap that it costs at most", WALL_LOAD / FULL_LOAD),
    ],
    &[
        Fact::new("Damage", MAW_DAMAGE, "").grows(),
        Fact::new("Throws this far", MAW_WAY, "m"),
        Fact::new("Stuns for", MAW_STUN, "s"),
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
        self.patient_power() * self.devoted_power() * self.siege_power()
            + LOADED_POWER * self.load / FULL_LOAD
    }

    pub fn reclaimed(&mut self, metal: f32) {
        if self.kind == Kind::Barrow {
            self.load = (self.load + metal * LOAD_PER_METAL).min(FULL_LOAD);
        }
    }
}

impl World {
    /// What Barrow reclaims fills its hopper and repairs it.
    pub(crate) fn eat(&mut self, player: usize, metal: f32) {
        let hero = &mut self.players[player].hero;
        hero.reclaimed(metal);
        if hero.kind == Kind::Barrow
            && metal > 0.0
            && let Some(i) = self.players[player].commander.and_then(|id| self.find(id))
        {
            self.heal(i, metal * REPAIR_PER_METAL);
        }
    }

    /// Pieces of scrap side by side. They stop everyone, and every shot hits them.
    pub(crate) fn heap_wall(&mut self, player: usize, at: Vec2, direction: Vec2) {
        let hero = &mut self.players[player].hero;
        let scrap = hero.load.min(WALL_LOAD);
        hero.load -= scrap;
        let seconds = WALL_SECONDS + WALL_LOADED_SECONDS * scrap / WALL_LOAD;
        let seconds = seconds * self.ability_power(player, 1);
        let team = self.players[player].team;
        for n in 0..WALL_PIECES {
            let side = (n - WALL_PIECES / 2) as f32 * WALL_STEP;
            let place = at + direction.perp() * side - direction * (side * side * 0.02);
            if self.map.is_building(self.map.cell_at(place)) {
                continue;
            }
            if let Some(id) = self.spawn(Kind::Scrap, player as u8, place) {
                let k = self.slot(id);
                self.units[k].expires = self.tick + (seconds * TICK_RATE as f32) as u32;
                let place = self.position[k];
                self.effect(EffectKind::Crash, place, 0.2, 2.2, team);
            }
        }
    }

    /// Grab an enemy and throw it over the back.
    pub(crate) fn throw_over(&mut self, player: usize, i: usize, victim: Option<UnitId>) {
        let Some(k) = victim.and_then(|id| self.find(id)) else {
            return;
        };
        let (p, q) = (self.position[i], self.position[k]);
        let way = (q - p).normalize_or(Vec2::from_angle(self.heading[i]));
        let damage = MAW_DAMAGE * self.ability_power(player, 2);
        let cause = Cause::ability(player as u8, 2);
        self.combat.damage.push((k as u32, damage, cause));
        self.toss(k, p - way * MAW_WAY, MAW_FLIGHT, 6.0);
        self.stun(k, MAW_FLIGHT + MAW_STUN);
        self.effect(EffectKind::Bite, q, 1.2, 2.6, self.bodies[i].team);
    }

    pub(crate) fn update_barrows(&mut self) {
        for k in 0..self.units.len() {
            let expires = self.units[k].expires;
            if expires > 0 && self.tick >= expires {
                let damage = (k as u32, f32::MAX, Cause::NOBODY);
                self.combat.damage.push(damage);
            }
        }
        for player in 0..self.players.len() {
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                continue;
            };
            let (p, team) = (self.position[i], self.bodies[i].team);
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
        if self.is_stopped(hook.shot.team, a, b) {
            return false;
        }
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
            if is_movable {
                self.stun(k, PULL_STUN);
            }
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
