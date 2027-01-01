//! Whom the units of a wave attack, by the rules of minions in League of Legends: they stay
//! with their target, take on units before buildings and commanders last, and turn on
//! whoever attacks a commander of theirs next to them.

use crate::kinds::{Kind, Weapon};
use crate::paragon::DECREE_CALL;
use crate::world::{TICK_RATE, Unit, UnitId, World};

/// Units this close to an attacked commander come to its help.
const CALL_RADIUS: f32 = 24.0;
/// If the culprit is no further than this out of their range, and for how long after its
/// last attack.
const CHASE: f32 = 6.0;
const ANGER_TICKS: u32 = 3 * TICK_RATE;
/// Without being called, they only care about commanders that are almost in range.
const TOLERANCE: f32 = 2.5;
/// Attackers of a commander seem this much closer than they are.
const THREAT: f32 = 0.6;

impl World {
    /// Does it follow these rules? Drones and commanders have a mind of their own.
    pub(crate) fn is_wave_unit(&self, i: usize) -> bool {
        self.is_lanes && self.bodies[i].kind.is_wave_unit()
    }

    /// Added to the score of a target, so that lower ranks always come first. `None` if it
    /// is out of the question.
    pub(crate) fn wave_rank(&self, k: usize, gap: f32, weapon: &Weapon) -> Option<f32> {
        let kind = self.bodies[k].kind;
        if kind.is_commander() {
            (gap <= weapon.range + TOLERANCE).then_some(2000.0)
        } else if kind == Kind::Drone {
            // Otherwise a wave would do nothing but shoot down drones.
            (gap <= weapon.range + TOLERANCE).then_some(1500.0)
        } else if kind.is_mobile() {
            Some(0.0)
        } else {
            Some(1000.0)
        }
    }

    /// How close an enemy unit seems.
    pub(crate) fn threat(&self, k: usize) -> f32 {
        if self.combat.is_threat[k] {
            THREAT
        } else {
            1.0
        }
    }

    /// Which units attack a commander right now.
    pub(crate) fn find_threats(&mut self) {
        let mut threats = std::mem::take(&mut self.combat.is_threat);
        threats.clear();
        threats.extend(self.units.iter().map(|unit| {
            let target = unit.gun.target.filter(|_| unit.gun.in_range);
            let target = target.and_then(|id| self.find(id));
            target.is_some_and(|k| self.bodies[k].kind.is_commander())
        }));
        self.combat.is_threat = threats;
    }

    // Runs within `pick_targets`, where `self.units` is empty.
    /// Whether a unit goes on with what it attacks, instead of looking around.
    pub(crate) fn keeps_target(&self, i: usize, unit: &Unit, weapon: &Weapon) -> bool {
        let Some(k) = unit.gun.target.and_then(|id| self.find(id)) else {
            return false;
        };
        let body = &self.bodies[k];
        let gap = self.position[i].distance(self.position[k]) - body.radius;
        let is_busy = unit.gun.in_range && unit.gun.in_sight && unit.gun.blocked < 3;
        if self.bodies[i].kind.is_commander() {
            return is_busy && gap <= self.weapon_range(i, weapon);
        }
        let is_angry = self.tick < unit.gun.angry_until;
        if body.kind.is_commander() {
            return is_angry && gap <= weapon.range + CHASE;
        }
        if is_angry {
            // A decree named it, also if it is a bastion or not in range yet.
            return gap <= DECREE_CALL;
        }
        body.kind.is_wave_unit() && is_busy && gap <= weapon.range + 0.5
    }

    /// A commander attacks another one: the units next to the victim turn on it.
    pub(crate) fn call_wave(&mut self, victim: usize, culprit: usize) {
        if !self.is_lanes {
            return;
        }
        let (at, team) = (self.position[victim], self.bodies[victim].team);
        let (place, id) = (self.position[culprit], self.ids[culprit]);
        for i in 0..self.bodies.len() {
            let p = self.position[i];
            if self.bodies[i].team != team || !self.is_wave_unit(i) || p.distance(at) > CALL_RADIUS
            {
                continue;
            }
            let Some(weapon) = &self.bodies[i].kind.stats().weapon else {
                continue;
            };
            let gap = p.distance(place) - self.bodies[culprit].radius;
            let is_possible = gap <= weapon.range + CHASE
                && gap >= weapon.min_range
                && self.can_target(i, weapon, id);
            if is_possible {
                let gun = &mut self.units[i].gun;
                if gun.target != Some(id) {
                    gun.target = Some(id);
                    gun.is_new = true;
                }
                gun.angry_until = self.tick + ANGER_TICKS;
            }
        }
    }

    /// Whom a unit is attacking, or about to.
    pub fn target_of(&self, id: UnitId) -> Option<UnitId> {
        self.units[self.slot(id)].gun.target
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::map::Map;
    use crate::stats::Cause;
    use glam::vec2;

    fn field() -> World {
        let mut w = World::new(Map::new(160, 80, |_| false, |_| 0.0));
        w.is_lanes = true;
        // Nobody attacks unless the test says so.
        for player in &mut w.players {
            player.hero.auto_attack = false;
        }
        w
    }

    fn add(w: &mut World, kind: Kind, player: u8, x: f32, y: f32) -> UnitId {
        w.spawn(kind, player, vec2(x, y)).unwrap()
    }

    fn row(w: &mut World, kind: Kind, player: u8, x: f32) -> Vec<UnitId> {
        (0..6)
            .map(|k| add(w, kind, player, x, 34.0 + k as f32 * 2.0))
            .collect()
    }

    fn run(w: &mut World, seconds: f32) {
        for _ in 0..(seconds * TICK_RATE as f32) as u32 {
            w.step();
        }
    }

    fn count(w: &World, units: &[UnitId], target: UnitId) -> usize {
        let alive = units.iter().filter(|&&id| w.is_alive(id));
        alive.filter(|&&id| w.target_of(id) == Some(target)).count()
    }

    #[test]
    fn units_fight_units_even_if_a_commander_is_closer() {
        let mut w = field();
        let mine = row(&mut w, Kind::Bot, 0, 50.0);
        let hero = add(&mut w, Kind::Barrow, 1, 58.0, 39.0);
        // They would not live long enough otherwise.
        let foes = row(&mut w, Kind::Tank, 1, 63.0);
        run(&mut w, 1.5);
        assert!(foes.iter().any(|&foe| count(&w, &mine, foe) > 0));
        assert_eq!(count(&w, &mine, hero), 0);
    }

    #[test]
    fn a_lone_commander_is_attacked_until_a_wave_arrives() {
        let mut w = field();
        let mine = row(&mut w, Kind::Tank, 0, 50.0);
        let hero = add(&mut w, Kind::Barrow, 1, 60.0, 39.0);
        run(&mut w, 1.0);
        assert!(count(&w, &mine, hero) >= 5);
        row(&mut w, Kind::Tank, 1, 64.0);
        run(&mut w, 1.0);
        assert_eq!(count(&w, &mine, hero), 0);
    }

    #[test]
    fn units_stay_with_their_target_when_a_closer_one_comes() {
        let mut w = field();
        let mine = add(&mut w, Kind::Tank, 0, 50.0, 40.0);
        let first = add(&mut w, Kind::Colossus, 1, 62.0, 40.0);
        // Unfinished, so it does not fight back.
        let k = w.slot(first);
        w.units[k].build_left = 100.0;
        run(&mut w, 1.0);
        assert_eq!(w.target_of(mine), Some(first));
        let closer = add(&mut w, Kind::Tank, 1, 55.0, 40.0);
        run(&mut w, 1.0);
        assert_eq!(w.target_of(mine), Some(first), "not {closer}");
    }

    #[test]
    fn attacking_a_commander_turns_its_wave_on_the_attacker_for_a_while() {
        let mut w = field();
        let hurt = add(&mut w, Kind::Barrow, 0, 48.0, 39.0);
        let mine = row(&mut w, Kind::Tank, 0, 51.0);
        let culprit = add(&mut w, Kind::Barrow, 1, 60.0, 39.0);
        row(&mut w, Kind::Tank, 1, 64.0);
        run(&mut w, 1.0);
        assert_eq!(count(&w, &mine, culprit), 0);
        // An ability that hits it is not enough, unlike for bastions.
        let k = w.slot(hurt) as u32;
        w.combat.damage.push((k, 100.0, Cause::ability(1, 0)));
        w.step();
        assert_eq!(count(&w, &mine, culprit), 0);

        w.order_attack(&[culprit], hurt);
        run(&mut w, 1.2);
        assert!(count(&w, &mine, culprit) >= 4, "they help");
        w.order_stop(&[culprit]);
        w.players[1].hero.is_engaged = false;
        run(&mut w, ANGER_TICKS as f32 / TICK_RATE as f32 + 0.6);
        assert_eq!(count(&w, &mine, culprit), 0, "and calm down again");
    }

    #[test]
    fn a_wave_far_away_does_not_care() {
        let mut w = field();
        let hurt = add(&mut w, Kind::Barrow, 0, 30.0, 39.0);
        let culprit = add(&mut w, Kind::Barrow, 1, 40.0, 39.0);
        let far = row(&mut w, Kind::Tank, 0, 90.0);
        w.order_attack(&[culprit], hurt);
        run(&mut w, 2.0);
        assert!(w.health(hurt) < 1.0);
        assert_eq!(count(&w, &far, culprit), 0);
    }

    #[test]
    fn commanders_come_after_buildings() {
        let mut w = field();
        let mine = row(&mut w, Kind::Tank, 0, 50.0);
        let hero = add(&mut w, Kind::Barrow, 1, 57.0, 39.0);
        let tower = add(&mut w, Kind::Factory, 1, 64.0, 39.0);
        run(&mut w, 1.0);
        assert!(count(&w, &mine, tower) >= 5);
        assert_eq!(count(&w, &mine, hero), 0);
    }
}
