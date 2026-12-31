//! The fountain behind each Core, where commanders rise and recover, and the way back to it.

use crate::combat::EffectKind;
use crate::map::Map;
use crate::maps::SANCTUARY_DISTANCE;
use crate::stats::Cause;
use crate::status::Status;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;

pub const FOUNTAIN_RADIUS: f32 = 18.0;
/// Part of its health that a commander recovers per second, once nobody hurts it.
const HEALING: f32 = 0.2;
const CALM_TICKS: u32 = 2 * TICK_RATE;
/// Commanders that leave it are faster for this long.
const BLESSED_TICKS: u32 = 4 * TICK_RATE;
/// Part of their health that enemies lose per second.
const BURNING: f32 = 0.15;
/// Standing still for this long takes a commander home.
pub const RECALL_SECONDS: f32 = 6.0;

impl Map {
    pub fn fountain(&self, team: usize) -> Vec2 {
        let core = self.core(team);
        core + (core - self.base(team)).normalize_or_zero() * SANCTUARY_DISTANCE
    }
}

impl World {
    /// Where a commander goes to recover.
    pub fn home(&self, team: usize) -> Vec2 {
        if self.has_fountains {
            self.map.fountain(team)
        } else {
            self.map.base(team)
        }
    }

    /// Where a commander enters the game: side by side, looking at the enemy.
    pub(crate) fn spawn_place(&self, player: usize) -> Vec2 {
        let team = self.players[player].team as usize;
        let earlier = self.players[..player].iter();
        let row = earlier.filter(|other| other.team as usize == team).count() as f32;
        // Alternating to both sides: 0, 5, -5, 10, -10.
        let side = (row / 2.0).ceil() * if row % 2.0 == 0.0 { -5.0 } else { 5.0 };
        let mut place = self.home(team) + Vec2::new(0.0, side);
        if self.has_fountains {
            // In front of the pool in the middle.
            let ahead = self.map.base(team) - self.map.core(team);
            place += ahead.normalize_or_zero() * 8.0;
        }
        place
    }

    pub(crate) fn run_fountains(&mut self) {
        if !self.has_fountains {
            return;
        }
        let places = [self.map.fountain(0), self.map.fountain(1)];
        for i in 0..self.bodies.len() {
            let body = self.bodies[i];
            let p = self.position[i];
            let Some(team) = (0..2).find(|&team| p.distance(places[team]) < FOUNTAIN_RADIUS) else {
                continue;
            };
            let full = self.full_health(i);
            if body.team as usize != team {
                let loss = full * BURNING * DT;
                self.combat.damage.push((i as u32, loss, Cause::NOBODY));
            } else if body.kind.is_commander()
                && (self.units[i].last_hit == 0 || self.tick >= self.units[i].last_hit + CALM_TICKS)
            {
                self.heal(i, full * HEALING * DT);
                let until = self.tick + BLESSED_TICKS;
                self.units[i].status.give(Status::Hastened, until);
            }
        }
    }

    /// Repair a unit, and remember it for the statistics.
    pub(crate) fn heal(&mut self, i: usize, amount: f32) {
        let full = self.full_health(i);
        let unit = &mut self.units[i];
        let healed = (full - unit.health).clamp(0.0, amount);
        unit.health += healed;
        let body = self.bodies[i];
        if body.kind.is_commander() {
            self.players[body.owner as usize].tally.healed += healed;
        }
    }

    /// Start the way home. Moving, attacking, abilities and damage interrupt it.
    pub fn recall_commander(&mut self, player: usize) {
        let Some(id) = self.players[player].commander else {
            return;
        };
        let team = self.players[player].team as usize;
        let hero = &self.players[player].hero;
        if !self.has_fountains
            || hero.recall > 0.0
            || self.is_dashing(player)
            || self.position(id).distance(self.map.fountain(team)) < FOUNTAIN_RADIUS
        {
            return;
        }
        self.order_stop(&[id]);
        let hero = &mut self.players[player].hero;
        hero.plan = None;
        hero.recall = RECALL_SECONDS;
    }

    pub fn cancel_recall(&mut self, player: usize) {
        self.players[player].hero.recall = 0.0;
    }

    /// Seconds until the commander is home, or 0.
    pub fn recall_seconds(&self, player: usize) -> f32 {
        self.players[player].hero.recall
    }

    pub(crate) fn update_recall(&mut self, player: usize, i: usize) {
        let hero = &mut self.players[player].hero;
        if hero.recall <= 0.0 {
            return;
        }
        if !self.units[i].orders.is_empty() {
            hero.recall = 0.0;
            return;
        }
        hero.recall -= DT;
        if hero.recall > 0.0 {
            return;
        }
        hero.recall = 0.0;
        hero.is_sieging = false;
        hero.siege = 0.0;
        let (from, team) = (self.position[i], self.bodies[i].team);
        let to = self.landing_place(i, self.spawn_place(player));
        self.effect(EffectKind::Repair, from, 0.4, 5.0, team);
        self.effect(EffectKind::Repair, to, 0.4, 5.0, team);
        self.position[i] = to;
        self.previous[i] = to;
        self.velocity[i] = Vec2::ZERO;
        let heading = self.heading[i];
        self.units[i].settle(to, heading);
    }

    pub fn is_recalling(&self, id: UnitId) -> bool {
        let body = &self.bodies[self.slot(id)];
        body.kind.is_commander() && self.players[body.owner as usize].hero.recall > 0.0
    }
}
