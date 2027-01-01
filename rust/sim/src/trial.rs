//! What experiments for the balance change about a match: how strong a player is, and how a
//! bot plays. In the game itself, nobody is stronger than others,
//! and bots have the plans from `Plan::of`.

use crate::game::Match;
use crate::kinds::Kind;
use crate::world::World;

/// Factors on what the commander of a player has.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Strength {
    pub health: f32,
    /// Damage of its attacks, and how fast its drones shoot.
    pub attack: f32,
    /// What a rank improves: damage, healing or duration.
    pub abilities: [f32; 4],
    /// How far it reclaims.
    pub reach: f32,
    /// Metal from wrecks.
    pub metal: f32,
    /// The same as in `TeamRule`, and on top of it.
    pub dealt: f32,
    pub taken: f32,
}

impl Default for Strength {
    fn default() -> Self {
        Self {
            health: 1.0,
            attack: 1.0,
            abilities: [1.0; 4],
            reach: 1.0,
            metal: 1.0,
            dealt: 1.0,
            taken: 1.0,
        }
    }
}

/// Choices of a bot that depend on taste, not on skill.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Plan {
    /// The ability on Q, W or E (0 to 2) that it learns and improves first.
    pub first: usize,
    /// Improves that one as far as it can, before it learns the others.
    pub is_focused: bool,
    /// The works it improves, one after the other.
    pub works: [Kind; 4],
    /// Factor on the distance that it keeps behind its wave.
    pub distance: f32,
    /// Factor on how long it believes to survive a fight.
    pub nerve: f32,
    /// Factor on the health below which it goes home.
    pub caution: f32,
}

impl Default for Plan {
    fn default() -> Self {
        Self {
            first: 0,
            is_focused: false,
            works: [
                Kind::BotWorks,
                Kind::TankWorks,
                Kind::AirWorks,
                Kind::TankWorks,
            ],
            distance: 1.0,
            nerve: 1.0,
            caution: 1.0,
        }
    }
}

impl Plan {
    /// What wins most with this commander, from thousands of matches with other plans:
    /// `--example balance -- plans`.
    pub fn of(kind: Kind) -> Self {
        let usual = Self::default();
        match kind {
            Kind::Kiln => Self {
                nerve: 0.7,
                caution: 0.6,
                ..usual
            },
            // The hook needs someone who follows it up.
            Kind::Barrow => Self { first: 1, ..usual },
            Kind::Paragon => Self {
                caution: 0.6,
                ..usual
            },
            _ => usual,
        }
    }
}

impl Match {
    /// Another course of chance. Without it, the same players always play the same match.
    pub fn seed(&mut self, seed: u32) {
        self.world.combat.seed(seed);
    }

    /// Only before the first step.
    pub fn set_strength(&mut self, player: usize, strength: Strength) {
        self.world.players[player].strength = strength;
        if let Some(id) = self.world.commander(player) {
            let i = self.world.slot(id);
            self.world.units[i].health = self.world.full_health(i);
        }
    }

    pub fn set_plan(&mut self, player: usize, plan: Plan) {
        self.world.players[player].plan = plan;
    }
}

impl World {
    /// Factor on the damage of a commander's attacks, from its level.
    pub(crate) fn attack_power(&self, player: usize) -> f32 {
        let player = &self.players[player];
        player.progress.damage() * player.strength.attack
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::bot::Skill;
    use crate::game::{Mode, Seat, Setup};
    use crate::maps::MapId;

    fn start() -> Match {
        let seats = [Kind::Kiln, Kind::Shrike].iter().enumerate();
        let seats = seats.map(|(team, &commander)| Seat {
            team: team as u8,
            commander,
            bot: Some(Skill::Hard),
        });
        Match::new(Setup {
            mode: Mode::Lanes,
            map: MapId::OneLane,
            fog: true,
            rules: Default::default(),
            seats: seats.collect(),
            mission: None,
        })
    }

    /// Where both commanders are after a minute and a half, when the waves have met.
    fn course(mut game: Match) -> Vec<glam::Vec2> {
        (0..90 * 30).for_each(|_| game.step());
        let world = &game.world;
        world.ids().iter().map(|&id| world.position(id)).collect()
    }

    #[test]
    fn a_seed_gives_another_match_and_the_same_seed_the_same() {
        let seeded = |seed| {
            let mut game = start();
            game.seed(seed);
            course(game)
        };
        assert_eq!(seeded(7), seeded(7));
        assert_ne!(seeded(7), seeded(8));
        assert_ne!(seeded(7), course(start()));
    }

    #[test]
    fn strength_changes_health_and_attack_of_one_player_only() {
        let mut game = start();
        let before = [0, 1].map(|p| game.world.attack_power(p));
        let strength = Strength {
            health: 1.5,
            attack: 1.2,
            ..Strength::default()
        };
        game.set_strength(0, strength);
        let full = |p: usize| {
            let id = game.world.commander(p).unwrap();
            assert_eq!(game.world.health(id), 1.0);
            game.world.full_health(game.world.slot(id))
        };
        assert_eq!(full(0), Kind::Kiln.stats().health * 1.5);
        assert_eq!(full(1), Kind::Shrike.stats().health);
        assert_eq!(game.world.attack_power(0), before[0] * 1.2);
        assert_eq!(game.world.attack_power(1), before[1]);
    }

    #[test]
    fn a_focused_bot_improves_its_first_ability_first() {
        let mut game = start();
        let plan = Plan {
            first: 2,
            is_focused: true,
            ..Plan::default()
        };
        game.set_plan(0, plan);
        for player in 0..2 {
            game.world.players[player].progress.level = 7;
        }
        (0..90).for_each(|_| game.step());
        assert_eq!(game.world.progress(0).ranks, [1, 1, 4, 1]);
        assert_eq!(game.world.progress(1).ranks, [4, 1, 1, 1]);
    }
}
