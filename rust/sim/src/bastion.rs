//! Bastions fight by the rules of towers in League of Legends: whoever comes alone gets
//! shot, whoever comes with others is spared until the others are gone, and whoever hurts
//! a commander next to one is next.

use crate::catalog::Fact;
use crate::kinds::{Kind, Weapon};
use crate::stats::Cause;
use crate::world::{TICK_RATE, Unit, UnitId, World};

/// Commanders take this much more from every shot, and more with their level, so that they
/// fall after five or six shots in a row at any time of a match.
const AGAINST_COMMANDERS: f32 = 2.4;
const AGAINST_GIANTS: f32 = 1.5;
/// Every shot at a commander or a giant is stronger than the one before, up to this many
/// times.
const WARMING: f32 = 0.4;
pub const MAX_WARMTH: u8 = 5;
/// It cools down this long after the last of those shots, whoever it hit.
const COOL_TICKS: u32 = 5 * TICK_RATE;
/// Commanders this close to a bastion of their team can count on it.
const CALL_RADIUS: f32 = 56.0;

pub(crate) const FACTS: [Fact; 4] = [
    Fact::share("Extra damage to commanders", AGAINST_COMMANDERS - 1.0),
    Fact::share(
        "More with every further shot at a commander or giant",
        WARMING,
    ),
    Fact::share("More at most", WARMING * MAX_WARMTH as f32),
    Fact::share("Extra damage taken once its line is broken", BRITTLE - 1.0),
];

/// Whom it shoots first. Commanders come last among those that can walk.
fn rank(kind: Kind) -> u8 {
    match kind {
        _ if kind.is_giant() => 0,
        Kind::Tank | Kind::Artillery => 0,
        _ if kind.is_commander() => 2,
        _ if kind.is_mobile() => 1,
        _ => 3,
    }
}

/// A commander that a bastion shoots at.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Lock {
    pub bastion: UnitId,
    pub victim: UnitId,
    /// Up to `MAX_WARMTH`.
    pub warmth: u8,
}

/// From this minute on, the fires of bastions and Cores go out: every minute they take
/// this much more damage. So sieges get easier over time.
const DECAY_FROM: f32 = 10.0;
const DECAY: f32 = 0.3;
/// Bastions and Core of a team that has lost a whole lane take this much more damage.
const BRITTLE: f32 = 2.0;

impl World {
    /// Factor on the damage that a unit takes because the match is old or as good as won.
    pub(crate) fn decay(&self, i: usize) -> f32 {
        if !self.is_lanes || !self.bodies[i].kind.is_landmark() {
            return 1.0;
        }
        let minutes = self.tick as f32 / (TICK_RATE * 60) as f32;
        let brittle = if self.is_broken[self.bodies[i].team as usize] {
            BRITTLE
        } else {
            1.0
        };
        brittle * (1.0 + DECAY * (minutes - DECAY_FROM).max(0.0))
    }

    fn is_in_reach(&self, i: usize, weapon: &Weapon, id: UnitId) -> bool {
        self.can_target(i, weapon, id)
            && self.find(id).is_some_and(|k| {
                let distance = self.position[i].distance(self.position[k]);
                distance - self.bodies[k].radius <= weapon.range
            })
    }

    // Runs within `pick_targets`, where `self.units` is empty.
    pub(crate) fn pick_bastion_target(&self, i: usize, unit: &mut Unit, weapon: &Weapon) {
        // Walls do not help against it.
        unit.gun.in_sight = true;
        // It stays with its target until that is dead or gone.
        if unit
            .gun
            .target
            .is_some_and(|id| self.is_in_reach(i, weapon, id))
        {
            return;
        }
        let p = self.position[i];
        let around = glam::Vec2::splat(weapon.range + 3.0);
        unit.gun.target = self.combat.known[self.bodies[i].team as usize]
            .around(p - around, p + around)
            .map(|&(k, q)| (k as usize, q.distance_squared(p)))
            .filter(|&(k, _)| self.is_in_reach(i, weapon, self.ids[k]))
            .min_by(|&(a, near), &(b, far)| {
                let ranks = rank(self.bodies[a].kind).cmp(&rank(self.bodies[b].kind));
                ranks.then(near.total_cmp(&far))
            })
            .map(|(k, _)| self.ids[k]);
    }

    /// A commander got hurt by another player's commander: its bastions take revenge,
    /// unless they already shoot at a commander.
    pub(crate) fn call_bastions(&mut self, hurt: usize, cause: Cause) {
        if !cause.is_commander() {
            return;
        }
        let Some(culprit) = self.players[cause.player as usize].commander else {
            return;
        };
        let (p, team) = (self.position[hurt], self.bodies[hurt].team);
        for i in 0..self.bodies.len() {
            if self.bodies[i].kind != Kind::Bastion
                || self.bodies[i].team != team
                || self.position[i].distance(p) > CALL_RADIUS
            {
                continue;
            }
            let target = self.units[i].gun.target.and_then(|id| self.find(id));
            let is_busy = target.is_some_and(|k| self.bodies[k].kind.is_commander());
            let weapon = Kind::Bastion.stats().weapon.as_ref();
            if !is_busy && weapon.is_some_and(|weapon| self.is_in_reach(i, weapon, culprit)) {
                self.units[i].gun.target = Some(culprit);
            }
        }
    }

    /// Damage factor of its next shot. Shooting at commanders and giants heats it up.
    pub(crate) fn heat_bastion(&mut self, i: usize) -> f32 {
        let target = self.units[i].gun.target.and_then(|id| self.find(id));
        let base = match target.map(|k| self.bodies[k]) {
            Some(body) if body.kind.is_commander() => {
                AGAINST_COMMANDERS * self.players[body.owner as usize].progress.health()
            }
            Some(body) if body.kind.is_giant() => AGAINST_GIANTS,
            _ => return 1.0,
        };
        let warmth = self.warmth(i);
        let gun = &mut self.units[i].gun;
        gun.warmth = (warmth + 1).min(MAX_WARMTH);
        gun.cold_from = self.tick + COOL_TICKS;
        base * (1.0 + WARMING * warmth as f32)
    }

    fn warmth(&self, i: usize) -> u8 {
        let gun = &self.units[i].gun;
        if self.tick < gun.cold_from {
            gun.warmth
        } else {
            0
        }
    }

    /// All commanders that are shot at by bastions right now.
    pub fn locks(&self) -> impl Iterator<Item = Lock> {
        (0..self.bodies.len())
            .filter(|&i| self.bodies[i].kind == Kind::Bastion)
            .filter_map(|i| {
                let victim = self.units[i].gun.target?;
                let k = self.find(victim)?;
                self.bodies[k].kind.is_commander().then(|| Lock {
                    bastion: self.ids[i],
                    victim,
                    warmth: self.warmth(i),
                })
            })
    }
}
