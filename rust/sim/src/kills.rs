//! Who destroyed which commander or bastion: for the feed and the announcements.

use crate::stats::{ASSIST_TICKS, Cause};
use crate::world::{TICK_RATE, World};
use serde::{Deserialize, Serialize};

/// A kill within this time after the previous one continues a combo.
const COMBO_TICKS: u32 = 12 * TICK_RATE;

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub enum Victim {
    /// The commander of this player.
    Commander(u8),
    /// A bastion of this team.
    Bastion(u8),
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub enum Slayer {
    /// `part` is what the player did it with, see `Cause`.
    Player {
        player: u8,
        part: u8,
    },
    Bastion,
    /// Units that no player commands, such as a wave.
    Army,
    /// The fire of an enemy sanctuary.
    Sanctuary,
}

#[derive(Clone, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub struct Kill {
    /// Counts from 0 in each match.
    pub number: u16,
    pub victim: Victim,
    pub slayer: Slayer,
    /// Other players who hurt the victim a moment ago.
    pub helpers: Vec<u8>,
    /// Commanders that the slayer destroyed one shortly after the other, with this one.
    pub combo: u8,
    /// Commanders that the slayer destroyed since its last death, with this one.
    pub streak: u8,
    /// The streak of the victim, which is over now.
    pub ended: u8,
    /// The first commander of the match that fell.
    pub is_first: bool,
    /// No commander of the victim's team is left. Only for teams of two or more.
    pub is_last: bool,
}

/// What a player did since its commander last died.
#[derive(Clone, Copy, Default)]
pub(crate) struct Run {
    streak: u8,
    combo: u8,
    /// Tick of the latest kill.
    latest: u32,
}

impl World {
    /// All kills since the start of the match.
    pub fn kills(&self) -> &[Kill] {
        &self.kills
    }

    /// Units that nobody commands belong to players without a commander.
    fn has_commander(&self, player: usize) -> bool {
        let player = &self.players[player];
        player.commander.is_some() || player.respawn.is_some()
    }

    /// The player behind the damage, if it is one of the enemies of `team`.
    fn culprit(&self, cause: Cause, team: u8) -> Option<Slayer> {
        let player = self.players.get(cause.player as usize)?;
        let is_enemy = player.team != team && self.has_commander(cause.player as usize);
        is_enemy.then_some(Slayer::Player {
            player: cause.player,
            part: cause.part,
        })
    }

    fn nobody(cause: Cause) -> Slayer {
        if cause.is_bastion {
            Slayer::Bastion
        } else if cause == Cause::NOBODY {
            Slayer::Sanctuary
        } else {
            Slayer::Army
        }
    }

    /// The last player to hurt a commander gets the kill, also if a bastion finished it.
    pub(crate) fn record_kill(&mut self, cause: Cause, victim: u8) {
        let team = self.players[victim as usize].team;
        let mut hurt_by = std::mem::take(&mut self.players[victim as usize].hurt_by);
        hurt_by.retain(|&(_, tick)| tick + ASSIST_TICKS >= self.tick);
        let slayer = match hurt_by.pop() {
            Some((cause, _)) => Slayer::Player {
                player: cause.player,
                part: cause.part,
            },
            None => (self.culprit(cause, team)).unwrap_or(Self::nobody(cause)),
        };
        let ended = std::mem::take(&mut self.players[victim as usize].run).streak;
        let mut run = Run::default();
        if let Slayer::Player { player, .. } = slayer {
            let own = &mut self.players[player as usize].run;
            let goes_on = own.combo > 0 && own.latest + COMBO_TICKS >= self.tick;
            own.combo = if goes_on { own.combo + 1 } else { 1 };
            own.streak = own.streak.saturating_add(1);
            own.latest = self.tick;
            run = *own;
        }
        let mut mates = (0..self.players.len())
            .filter(|&i| i != victim as usize && self.players[i].team == team)
            .filter(|&i| self.has_commander(i))
            .peekable();
        let is_last = mates.peek().is_some() && mates.all(|i| self.players[i].commander.is_none());
        let is_first = !(self.kills.iter()).any(|k| matches!(k.victim, Victim::Commander(_)));
        self.kills.push(Kill {
            number: self.kills.len() as u16,
            victim: Victim::Commander(victim),
            slayer,
            helpers: hurt_by.iter().map(|(cause, _)| cause.player).collect(),
            combo: run.combo,
            streak: run.streak,
            ended,
            is_first,
            is_last,
        });
    }

    pub(crate) fn record_breach(&mut self, cause: Cause, team: u8) {
        self.kills.push(Kill {
            number: self.kills.len() as u16,
            victim: Victim::Bastion(team),
            slayer: (self.culprit(cause, team)).unwrap_or(Self::nobody(cause)),
            helpers: Vec::new(),
            combo: 0,
            streak: 0,
            ended: 0,
            is_first: false,
            is_last: false,
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::map::Map;
    use crate::maps::MapId;
    use crate::stats::ATTACK;

    /// Two against two, and an extra player per team for the waves.
    fn world() -> World {
        let map: Map = MapId::OneLane.layout().build();
        let mut world = World::with_players(map, &[0, 1, 0, 1, 0, 1]);
        for player in 0..4 {
            world.spawn_commander(player);
        }
        world
    }

    fn by(player: u8, part: u8) -> Cause {
        Cause {
            player,
            part,
            is_bastion: false,
            is_burst: false,
            branch: u8::MAX,
            master: u8::MAX,
        }
    }

    /// Real damage, through the same way as in a match.
    fn slay(world: &mut World, cause: Cause, victim: usize) -> Kill {
        let unit = world.slot(world.commander(victim).unwrap()) as u32;
        world.combat.damage.push((unit, 1e6, cause));
        world.step();
        world.kills().last().unwrap().clone()
    }

    #[test]
    fn a_kill_tells_who_helped_and_with_what() {
        let mut world = world();
        let victim = world.slot(world.commander(1).unwrap()) as u32;
        world.combat.damage.push((victim, 50.0, by(2, 1)));
        world.step();
        let kill = slay(&mut world, by(0, 3), 1);
        assert_eq!(kill.slayer, Slayer::Player { player: 0, part: 3 });
        assert_eq!(kill.helpers, [2]);
        assert_eq!(kill.victim, Victim::Commander(1));
        assert!(kill.is_first && !kill.is_last);
        assert_eq!((world.tally(0).kills, world.tally(2).assists), (1, 1));
    }

    #[test]
    fn the_last_player_to_hurt_gets_the_kill_of_a_bastion() {
        let bastion = Cause {
            player: 5,
            part: crate::stats::ARMY,
            is_bastion: true,
            is_burst: false,
            branch: u8::MAX,
            master: u8::MAX,
        };
        let mut world = world();
        assert_eq!(slay(&mut world, bastion, 0).slayer, Slayer::Bastion);
        assert_eq!(slay(&mut world, Cause::NOBODY, 1).slayer, Slayer::Sanctuary);
        let victim = world.slot(world.commander(2).unwrap()) as u32;
        world.combat.damage.push((victim, 50.0, by(3, ATTACK)));
        world.step();
        let by_player = Slayer::Player {
            player: 3,
            part: ATTACK,
        };
        assert_eq!(slay(&mut world, bastion, 2).slayer, by_player);
        assert_eq!(world.tally(3).kills, 1);
    }

    #[test]
    fn combos_need_haste_and_streaks_end_with_death() {
        let mut world = world();
        let first = slay(&mut world, by(0, 0), 1);
        let second = slay(&mut world, by(0, 0), 3);
        assert_eq!((first.combo, first.streak), (1, 1));
        assert_eq!((second.combo, second.streak), (2, 2));
        assert!(!first.is_last && second.is_last && !second.is_first);

        world.tick += COMBO_TICKS;
        for player in [1, 3] {
            world.players[player].respawn = None;
            world.spawn_commander(player);
        }
        let third = slay(&mut world, by(0, 0), 1);
        assert_eq!((third.combo, third.streak), (1, 3));
        let revenge = slay(&mut world, by(3, 0), 0);
        assert_eq!((revenge.ended, revenge.streak), (3, 1));
        world.players[0].respawn = None;
        world.spawn_commander(0);
        assert_eq!(slay(&mut world, by(0, 0), 3).streak, 1);
    }
}
