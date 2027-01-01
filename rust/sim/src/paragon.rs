//! The commander "Paragon, the Standard Bearer".
//!
//! Paragon is as strong as the army around it: every ally close by strengthens it, and it
//! protects them in return. Alone it is weak.

use crate::catalog::{Fact, Facts};
use crate::combat::{EffectKind, Look};
use crate::hero::{Ability, Hero, Zone};
use crate::kinds::Kind;
use crate::status::{BRANDED, GUARDED, HASTENED_SPEED, Status, WALLED};
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;

/// How far its banner is followed.
const AURA: f32 = 16.0;
/// Allies for full devotion; heavy ones count for several.
const FULL_CONGREGATION: f32 = 18.0;
/// In ticks.
const AURA_INTERVAL: u32 = 6;
const DEVOTION_PER_SECOND: f32 = 0.5;
/// With full devotion: extra damage it deals, and part of all damage it does not feel.
const DEVOTED_POWER: f32 = 0.5;
const DEVOTED_ARMOR: f32 = 0.22;

const DECREE_DAMAGE: f32 = 260.0;
const BRAND_SECONDS: f32 = 5.0;
const WALL_SECONDS: f32 = 4.0;
const HASTE_SECONDS: f32 = 3.5;
pub(crate) const ADVANCE_DAMAGE: f32 = 175.0;
pub(crate) const MIRACLE_DELAY: f32 = 1.0;
/// Who fell longer ago stays dead.
const MIRACLE_SECONDS: f32 = 25.0;
/// Most that comes back at once, in metal of their wrecks.
const MIRACLE_METAL: f32 = 130.0;
const RAISED_HEALTH: f32 = 0.6;

pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::new("Allies for full devotion", FULL_CONGREGATION, ""),
        Fact::new("Within", AURA, "m"),
        Fact::share("Full: stronger attacks and Decree", DEVOTED_POWER),
        Fact::share("Full: less damage taken", DEVOTED_ARMOR),
        Fact::share("Allies take less damage", 1.0 - GUARDED),
    ],
    &[
        Fact::new("Damage", DECREE_DAMAGE, "").grows(),
        Fact::share("Victims take more damage", BRANDED - 1.0),
        Fact::new("For", BRAND_SECONDS, "s"),
    ],
    &[
        Fact::share("Allies take less damage", 1.0 - WALLED),
        Fact::new("Lasts", WALL_SECONDS, "s").grows(),
    ],
    &[
        Fact::new("Damage", ADVANCE_DAMAGE, "").grows(),
        Fact::share("Allies move faster", HASTENED_SPEED - 1.0),
        Fact::new("For", HASTE_SECONDS, "s").grows(),
        Fact::new("Allies within", AURA, "m"),
    ],
    &[
        Fact::new("Fell within the last", MIRACLE_SECONDS, "s"),
        Fact::new("Wrecks worth at most, in metal", MIRACLE_METAL, "").grows(),
        Fact::share("Health of the risen", RAISED_HEALTH),
        Fact::new("Rise after", MIRACLE_DELAY, "s"),
    ],
];

/// A unit that died, for `Miracle`.
pub(crate) struct Fallen {
    pub kind: Kind,
    pub owner: u8,
    pub team: u8,
    pub position: Vec2,
    pub tick: u32,
}

fn weight(kind: Kind) -> f32 {
    match kind {
        Kind::Colossus => 6.0,
        Kind::Breaker | Kind::Warden => 3.0,
        Kind::Tank | Kind::Artillery => 2.0,
        Kind::Drone => 0.4,
        _ => 1.0,
    }
}

impl Hero {
    pub fn devoted_power(&self) -> f32 {
        1.0 + DEVOTED_POWER * self.devotion
    }

    pub fn devoted_armor(&self) -> f32 {
        1.0 - DEVOTED_ARMOR * self.devotion
    }
}

fn ticks(seconds: f32) -> u32 {
    (seconds * TICK_RATE as f32) as u32
}

impl World {
    /// Give a status to everyone of a team around a place.
    pub(crate) fn bless(&mut self, at: Vec2, radius: f32, team: u8, status: Status, seconds: f32) {
        let until = self.tick + ticks(seconds);
        for k in 0..self.units.len() {
            if self.bodies[k].team == team && self.position[k].distance(at) < radius {
                self.units[k].status.give(status, until);
            }
        }
    }

    pub(crate) fn update_paragons(&mut self) {
        for player in 0..self.players.len() {
            let hero = &self.players[player].hero;
            if hero.kind != Kind::Paragon {
                continue;
            }
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                self.players[player].hero.devotion = 0.0;
                continue;
            };
            let (p, team) = (self.position[i], self.bodies[i].team);
            if self.tick.is_multiple_of(AURA_INTERVAL) {
                let congregation: f32 = self
                    .bodies
                    .iter()
                    .zip(&self.position)
                    .filter(|(body, q)| {
                        body.team == team
                            && body.kind.is_mobile()
                            && !body.kind.is_commander()
                            && q.distance(p) < AURA
                    })
                    .map(|(body, _)| weight(body.kind))
                    .sum();
                let hero = &mut self.players[player].hero;
                hero.followers = (congregation / FULL_CONGREGATION).min(1.0);
                self.bless(p, AURA, team, Status::Guarded, 0.4);
            }
            let hero = &mut self.players[player].hero;
            let step = DEVOTION_PER_SECOND * DT;
            hero.devotion += (hero.followers - hero.devotion).clamp(-step, step);
        }
        let now = self.tick;
        let is_recent = |fallen: &Fallen| now - fallen.tick < ticks(MIRACLE_SECONDS);
        self.fallen.retain(is_recent);
    }

    pub(crate) fn decree(&mut self, player: usize, i: usize, direction: Vec2) {
        let damage = DECREE_DAMAGE
            * self.players[player].hero.devoted_power()
            * self.ability_power(player, 0);
        let mut lance = self.lance(i, direction, Ability::Decree, Look::Decree, damage);
        lance.brand = Some((Status::Branded, ticks(BRAND_SECONDS)));
        self.lances.push(lance);
    }

    pub(crate) fn raise_wall(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let radius = Ability::ShieldWall.radius();
        let seconds = WALL_SECONDS * self.ability_power(self.bodies[i].owner as usize, 1);
        self.bless(p, radius, team, Status::Walled, seconds);
        self.effect(EffectKind::Wall, p, 0.2, radius, team);
    }

    pub(crate) fn hasten(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let seconds = HASTE_SECONDS * self.ability_power(self.bodies[i].owner as usize, 2);
        self.bless(p, AURA, team, Status::Hastened, seconds);
        self.effect(EffectKind::Advance, p, 0.2, AURA, team);
    }

    /// Bring back those of its team who fell here. Their wrecks are used up.
    pub(crate) fn raise_fallen(&mut self, zone: &Zone) {
        let (at, team) = (zone.position, zone.team);
        let mut all = std::mem::take(&mut self.fallen);
        // The most valuable first, and of those the latest.
        all.sort_by(|a, b| {
            let metal = |fallen: &Fallen| fallen.kind.wreck_metal();
            metal(b).total_cmp(&metal(a)).then(b.tick.cmp(&a.tick))
        });
        let most = MIRACLE_METAL * self.ability_power(zone.owner as usize, 3);
        let mut metal = 0.0;
        all.retain(|fallen| {
            let cost = fallen.kind.wreck_metal();
            let is_here = fallen.team == team && fallen.position.distance(at) < zone.radius;
            if !is_here || metal + cost > most {
                return true;
            }
            let Some(id) = self.spawn(fallen.kind, fallen.owner, fallen.position) else {
                return true;
            };
            metal += cost;
            self.wake(id);
            false
        });
        self.fallen = all;
        for wreck in &mut self.wrecks {
            if wreck.position.distance(at) < zone.radius {
                let part = wreck.metal.min(metal);
                wreck.metal -= part;
                metal -= part;
            }
        }
        self.wrecks.retain(|wreck| wreck.metal > 0.0);
        self.effect(EffectKind::Miracle, at, 0.2, zone.radius, team);
    }

    /// Where a miracle would bring back the most, and how many.
    pub(crate) fn best_miracle(&self, id: UnitId) -> (Vec2, usize) {
        let (p, team) = (self.position(id), self.team(id));
        let own = || self.fallen.iter().filter(|fallen| fallen.team == team);
        let reach = Ability::Miracle.range();
        let places = own().map(|fallen| fallen.position);
        // A few of them are enough to find the heap.
        places
            .filter(|at| at.distance(p) < reach)
            .step_by(4)
            .map(|at| {
                let near =
                    |fallen: &&Fallen| fallen.position.distance(at) < Ability::Miracle.radius();
                (at, own().filter(near).count())
            })
            .max_by_key(|(_, count)| *count)
            .unwrap_or((p, 0))
    }

    fn wake(&mut self, id: UnitId) {
        let k = self.slot(id);
        self.units[k].health *= RAISED_HEALTH;
        let (p, team) = (self.position[k], self.bodies[k].team);
        self.effect(EffectKind::Raise, p, 0.2, 1.6, team);
        self.raised.push(id);
    }
}
