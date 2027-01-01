//! What everyone did in a match, and with which ability: to see how strong things are.

use crate::kills::Slayer;
use crate::kinds::Kind;
use crate::world::{TICK_RATE, World};
use serde::{Deserialize, Serialize};

/// Parts of the damage: the abilities on Q, W, E and R, and these.
pub const ATTACK: u8 = 4;
pub const DRONES: u8 = 5;
/// All other units of a player.
pub const ARMY: u8 = 6;
pub const PARTS: usize = 7;

/// Metal for a kill.
const BOUNTY: f32 = 100.0;
const BOUNTY_PER_LEVEL: f32 = 20.0;
const ASSIST_SHARE: f32 = 0.6;
/// Whoever hurt a commander within this time helped to kill it.
pub(crate) const ASSIST_TICKS: u32 = 10 * TICK_RATE;

/// Who did damage, and with what.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Cause {
    pub player: u8,
    pub part: u8,
    /// The shot of a bastion. Its part is `ARMY`.
    pub is_bastion: bool,
    /// Damage next to what an attack really hit.
    pub is_burst: bool,
    /// For units of waves, what the unit can do with a hit, see `tree::branch_of_cause`.
    pub branch: u8,
    /// Player whose specialization the unit belongs to, or `u8::MAX`.
    pub master: u8,
}

impl Cause {
    pub const NOBODY: Cause = Cause {
        player: u8::MAX,
        part: ARMY,
        is_bastion: false,
        is_burst: false,
        branch: u8::MAX,
        master: u8::MAX,
    };

    pub fn ability(player: u8, slot: u8) -> Self {
        Self {
            player,
            part: slot,
            is_bastion: false,
            is_burst: false,
            branch: u8::MAX,
            master: u8::MAX,
        }
    }

    pub fn is_ability(self) -> bool {
        self.player != u8::MAX && self.part < ATTACK
    }

    /// The commander itself, or what belongs to it.
    pub fn is_commander(self) -> bool {
        self.player != u8::MAX && self.part < ARMY
    }
}

/// Only weapons can harm them, not the abilities of commanders.
pub fn withstands_abilities(kind: Kind) -> bool {
    matches!(kind, Kind::Bastion | Kind::Turret | Kind::Core)
}

#[derive(Clone, Copy, PartialEq, Debug, Default, Serialize, Deserialize)]
pub struct Tally {
    pub kills: u16,
    pub deaths: u16,
    pub assists: u16,
    /// Units, and bastions, that it destroyed.
    pub units: u16,
    pub bastions: u8,
    /// How often it helped to wake the Sleeper.
    pub sleepers: u8,
    pub casts: [u16; 4],
    /// Damage to enemies by part, without what was more than needed.
    pub damage: [f32; PARTS],
    /// How much of that went to commanders and to buildings.
    pub to_commanders: f32,
    pub to_buildings: f32,
    /// Damage that the own commander took, after armor and shield.
    pub taken: f32,
    pub healed: f32,
}

impl Tally {
    pub fn total(&self) -> f32 {
        self.damage.iter().sum()
    }
}

impl World {
    pub fn tally(&self, player: usize) -> &Tally {
        &self.players[player].tally
    }

    /// `amount` is what really was lost.
    pub(crate) fn record_damage(&mut self, cause: Cause, victim: usize, amount: f32) {
        let body = self.bodies[victim];
        let is_commander = body.kind.is_commander();
        if is_commander {
            self.players[body.owner as usize].tally.taken += amount;
        }
        let Some(player) = self.players.get_mut(cause.player as usize) else {
            return;
        };
        if player.team == body.team {
            return;
        }
        let is_led = player.commander.is_some() || player.respawn.is_some();
        let tally = &mut player.tally;
        tally.damage[cause.part as usize] += amount;
        if is_commander {
            tally.to_commanders += amount;
            // Burning ground of a Crucible belongs to nobody who could get a kill.
            if cause.is_commander() && is_led {
                let now = self.tick;
                let hurt_by = &mut self.players[body.owner as usize].hurt_by;
                hurt_by.retain(|(by, _)| by.player != cause.player);
                hurt_by.push((cause, now));
            }
        } else if !body.kind.is_mobile() {
            tally.to_buildings += amount;
        }
    }

    pub(crate) fn record_death(&mut self, cause: Cause, victim: usize) {
        let body = self.bodies[victim];
        if body.kind == Kind::Bastion {
            self.record_breach(cause, body.team);
        }
        if body.kind.is_commander() {
            self.record_kill(cause, body.owner);
            let victim = &mut self.players[body.owner as usize];
            victim.tally.deaths += 1;
            let level = victim.progress.level as f32;
            let kill = &self.kills[self.kills.len() - 1];
            let (slayer, helpers) = (kill.slayer, kill.helpers.clone());
            if let Slayer::Player { player, .. } = slayer {
                self.players[player as usize].tally.kills += 1;
                self.earn_bounty(player as usize, level, 1.0);
            }
            for player in helpers {
                self.players[player as usize].tally.assists += 1;
                self.earn_bounty(player as usize, level, ASSIST_SHARE);
            }
        } else if let Some(player) = self.players.get_mut(cause.player as usize)
            && player.team != body.team
        {
            if body.kind == Kind::Bastion {
                player.tally.bastions += 1;
            } else {
                player.tally.units += 1;
            }
        }
    }

    /// Metal for a fallen commander. Stronger victims are worth more, weaker ones less.
    fn earn_bounty(&mut self, player: usize, level: f32, share: f32) {
        if !self.is_lanes {
            return;
        }
        let player = &mut self.players[player];
        let ahead = level - player.progress.level as f32;
        let worth = (1.0 + 0.2 * ahead).clamp(0.5, 2.0);
        let metal = (BOUNTY + BOUNTY_PER_LEVEL * level) * worth * share;
        player.metal += metal;
    }
}
