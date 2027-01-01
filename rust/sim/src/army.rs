//! The army of each player in Lanes matches: squads that come with every wave, for metal. A
//! basic wave comes as well, for nothing, and grows with the time.

use crate::kinds::Kind;
use crate::world::World;
use serde::{Deserialize, Serialize};

/// What a player can order, always in the same size.
#[derive(Clone, Copy, Debug)]
pub struct Squad {
    pub kind: Kind,
    pub count: u8,
    /// For each wave.
    pub metal: f32,
    /// Level of the team from which on it can be ordered.
    pub level: u8,
    /// Only with the specialization that has this unit. One squad then comes for nothing, and
    /// these are the ones on top.
    pub is_own: bool,
}

const fn squad(kind: Kind, count: u8, metal: f32, level: u8) -> Squad {
    Squad {
        kind,
        count,
        metal,
        level,
        is_own: false,
    }
}

const fn own(kind: Kind, count: u8, metal: f32) -> Squad {
    Squad {
        kind,
        count,
        metal,
        level: 1,
        is_own: true,
    }
}

pub const SQUADS: [Squad; 29] = [
    squad(Kind::Bot, 6, 30.0, 1),
    squad(Kind::AntiArmor, 2, 45.0, 1),
    squad(Kind::Tank, 2, 70.0, 1),
    squad(Kind::Artillery, 1, 65.0, 1),
    squad(Kind::Wasp, 3, 75.0, 1),
    squad(Kind::Breaker, 1, 160.0, 3),
    squad(Kind::Warden, 1, 300.0, 5),
    squad(Kind::Colossus, 1, 850.0, 8),
    own(Kind::Stoker, 4, 50.0),
    own(Kind::Crucible, 1, 80.0),
    own(Kind::Ghoul, 2, 50.0),
    own(Kind::Gravedigger, 1, 90.0),
    own(Kind::Stalker, 3, 65.0),
    own(Kind::Falcon, 2, 90.0),
    own(Kind::Cherub, 2, 70.0),
    own(Kind::Templar, 2, 80.0),
    own(Kind::Coil, 1, 80.0),
    own(Kind::Thunderhead, 1, 110.0),
    own(Kind::Bombard, 1, 110.0),
    own(Kind::Sapper, 2, 80.0),
    own(Kind::Hatchery, 1, 110.0),
    own(Kind::Weaver, 2, 70.0),
    own(Kind::Smith, 1, 100.0),
    own(Kind::Grapnel, 1, 80.0),
    own(Kind::Sower, 3, 75.0),
    own(Kind::Seraph, 2, 110.0),
    own(Kind::Zephyr, 2, 75.0),
    own(Kind::Rampart, 1, 110.0),
    own(Kind::Leech, 2, 65.0),
];

/// Of one kind in each wave.
pub const MOST_SQUADS: u8 = 9;

/// How many squads of each kind, in the order of `SQUADS`.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Army(pub Vec<u8>);

impl Default for Army {
    fn default() -> Self {
        let mut counts = vec![0; SQUADS.len()];
        counts[0] = 1;
        Self(counts)
    }
}

impl Army {
    pub fn cost(&self) -> f32 {
        let each = self.0.iter().zip(&SQUADS);
        each.map(|(&count, squad)| count as f32 * squad.metal).sum()
    }
}

impl World {
    /// Whether a player can order this squad now.
    pub fn can_order(&self, player: usize, squad: &Squad) -> bool {
        self.players[player].progress.level >= squad.level
            && (!squad.is_own
                || self.has_unlocked(player, squad.kind) && self.relight_seconds(player) <= 0.0)
    }

    /// Set how many squads of a kind come with each wave.
    pub fn order_squads(&mut self, player: usize, kind: Kind, count: u8) {
        let Some(k) = SQUADS.iter().position(|squad| squad.kind == kind) else {
            return;
        };
        if self.can_order(player, &SQUADS[k]) {
            self.players[player].army.0[k] = count.min(MOST_SQUADS);
        }
    }

    /// The squads of a specialization go with it.
    pub(crate) fn drop_own_squads(&mut self, player: usize) {
        let army = &mut self.players[player].army;
        for (count, squad) in army.0.iter_mut().zip(&SQUADS) {
            if squad.is_own {
                *count = 0;
            }
        }
    }

    /// Pay for the army of a player, as far as the metal reaches. One squad of each kind comes
    /// before the second one of any.
    pub(crate) fn raise_army(&mut self, player: usize) -> Vec<Kind> {
        let counts = self.players[player].army.0.clone();
        let mut kinds = Vec::new();
        for round in 0..MOST_SQUADS {
            for (squad, &count) in SQUADS.iter().zip(&counts) {
                let me = &mut self.players[player];
                if round < count && me.metal >= squad.metal {
                    me.metal -= squad.metal;
                    kinds.extend(std::iter::repeat_n(squad.kind, squad.count as usize));
                }
            }
        }
        kinds
    }
}
