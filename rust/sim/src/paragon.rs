//! The commander "Paragon, the Standard Bearer".
//!
//! Paragon is as strong as the army around it: every ally close by strengthens it, and it
//! protects them in return. Alone it is weak.

use crate::catalog::{Fact, Facts};
use crate::combat::{Beam, EffectKind, Look, STOKED_FIRE};
use crate::hero::{Ability, Hero, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::status::{BRANDED, GUARDED, STOKED_SPEED, Status};
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::{Vec2, Vec3};

/// How far its banner is followed.
const AURA: f32 = 16.0;
/// Allies for full devotion; heavy ones count for several.
const FULL_CONGREGATION: f32 = 18.0;
/// In ticks.
const AURA_INTERVAL: u32 = 6;
const DEVOTION_PER_SECOND: f32 = 0.5;
/// With full devotion: extra damage it deals, and part of all damage it does not feel.
const DEVOTED_POWER: f32 = 0.35;
const DEVOTED_ARMOR: f32 = 0.12;

const DECREE_DAMAGE: f32 = 300.0;
const BRAND_SECONDS: f32 = 5.0;
/// Units this close to the named one attack it.
pub(crate) const DECREE_CALL: f32 = 32.0;
const WALL_SECONDS: f32 = 4.5;
const BANNER_SECONDS: f32 = 10.0;
/// Around the banner, when Paragon returns to it.
const RETURN_STUN: f32 = 0.8;
const RETURN_RADIUS: f32 = 6.0;
const RETURN_DAMAGE: f32 = 260.0;
pub(crate) const MIRACLE_DELAY: f32 = 1.0;
/// Who fell longer ago stays dead.
const MIRACLE_SECONDS: f32 = 25.0;
/// Most that comes back at once, in metal of their wrecks.
const MIRACLE_METAL: f32 = 110.0;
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
        Fact::share("The named one takes more damage", BRANDED - 1.0),
        Fact::new("For", BRAND_SECONDS, "s"),
        Fact::new("Units that obey, within", DECREE_CALL, "m"),
    ],
    &[Fact::new("Lasts", WALL_SECONDS, "s").grows()],
    &[
        Fact::new("The banner stands for", BANNER_SECONDS, "s"),
        Fact::share("Allies fire faster", STOKED_FIRE - 1.0),
        Fact::share("Allies move faster", STOKED_SPEED - 1.0),
        Fact::new("Return: damage", RETURN_DAMAGE, "").grows(),
        Fact::new("Return: stuns for", RETURN_STUN, "s"),
        Fact::new("Return: within", RETURN_RADIUS, "m"),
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
    pub patron: u8,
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

    /// Name one enemy. Every unit of the wave around it attacks it and nobody else.
    pub(crate) fn decree(&mut self, player: usize, i: usize, victim: Option<UnitId>) {
        let Some(k) = victim.and_then(|id| self.find(id)) else {
            return;
        };
        let damage = DECREE_DAMAGE
            * self.players[player].hero.devoted_power()
            * self.ability_power(player, 0);
        let cause = Cause::ability(player as u8, 0);
        self.combat.damage.push((k as u32, damage, cause));
        let until = self.tick + ticks(BRAND_SECONDS);
        self.units[k].status.give(Status::Branded, until);
        let (q, team, id) = (self.position[k], self.bodies[i].team, self.ids[k]);
        for n in 0..self.bodies.len() {
            let Some(weapon) = &self.bodies[n].kind.stats().weapon else {
                continue;
            };
            let hears = self.bodies[n].team == team
                && self.bodies[n].kind.is_wave_unit()
                && self.position[n].distance(q) < DECREE_CALL;
            if hears && self.can_target(n, weapon, id) {
                let gun = &mut self.units[n].gun;
                gun.target = Some(id);
                gun.is_new = true;
                gun.angry_until = until;
            }
        }
        let above = self.bodies[k].kind.stats().height + 1.0;
        self.effect(EffectKind::Brand, q, above, 3.4, team);
        self.combat.beams.push(Beam {
            from: Vec3::new(self.position[i].x, self.level[i] + 3.4, self.position[i].y),
            to: Vec3::new(q.x, self.level[k] + 1.4, q.y),
            look: Look::Decree,
            team,
            width: 0.4,
            age: 0,
        });
    }

    pub(crate) fn raise_light(&mut self, player: usize, at: Vec2, direction: Vec2) {
        let team = self.players[player].team;
        let half = Ability::LightWall.radius();
        let seconds = WALL_SECONDS * self.ability_power(player, 1);
        let by = (team, player as u8);
        let mut zone = Zone::new(ZoneKind::LightWall, at, half, by, seconds, 0.0);
        zone.direction = direction;
        self.zones.push(zone);
        self.effect(EffectKind::Advance, at, 0.2, half * 0.7, team);
    }

    pub(crate) fn plant_banner(&mut self, player: usize, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let (radius, by) = (Ability::Banner.radius(), (team, player as u8));
        self.zones.push(Zone::new(
            ZoneKind::Banner,
            p,
            radius,
            by,
            BANNER_SECONDS,
            0.0,
        ));
        self.players[player].hero.banner = Some((p, BANNER_SECONDS));
        self.effect(EffectKind::Advance, p, 0.2, radius, team);
    }

    /// Allies at the banner fight faster. Returns whether it still stands.
    pub(crate) fn wave_banner(&mut self, zone: &Zone) -> bool {
        if self.tick.is_multiple_of(AURA_INTERVAL) {
            self.bless(zone.position, zone.radius, zone.team, Status::Stoked, 0.4);
        }
        self.players[zone.owner as usize].hero.banner.is_some()
    }

    pub(crate) fn return_to_banner(&mut self, player: usize, i: usize) {
        let Some((at, _)) = self.players[player].hero.banner.take() else {
            return;
        };
        let (from, team) = (self.position[i], self.bodies[i].team);
        self.effect(EffectKind::Raise, from, 0.2, 2.4, team);
        self.step_to(i, at);
        let damage = RETURN_DAMAGE * self.ability_power(player, 2);
        let cause = Cause::ability(player as u8, 2);
        self.blast(at, RETURN_RADIUS, damage, cause, 0.0);
        self.stun_all(at, RETURN_RADIUS, team, RETURN_STUN);
        self.effect(EffectKind::Wall, at, 0.2, RETURN_RADIUS, team);
        self.players[player].hero.since_cast = 0.0;
    }

    /// Be somewhere else at once.
    pub(crate) fn step_to(&mut self, i: usize, to: Vec2) {
        let to = self.landing_place(i, to);
        self.position[i] = to;
        self.previous[i] = to;
        self.velocity[i] = Vec2::ZERO;
        self.units[i].orders.clear();
        let heading = self.heading[i];
        self.units[i].settle(to, heading);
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
            let k = self.slot(id);
            self.enlist(k, fallen.patron);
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

    pub(crate) fn wake(&mut self, id: UnitId) {
        let k = self.slot(id);
        self.units[k].health *= RAISED_HEALTH;
        let (p, team) = (self.position[k], self.bodies[k].team);
        self.effect(EffectKind::Raise, p, 0.2, 1.6, team);
        self.raised.push(id);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::map::Map;

    #[test]
    fn the_whole_wave_attacks_whom_the_decree_names() {
        for kind in [Kind::Colossus, Kind::Bastion] {
            for is_named in [false, true] {
                let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
                w.is_lanes = true;
                let mut spawn = |kind, team, x, y| w.spawn(kind, team, Vec2::new(x, y)).unwrap();
                let c = spawn(Kind::Paragon, 0, 36.0, 40.0);
                let wave = [34.0, 38.0, 42.0, 46.0].map(|y| spawn(Kind::Tank, 0, 44.0, y));
                let near = [36.0, 40.0, 44.0].map(|y| spawn(Kind::Breaker, 1, 52.0, y));
                let named = spawn(kind, 1, 62.0, 40.0);
                // None of them fights back.
                for id in near.into_iter().chain([named]) {
                    let k = w.slot(id);
                    w.units[k].build_left = 1000.0;
                }
                w.step();
                if is_named {
                    w.cast(c, Ability::Decree, Vec2::new(62.0, 40.0));
                }
                w.order_move(&[c], Vec2::new(5.0, 40.0), false);
                w.order_attack_move(&wave, Vec2::new(150.0, 40.0), false);
                for _ in 0..4 * TICK_RATE {
                    w.step();
                }
                let count = wave.iter().filter(|&&id| w.target_of(id) == Some(named));
                let expected = if is_named { 4 } else { 0 };
                assert_eq!(count.count(), expected, "{kind:?} {is_named}");
            }
        }
    }
}
