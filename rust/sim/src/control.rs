//! Crowd control: what takes the control over a unit or a commander away for a moment, and
//! walls of light that no shot passes.

use crate::combat::{Beam, EffectKind, Look};
use crate::hero::ZoneKind;
use crate::kinds::Kind;
use crate::map::size_class;
use crate::status::Status;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::{Vec2, Vec3};

/// Giants shake it off in this part of the time.
const GIANTS: f32 = 0.5;
/// Ticks between two flashes over the head of a stunned unit.
const DAZE_INTERVAL: u32 = 12;

/// A unit in the air, on its way to where someone threw it.
pub(crate) struct Toss {
    unit: UnitId,
    from: Vec2,
    to: Vec2,
    age: f32,
    duration: f32,
    height: f32,
}

impl World {
    fn resists_control(&self, k: usize) -> bool {
        !self.bodies[k].kind.is_mobile() || self.is_spared(k)
    }

    fn control_seconds(&self, k: usize, seconds: f32) -> u32 {
        let factor = if self.bodies[k].kind.is_giant() {
            GIANTS
        } else {
            1.0
        };
        self.tick + (seconds * factor * TICK_RATE as f32) as u32
    }

    /// It can do nothing at all: not move, not shoot and not use abilities.
    pub(crate) fn stun(&mut self, k: usize, seconds: f32) {
        if self.resists_control(k) {
            return;
        }
        let until = self.control_seconds(k, seconds);
        self.units[k].status.give(Status::Stunned, until);
        if self.bodies[k].kind.is_commander() {
            let hero = &mut self.players[self.bodies[k].owner as usize].hero;
            hero.hook = None;
            hero.lance_aim = None;
            hero.breath = 0.0;
            hero.recall = 0.0;
            hero.cloak = 0.0;
        }
    }

    /// It cannot move, but it can shoot.
    pub(crate) fn root(&mut self, k: usize, seconds: f32) {
        if self.resists_control(k) {
            return;
        }
        let until = self.control_seconds(k, seconds);
        self.units[k].status.give(Status::Rooted, until);
        if self.bodies[k].kind.is_commander() {
            let hero = &mut self.players[self.bodies[k].owner as usize].hero;
            hero.recall = 0.0;
        }
    }

    pub(crate) fn is_stunned(&self, k: usize) -> bool {
        self.units[k].status.has(Status::Stunned, self.tick)
    }

    pub(crate) fn is_held(&self, k: usize) -> bool {
        let status = &self.units[k].status;
        status.has(Status::Stunned, self.tick) || status.has(Status::Rooted, self.tick)
    }

    /// Enemies of a team in a circle that control can reach.
    pub(crate) fn enemies_in(&self, at: Vec2, radius: f32, team: u8) -> Vec<usize> {
        (0..self.bodies.len())
            .filter(|&k| {
                let body = &self.bodies[k];
                body.team != team
                    && body.kind.is_mobile()
                    && self.position[k].distance(at) - body.radius < radius
                    && !self.is_spared(k)
            })
            .collect()
    }

    pub(crate) fn stun_all(&mut self, at: Vec2, radius: f32, team: u8, seconds: f32) {
        for k in self.enemies_in(at, radius, team) {
            self.stun(k, seconds);
        }
    }

    pub(crate) fn root_all(&mut self, at: Vec2, radius: f32, team: u8, seconds: f32) {
        for k in self.enemies_in(at, radius, team) {
            self.root(k, seconds);
        }
    }

    /// Throw a unit through the air. It can do nothing until it lands. Giants stay on the
    /// ground, and so does Toll in siege mode.
    pub(crate) fn toss(&mut self, k: usize, to: Vec2, seconds: f32, height: f32) {
        let body = self.bodies[k];
        if self.resists_control(k) || body.kind.is_giant() {
            return;
        }
        if body.kind == Kind::Toll && self.players[body.owner as usize].hero.is_rooted() {
            self.stun(k, seconds);
            return;
        }
        let from = self.position[k];
        let to = if body.kind.is_commander() {
            self.landing_place(k, to)
        } else {
            let class = size_class(body.radius);
            match self.map.nearest_passable(class, to, None) {
                Some(cell) if cell == self.map.cell_at(to) => to,
                Some(cell) => self.map.cell_center(cell),
                None => from,
            }
        };
        self.stun(k, seconds);
        let unit = self.ids[k];
        self.tosses.retain(|toss| toss.unit != unit);
        self.tosses.push(Toss {
            unit,
            from,
            to,
            age: 0.0,
            duration: seconds,
            height,
        });
    }

    /// Throw everyone in a circle away from its middle.
    pub(crate) fn push_out(&mut self, at: Vec2, radius: f32, team: u8, way: f32, seconds: f32) {
        for k in self.enemies_in(at, radius, team) {
            let p = self.position[k];
            let to = p + (p - at).normalize_or(Vec2::X) * way;
            self.toss(k, to, seconds, 2.5);
        }
    }

    pub(crate) fn fly_tosses(&mut self) {
        let mut tosses = std::mem::take(&mut self.tosses);
        tosses.retain_mut(|toss| {
            let Some(k) = self.find(toss.unit) else {
                return false;
            };
            toss.age += DT;
            let t = (toss.age / toss.duration).min(1.0);
            self.position[k] = toss.from.lerp(toss.to, t);
            self.velocity[k] = Vec2::ZERO;
            self.knock[k] = Vec2::ZERO;
            if t >= 1.0 && self.units[k].orders.is_empty() {
                let heading = self.heading[k];
                self.units[k].settle(toss.to, heading);
            }
            t < 1.0
        });
        self.tosses = tosses;
        if self.tick.is_multiple_of(DAZE_INTERVAL) {
            for k in 0..self.units.len() {
                if self.is_stunned(k) {
                    let body = self.bodies[k];
                    let above = body.kind.stats().height + 0.5;
                    self.effect(
                        EffectKind::Daze,
                        self.position[k],
                        above,
                        body.radius,
                        body.team,
                    );
                } else if self.units[k].status.has(Status::Rooted, self.tick) {
                    let body = self.bodies[k];
                    self.effect(
                        EffectKind::Bind,
                        self.position[k],
                        0.2,
                        body.radius,
                        body.team,
                    );
                }
            }
        }
    }

    /// How high a unit is in the air.
    pub(crate) fn toss_height(&self, unit: UnitId) -> f32 {
        let toss = self.tosses.iter().find(|toss| toss.unit == unit);
        toss.map_or(0.0, |toss| {
            let t = toss.age / toss.duration;
            toss.height * 4.0 * t * (1.0 - t)
        })
    }

    /// Whether a shot of `team` on its way from `a` to `b` meets an enemy wall of light.
    pub(crate) fn is_stopped(&self, team: u8, a: Vec2, b: Vec2) -> bool {
        self.zones
            .iter()
            .filter(|zone| zone.kind == ZoneKind::LightWall && zone.team != team)
            .any(|wall| {
                let along = wall.direction.perp() * wall.radius;
                let (c, d) = (wall.position - along, wall.position + along);
                let side = |p: Vec2, q: Vec2, r: Vec2| (q - p).perp_dot(r - p) > 0.0;
                side(a, b, c) != side(a, b, d) && side(c, d, a) != side(c, d, b)
            })
    }

    /// Bright bars show where the wall stands.
    pub(crate) fn draw_wall(&mut self, at: Vec2, direction: Vec2, half: f32, team: u8) {
        let along = direction.perp() * half;
        let ground = self.map.ground().height(at);
        for (height, width) in [(0.4, 0.3), (1.7, 0.16), (3.0, 0.22)] {
            let point = |p: Vec2| Vec3::new(p.x, ground + height, p.y);
            self.combat.beams.push(Beam {
                from: point(at - along),
                to: point(at + along),
                look: Look::Verse,
                team,
                width,
                age: 1,
            });
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hero::Ability;
    use crate::map::Map;

    fn field() -> World {
        World::new(Map::new(160, 80, |_| false, |_| 0.0))
    }

    fn run(w: &mut World, seconds: f32) {
        for _ in 0..(seconds * TICK_RATE as f32).round() as u32 {
            w.step();
        }
    }

    #[test]
    fn a_stun_takes_everything_and_a_root_only_the_way() {
        for (is_stun, may_shoot) in [(true, false), (false, true)] {
            for kind in [Kind::Tank, Kind::Kiln] {
                let mut w = field();
                let id = w.spawn(kind, 0, Vec2::new(40.0, 40.0)).unwrap();
                let pad = w.spawn(Kind::Factory, 1, Vec2::new(53.0, 40.0)).unwrap();
                let k = w.slot(id);
                if is_stun {
                    w.stun(k, 2.0);
                } else {
                    w.root(k, 2.0);
                }
                w.order_attack(&[id], pad);
                run(&mut w, 1.9);
                assert_eq!(w.health(pad) < 1.0, may_shoot, "{kind:?}");
                w.order_move(&[id], Vec2::new(20.0, 40.0), false);
                let place = w.position(id);
                w.step();
                assert!(w.position(id).distance(place) < 0.01, "{kind:?} walked");
                run(&mut w, 2.0);
                assert!(w.position(id).x < 38.0, "{kind:?} is free again");
            }
        }
    }

    #[test]
    fn a_stunned_commander_uses_no_abilities_and_a_rooted_one_does_not_leap() {
        let leaps = |is_stun: bool, ability: Ability| {
            let mut w = field();
            let id = w.spawn(Kind::Shrike, 0, Vec2::new(40.0, 40.0)).unwrap();
            let k = w.slot(id);
            if is_stun {
                w.stun(k, 1.0);
            } else {
                w.root(k, 1.0);
            }
            w.cast(id, ability, Vec2::new(50.0, 40.0));
            w.cooldowns(0)[ability.slot()] > 0.0
        };
        assert!(!leaps(true, Ability::Lance) && !leaps(true, Ability::Pounce));
        assert!(leaps(false, Ability::Lance) && !leaps(false, Ability::Pounce));
    }

    #[test]
    fn giants_shake_it_off_earlier_and_buildings_do_not_care() {
        let held = |kind: Kind| {
            let mut w = field();
            let id = w.spawn(kind, 0, Vec2::new(40.0, 40.0)).unwrap();
            let k = w.slot(id);
            w.stun(k, 2.0);
            w.toss(k, Vec2::new(50.0, 40.0), 0.5, 2.0);
            let mut ticks = 0;
            while w.is_stunned(k) {
                w.step();
                ticks += 1;
            }
            (ticks, w.position(id).x > 45.0)
        };
        assert_eq!(held(Kind::Tank), (60, true));
        assert_eq!(held(Kind::Kiln), (60, true));
        assert_eq!(held(Kind::Colossus), (30, false), "and stay on the ground");
        assert_eq!(held(Kind::Turret), (0, false));
    }
}
