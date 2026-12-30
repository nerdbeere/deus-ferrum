//! Works: buildings that add units to every wave of a Lanes match. Commanders build them,
//! and they do not withstand much. And the levels that all buildings of players have.

use crate::hero::BASE_RADIUS;
use crate::kinds::Kind;
use crate::world::{UnitId, World};
use glam::Vec2;

/// Per player.
pub const MAX_WORKS: usize = 8;
/// Levels of buildings. Works send as many times their crew.
pub const MAX_TIER: u8 = 3;
/// What every level adds.
pub(crate) const TIER_HEALTH: f32 = 0.4;
pub(crate) const TIER_DAMAGE: f32 = 0.4;
pub(crate) const TIER_RADAR: f32 = 0.3;
pub(crate) const TIER_REPAIR: f32 = 0.5;
pub(crate) const TIER_SPEED: f32 = 0.35;
/// Every further one, and every improvement, costs this much more.
const PRICE_GROWTH: f32 = 0.5;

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
            Kind::AntiArmor,
        ],
        Kind::TankWorks if wave % 3 == 2 => &[Kind::Tank, Kind::Tank, Kind::Artillery],
        Kind::TankWorks => &[Kind::Tank, Kind::Tank],
        Kind::AirWorks => &[Kind::Wasp, Kind::Wasp, Kind::Wasp],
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

    /// Metal for a building. Works get more expensive with each one that stands, and with
    /// each improvement.
    pub fn price(&self, player: usize, kind: Kind) -> Option<f32> {
        let metal = kind.structure()?.metal;
        let tiers = self.works_of(player).map(|id| self.tier(id) as usize);
        Some(price(kind, metal, tiers.sum()))
    }

    /// Metal for the next level of a building. `None` if there is none.
    pub fn upgrade_price(&self, id: UnitId) -> Option<f32> {
        let (body, tier) = (self.bodies[self.slot(id)], self.tier(id));
        let tiers = self
            .works_of(body.owner as usize)
            .map(|id| self.tier(id) as usize);
        upgrade_price(body.kind, tier, tiers.sum())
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
        1.0 + share * (self.units[i].tier - 1) as f32
    }

    /// Finished works of a team: what they are, where, and on which lane they send their
    /// units. Those in the base take turns; others serve the lane they stand at.
    pub(crate) fn works(
        &self,
        team: usize,
        lanes: &[Vec<Vec2>],
        wave: u32,
    ) -> Vec<(Kind, u8, Vec2, usize)> {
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
                (self.bodies[i].kind, self.units[i].tier, p, lane)
            })
            .collect()
    }
}

/// The same for whoever only knows the sum of all tiers.
pub fn price(kind: Kind, metal: f32, works: usize) -> f32 {
    if kind.is_works() {
        (metal * (1.0 + PRICE_GROWTH * works as f32)).round()
    } else {
        metal
    }
}

/// The same for the next level of a building.
pub fn upgrade_price(kind: Kind, tier: u8, works: usize) -> Option<f32> {
    let metal = kind.structure()?.metal;
    if tier >= MAX_TIER {
        None
    } else if kind.is_works() {
        Some(price(kind, metal, works))
    } else {
        Some((metal * (1.0 + PRICE_GROWTH * tier as f32)).round())
    }
}
