//! Game simulation for Deus Ferrum. Knows nothing about Godot or the network.

mod aggro;
mod army;
mod barrow;
mod bastion;
mod battle;
mod bot;
mod brood;
pub mod catalog;
mod combat;
mod control;
mod economy;
mod field;
mod formation;
mod fountain;
mod game;
mod giants;
mod grid;
mod hero;
mod kills;
mod kinds;
mod map;
pub mod maps;
mod mission;
mod movement;
mod paragon;
mod progress;
mod saint_units;
mod shrike;
mod sleeper;
mod stats;
mod status;
mod tactics;
mod team_rule;
mod tempest;
mod timing;
mod toll;
mod tree;
mod trial;
pub mod view;
mod vision;
mod works;
mod world;

pub use army::{Army, MOST_SQUADS, SQUADS, Squad};
pub use bastion::{Lock, MAX_WARMTH};
pub use battle::Battle;
pub use bot::Skill;
pub use combat::{
    AGAINST_WAVES, Beam, COMMANDER_REGENERATION, Effect, EffectKind, Look, Projectile,
};
pub use economy::{CANCEL_SECONDS, INCOME, Wreck, reclaim_radius};
pub use formation::{Spot, along_line};
pub use fountain::{FOUNTAIN_RADIUS, RECALL_SECONDS};
pub use game::{BURNOUT_MINUTE, Command, Match, Mode, Rules, Seat, Setup};
pub use glam;
pub use hero::{
    Ability, Aim, BASE_RADIUS, BUILD_RANGE, FULL_HEAT, REPAIR_RADIUS, Zone, ZoneKind,
    building_distance,
};
pub use kills::{Kill, Slayer, Victim};
pub use kinds::*;
pub use map::{Ground, HEIGHT_STEP, MARGIN, Map, Terrain};
pub use maps::MapId;
pub use mission::{Company, FRIENDS, Gift, Gifts, MOST_SAVED, Mission, MissionId, MissionView};
pub use progress::{LEVELS_PER_RANK, MAX_LEVEL, MAX_RANKS, Progress, ULTIMATE_LEVELS};
pub use sleeper::{SLEEPER_RADIUS, SleeperView};
pub use stats::{ARMY, ATTACK, DRONES, PARTS, Tally, withstands_abilities};
pub use status::Status;
pub use team_rule::TeamRule;
pub use timing::Phase;
pub use toll::SIEGE_RANGE;
pub use tree::{BOONS, Boon, Choice, FORKS, RELIGHT_SECONDS, Specialization, specializations};
pub use trial::{Plan, Strength};
pub use vision::{VISION_CELL, Vision};
pub use works::{MAX_TIER, STEPS, WORKS, upgrade_price};
pub use world::{DT, TICK_RATE, UnitId, World, climb};
