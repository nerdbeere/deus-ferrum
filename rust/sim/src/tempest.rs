//! The commander "Tempest, the Caged Storm".
//!
//! Tempest charges itself by moving, and the charge makes its lightning jump from enemy to
//! enemy. It is made against crowds, and has to keep moving.

use crate::catalog::{Fact, Facts};
use crate::combat::{Beam, EffectKind, Look, Projectile, STOKED_FIRE, ground_plane};
use crate::hero::{Ability, Hero, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::{Cause, withstands_abilities};
use crate::status::{SLOWED_SPEED, STOKED_SPEED, Status};
use crate::world::{DT, World};
use glam::{Vec2, Vec3};

/// Meters of movement for a full charge.
const CHARGE_WAY: f32 = 30.0;
/// Enemies that a fully charged attack jumps to, how far, and with which part of the damage.
const JUMPS: f32 = 7.0;
const JUMP_REACH: f32 = 9.0;
const JUMP_SHARE: f32 = 0.75;
/// Extra damage to a lone enemy for every jump that finds nobody else.
const GROUNDED_SHARE: f32 = 0.18;

const ORB_SPEED: f32 = 30.0;
/// How long the ball stays where it was thrown.
const ORB_SECONDS: f32 = 3.0;
/// Of every shock, to everyone around it.
const ORB_DAMAGE: f32 = 50.0;
/// In ticks.
const ORB_INTERVAL: u32 = 9;
/// Arcs that are seen with every shock.
const ORB_ARCS: usize = 7;

const FIELD_DAMAGE: f32 = 300.0;
const FIELD_SECONDS: f32 = 3.0;
const FIELD_SHIELD: f32 = 2900.0;
const FIELD_SHIELD_SECONDS: f32 = 4.0;

const FLICKER_DAMAGE: f32 = 300.0;
const FLICKER_CHARGE: f32 = 0.5;

pub(crate) const STORM_SECONDS: f32 = 6.0;
const STORM_DAMAGE: f32 = 410.0;
const STORM_INTERVAL: u32 = 5;
/// The same enemy is not struck again for this many ticks. So the storm is terrible for a
/// crowd, but does not kill whoever is alone in it.
const STRUCK_TICKS: u32 = 30;

pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::new("Full after a way of", CHARGE_WAY, "m"),
        Fact::new("Full: jumps to more enemies", JUMPS, ""),
        Fact::new("Each within", JUMP_REACH, "m"),
        Fact::share(
            "Lone enemy: more damage for each unused jump",
            GROUNDED_SHARE,
        ),
    ],
    &[
        Fact::new("Damage of each strike", ORB_DAMAGE, "").grows(),
        Fact::new("Strikes every", ORB_INTERVAL as f32 * DT, "s"),
        Fact::new("Lasts", ORB_SECONDS, "s"),
        Fact::new("Flies at", ORB_SPEED, "m/s"),
    ],
    &[
        Fact::new("Damage", FIELD_DAMAGE, "").grows(),
        Fact::new("Shield", FIELD_SHIELD, "").grows(),
        Fact::new("Shield lasts", FIELD_SHIELD_SECONDS, "s"),
        Fact::share("Enemies move slower", 1.0 - SLOWED_SPEED),
        Fact::new("For", FIELD_SECONDS, "s"),
        Fact::share("Allies move faster", STOKED_SPEED - 1.0),
        Fact::share("Allies fire faster", STOKED_FIRE - 1.0),
        Fact::new("For", FIELD_SHIELD_SECONDS, "s").grows(),
    ],
    &[
        Fact::new("Discharge damage", FLICKER_DAMAGE, "").grows(),
        Fact::share("Charge gained", FLICKER_CHARGE),
    ],
    &[
        Fact::new("Damage of each strike", STORM_DAMAGE, "").grows(),
        Fact::new("Lasts", STORM_SECONDS, "s"),
        Fact::new("Strikes per second", 1.0 / (STORM_INTERVAL as f32 * DT), ""),
        Fact::new("Same enemy at most every", STRUCK_TICKS as f32 * DT, "s"),
        Fact::share("Enemies move slower", 1.0 - SLOWED_SPEED),
    ],
];

/// The ball of `BallLightning` on its way. Where it lands, it becomes a `ZoneKind::Ball`.
pub(crate) struct Orb {
    pub shot: Projectile,
    owner: u8,
    way_left: f32,
}

impl Hero {
    /// How many enemies its next attack jumps to. Uses up the charge.
    pub fn discharge(&mut self) -> u8 {
        (std::mem::take(&mut self.current) * JUMPS) as u8
    }
}

impl World {
    pub(crate) fn update_tempests(&mut self) {
        for player in 0..self.players.len() {
            if self.players[player].hero.kind != Kind::Tempest {
                continue;
            }
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                self.players[player].hero.current = 0.0;
                continue;
            };
            let way = self.position[i].distance(self.previous[i]).min(1.0);
            let hero = &mut self.players[player].hero;
            hero.current = (hero.current + way / CHARGE_WAY).min(1.0);
        }
        self.fly_orbs();
    }

    /// Lightning from an enemy that was hit to those around it.
    pub(crate) fn jump(&mut self, first: usize, jumps: u8, strike: f32, cause: Cause) {
        let team = self.players[cause.player as usize].team;
        let mut hit = vec![first as u32];
        let mut from = first;
        let mut damage = strike;
        for done in 0..jumps {
            let p = self.position[from];
            let next = self
                .combat
                .near_line(p, p, JUMP_REACH)
                .filter(|near| near.team != team && !hit.contains(&near.unit))
                .map(|near| (near.position.distance(p) - near.radius, near.unit))
                .filter(|(distance, _)| *distance < JUMP_REACH)
                .min_by(|a, b| a.0.total_cmp(&b.0));
            let Some((_, unit)) = next else {
                // Nowhere to go, so the rest of the charge stays where it struck.
                if self.bodies[first].kind.is_mobile() {
                    let rest = strike * GROUNDED_SHARE * (jumps - done) as f32;
                    self.combat.damage.push((first as u32, rest, cause));
                }
                return;
            };
            damage *= JUMP_SHARE.sqrt();
            self.combat.damage.push((unit, damage, cause));
            let start = self.above(from);
            self.spark(start, unit as usize, team, 0.2);
            hit.push(unit);
            from = unit as usize;
        }
    }

    fn above(&self, k: usize) -> Vec3 {
        let (p, height) = (self.position[k], self.bodies[k].kind.stats().height);
        Vec3::new(p.x, self.level[k] + height * 0.6, p.y)
    }

    fn spark(&mut self, from: Vec3, k: usize, team: u8, width: f32) {
        let to = self.above(k);
        self.combat.beams.push(Beam {
            from,
            to,
            look: Look::Spark,
            team,
            width,
            age: 0,
        });
        self.effect(EffectKind::Spark, self.position[k], 1.0, 1.2, team);
    }

    pub(crate) fn throw_orb(&mut self, i: usize, to: Vec2) {
        let way = to - self.position[i];
        let direction = way.normalize_or(Vec2::from_angle(self.heading[i]));
        let p = self.position[i];
        let start = Vec3::new(p.x, self.level[i] + 2.4, p.y);
        let velocity = Vec3::new(direction.x, 0.0, direction.y) * ORB_SPEED;
        self.orbs.push(Orb {
            shot: Projectile::plain(start, velocity, Look::Orb, self.bodies[i].team),
            owner: self.bodies[i].owner,
            way_left: way.length(),
        });
    }

    fn fly_orbs(&mut self) {
        let mut orbs = std::mem::take(&mut self.orbs);
        orbs.retain_mut(|orb| {
            let step = (ORB_SPEED * DT).min(orb.way_left);
            orb.shot.previous = orb.shot.position;
            orb.shot.position += orb.shot.velocity.normalize_or_zero() * step;
            orb.way_left -= step;
            let is_blocked = self.is_solid(orb.shot.position);
            if orb.way_left > 0.0 && !is_blocked {
                return true;
            }
            let at = if is_blocked {
                orb.shot.previous
            } else {
                orb.shot.position
            };
            self.zones.push(Zone {
                kind: ZoneKind::Ball,
                position: ground_plane(at),
                radius: Ability::BallLightning.radius(),
                team: orb.shot.team,
                owner: orb.owner,
                slot: 0,
                victim: None,
                age: 0.0,
                duration: ORB_SECONDS,
                damage: 0.0,
            });
            false
        });
        self.orbs = orbs;
    }

    /// The ball shocks everyone around it again and again.
    pub(crate) fn shock(&mut self, zone: &Zone) {
        if zone.age >= zone.duration {
            self.effect(
                EffectKind::Discharge,
                zone.position,
                0.2,
                zone.radius,
                zone.team,
            );
        }
        let tick = (zone.age / DT).round() as u32;
        if tick % ORB_INTERVAL != 1 {
            return;
        }
        let (p, team) = (zone.position, zone.team);
        let damage = ORB_DAMAGE * self.ability_power(zone.owner as usize, 0);
        self.blast(p, zone.radius, damage, zone.cause(), 0.0);
        let mut near: Vec<(f32, u32)> = self
            .combat
            .near_line(p, p, zone.radius)
            .filter(|near| near.team != team)
            .filter(|near| !withstands_abilities(self.bodies[near.unit as usize].kind))
            .map(|near| (near.position.distance(p) - near.radius, near.unit))
            .filter(|(distance, _)| *distance < zone.radius)
            .collect();
        near.sort_by(|a, b| a.0.total_cmp(&b.0));
        let ball = Vec3::new(p.x, self.map.ground().height(p) + 2.4, p.y);
        for &(_, unit) in near.iter().take(ORB_ARCS) {
            self.spark(ball, unit as usize, team, 0.16);
        }
    }

    pub(crate) fn static_field(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let radius = Ability::StaticField.radius();
        let by = self.bodies[i].owner;
        let power = self.ability_power(by as usize, 1);
        let damage = FIELD_DAMAGE * power;
        let hero = &mut self.players[by as usize].hero;
        hero.raise_shield(FIELD_SHIELD * power, FIELD_SHIELD_SECONDS);
        self.blast(p, radius, damage, Cause::ability(by, 1), 0.0);
        self.bless(p, radius, 1 - team, Status::Slowed, FIELD_SECONDS);
        // Its allies take the charge along.
        self.bless(
            p,
            radius,
            team,
            Status::Stoked,
            FIELD_SHIELD_SECONDS * power,
        );
        self.effect(EffectKind::Static, p, 0.2, radius, team);
    }

    /// Be somewhere else at once, and leave a discharge behind.
    pub(crate) fn flicker(&mut self, player: usize, i: usize, to: Vec2) {
        let (from, team) = (self.position[i], self.bodies[i].team);
        let to = self.landing_place(i, to);
        let radius = Ability::Flicker.radius();
        let damage = FLICKER_DAMAGE * self.ability_power(player, 2);
        self.blast(from, radius, damage, Cause::ability(player as u8, 2), 6.0);
        self.effect(EffectKind::Discharge, from, 0.2, radius, team);
        self.position[i] = to;
        self.previous[i] = to;
        self.velocity[i] = Vec2::ZERO;
        self.units[i].orders.clear();
        let heading = self.heading[i];
        self.units[i].settle(to, heading);
        self.effect(EffectKind::Discharge, to, 0.2, 2.4, team);
        let hero = &mut self.players[player].hero;
        hero.plan = None;
        hero.current = (hero.current + FLICKER_CHARGE).min(1.0);
    }

    /// Lightning strikes someone in the zone again and again.
    pub(crate) fn storm(&mut self, zone: &Zone) {
        if !self.tick.is_multiple_of(STORM_INTERVAL) {
            return;
        }
        let (at, team) = (zone.position, zone.team);
        self.bless(at, zone.radius, 1 - team, Status::Slowed, 0.4);
        let now = self.tick;
        self.struck.retain(|&(_, tick)| tick + STRUCK_TICKS > now);
        let near: Vec<u32> = self
            .combat
            .near_line(at, at, zone.radius)
            .filter(|near| near.team != team)
            .filter(|near| near.position.distance(at) - near.radius < zone.radius)
            .filter(|near| {
                let id = self.ids[near.unit as usize];
                self.struck.iter().all(|&(struck, _)| struck != id)
                    && !withstands_abilities(self.bodies[near.unit as usize].kind)
            })
            .map(|near| near.unit)
            .collect();
        let random = self.combat.random() * 0.5 + 0.5;
        let sky = |p: Vec2| Vec3::new(p.x - 4.0, 26.0, p.y - 2.0);
        if let Some(&unit) = near.get((random * near.len() as f32) as usize) {
            let damage = STORM_DAMAGE * self.ability_power(zone.owner as usize, 3);
            self.combat.damage.push((unit, damage, zone.cause()));
            self.struck.push((self.ids[unit as usize], self.tick));
            let from = sky(self.position[unit as usize]);
            self.spark(from, unit as usize, team, 0.5);
        } else {
            // Nobody there, but still a storm.
            let angle = random * 40.0;
            let p = at + Vec2::from_angle(angle) * zone.radius * random.sqrt();
            let to = Vec3::new(p.x, self.map.ground().height(p), p.y);
            self.combat.beams.push(Beam {
                from: sky(p),
                to,
                look: Look::Spark,
                team,
                width: 0.4,
                age: 0,
            });
        }
    }
}
