//! Experimentals: giants that a player pays for at home and sends with the next wave. Each helps
//! in another part of a match: the Breaker early, the Warden in the middle, the Colossus late.

use crate::catalog::Fact;
use crate::kinds::Kind;
use crate::status::{PLATED, Status};
use crate::world::{TICK_RATE, World};

/// More damage of the Breaker to buildings, and less from bastions.
const BREAKING: f32 = 3.0;
const HARDENED: f32 = 0.5;
/// Around the Warden.
const WARD_RADIUS: f32 = 14.0;
/// Longer than the time between two rounds of the ward.
const WARD_SECONDS: f32 = 1.0;
/// Part of the health of each unit that comes back per second.
const WARD_REPAIR: f32 = 0.03;

pub(crate) const BREAKER_FACTS: [Fact; 2] = [
    Fact::share("More against buildings", BREAKING - 1.0),
    Fact::share("Less damage from bastions", HARDENED),
];
pub(crate) const WARDEN_FACTS: [Fact; 3] = [
    Fact::new("Allies within", WARD_RADIUS, "m"),
    Fact::share("Allies take less damage", 1.0 - PLATED),
    Fact::share("Units: health per second", WARD_REPAIR),
];

impl World {
    /// The Breaker is made for buildings. `attacker` is the giant that did the damage.
    pub(crate) fn breaking(&self, unit: usize, attacker: Option<Kind>, by_bastion: bool) -> f32 {
        let kind = self.bodies[unit].kind;
        let done = match attacker {
            Some(Kind::Breaker) if !kind.is_mobile() => BREAKING,
            _ => 1.0,
        };
        let taken = if kind == Kind::Breaker && by_bastion {
            1.0 - HARDENED
        } else {
            1.0
        };
        done * taken
    }

    /// Wardens protect and repair everyone in the wave around them.
    pub(crate) fn run_wardens(&mut self) {
        if !self.tick.is_multiple_of(TICK_RATE / 2) {
            return;
        }
        for i in 0..self.bodies.len() {
            if self.bodies[i].kind != Kind::Warden {
                continue;
            }
            let (p, team) = (self.position[i], self.bodies[i].team);
            self.bless(p, WARD_RADIUS, team, Status::Plated, WARD_SECONDS);
            for k in 0..self.bodies.len() {
                let near = self.position[k].distance_squared(p) < WARD_RADIUS * WARD_RADIUS;
                if near
                    && k != i
                    && self.bodies[k].team == team
                    && self.bodies[k].kind.is_wave_unit()
                {
                    let full = self.full_health(k);
                    self.heal(k, full * WARD_REPAIR * 0.5);
                }
            }
        }
    }

    /// Pay for an experimental. It comes with the next wave; one at a time.
    pub fn send_giant(&mut self, player: usize, kind: Kind) {
        let Some(price) = kind.send_price() else {
            return;
        };
        let can_pay = self.players[player].metal >= price;
        if self.is_lanes && can_pay && self.players[player].sent.is_none() && self.can_forge(player)
        {
            self.players[player].metal -= price;
            self.players[player].sent = Some(kind);
        }
    }
}
