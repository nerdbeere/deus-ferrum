//! Works: the buildings of a player at home in a Lanes match, where its army comes from. They
//! grow with the level of the team. And the levels that all buildings have.

use crate::combat::EffectKind;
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
/// Every level costs this much more.
const PRICE_GROWTH: f32 = 0.5;

/// Every level of a team makes all units of its waves this much stronger.
const STEEL: f32 = 0.035;

/// Steps of each works.
pub const STEPS: u8 = 4;
/// Highest level of any other building.
pub const MAX_TIER: u8 = 3;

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

    /// For each team, how much more damage its units do, and how much less they take.
    pub(crate) fn measure_steel(&self) -> [f32; 2] {
        let mut steel = [1.0; 2];
        for player in self.players.iter().filter(|p| p.commander.is_some()) {
            let level = player.progress.level as f32;
            steel[player.team as usize] = 1.0 + STEEL * (level - 1.0);
        }
        steel
    }

    /// The works grow with the level of the team.
    pub(crate) fn grow_works(&mut self) {
        for i in 0..self.bodies.len() {
            if self.bodies[i].kind.is_works() {
                let level = self.players[self.bodies[i].owner as usize].progress.level;
                let tier = (level / 3).min(STEPS);
                if self.units[i].tier != tier {
                    self.units[i].tier = tier;
                    let (p, team) = (self.position[i], self.bodies[i].team);
                    self.effect(EffectKind::Stoke, p, 0.4, 5.0, team);
                }
            }
        }
    }

    /// Metal for the next level of a building. `None` if there is none.
    pub fn upgrade_price(&self, id: UnitId) -> Option<f32> {
        let (body, tier) = (self.bodies[self.slot(id)], self.tier(id));
        upgrade_price(body.kind, tier)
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
        1.0 + share * self.units[i].tier.saturating_sub(1) as f32
    }
}

/// The same for whoever only knows the level of the building.
pub fn upgrade_price(kind: Kind, tier: u8) -> Option<f32> {
    let metal = kind.structure()?.metal;
    let is_open = tier < MAX_TIER && !kind.is_works();
    is_open.then(|| (metal * (1.0 + PRICE_GROWTH * tier as f32)).round())
}
