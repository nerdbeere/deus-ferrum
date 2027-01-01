//! The commander "Shrike, the Impaler".
//!
//! Shrike hunts single large targets. The longer it holds back, the harder its next hit, so
//! it strikes, slips away and waits, instead of standing in the front line.

use crate::brood::SKITTER_DAMAGE;
use crate::catalog::{Fact, Facts};
use crate::combat::{Beam, EffectKind, Look, Projectile, STOKED_FIRE, ground_plane};
use crate::hero::{Ability, Hero, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::map::size_class;
use crate::stats::Cause;
use crate::status::{HASTENED_SPEED, STOKED_SPEED, Status};
use crate::world::{Body, DT, UnitId, World};
use glam::{Vec2, Vec3};

/// Seconds without an attack until its patience is full; it grows faster while cloaked.
const PATIENCE_SECONDS: f32 = 5.0;
const CLOAKED_PATIENCE: f32 = 2.0;
/// Extra damage of the next hit with full patience.
const PATIENT_POWER: f32 = 2.0;
/// Health per second with full patience.
pub(crate) const PATIENT_RECOVERY: f32 = 175.0;

const LANCE_SPEED: f32 = 80.0;
/// It stands still and everyone sees where the lance will go.
pub(crate) const LANCE_WINDUP: f32 = 0.5;
const LANCE_DAMAGE: f32 = 520.0;
/// Factor against giants and commanders.
const AGAINST_GREAT: f32 = 1.4;

pub(crate) const CLOAK_SECONDS: f32 = 6.0;
pub(crate) const CLOAK_SPEED: f32 = 1.3;
/// Vanishing, it calls its allies to the hunt.
const CALL_RADIUS: f32 = 14.0;
const CALL_SECONDS: f32 = 4.0;
/// The first part of it, in which they charge.
const CHARGE_SECONDS: f32 = CALL_SECONDS * 0.5;
/// An enemy this close sees it anyway.
const CLOAK_REVEAL: f32 = 8.0;

const LEAP_SPEED: f32 = 34.0;
const LEAP_HEIGHT: f32 = 8.0;
const LANDING_DAMAGE: f32 = 485.0;
const LANDING_PATIENCE: f32 = 0.5;

const VERDICT_DELAY: f32 = 1.6;
const VERDICT_DAMAGE: f32 = 1200.0;
/// Plus this part of all health that the victim has lost.
const VERDICT_SHARE: f32 = 0.3;
/// The victim gets away beyond this distance, or behind a cliff.
const VERDICT_REACH: f32 = 38.0;

pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::new("Full after", PATIENCE_SECONDS, "s"),
        Fact::new(
            "Full after, cloaked",
            PATIENCE_SECONDS / CLOAKED_PATIENCE,
            "s",
        ),
        Fact::share("Full: stronger attack or Lance", PATIENT_POWER),
        Fact::new("Full: health per second", PATIENT_RECOVERY, ""),
    ],
    &[
        Fact::new("Damage", LANCE_DAMAGE, "").grows(),
        Fact::share("More to giants and commanders", AGAINST_GREAT - 1.0),
        Fact::new("Flies after", LANCE_WINDUP, "s"),
    ],
    &[
        Fact::new("Hidden for", CLOAK_SECONDS, "s").grows(),
        Fact::share("Hidden: faster", CLOAK_SPEED - 1.0),
        Fact::new("Seen by enemies within", CLOAK_REVEAL, "m"),
        Fact::new("Allies within", CALL_RADIUS, "m"),
        Fact::share("Allies charge: faster", HASTENED_SPEED - 1.0),
        Fact::new("Charge lasts", CHARGE_SECONDS, "s"),
        Fact::share("Allies move faster", STOKED_SPEED - 1.0),
        Fact::share("Allies fire faster", STOKED_FIRE - 1.0),
        Fact::new("For", CALL_SECONDS, "s").grows(),
    ],
    &[
        Fact::new("Landing damage", LANDING_DAMAGE, "").grows(),
        Fact::share("Patience back", LANDING_PATIENCE),
    ],
    &[
        Fact::new("Damage", VERDICT_DAMAGE, "").grows(),
        Fact::share("Plus, of the health already lost", VERDICT_SHARE),
        Fact::new("Strikes after", VERDICT_DELAY, "s"),
        Fact::new("Escape beyond", VERDICT_REACH, "m"),
    ],
];

pub(crate) struct Leap {
    from: Vec2,
    to: Vec2,
    /// Heights of the ground at both ends.
    ground: (f32, f32),
    duration: f32,
    age: f32,
}

impl Leap {
    fn progress(&self) -> f32 {
        (self.age / self.duration).min(1.0)
    }

    fn position(&self) -> Vec2 {
        self.from.lerp(self.to, self.progress())
    }

    /// Absolute, so that the arc stays smooth above cliffs.
    fn height(&self) -> f32 {
        let t = self.progress();
        let ground = self.ground.0 + (self.ground.1 - self.ground.0) * t;
        ground + LEAP_HEIGHT * 4.0 * t * (1.0 - t)
    }
}

/// A shot that goes through everyone: `Lance` and `Decree`.
pub(crate) struct Lance {
    pub shot: Projectile,
    owner: u8,
    way_left: f32,
    damage: f32,
    /// Factor against giants and commanders.
    against_great: f32,
    radius: f32,
    /// What it does to whoever it hits, and for how many ticks.
    pub brand: Option<(Status, u32)>,
    hit: Vec<UnitId>,
}

fn is_great(kind: Kind) -> bool {
    kind.is_commander() || kind.is_giant()
}

impl Hero {
    /// Factor for the damage of its next hit.
    pub fn patient_power(&self) -> f32 {
        1.0 + PATIENT_POWER * self.patience
    }

    pub fn update_patience(&mut self) {
        self.cloak = (self.cloak - DT).max(0.0);
        if self.kind == Kind::Shrike {
            let rate = if self.cloak > 0.0 {
                CLOAKED_PATIENCE
            } else {
                1.0
            };
            self.patience = (self.patience + DT * rate / PATIENCE_SECONDS).min(1.0);
        }
    }
}

impl World {
    pub fn is_cloaked(&self, id: UnitId) -> bool {
        self.is_cloaked_at(self.slot(id))
    }

    /// Whether the unit at this index is cloaked.
    pub(crate) fn is_cloaked_at(&self, i: usize) -> bool {
        let body = &self.bodies[i];
        body.kind.is_commander() && self.players[body.owner as usize].hero.cloak > 0.0
    }

    /// How high a leaping commander is above the ground.
    pub fn leap_height(&self, player: usize) -> f32 {
        let hero = &self.players[player].hero;
        hero.leap.as_ref().map_or(0.0, |leap| {
            let ground = self.map.ground().height(leap.position());
            (leap.height() - ground).max(0.0)
        })
    }

    /// Take cloaked commanders out of what the other team knows.
    pub(crate) fn hide_cloaked(&mut self) {
        for player in &self.players {
            if player.hero.cloak <= 0.0 {
                continue;
            }
            let Some(i) = player.commander.and_then(|id| self.find(id)) else {
                continue;
            };
            let p = self.position[i];
            let is_close = |(body, q): (&Body, &Vec2)| {
                body.team != player.team && q.distance(p) - body.radius < CLOAK_REVEAL
            };
            if !self.bodies.iter().zip(&self.position).any(is_close) {
                self.known[i].seen = 1 << player.team;
                self.known[i].radar &= 1 << player.team;
            }
        }
    }

    /// The signal for the hunt: allies around it charge.
    pub(crate) fn call_hunt(&mut self, i: usize, power: f32) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        self.bless(p, CALL_RADIUS, team, Status::Stoked, CALL_SECONDS * power);
        self.bless(p, CALL_RADIUS, team, Status::Hastened, CHARGE_SECONDS);
        self.effect(EffectKind::Hunt, p, 0.4, CALL_RADIUS, team);
    }

    /// Shrike stands until the lance flies. A thin line warns everyone in its way.
    pub(crate) fn aim_lance(&mut self, player: usize, i: usize) {
        let Some((direction, left)) = self.players[player].hero.lance_aim else {
            return;
        };
        if left <= 0.0 {
            self.players[player].hero.lance_aim = None;
            self.throw_lance(player, i, direction);
            return;
        }
        self.players[player].hero.lance_aim = Some((direction, left - DT));
        self.heading[i] = direction.to_angle();
        let end = self.position[i] + direction * Ability::Lance.range();
        self.sight_line(i, end, self.level[i] + 2.2);
    }

    fn sight_line(&mut self, i: usize, to: Vec2, height: f32) {
        let p = self.position[i];
        self.combat.beams.push(Beam {
            from: Vec3::new(p.x, self.level[i] + 2.2, p.y),
            to: Vec3::new(to.x, height, to.y),
            look: Look::Lance,
            team: self.bodies[i].team,
            width: 0.1,
            age: 0,
        });
    }

    pub(crate) fn throw_lance(&mut self, player: usize, i: usize, direction: Vec2) {
        let power = self.ability_power(player, 0);
        let hero = &mut self.players[player].hero;
        let damage = power * LANCE_DAMAGE * hero.patient_power();
        hero.patience = 0.0;
        let mut lance = self.lance(i, direction, Ability::Lance, Look::Lance, damage);
        lance.against_great = AGAINST_GREAT;
        self.lances.push(lance);
    }

    /// Leaves from the commander's place, and is not in the world yet.
    pub(crate) fn lance(
        &self,
        i: usize,
        direction: Vec2,
        ability: Ability,
        look: Look,
        damage: f32,
    ) -> Lance {
        let p = self.position[i];
        let start = Vec3::new(p.x, self.level[i] + 2.2, p.y);
        let velocity = Vec3::new(direction.x, 0.0, direction.y) * LANCE_SPEED;
        Lance {
            shot: Projectile::plain(start, velocity, look, self.bodies[i].team),
            owner: self.bodies[i].owner,
            way_left: ability.range(),
            damage,
            against_great: 1.0,
            radius: ability.radius(),
            brand: None,
            hit: Vec::new(),
        }
    }

    pub(crate) fn fly_lances(&mut self) {
        let mut lances = std::mem::take(&mut self.lances);
        lances.retain_mut(|lance| {
            let shot = &mut lance.shot;
            shot.previous = shot.position;
            shot.position += shot.velocity * DT;
            lance.way_left -= LANCE_SPEED * DT;
            let (a, b) = (ground_plane(shot.previous), ground_plane(shot.position));
            let way = b - a;
            let mut found = Vec::new();
            for target in self.combat.near_line(a, b, lance.radius) {
                let along = (target.position - a).dot(way) / way.length_squared();
                let closest = a + way * along.clamp(0.0, 1.0);
                let reach = target.radius + lance.radius;
                if target.team != shot.team && target.position.distance(closest) < reach {
                    found.push(target.unit);
                }
            }
            for unit in found {
                let k = unit as usize;
                if lance.hit.contains(&self.ids[k]) {
                    continue;
                }
                lance.hit.push(self.ids[k]);
                let factor = if is_great(self.bodies[k].kind) {
                    lance.against_great
                } else {
                    1.0
                };
                self.combat.damage.push((
                    unit,
                    lance.damage * factor,
                    Cause::ability(lance.owner, 0),
                ));
                if let Some((status, ticks)) = lance.brand {
                    self.units[k].status.give(status, self.tick + ticks);
                }
                // Only a decree has a brand.
                let kind = if lance.brand.is_some() {
                    EffectKind::Brand
                } else {
                    EffectKind::Pierce
                };
                self.effect(kind, self.position[k], 1.4, 1.8, shot.team);
            }
            lance.way_left > 0.0 && !self.is_solid(shot.position)
        });
        self.lances = lances;
    }

    /// Jump over whatever is in between, to a place that is connected to this one.
    pub(crate) fn leap(&mut self, player: usize, i: usize, to: Vec2) {
        let from = self.position[i];
        let to = self.landing_place(i, to);
        let ground = self.map.ground();
        let hero = &mut self.players[player].hero;
        hero.plan = None;
        hero.leap = Some(Leap {
            from,
            to,
            ground: (ground.height(from), ground.height(to)),
            duration: (from.distance(to) / LEAP_SPEED).max(0.25),
            age: 0.0,
        });
        self.units[i].orders.clear();
        let team = self.bodies[i].team;
        let kind = if self.bodies[i].kind == Kind::Shrike {
            EffectKind::Pounce
        } else {
            EffectKind::Skitter
        };
        self.effect(kind, from, 0.2, 2.0, team);
    }

    /// The closest place to `to` where a unit fits and from where it can walk back.
    pub(crate) fn landing_place(&self, i: usize, to: Vec2) -> Vec2 {
        let from = self.position[i];
        let class = size_class(self.bodies[i].radius);
        let place = self
            .map
            .nearest_passable(class, from, None)
            .map(|cell| self.map.component(class, cell))
            .and_then(|component| self.map.nearest_passable(class, to, Some(component)));
        match place {
            Some(cell) if cell == self.map.cell_at(to) => to,
            Some(cell) => self.map.cell_center(cell),
            None => from,
        }
    }

    /// Move a leaping commander. True if it is in the air.
    pub(crate) fn fly_leap(&mut self, player: usize, i: usize) -> bool {
        let Some(leap) = &mut self.players[player].hero.leap else {
            return false;
        };
        leap.age += DT;
        let (at, landed) = (leap.position(), leap.progress() >= 1.0);
        self.position[i] = at;
        self.velocity[i] = Vec2::ZERO;
        if landed {
            let hero = &mut self.players[player].hero;
            hero.leap = None;
            let (ability, damage, effect) = if hero.kind == Kind::Shrike {
                hero.patience = (hero.patience + LANDING_PATIENCE).min(1.0);
                (Ability::Pounce, LANDING_DAMAGE, EffectKind::Pounce)
            } else {
                (Ability::Skitter, SKITTER_DAMAGE, EffectKind::Skitter)
            };
            let heading = self.heading[i];
            self.units[i].settle(at, heading);
            let (radius, team) = (ability.radius(), self.bodies[i].team);
            self.blast(
                at,
                radius,
                damage * self.ability_power(player, 2),
                Cause::ability(player as u8, 2),
                6.0,
            );
            self.effect(effect, at, 0.2, radius, team);
        }
        true
    }

    /// Where a leaping commander belongs, whatever it would bump into on the ground.
    pub(crate) fn leap_position(&self, i: usize) -> Option<Vec2> {
        let body = &self.bodies[i];
        let hero = &self.players[body.owner as usize].hero;
        let leap = hero.leap.as_ref().filter(|_| body.kind.is_commander())?;
        Some(leap.position())
    }

    /// The enemy in the circle that is closest to its middle. Commanders and giants come first.
    pub(crate) fn find_victim(&self, i: usize, target: Vec2) -> Option<UnitId> {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let at = p + (target - p).clamp_length_max(Ability::Verdict.range());
        (0..self.bodies.len())
            .filter(|&k| {
                let body = &self.bodies[k];
                body.team != team
                    && body.kind.is_mobile()
                    && self.known[k].seen & (1 << team) != 0
                    && self.position[k].distance(at) - body.radius < Ability::Verdict.radius()
            })
            .min_by(|&a, &b| {
                let rank = |k: usize| {
                    let gap = self.position[k].distance(at) - self.bodies[k].radius;
                    (!is_great(self.bodies[k].kind), gap)
                };
                let (a, b) = (rank(a), rank(b));
                a.0.cmp(&b.0).then(a.1.total_cmp(&b.1))
            })
            .map(|k| self.ids[k])
    }

    pub(crate) fn mark(&mut self, player: usize, victim: UnitId) {
        let k = self.slot(victim);
        self.zones.push(Zone {
            kind: ZoneKind::Mark,
            position: self.position[k],
            radius: self.bodies[k].radius + 2.2,
            team: self.players[player].team,
            owner: player as u8,
            slot: 3,
            victim: Some(victim),
            age: 0.0,
            duration: VERDICT_DELAY,
            damage: VERDICT_DAMAGE * self.ability_power(player, 3),
        });
    }

    /// The mark follows its victim until the lance falls. Returns whether it still stands.
    pub(crate) fn follow_victim(&mut self, zone: &mut Zone) -> bool {
        let owner = self.players[zone.owner as usize].commander;
        let (Some(i), Some(k)) = (
            owner.and_then(|id| self.find(id)),
            zone.victim.and_then(|id| self.find(id)),
        ) else {
            return false;
        };
        let (p, q) = (self.position[i], self.position[k]);
        zone.position = q;
        if zone.age < zone.duration {
            // Cover breaks the line, and the victim sees that.
            if self.map.open_line(p, q) && p.distance(q) <= VERDICT_REACH {
                self.sight_line(i, q, self.level[k] + 2.2);
            }
            return true;
        }
        if p.distance(q) > VERDICT_REACH || !self.map.open_line(p, q) {
            return false;
        }
        let stats = self.bodies[k].kind.stats();
        let lost = self.full_health(k) - self.units[k].health;
        self.combat
            .damage
            .push((k as u32, zone.damage + VERDICT_SHARE * lost, zone.cause()));
        self.combat.beams.push(Beam {
            from: Vec3::new(p.x, self.level[i] + 2.6, p.y),
            to: Vec3::new(q.x, self.level[k] + stats.height * 0.6, q.y),
            look: Look::Lance,
            team: zone.team,
            width: 0.7,
            age: 0,
        });
        self.effect(EffectKind::Verdict, q, 0.3, zone.radius + 2.0, zone.team);
        false
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::map::Map;

    #[test]
    fn the_verdict_hits_whom_it_points_at_and_punishes_the_wounded() {
        let full = Kind::Colossus.stats().health;
        let damage = |lost: f32| {
            let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
            let mut spawn = |kind, team, x, y| w.spawn(kind, team, Vec2::new(x, y)).unwrap();
            let shrike = spawn(Kind::Shrike, 0, 30.0, 40.0);
            let giant = spawn(Kind::Colossus, 1, 58.0, 40.0);
            let bot = spawn(Kind::Bot, 1, 58.0, 47.0);
            w.step();
            let k = w.slot(giant);
            w.units[k].health -= full * lost;
            w.cast(shrike, Ability::Verdict, Vec2::new(58.0, 43.0));
            // Walking, it does not shoot.
            w.order_move(&[shrike], Vec2::new(40.0, 20.0), false);
            for _ in 0..60 {
                w.step();
            }
            assert_eq!(w.health(bot), 1.0);
            (1.0 - lost - w.health(giant)) * full
        };
        let (healthy, wounded) = (damage(0.0), damage(0.5));
        assert!((healthy - VERDICT_DAMAGE).abs() < 5.0, "{healthy}");
        let expected = VERDICT_DAMAGE + VERDICT_SHARE * 0.5 * full;
        assert!((wounded - expected).abs() < 5.0, "{wounded}");
    }
}
