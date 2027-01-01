//! Works: buildings that add units to every wave of a Lanes match. Every player has them from
//! the start and improves them from anywhere. And the levels that all buildings have.

use crate::hero::BASE_RADIUS;
use crate::kinds::Kind;
use crate::world::{UnitId, World};
use glam::Vec2;

/// Every player has one of each.
pub const WORKS: [Kind; 3] = [Kind::BotWorks, Kind::TankWorks, Kind::AirWorks];
/// What every level adds.
pub(crate) const TIER_HEALTH: f32 = 0.4;
pub(crate) const TIER_DAMAGE: f32 = 0.4;
pub(crate) const TIER_RADAR: f32 = 0.3;
pub(crate) const TIER_REPAIR: f32 = 0.5;
pub(crate) const TIER_SPEED: f32 = 0.35;
/// Every level costs this much more. For works, those of the others count as well.
const PRICE_GROWTH: f32 = 0.5;
const WORKS_GROWTH: f32 = 0.5;

/// Every level of works makes all units of the waves this much stronger. More units also
/// leave more wrecks for the enemy, but better ones do not.
const STEEL: f32 = 0.06;

/// Steps of each works. Only one works of each player gets to the last one.
pub const STEPS: u8 = 4;

/// Highest level of a building. Works start cold, at 0, and send as many crews.
pub fn max_tier(kind: Kind) -> u8 {
    if kind.is_works() { STEPS } else { 3 }
}

/// What one of them adds to wave number `wave`.
pub fn crew(works: Kind, wave: u32) -> &'static [Kind] {
    match works {
        Kind::BotWorks => &[
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::Bot,
            Kind::AntiArmor,
        ],
        Kind::TankWorks if wave % 3 == 2 => &[Kind::Tank, Kind::Tank, Kind::Tank, Kind::Artillery],
        Kind::TankWorks => &[Kind::Tank, Kind::Tank, Kind::Tank],
        Kind::AirWorks => &[Kind::Wasp, Kind::Wasp, Kind::Wasp, Kind::Wasp],
        _ => &[],
    }
}

impl World {
    pub fn works_of(&self, player: usize) -> impl Iterator<Item = UnitId> {
        self.bodies
            .iter()
            .zip(&self.ids)
            .filter(move |(body, _)| body.owner as usize == player && body.kind.is_works())
            .map(|(_, &id)| id)
    }

    /// Put the works of a player into the base, still cold.
    pub(crate) fn place_works(&mut self, player: usize) {
        let team = self.players[player].team as usize;
        let core = self.map.core(team);
        let back = (core - self.map.base(team)).normalize();
        let places = [15.0f32, 21.0, 27.0, 33.0, 39.0]
            .into_iter()
            .flat_map(|ring| {
                (0..10).map(move |step| {
                    let side = if step % 2 == 0 { 1.0 } else { -1.0 };
                    let angle = side * (0.5 + (step / 2) as f32 * 0.45);
                    core + Vec2::from_angle(angle).rotate(back) * ring
                })
            });
        let mut places = places.collect::<Vec<Vec2>>().into_iter();
        for kind in WORKS {
            let Some(at) = places.find(|&at| self.has_room(kind, at)) else {
                return;
            };
            if let Some(id) = self.spawn(kind, player as u8, at) {
                let i = self.slot(id);
                self.units[i].tier = 0;
            }
        }
    }

    /// Levels in the order of `WORKS`.
    pub fn works_levels(&self, player: usize) -> [u8; 3] {
        let mut levels = [0; 3];
        for id in self.works_of(player) {
            if let Some(k) = WORKS.iter().position(|&kind| kind == self.kind(id)) {
                levels[k] += self.tier(id);
            }
        }
        levels
    }

    /// For each team, how much more damage its units do, and how much less they take.
    /// Teammates share the work, so their levels count on average.
    pub(crate) fn measure_steel(&self) -> [f32; 2] {
        let (mut levels, mut works) = ([0.0; 2], [0.0; 2]);
        for (body, unit) in self.bodies.iter().zip(&self.units) {
            if body.kind.is_works() {
                levels[body.team as usize] += unit.tier as f32;
                works[body.team as usize] += 1.0;
            }
        }
        // Every player has three.
        [0, 1].map(|t| 1.0 + STEEL * levels[t] * WORKS.len() as f32 / f32::max(works[t], 1.0))
    }

    /// Metal for the next level of a building. `None` if there is none.
    pub fn upgrade_price(&self, id: UnitId) -> Option<f32> {
        let (body, tier) = (self.bodies[self.slot(id)], self.tier(id));
        upgrade_price(body.kind, tier, self.works_levels(body.owner as usize))
    }

    /// Improve an own building. It is out of service until that is done.
    pub fn upgrade(&mut self, player: usize, id: UnitId) {
        let Some(i) = self.find(id) else { return };
        let body = self.bodies[i];
        let Some(structure) = body.kind.structure() else {
            return;
        };
        if body.owner as usize != player || self.units[i].build_left > 0.0 {
            return;
        }
        if body.kind.is_works() && self.is_lanes && !self.can_forge(player) {
            return;
        }
        if let Some(price) = self.upgrade_price(id)
            && self.players[player].metal >= price
        {
            self.players[player].metal -= price;
            self.units[i].tier += 1;
            self.units[i].build_left = structure.seconds;
        }
    }

    /// How much stronger a building is than a new one, if every level adds this share.
    pub(crate) fn tier_bonus(&self, i: usize, share: f32) -> f32 {
        1.0 + share * self.units[i].tier.saturating_sub(1) as f32
    }

    /// Finished works of a team, their steps, and on which lane they send their
    /// units. Those in the base take turns; others serve the lane they stand at.
    pub(crate) fn works(
        &self,
        team: usize,
        lanes: &[Vec<Vec2>],
        wave: u32,
    ) -> Vec<(UnitId, u8, usize)> {
        let core = self.map.core(team);
        let own = (0..self.bodies.len()).filter(|&i| {
            let body = &self.bodies[i];
            body.team as usize == team && body.kind.is_works() && self.units[i].build_left <= 0.0
        });
        own.enumerate()
            .map(|(k, i)| {
                let p = self.position[i];
                let lane = if p.distance(core) < BASE_RADIUS {
                    (k + wave as usize) % lanes.len()
                } else {
                    crate::bot::closest_lane(lanes, p)
                };
                (self.ids[i], self.units[i].tier, lane)
            })
            .collect()
    }
}

/// The same for whoever only knows the steps of all works of the player.
pub fn upgrade_price(kind: Kind, tier: u8, works: [u8; 3]) -> Option<f32> {
    let metal = kind.structure()?.metal;
    let is_taken = tier + 1 == STEPS && works.contains(&STEPS);
    if tier >= max_tier(kind) || kind.is_works() && is_taken {
        None
    } else if kind.is_works() {
        Some((metal * (1.0 + WORKS_GROWTH * works.iter().sum::<u8>() as f32)).round())
    } else {
        Some((metal * (1.0 + PRICE_GROWTH * tier as f32)).round())
    }
}
