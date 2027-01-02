//! A commander that is fair alone against one enemy can be too strong or too weak in a team.
//! In team matches, each one therefore does, and takes, a bit more or less damage.

use crate::game::Mode;
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::world::World;

/// Factors on damage in team matches.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct TeamRule {
    /// What the commander does with attacks and abilities, and what its drones do.
    pub dealt: f32,
    /// What the commander itself takes, from everyone.
    pub taken: f32,
}

impl TeamRule {
    /// As in a match of one against one.
    pub const NONE: Self = Self {
        dealt: 1.0,
        taken: 1.0,
    };

    /// Whether matches with so many players have the rule. It was only measured with lanes, and
    /// missions have a balance of their own.
    pub fn counts_in(mode: Mode, players: usize, is_mission: bool) -> bool {
        mode == Mode::Lanes && players > 2 && !is_mission
    }

    /// Measured with `--example balance -- rules` and `teams`.
    pub fn of(kind: Kind) -> Self {
        let (dealt, taken) = match kind {
            Kind::Kiln => (1.2, 0.72),
            Kind::Barrow => (0.95, 0.98),
            Kind::Paragon => (0.65, 1.48),
            Kind::Toll => (1.0, 0.86),
            Kind::Shrike => (1.18, 0.87),
            Kind::Tempest => (1.15, 0.9),
            Kind::Brood => (1.25, 0.75),
            _ => (1.0, 1.0),
        };
        Self { dealt, taken }
    }
}

impl World {
    /// Factor on the damage of `cause`, and on what a commander of `victim` takes.
    pub(crate) fn team_factor(&self, cause: Cause, victim: Option<usize>) -> f32 {
        let dealt = match self.players.get(cause.player as usize) {
            Some(player) if cause.is_commander() => player.rule.dealt * player.strength.dealt,
            _ => 1.0,
        };
        let taken = victim.map_or(1.0, |player| {
            let player = &self.players[player];
            player.rule.taken * player.strength.taken
        });
        dealt * taken
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::game::{Match, Mode, Seat, Setup};
    use crate::maps::MapId;
    use crate::stats::{ARMY, ATTACK};

    fn rules(mode: Mode, players: usize) -> Vec<TeamRule> {
        let seats = (0..players).map(|i| Seat {
            team: i as u8 % 2,
            commander: Kind::Toll,
            bot: None,
        });
        let game = Match::new(Setup {
            mode,
            map: MapId::TwoLanes,
            fog: true,
            rules: Default::default(),
            seats: seats.collect(),
            mission: None,
        });
        game.world.players.iter().map(|p| p.rule).collect()
    }

    #[test]
    fn only_team_matches_have_the_rule() {
        assert!(rules(Mode::Lanes, 2).iter().all(|r| *r == TeamRule::NONE));
        assert!(rules(Mode::Rts, 4).iter().all(|r| *r == TeamRule::NONE));
        let rules = rules(Mode::Lanes, 4);
        assert!(rules[..4].iter().all(|r| *r == TeamRule::of(Kind::Toll)));
        // Those who own the waves and bastions.
        assert!(rules[4..].iter().all(|r| *r == TeamRule::NONE));
    }

    #[test]
    fn the_rule_counts_for_the_commander_and_not_for_its_army() {
        let map = MapId::TwoLanes.layout().build();
        let mut world = World::with_players(map, &[0, 1]);
        world.players[0].rule.dealt = 0.5;
        world.players[1].rule.taken = 0.8;
        let by = |part| Cause {
            player: 0,
            part,
            ..Cause::NOBODY
        };
        assert_eq!(world.team_factor(by(ATTACK), None), 0.5);
        assert_eq!(world.team_factor(by(0), Some(1)), 0.4);
        assert_eq!(world.team_factor(by(ARMY), None), 1.0);
        assert_eq!(world.team_factor(by(ARMY), Some(1)), 0.8);
        assert_eq!(world.team_factor(Cause::NOBODY, None), 1.0);
    }
}
