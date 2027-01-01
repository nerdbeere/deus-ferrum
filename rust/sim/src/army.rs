//! What comes with a wave on top of the basic one in Lanes matches. Nobody orders it: the metal
//! of each player turns into squads by itself.

use crate::kinds::Kind;
use crate::world::World;

/// Units that come together, always in the same number.
#[derive(Clone, Copy, Debug)]
pub struct Squad {
    pub kind: Kind,
    pub count: u8,
    pub metal: f32,
    /// Level of the team from which on it can come.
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

/// Squads of one kind that metal can bring in each wave.
const MOST_SQUADS: u8 = 3;
/// A giant comes only if it needs at most this part of the metal.
const GIANT_SHARE: f32 = 0.6;

impl World {
    /// Whether metal of this player can bring this squad now.
    fn can_raise(&self, player: usize, squad: &Squad) -> bool {
        self.players[player].progress.level >= squad.level
            && (!squad.is_own
                || self.has_unlocked(player, squad.kind) && self.relight_seconds(player) <= 0.0)
    }

    /// Turn metal of a player into squads, at most `share` of it. The units of its
    /// specialization come first, then the strongest. One squad of each kind comes before the
    /// second one of any.
    pub(crate) fn raise_army(&mut self, player: usize, share: f32) -> Vec<Kind> {
        let squads = SQUADS.iter().filter(|squad| self.can_raise(player, squad));
        let mut squads: Vec<&Squad> = squads.collect();
        squads.sort_by(|a, b| {
            let own = b.is_own.cmp(&a.is_own);
            own.then(b.metal.total_cmp(&a.metal))
        });
        let mut metal = self.players[player].metal * share;
        let mut kinds = Vec::new();
        for _ in 0..MOST_SQUADS {
            for squad in &squads {
                let is_giant = squad.kind.is_giant();
                let most = metal * if is_giant { GIANT_SHARE } else { 1.0 };
                if squad.metal <= most {
                    metal -= squad.metal;
                    self.players[player].metal -= squad.metal;
                    kinds.extend(std::iter::repeat_n(squad.kind, squad.count as usize));
                }
            }
        }
        kinds
    }
}
