//! Game simulation for Deus Ferrum. Knows nothing about Godot or the network.

mod barrow;
mod bastion;
mod battle;
mod bot;
mod combat;
mod economy;
mod field;
mod formation;
mod game;
mod grid;
mod hero;
mod kinds;
mod map;
pub mod maps;
mod movement;
mod shrike;
pub mod view;
mod vision;
mod world;

pub use bastion::{Lock, MAX_WARMTH};
pub use battle::Battle;
pub use combat::{Beam, Effect, EffectKind, Look, Projectile};
pub use economy::{CANCEL_SECONDS, INCOME, RECLAIM_RADIUS, Wreck};
pub use formation::{Spot, along_line};
pub use game::{Command, Match, Mode, Seat, Setup};
pub use glam;
pub use hero::{Ability, Aim, BASE_RADIUS, BUILD_RANGE, FULL_HEAT, REPAIR_RADIUS, Zone, ZoneKind};
pub use kinds::*;
pub use map::{Ground, HEIGHT_STEP, MARGIN, Map, Terrain};
pub use maps::MapId;
pub use vision::{VISION_CELL, Vision};
pub use world::{DT, TICK_RATE, UnitId, World};
