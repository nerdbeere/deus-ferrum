//! Works: buildings that add units to every wave of a Lanes match. Commanders build them,
//! and they do not withstand much.

use crate::hero::BASE_RADIUS;
use crate::kinds::Kind;
use crate::world::{UnitId, World};
use glam::Vec2;

/// Per player.
pub const MAX_WORKS: usize = 8;
/// Built on top of each other, works send this many times their crew.
pub const MAX_TIER: u8 = 3;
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

    /// Own finished works of this kind at this place that can still be improved.
    pub fn improvable(&self, player: usize, kind: Kind, at: Vec2) -> Option<UnitId> {
        self.works_of(player).find(|&id| {
            let i = self.slot(id);
            self.bodies[i].kind == kind
                && self.position[i].distance(at) < kind.stats().radius + 0.6
                && self.units[i].tier < MAX_TIER
                && self.units[i].build_left <= 0.0
        })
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
