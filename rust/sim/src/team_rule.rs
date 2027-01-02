//! A commander that is fair alone against one enemy can be too strong or too weak in a team, or
//! if waves wait for the end of a fight. There, each one therefore does, and takes, more or less
//! damage.

use crate::game::Mode;
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::world::World;

/// Factors on damage in team matches, and in duels with rounds.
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

    /// Whether a duel has the rule for rounds.
    pub fn counts_in_rounds(
        mode: Mode,
        players: usize,
        is_mission: bool,
        has_rounds: bool,
    ) -> bool {
        has_rounds && mode == Mode::Lanes && players == 2 && !is_mission
    }

    /// What a commander has in a match with so many players.
    pub fn for_match(
        kind: Kind,
        mode: Mode,
        players: usize,
        is_mission: bool,
        has_rounds: bool,
    ) -> Self {
        if Self::counts_in(mode, players, is_mission) {
            Self::of(kind)
        } else if Self::counts_in_rounds(mode, players, is_mission, has_rounds) {
            Self::in_rounds(kind)
        } else {
            Self::NONE
        }
    }

    /// In rounds, whoever lives from a steady stream of units has little, and whoever fights
    /// alone has much time. Measured with `--example balance -- rounds`, so only for duels.
    pub fn in_rounds(kind: Kind) -> Self {
        let (dealt, taken) = match kind {
            Kind::Kiln => (0.96, 1.04),
            Kind::Barrow => (1.17, 0.86),
            Kind::Paragon => (1.48, 0.68),
            Kind::Toll => (0.88, 1.14),
            Kind::Shrike => (0.88, 1.14),
            Kind::Tempest => (0.88, 1.14),
            Kind::Brood => (0.85, 1.17),
            _ => (1.0, 1.0),
        };
        Self { dealt, taken }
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
    use crate::game::{Match, Mode, Rules, Seat, Setup};
    use crate::maps::MapId;
    use crate::stats::{ARMY, ATTACK};

    fn rules(mode: Mode, players: usize) -> Vec<TeamRule> {
        rules_with(mode, players, false)
    }

    fn rules_with(mode: Mode, players: usize, has_rounds: bool) -> Vec<TeamRule> {
        let seats = (0..players).map(|i| Seat {
            team: i as u8 % 2,
            commander: Kind::Toll,
            bot: None,
        });
        let game = Match::new(Setup {
            mode,
            map: MapId::TwoLanes,
            fog: true,
            rules: Rules {
                has_rounds,
                ..Rules::default()
            },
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
    fn rounds_have_a_rule_of_their_own_but_only_in_duels() {
        let duel = rules_with(Mode::Lanes, 2, true);
        assert_eq!(duel[0], TeamRule::in_rounds(Kind::Toll));
        let teams = rules_with(Mode::Lanes, 4, true);
        assert_eq!(teams[0], TeamRule::of(Kind::Toll));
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
