//! Healing fires: one behind the first bastion of each lane. A hurt commander of the team takes
//! the fire and gets health back. It burns again after a while, until the bastion falls.

use crate::combat::EffectKind;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

/// How close a commander has to be.
pub const HEALING_FIRE_RADIUS: f32 = 3.0;
/// Part of the full health that it gives.
pub const HEALING_FIRE_SHARE: f32 = 0.25;
/// Seconds until it burns again.
pub const HEALING_FIRE_SECONDS: u32 = 60;
/// A commander with more health does not take it.
const HURT: f32 = 0.95;

pub(crate) struct HealingFire {
    bastion: UnitId,
    team: u8,
    place: Vec2,
    /// Tick from which it burns.
    ready: u32,
}

/// For everyone to see.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct HealingFireView {
    pub position: Vec2,
    pub team: u8,
    /// Seconds until it burns again, or 0.
    pub wait: f32,
}

impl World {
    pub(crate) fn light_healing_fire(&mut self, bastion: UnitId, place: Vec2) {
        let team = self.team(bastion);
        self.healing_fires.push(HealingFire {
            bastion,
            team,
            place,
            ready: 0,
        });
    }

    pub fn healing_fires(&self) -> impl Iterator<Item = HealingFireView> + '_ {
        self.healing_fires.iter().map(|fire| HealingFireView {
            position: fire.place,
            team: fire.team,
            wait: fire.ready.saturating_sub(self.tick) as f32 * DT,
        })
    }

    pub(crate) fn update_healing_fires(&mut self) {
        let mut fires = std::mem::take(&mut self.healing_fires);
        fires.retain(|fire| self.is_alive(fire.bastion));
        for fire in &mut fires {
            if fire.ready > self.tick {
                continue;
            }
            let guest = self
                .players
                .iter()
                .filter(|player| player.team == fire.team)
                .filter_map(|player| self.find(player.commander?))
                .find(|&i| {
                    self.position[i].distance(fire.place) < HEALING_FIRE_RADIUS
                        && self.units[i].health < self.full_health(i) * HURT
                });
            let Some(i) = guest else { continue };
            self.heal(i, self.full_health(i) * HEALING_FIRE_SHARE);
            fire.ready = self.tick + HEALING_FIRE_SECONDS * TICK_RATE;
            self.effect(EffectKind::Heal, self.position[i], 0.2, 3.4, fire.team);
        }
        self.healing_fires = fires;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{Kind, MapId, Match, Mode, Rules, Seat, Setup};

    #[test]
    fn a_fire_heals_a_hurt_commander_until_its_bastion_falls() {
        let seats = [Kind::Kiln, Kind::Barrow].iter().enumerate();
        let seats = seats.map(|(team, &commander)| Seat {
            team: team as u8,
            commander,
            bot: None,
        });
        let setup = Setup {
            mode: Mode::Lanes,
            map: MapId::OneLane,
            fog: true,
            rules: Rules::default(),
            mission: None,
            seats: seats.collect(),
        };
        let mut game = Match::new(setup);
        game.step();
        let fire = |w: &World| w.healing_fires().find(|fire| fire.team == 0);
        let place = fire(&game.world).unwrap().position;
        let w = &mut game.world;
        let i = w.slot(w.commander(0).unwrap());
        let enemy = w.slot(w.commander(1).unwrap());
        for k in [i, enemy] {
            w.position[k] = place;
            w.units[k].settle(place, 0.0);
        }
        w.update_healing_fires();
        assert_eq!(fire(w).unwrap().wait, 0.0, "nobody is hurt");
        w.units[enemy].health *= 0.5;
        w.update_healing_fires();
        assert_eq!(fire(w).unwrap().wait, 0.0, "not for the enemy");

        let full = w.full_health(i);
        w.units[i].health = full * 0.5;
        w.update_healing_fires();
        w.update_healing_fires();
        assert!((w.units[i].health / full - 0.75).abs() < 0.01, "once");
        assert!(fire(w).unwrap().wait > HEALING_FIRE_SECONDS as f32 - 0.1);

        let first = w.slot(w.healing_fires[0].bastion);
        w.units[first].health = 0.5;
        w.combat
            .damage
            .push((first as u32, 1e6, crate::stats::Cause::NOBODY));
        game.step();
        game.step();
        assert!(fire(&game.world).is_none());
    }
}
