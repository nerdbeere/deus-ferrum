//! The Sleeper: a giant away from the lanes of a Lanes match. Whoever has a commander next
//! to it for long enough, and no enemy commander there, wakes it for the own team. Waves
//! never get there, so this is won by those who fight commanders.

use crate::combat::EffectKind;
use crate::kinds::Kind;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

/// How close commanders have to be.
pub const SLEEPER_RADIUS: f32 = 7.0;
/// From when it can be woken, and how long the next one takes.
const FIRST_SECONDS: u32 = 180;
const NEXT_SECONDS: u32 = 150;
/// Seconds for one commander, and how much faster each further one makes it.
const CLAIM_SECONDS: f32 = 8.0;
const COMPANY: f32 = 0.35;
/// It wakes with this part of its health: worth fighting for, but no victory by itself.
const VIGOR: f32 = 0.35;
/// For everyone who took part, and for everyone in the team.
const XP: f32 = 200.0;
const METAL: f32 = 60.0;

pub(crate) struct Sleeper {
    /// It lies at one after the other.
    places: Vec<Vec2>,
    turn: usize,
    /// Tick from which it can be woken.
    ready: u32,
    team: u8,
    /// From 0 to 1, how far that team is.
    claim: f32,
}

/// For everyone to see.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct SleeperView {
    pub position: Vec2,
    /// Seconds until it can be woken.
    pub wait: f32,
    pub team: u8,
    pub claim: f32,
}

impl World {
    pub(crate) fn place_sleeper(&mut self, places: Vec<Vec2>) {
        if !places.is_empty() {
            self.sleeper = Some(Sleeper {
                places,
                turn: 0,
                ready: FIRST_SECONDS * TICK_RATE,
                team: 0,
                claim: 0.0,
            });
        }
    }

    pub fn sleeper(&self) -> Option<SleeperView> {
        self.sleeper.as_ref().map(|sleeper| SleeperView {
            position: sleeper.places[sleeper.turn % sleeper.places.len()],
            wait: sleeper.ready.saturating_sub(self.tick) as f32 * DT,
            team: sleeper.team,
            claim: sleeper.claim,
        })
    }

    pub(crate) fn update_sleeper(&mut self) {
        let Some(view) = self.sleeper().filter(|view| view.wait <= 0.0) else {
            return;
        };
        let commanders = self.players.iter().enumerate();
        let near: Vec<(usize, u8, UnitId)> = commanders
            .filter_map(|(k, player)| Some((k, player.team, player.commander?)))
            .filter(|&(_, _, id)| self.position(id).distance(view.position) < SLEEPER_RADIUS)
            .collect();
        let sleeper = self.sleeper.as_mut().expect("it was there");
        let Some(&(_, team, _)) = near.first() else {
            sleeper.claim = (sleeper.claim - DT / CLAIM_SECONDS).max(0.0);
            return;
        };
        if near.iter().any(|&(_, other, _)| other != team) {
            return;
        }
        let speed = (1.0 + COMPANY * (near.len() - 1) as f32) * DT / CLAIM_SECONDS;
        if sleeper.team != team && sleeper.claim > 0.0 {
            // First undo what the others did.
            sleeper.claim = (sleeper.claim - 2.0 * speed).max(0.0);
            return;
        }
        sleeper.team = team;
        sleeper.claim += speed;
        if sleeper.claim < 1.0 {
            return;
        }
        sleeper.claim = 0.0;
        sleeper.turn += 1;
        sleeper.ready = self.tick + NEXT_SECONDS * TICK_RATE;
        for player in &mut self.players {
            if player.team == team {
                player.metal += METAL;
            }
        }
        for &(player, _, id) in &near {
            self.players[player].tally.sleepers += 1;
            self.learn_from(player, id, XP);
        }
        // Units of a team that belong to nobody have the last two places.
        let crew = (self.players.len() - 2 + team as usize) as u8;
        if let Some(id) = self.spawn(Kind::Colossus, crew, view.position) {
            let i = self.slot(id);
            self.units[i].health *= VIGOR;
            self.raised.push(id);
        }
        self.effect(EffectKind::Eruption, view.position, 0.5, 9.0, team);
    }
}
