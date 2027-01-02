//! Targeting, simulated projectiles, damage and abilities.
//!
//! As in Beyond All Reason, units hold their fire while an ally is in the way, but a
//! shot in flight hits whoever it meets. Everything here has a height, so tall units
//! can fire over small ones.

use crate::economy::WRECK_SECONDS;
use crate::grid::Grid;
use crate::hero::{Ability, ERUPTION_AGAINST_WAVES};
use crate::kinds::*;
use crate::mission::{self, Gift};
use crate::paragon::Fallen;
use crate::stats::{ARMY, ATTACK, Cause, DRONES, withstands_abilities};
use crate::status::Status;
use crate::timing::Phase;
use crate::toll::AGAINST_BUILDINGS;
use crate::tree::{Boon, CRUCIBLE, branch_of_cause};
use crate::view::{Hit, Spot3, Wound, WoundSource};
use crate::world::{CROWD, DT, PARALLEL_CHUNK, Stance, TICK_RATE, Unit, UnitId, World, wrap_angle};
use glam::{Vec2, Vec3};
use rayon::prelude::*;
use serde::{Deserialize, Serialize};

const RETARGET_INTERVAL: u32 = 8;
/// How often lines of sight to the target are checked again.
const SIGHT_INTERVAL: u32 = 5;
/// Wait before trying again when an ally is in the way.
const BLOCKED_DELAY: f32 = 0.2;
const AIM_SPEED: f32 = 9.0;
const AIM_TOLERANCE: f32 = 0.15;
const GRAVITY: f32 = 20.0;
/// How high direct shots rise above the straight line, per meter of distance. This low
/// arc is what lets the ranks further back fire over those in front.
const LOB: f32 = 0.06;
/// Part of the damage of a shot that a dome passes on to its Rampart.
const DOME_SHARE: f32 = 0.6;
const HIT_CELL: f32 = 3.0;
const TARGET_CELL: f32 = 8.0;
const BUILDING_HEIGHT: f32 = 5.0;
pub const COMMANDER_REGENERATION: f32 = 40.0;
/// An attack that has begun still reaches a target that steps back this far, in meters.
const WINDUP_LEEWAY: f32 = 2.5;
/// A unit that was ready to shoot for so long has rested, see `Boon::Opening`.
const RESTED_SECONDS: f32 = 2.0;
/// A commander's shot flies at least this long, so that everybody sees it.
const SHORTEST_FLIGHT: f32 = 0.1;
/// Reload factor of units fired up by their commander.
pub(crate) const STOKED_FIRE: f32 = 1.5;
pub(crate) const MELTDOWN_FIRE: f32 = 2.0;
/// How far the attacks of some commanders burst, and with which part of their damage.
pub(crate) const MELTDOWN_SPLASH: f32 = 4.0;
pub(crate) const MELTDOWN_SHARE: f32 = 0.6;
pub(crate) const SCRAP_SPLASH: f32 = 2.8;
pub(crate) const SCRAP_SHARE: f32 = 0.5;
/// The blast of a bastion's shot, which spares commanders.
const JUDGEMENT_SPLASH: f32 = 4.2;
const JUDGEMENT_SHARE: f32 = 0.75;
pub(crate) const BELL_SPLASH: f32 = 3.6;
pub(crate) const BELL_SHARE: f32 = 0.6;
/// Damage of abilities to everyone but commanders in Lanes matches: whoever clears waves
/// best should not win by that alone.
pub const AGAINST_WAVES: f32 = 0.6;
/// Error of radar contacts in meters.
const RADAR_ERROR: f32 = 3.0;

#[derive(Clone, Copy)]
pub(crate) struct Gun {
    pub target: Option<UnitId>,
    /// The target can be hit from here.
    pub in_range: bool,
    /// How often in a row an ally was in the way.
    pub blocked: u8,
    /// Nothing solid between here and the target: for shots, and for walking there.
    pub in_sight: bool,
    pub is_way_clear: bool,
    pub aim: f32,
    pub previous_aim: f32,
    /// Point to shell when there is no target.
    pub ground: Option<Vec2>,
    reload: f32,
    pub(crate) windup: f32,
    /// Until this tick, a commander stands for an attack that the player ordered before the next
    /// move. Without this, a quick click on the ground would cancel the attack.
    pub(crate) promised: u32,
    /// It did not shoot for a while before this shot.
    pub is_rested: bool,
    /// A Stalker strikes out of hiding.
    pub is_hidden: bool,
    /// A unit goes for a commander until this tick, because it attacked another one.
    pub angry_until: u32,
    /// The target was set from outside, so nobody checked yet what is in between.
    pub is_new: bool,
    /// How often a bastion shot at commanders in a row, and when it forgets that.
    pub warmth: u8,
    pub cold_from: u32,
}

impl Gun {
    pub fn new(heading: f32, id: UnitId) -> Self {
        Self {
            target: None,
            in_range: false,
            blocked: 0,
            in_sight: false,
            is_way_clear: false,
            aim: heading,
            previous_aim: heading,
            // Units built together should not fire in lockstep.
            reload: (id % 16) as f32 * 0.05,
            ground: None,
            windup: 0.0,
            promised: 0,
            is_rested: false,
            is_hidden: false,
            angry_until: 0,
            is_new: false,
            warmth: 0,
            cold_from: 0,
        }
    }

    /// Whether it did not shoot for this long, though it could.
    pub(crate) fn is_idle_for(&self, seconds: f32) -> bool {
        self.reload < -seconds
    }

    /// An attack that does not leave costs no time.
    fn cancel_windup(&mut self) {
        if self.windup > 0.0 {
            self.windup = 0.0;
            self.reload = 0.0;
        }
    }
}

/// What a projectile looks like.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Look {
    Bullet,
    Shell,
    Rocket,
    Mortar,
    /// The commander's attack, and the same during a meltdown.
    Ingot,
    HotIngot,
    Slag,
    /// Barrow's attack, and its claw.
    Scrap,
    Hook,
    /// Shrike's attack, and its thrown lance.
    Thorn,
    Lance,
    /// The shot of a bastion.
    Judgement,
    /// Paragon's attack and its decree.
    Verse,
    Decree,
    /// Tempest's attack and its ball of lightning.
    Spark,
    Orb,
    /// Toll's attack.
    Bell,
    /// Brood's attack.
    Sting,
}

/// Positions are (map x, height, map y), like in Godot.
#[derive(Clone, Copy)]
pub struct Projectile {
    pub position: Vec3,
    pub previous: Vec3,
    pub velocity: Vec3,
    pub look: Look,
    pub team: u8,
    gravity: f32,
    life: f32,
    owner: UnitId,
    weapon: &'static Weapon,
    /// Homing shots follow this unit.
    target: Option<UnitId>,
    /// Damage factor of homing shots.
    power: f32,
    /// Enemies that lightning goes on to.
    jumps: u8,
    cause: Cause,
    /// It is at its target, and hits in the next tick.
    has_arrived: bool,
}

impl Projectile {
    /// Something that flies straight and is moved by whoever made it.
    pub(crate) fn plain(position: Vec3, velocity: Vec3, look: Look, team: u8) -> Self {
        let weapon = Kind::Kiln.stats().weapon.as_ref();
        Self {
            position,
            previous: position,
            velocity,
            look,
            team,
            gravity: 0.0,
            life: f32::INFINITY,
            owner: UnitId::MAX,
            weapon: weapon.expect("the commander is armed"),
            target: None,
            power: 1.0,
            jumps: 0,
            cause: Cause::NOBODY,
            has_arrived: false,
        }
    }
}

#[derive(Clone, Copy)]
pub struct Beam {
    pub from: Vec3,
    pub to: Vec3,
    pub look: Look,
    pub team: u8,
    pub width: f32,
    /// In ticks.
    pub age: u8,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum EffectKind {
    Impact,
    Explosion,
    Death,
    Stoke,
    Muzzle,
    Eruption,
    /// Small glowing bits, for trails.
    Ember,
    Repair,
    /// A load of scrap comes down.
    Crash,
    // The effects of abilities. Each commander has its own look.
    // Kiln: the burst of a slag shot, the wave of Stoke, the trail of a dash.
    Slag,
    Forge,
    Piston,
    // Barrow: a hit of the claw, Devour, the dust and the steps of a stampede, the load of
    // scrap on the ground.
    Bite,
    Devour,
    Dust,
    Trample,
    Avalanche,
    // Shrike: a hit of the lance, Call of the Hunt, a jump, the verdict.
    Pierce,
    Hunt,
    Pounce,
    Verdict,
    // Paragon: a hit of the decree, the wall, Advance and its trail, one unit that rises, the
    // wave of a miracle.
    Brand,
    Wall,
    Advance,
    Stride,
    Raise,
    Miracle,
    // Tempest: a hit of lightning, the static field, a large discharge.
    Spark,
    Static,
    Discharge,
    // Toll: the hit of a shell, the bell, the dust when it ends its siege mode.
    Knell,
    Peal,
    Drag,
    // Brood: the call and the attack of the swarm, new drones, Clutch, a jump.
    Swarm,
    Dive,
    Hatch,
    Clutch,
    Skitter,
    // Toll: the spades of its siege mode hit the ground.
    Plant,
    // Kiln's breath, a bond around someone who is about to be pulled.
    Flame,
    Bind,
    // The attacks of the commanders hit.
    KilnHit,
    BarrowHit,
    ShrikeHit,
    ParagonHit,
    TempestHit,
    TollHit,
    BroodHit,
    // Kiln's hammer hits the ground.
    Slam,
    // Tempest leaves a place, or arrives.
    Flicker,
    /// A commander takes a healing fire.
    Heal,
    /// A commander leaves for the fountain, or appears there.
    Home,
}

impl Look {
    /// The effect where a shot that follows its target hits.
    fn strike(self) -> EffectKind {
        match self {
            Look::Ingot | Look::HotIngot => EffectKind::KilnHit,
            Look::Scrap => EffectKind::BarrowHit,
            Look::Thorn => EffectKind::ShrikeHit,
            Look::Verse => EffectKind::ParagonHit,
            Look::Spark => EffectKind::TempestHit,
            Look::Bell => EffectKind::TollHit,
            Look::Sting => EffectKind::BroodHit,
            _ => EffectKind::Impact,
        }
    }
}

#[derive(Clone, Copy)]
pub struct Effect {
    pub kind: EffectKind,
    pub position: Vec3,
    pub size: f32,
    pub team: u8,
    /// Seconds.
    pub age: f32,
}

impl EffectKind {
    pub fn duration(self) -> f32 {
        match self {
            EffectKind::Impact
            | EffectKind::KilnHit
            | EffectKind::BarrowHit
            | EffectKind::ShrikeHit
            | EffectKind::ParagonHit
            | EffectKind::TempestHit
            | EffectKind::TollHit
            | EffectKind::BroodHit => 0.2,
            EffectKind::Explosion => 0.75,
            EffectKind::Death => 1.3,
            EffectKind::Stoke => 0.7,
            EffectKind::Muzzle => 0.1,
            EffectKind::Eruption => 1.4,
            EffectKind::Ember => 0.5,
            EffectKind::Repair | EffectKind::Heal => 0.9,
            EffectKind::Home => 1.1,
            EffectKind::Crash => 1.2,
            EffectKind::Spark => 0.2,
            EffectKind::Pierce => 0.4,
            EffectKind::Bite
            | EffectKind::Trample
            | EffectKind::Brand
            | EffectKind::Stride
            | EffectKind::Drag
            | EffectKind::Piston => 0.5,
            EffectKind::Dust | EffectKind::Hatch | EffectKind::Bind => 0.6,
            EffectKind::Flame => 0.35,
            EffectKind::Discharge | EffectKind::Flicker | EffectKind::Swarm => 0.7,
            EffectKind::Slag | EffectKind::Devour | EffectKind::Dive | EffectKind::Skitter => 0.9,
            EffectKind::Forge
            | EffectKind::Hunt
            | EffectKind::Advance
            | EffectKind::Raise
            | EffectKind::Static
            | EffectKind::Slam => 1.0,
            EffectKind::Pounce | EffectKind::Peal | EffectKind::Miracle | EffectKind::Clutch => 1.2,
            EffectKind::Verdict => 1.3,
            EffectKind::Avalanche | EffectKind::Knell | EffectKind::Plant => 1.5,
            EffectKind::Wall => 1.6,
        }
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Target {
    pub unit: u32,
    pub position: Vec2,
    pub radius: f32,
    bottom: f32,
    top: f32,
    pub team: u8,
}

pub(crate) struct Combat {
    /// Per unit, whether it attacks a commander.
    pub is_threat: Vec<bool>,
    projectiles: Vec<Projectile>,
    pub beams: Vec<Beam>,
    /// Damage of `Boon::Spark` for the next tick.
    pub sparks: Vec<(UnitId, f32, Cause)>,
    pub effects: Vec<Effect>,
    all: Vec<Target>,
    large: Vec<Target>,
    small: Vec<Target>,
    grid: Grid<Target>,
    /// Per team: the enemies it knows about.
    pub known: [Grid<(u32, Vec2)>; 2],
    pub damage: Vec<(u32, f32, Cause)>,
    random: u32,
}

impl Combat {
    pub fn new() -> Self {
        Self {
            is_threat: Vec::new(),
            projectiles: Vec::new(),
            beams: Vec::new(),
            sparks: Vec::new(),
            effects: Vec::new(),
            all: Vec::new(),
            large: Vec::new(),
            small: Vec::new(),
            grid: Grid::new(),
            known: [Grid::new(), Grid::new()],
            damage: Vec::new(),
            random: 0x9E37_79B9,
        }
    }

    pub fn seed(&mut self, seed: u32) {
        // Neighbors have to differ in all bits, and 0 would stay 0.
        self.random = seed.wrapping_mul(0x9E37_79B9).rotate_left(13) ^ 0x5BD1_E995 | 1;
    }

    /// From -1 to 1.
    pub fn random(&mut self) -> f32 {
        self.random ^= self.random << 13;
        self.random ^= self.random >> 17;
        self.random ^= self.random << 5;
        self.random as f32 / u32::MAX as f32 * 2.0 - 1.0
    }

    /// Everyone whose footprint is within `margin` of a line.
    pub fn near_line(&self, a: Vec2, b: Vec2, margin: f32) -> impl Iterator<Item = &Target> {
        let reach = Vec2::splat(LARGE + margin);
        self.grid
            .around(a.min(b) - reach, a.max(b) + reach)
            .chain(&self.large)
    }

    /// First unit that a straight flight meets: how far along (0 to 1), and who.
    fn trace(
        &self,
        a: Vec3,
        b: Vec3,
        margin: f32,
        counts: impl Fn(&Target) -> bool,
    ) -> Option<(f32, u32)> {
        let (start, end) = (ground_plane(a), ground_plane(b));
        let way = end - start;
        let length_squared = way.length_squared().max(1e-6);
        let mut best: Option<(f32, u32)> = None;
        for target in self.near_line(start, end, margin) {
            let offset = target.position - start;
            let closest = (offset.dot(way) / length_squared).clamp(0.0, 1.0);
            let miss = (offset - way * closest).length_squared();
            let reach = target.radius + margin;
            if miss >= reach * reach {
                continue;
            }
            // Back from the closest point to where the flight enters the footprint.
            let enter = (closest - ((reach * reach - miss) / length_squared).sqrt()).max(0.0);
            if best.is_some_and(|(t, _)| t <= enter) || !counts(target) {
                continue;
            }
            // Falling shots may come in from above within the footprint.
            let (high, low) = (a.lerp(b, enter).y, a.lerp(b, closest).y);
            if high.min(low) < target.top && high.max(low) > target.bottom - 0.3 {
                best = Some((enter, target.unit));
            }
        }
        best
    }
}

pub(crate) fn ground_plane(p: Vec3) -> Vec2 {
    Vec2::new(p.x, p.z)
}

/// Where radar shows a unit: close, but not exactly there, and slowly wandering.
pub fn radar_offset(id: UnitId, tick: u32) -> Vec2 {
    let seed = (id.wrapping_mul(2_654_435_761) >> 16) as f32 * 0.001;
    let time = tick as f32 * DT;
    Vec2::new((time * 0.7 + seed).sin(), (time * 0.9 + seed * 1.7).cos()) * RADAR_ERROR * 0.7
}

impl World {
    /// Part of the damage that an ability does to the units of a wave.
    fn against_waves(&self, cause: Cause) -> f32 {
        let kind = self.players[cause.player as usize].hero.kind;
        if kind == Kind::Kiln && cause.part as usize == Ability::Eruption.slot() {
            ERUPTION_AGAINST_WAVES
        } else {
            AGAINST_WAVES
        }
    }

    pub fn projectiles(&self) -> &[Projectile] {
        &self.combat.projectiles
    }

    /// Slag shots, hooks and lances of the commanders.
    pub fn ability_shots(&self) -> impl Iterator<Item = &Projectile> {
        let hooks = self.players.iter().filter_map(|p| p.hero.hook.as_ref());
        let slags = self.slags.iter().map(|slag| &slag.shot);
        let lances = self.lances.iter().map(|lance| &lance.shot);
        slags
            .chain(hooks.map(|hook| &hook.shot))
            .chain(lances)
            .chain(self.orbs.iter().map(|orb| &orb.shot))
    }

    pub fn beams(&self) -> &[Beam] {
        &self.combat.beams
    }

    pub fn effects(&self) -> &[Effect] {
        &self.combat.effects
    }

    /// Where the team's radar shows this unit.
    pub fn radar_position(&self, id: UnitId) -> Vec2 {
        self.position(id) + radar_offset(id, self.tick)
    }

    pub(crate) fn fight(&mut self) {
        self.index_targets();
        self.pick_targets();
        self.timing.end(Phase::Target);
        for i in 0..self.units.len() {
            self.update_gun(i);
        }
        self.show_windups();
        self.timing.end(Phase::Guns);
        self.fly_projectiles();
        self.fly_slags();
        self.fly_lances();
        self.update_barrows();
        self.update_paragons();
        self.update_tempests();
        self.update_tolls();
        self.update_broods();
        self.update_zones();
        self.run_structures();
        self.run_fountains();
        self.run_wardens();
        self.run_saint_units();
        self.fly_tosses();
        self.apply_damage();
        self.combat.beams.retain_mut(|beam| {
            beam.age += 1;
            beam.age <= 4
        });
        self.combat.effects.retain_mut(|effect| {
            effect.age += DT;
            effect.age < effect.kind.duration()
        });
        self.respawn_commanders();
        self.timing.end(Phase::Effects);
    }

    fn index_targets(&mut self) {
        let spared = self.spared_friends();
        let combat = &mut self.combat;
        combat.all.clear();
        for (i, body) in self.bodies.iter().enumerate() {
            combat.all.push(Target {
                unit: i as u32,
                position: self.position[i],
                radius: body.radius,
                bottom: self.level[i],
                top: self.level[i] + body.kind.stats().height,
                team: body.team,
            });
        }
        combat.small.clear();
        combat.large.clear();
        for target in &combat.all {
            if target.radius > LARGE {
                combat.large.push(*target);
            } else {
                combat.small.push(*target);
            }
        }
        let size = self.map.size();
        combat
            .grid
            .rebuild(HIT_CELL, size, &combat.small, |t| t.position);
        for (team, grid) in combat.known.iter_mut().enumerate() {
            let enemies: Vec<(u32, Vec2)> = self
                .known
                .iter()
                .zip(&combat.all)
                .filter(|(known, target)| {
                    target.team as usize != team
                        && (known.seen | known.radar) & (1 << team) != 0
                        && !spared.contains(&Some(self.ids[target.unit as usize]))
                })
                .map(|(_, target)| (target.unit, target.position))
                .collect();
            grid.rebuild(TARGET_CELL, size, &enemies, |e| e.1);
        }
    }

    /// The expensive part of aiming: who to shoot at, and what is in between. Units only
    /// change themselves here, so this runs on all cores.
    fn pick_targets(&mut self) {
        self.find_threats();
        let mut units = std::mem::take(&mut self.units);
        let pick = |(i, unit)| self.pick_target(i, unit);
        if units.len() < CROWD {
            units.iter_mut().enumerate().for_each(pick);
        } else {
            let all = units.par_iter_mut().enumerate();
            all.with_min_len(PARALLEL_CHUNK).for_each(pick);
        }
        self.units = units;
    }

    // While `pick_targets` runs, `self.units` is empty; use the passed unit.
    fn pick_target(&self, i: usize, unit: &mut Unit) {
        let stats = self.bodies[i].kind.stats();
        let Some(weapon) = &stats.weapon else { return };
        if unit.build_left > 0.0 {
            return;
        }
        // An attack that has started keeps its target.
        let is_bound = unit.gun.windup > 0.0 || unit.gun.promised > self.tick;
        let started = unit.gun.target.filter(|_| is_bound);
        if started.is_some_and(|id| self.can_target(i, weapon, id)) {
            return;
        }
        if self.bodies[i].kind == Kind::Bastion {
            return self.pick_bastion_target(i, unit, weapon);
        }
        let area = match unit.orders.front().map(|order| order.stance) {
            Some(Stance::Area { center, radius }) => Some((center, radius)),
            _ => None,
        };
        let turn = self.tick + self.ids[i];
        let previous = unit.gun.target;
        let hunted = match unit.orders.front().map(|order| order.stance) {
            Some(Stance::Hunt(id)) => Some(id),
            _ => None,
        };
        if hunted.is_some_and(|id| self.can_target(i, weapon, id)) {
            unit.gun.target = hunted;
        } else {
            let lost = previous.is_some_and(|id| {
                !self.can_target(i, weapon, id)
                    || area
                        .is_some_and(|(center, radius)| self.position(id).distance(center) > radius)
            });
            // Those with a mind for one target at a time only look around without one.
            let is_loyal = self.is_lanes
                && (self.is_wave_unit(i) || self.bodies[i].kind.is_commander())
                && self.keeps_target(i, unit, weapon);
            if lost || !is_loyal && turn.is_multiple_of(RETARGET_INTERVAL) {
                unit.gun.target = self.choose_target(i, unit, weapon);
                unit.gun.angry_until = 0;
            }
        }
        unit.gun.ground = match area {
            Some((center, radius))
                if unit.gun.target.is_none() && matches!(weapon.flight, Flight::Arc(_)) =>
            {
                // Another spot for every shot.
                let seed = (self.ids[i].wrapping_mul(31) + self.tick / 30) as f32;
                let spot = Vec2::from_angle(seed * 2.4) * radius * (seed * 0.618).fract().sqrt();
                Some(center + spot)
            }
            _ => None,
        };
        let changed = unit.gun.target != previous || std::mem::take(&mut unit.gun.is_new);
        if let Some(target) = unit.gun.target.and_then(|id| self.find(id))
            && (changed || turn.is_multiple_of(SIGHT_INTERVAL))
        {
            let p = self.position[i];
            let is_arc = matches!(weapon.flight, Flight::Arc(_));
            unit.gun.in_sight = is_arc || self.has_line(i, target);
            let q = self.near_side(target, p, stats.radius);
            unit.gun.is_way_clear =
                self.bodies[i].kind.flies() || self.map.clear_line(p, q, stats.radius);
        }
    }

    fn update_gun(&mut self, i: usize) {
        let kind = self.bodies[i].kind;
        self.units[i].gun.previous_aim = self.units[i].gun.aim;
        if kind.is_commander() {
            let full = self.full_health(i);
            let owner = self.bodies[i].owner as usize;
            let recovery = COMMANDER_REGENERATION + self.players[owner].hero.recovery();
            let health = &mut self.units[i].health;
            *health = (*health + recovery * DT).min(full);
        }
        let Some(weapon) = &kind.stats().weapon else {
            return;
        };
        if self.units[i].build_left > 0.0 {
            return;
        }
        if self.is_stunned(i) {
            self.units[i].gun.cancel_windup();
            return;
        }
        let team = self.bodies[i].team;
        let owner = self.bodies[i].owner as usize;
        let mut rate = 1.0;
        if self.units[i].status.has(Status::Stoked, self.tick) {
            rate *= STOKED_FIRE;
        }
        if kind.is_commander() && self.is_melting_down(owner) {
            rate *= MELTDOWN_FIRE;
        }
        if kind == Kind::Drone {
            rate *= self.drone_rate(owner);
        }
        self.units[i].gun.reload -= DT * rate;
        if kind.is_commander() {
            // Time does not add up, but a part of a tick must not get lost, or the rhythm
            // would limp.
            self.units[i].gun.reload = self.units[i].gun.reload.max(-DT * rate);
        }

        let p = self.position[i];
        if let Some(spot) = self.units[i].gun.ground {
            self.shell_ground(i, weapon, spot);
            return;
        }
        let mut target = self.units[i].gun.target.and_then(|id| self.find(id));
        // An attack that has started goes on, whatever the player wants next.
        let gun = &self.units[i].gun;
        let has_started = gun.windup > 0.0 || gun.promised > self.tick;
        if kind.is_commander() && self.is_cloaked(self.ids[i]) {
            // Only a clear order gives it away.
            let stance = self.units[i].orders.front().map(|order| order.stance);
            let has_order = stance.is_some_and(|stance| stance != Stance::Pass);
            target = target.filter(|_| has_order || has_started);
        }
        if kind.is_commander() {
            let hero = &self.players[owner].hero;
            let is_ready = hero.auto_attack || hero.is_engaged || hero.is_sieging;
            if hero.recall > 0.0 || hero.lance_aim.is_some() || !is_ready && !has_started {
                target = None;
            }
        }
        let Some(target) = target else {
            let heading = self.heading[i];
            let gun = &mut self.units[i].gun;
            gun.in_range = false;
            gun.blocked = 0;
            gun.cancel_windup();
            turn_gun(gun, heading, if kind.is_commander() { 100.0 } else { 0.4 });
            return;
        };

        // Aim where the target will be when the shot gets there.
        let mut at = self.position[target];
        if self.known[target].seen & (1 << self.bodies[i].team) == 0 {
            at += radar_offset(self.ids[target], self.tick);
        }
        let speed = match weapon.flight {
            Flight::Beam => f32::INFINITY,
            Flight::Homing(_) => f32::INFINITY,
            Flight::Bullet(speed) | Flight::Rocket(speed) | Flight::Arc(speed) => speed,
        };
        let distance = p.distance(at);
        let ahead = at + self.velocity[target] * (distance / speed);
        let edge = distance - self.bodies[target].radius;
        let is_arc = matches!(weapon.flight, Flight::Arc(_));
        let is_dashing = self.is_dashing(owner);
        let range = self.weapon_range(i, weapon);
        let gun = &mut self.units[i].gun;
        let leeway = if gun.windup > 0.0 { WINDUP_LEEWAY } else { 0.0 };
        let in_range = edge <= range + leeway && distance >= weapon.min_range && gun.in_sight;
        gun.in_range = in_range;
        if kind.is_commander() {
            // Attacks need a stand. Once one has started, the commander stands until the shot
            // leaves, see `desired_velocity`. Then it can walk at once. Only a dash cancels it.
            let (step, whole) = (DT * rate, kind.attack_windup() - 1e-3);
            if self.desired[i] != Vec2::ZERO || is_dashing {
                gun.cancel_windup();
                turn_gun(gun, self.heading[i], 100.0);
                return;
            }
            turn_gun(gun, (ahead - p).to_angle(), 100.0);
            if !in_range {
                gun.promised = 0;
                gun.cancel_windup();
                return;
            }
            if gun.windup == 0.0 {
                if gun.reload > 0.0 {
                    return;
                }
                gun.promised = 0;
                // The time until the next attack counts from here.
                gun.reload += weapon.reload;
            }
            gun.windup += step;
            if gun.windup < whole {
                return;
            }
            gun.windup = 0.0;
        }
        turn_gun(gun, (ahead - p).to_angle(), 1.0);
        let error = wrap_angle((ahead - p).to_angle() - gun.aim).abs();
        let is_loaded = kind.is_commander() || gun.reload <= 0.0;
        if !in_range || !is_loaded || error > AIM_TOLERANCE {
            return;
        }

        let height = target_height(self.level[target], self.bodies[target].kind);
        let muzzle = Vec3::new(p.x, self.level[i] + weapon.muzzle, p.y);
        let goal = Vec3::new(ahead.x, height, ahead.y);
        if !is_arc && !matches!(weapon.flight, Flight::Homing(_)) {
            let is_ally = |t: &Target| t.team == team && t.unit as usize != i;
            let lob = if weapon.flight == Flight::Beam {
                0.0
            } else {
                LOB * distance
            };
            // Follow the arc in a few straight pieces.
            let on_arc = |t: f32| muzzle.lerp(goal, t) + Vec3::Y * (4.0 * lob * t * (1.0 - t));
            let blocked = [(0.0, 0.2), (0.2, 0.5), (0.5, 0.8), (0.8, 1.0)]
                .iter()
                .any(|&(a, b)| {
                    let piece = self.combat.trace(on_arc(a), on_arc(b), 0.05, is_ally);
                    piece.is_some()
                });
            let gun = &mut self.units[i].gun;
            if blocked {
                gun.blocked = gun.blocked.saturating_add(1);
                gun.reload = BLOCKED_DELAY;
                return;
            }
            gun.blocked = 0;
        }
        if !kind.is_commander() {
            self.units[i].gun.is_rested = self.units[i].gun.reload < -RESTED_SECONDS;
            self.units[i].gun.is_hidden = self.is_stalking(i);
            self.units[i].gun.reload = weapon.reload * (1.0 + 0.05 * self.combat.random());
        }
        self.shoot(i, weapon, muzzle, goal);
        if kind.is_commander() && self.bodies[target].kind.is_commander() {
            self.call_wave(target, i);
        }
    }

    /// The next order would end an attack that the player has just ordered. If the shot can leave
    /// almost at once, the commander stands for it, and walks after that.
    pub fn finish_attack_first(&mut self, commander: UnitId) {
        /// Seconds of the reload that are short enough to wait for.
        const PATIENCE: f32 = 0.12;
        const MOST_TICKS: u32 = 6;
        let i = self.slot(commander);
        let unit = &self.units[i];
        let target = match unit.orders.front().map(|order| order.stance) {
            Some(Stance::Hunt(id)) => Some(id),
            Some(Stance::Pass) | None => None,
            _ => unit.gun.target,
        };
        let Some(weapon) = &self.bodies[i].kind.stats().weapon else {
            return;
        };
        let Some(id) = target.filter(|&id| self.can_target(i, weapon, id)) else {
            return;
        };
        let k = self.slot(id);
        let edge = self.position[i].distance(self.position[k]) - self.bodies[k].radius;
        if unit.gun.reload <= PATIENCE
            && edge <= self.weapon_range(i, weapon)
            && self.has_line(i, k)
        {
            let gun = &mut self.units[i].gun;
            gun.target = Some(id);
            gun.in_sight = true;
            gun.promised = self.tick + MOST_TICKS;
        }
    }

    /// How far the windups are, for the models of the commanders.
    fn show_windups(&mut self) {
        for player in 0..self.players.len() {
            let commander = self.players[player].commander.and_then(|id| self.find(id));
            let windup = commander.map_or(0.0, |i| {
                self.units[i].gun.windup / self.bodies[i].kind.attack_windup()
            });
            self.players[player].hero.windup = windup.min(1.0);
        }
    }

    /// Whom the commander of this player attacks, or walks to in order to attack.
    pub(crate) fn attacked_by(&self, player: usize) -> Option<UnitId> {
        let i = self.find(self.players[player].commander?)?;
        let unit = &self.units[i];
        if let Some(Stance::Hunt(id)) = unit.orders.front().map(|order| order.stance) {
            return Some(id);
        }
        let reload = self.bodies[i].kind.stats().weapon.as_ref()?.reload;
        let is_attacking =
            unit.gun.windup > 0.0 || self.players[player].hero.since_attack < reload + 0.2;
        unit.gun
            .target
            .filter(|_| is_attacking && unit.gun.in_range)
    }

    /// The hardest hits of this player's commander in this tick.
    pub(crate) fn hits_of(&self, player: usize, most: usize) -> Vec<Hit> {
        let mine = self.hits.iter().filter(|(by, _)| *by as usize == player);
        let mut mine: Vec<Hit> = mine.map(|&(_, hit)| hit).collect();
        mine.sort_by(|a, b| b.amount.total_cmp(&a.amount));
        mine.truncate(most);
        mine
    }

    /// Artillery with an area to attack but nothing to see in it.
    fn shell_ground(&mut self, i: usize, weapon: &'static Weapon, spot: Vec2) {
        let p = self.position[i];
        let distance = p.distance(spot);
        let angle = (spot - p).to_angle();
        let gun = &mut self.units[i].gun;
        gun.in_range = (weapon.min_range..=weapon.range).contains(&distance);
        turn_gun(gun, angle, 1.0);
        let is_aimed = wrap_angle(angle - gun.aim).abs() < AIM_TOLERANCE;
        if gun.in_range && is_aimed && gun.reload <= 0.0 {
            gun.reload = weapon.reload;
            let muzzle = Vec3::new(p.x, self.level[i] + weapon.muzzle, p.y);
            let goal = Vec3::new(spot.x, self.map.ground().height(spot), spot.y);
            self.shoot(i, weapon, muzzle, goal);
        }
    }

    /// Longer for a commander in siege mode.
    pub(crate) fn weapon_range(&self, i: usize, weapon: &Weapon) -> f32 {
        let body = &self.bodies[i];
        if body.kind.is_commander() {
            weapon.range * self.players[body.owner as usize].hero.siege_reach()
        } else {
            weapon.range * (1.0 + self.boon(i, Boon::Range))
        }
    }

    fn is_untouchable(&self, k: usize) -> bool {
        let body = &self.bodies[k];
        // Works are not what a match is fought over.
        body.kind == Kind::Core && self.is_core_guarded[body.team as usize]
            || body.kind.is_works() && self.is_lanes
    }

    /// Alive, an enemy, and known well enough for this weapon.
    pub(crate) fn can_target(&self, i: usize, weapon: &Weapon, id: UnitId) -> bool {
        let team = self.bodies[i].team;
        self.find(id).is_some_and(|k| {
            let known = self.known[k];
            let radar_is_enough = matches!(weapon.flight, Flight::Arc(_));
            self.bodies[k].team != team
                && (self.bodies[i].kind.hits_air() || !self.bodies[k].kind.flies())
                && !self.is_untouchable(k)
                && !self.is_spared(k)
                && (known.seen & (1 << team) != 0
                    || (radar_is_enough && known.radar & (1 << team) != 0))
        })
    }

    /// The edge of a building that faces `from`, because some stand on solid ground.
    fn near_side(&self, k: usize, from: Vec2, margin: f32) -> Vec2 {
        let q = self.position[k];
        if self.bodies[k].kind.is_mobile() {
            return q;
        }
        q + (from - q).clamp_length_max(self.bodies[k].radius + margin)
    }

    /// Nothing solid in between. Aircraft are above all of that.
    fn has_line(&self, i: usize, k: usize) -> bool {
        let p = self.position[i];
        self.bodies[i].kind.flies()
            || self.bodies[k].kind.flies()
            || self.map.open_line(p, self.near_side(k, p, 0.0))
    }

    /// Of all enemies that this unit can hit from where it stands, the closest to a place.
    pub(crate) fn closest_victim(&self, i: usize, place: Vec2) -> Option<UnitId> {
        let weapon = self.bodies[i].kind.stats().weapon.as_ref()?;
        let p = self.position[i];
        let range = self.weapon_range(i, weapon);
        let gap = |k: usize, from: Vec2| self.position[k].distance(from) - self.bodies[k].radius;
        (0..self.bodies.len())
            .filter(|&k| gap(k, p) <= range && self.can_target(i, weapon, self.ids[k]))
            .filter(|&k| self.has_line(i, k))
            .min_by(|&a, &b| gap(a, place).total_cmp(&gap(b, place)))
            .map(|k| self.ids[k])
    }

    fn choose_target(&self, i: usize, unit: &Unit, weapon: &Weapon) -> Option<UnitId> {
        let p = self.position[i];
        let kind = self.bodies[i].kind;
        let team = self.bodies[i].team as usize;
        let is_arc = matches!(weapon.flight, Flight::Arc(_));
        let is_wave_unit = self.is_wave_unit(i);
        // Whoever is ready to walk over looks further than the weapon reaches.
        let passing = match unit.orders.front() {
            Some(order) => order.stance == Stance::Pass,
            None => kind.is_commander(),
        };
        let area = match unit.orders.front().map(|order| order.stance) {
            Some(Stance::Area { center, radius }) => Some((center, radius)),
            _ => None,
        };
        let range = self.weapon_range(i, weapon);
        let reach = if kind.is_commander() && !passing {
            // Attack-moving, take on what is close, not whatever is on the horizon.
            range + 6.0
        } else if passing || is_arc {
            range + 2.5
        } else {
            kind.stats().sight
        };

        let grid = &self.combat.known[team];
        let (column, row) = (grid.column(p.x) as i32, grid.row(p.y) as i32);
        // The best few, because the very best may be behind a wall.
        let mut best = [(f32::INFINITY, 0u32); 4];
        for ring in 0..=(reach / grid.cell) as i32 + 1 {
            // Everything in this ring is at least this far away.
            if (ring - 1) as f32 * grid.cell > best[3].0.min(reach) {
                break;
            }
            for y in (row - ring).max(0)..=(row + ring).min(grid.rows as i32 - 1) {
                let edge = (y - row).abs() == ring;
                let step = if edge || ring == 0 {
                    1
                } else {
                    ring as usize * 2
                };
                for x in (column - ring..=column + ring).step_by(step) {
                    if x < 0 || x >= grid.columns as i32 {
                        continue;
                    }
                    for &(k, q) in grid.span(y as usize, x as usize, x as usize) {
                        let distance = p.distance(q);
                        let outside = area.is_some_and(|(c, r)| q.distance(c) > r);
                        let edge = distance - self.bodies[k as usize].radius;
                        let too_high = !kind.hits_air() && self.bodies[k as usize].kind.flies();
                        if edge > reach || distance < weapon.min_range || outside || too_high {
                            continue;
                        }
                        let rank = if is_wave_unit {
                            self.wave_rank(k as usize, edge, weapon)
                        } else {
                            Some(0.0)
                        };
                        let Some(rank) = rank else { continue };
                        let threat = if is_wave_unit {
                            self.threat(k as usize)
                        } else {
                            1.0
                        };
                        let light = self.bodies[k as usize].kind.is_light();
                        let wasteful = if light && weapon.against_light < 1.0 {
                            1.6
                        } else {
                            1.0
                        };
                        // Neighbors should not all pick the same target.
                        let taste = if kind.is_commander() {
                            0
                        } else {
                            (self.ids[i] ^ k.wrapping_mul(0x9E37_79B9)) % 64
                        };
                        // Large targets are as close as their edge.
                        let distance = (distance - self.bodies[k as usize].radius).max(0.0);
                        let score =
                            rank + distance * wasteful * threat * (1.0 + taste as f32 / 200.0);
                        if score < best[3].0 {
                            best[3] = (score, k);
                            best.sort_by(|a, b| a.0.total_cmp(&b.0));
                        }
                    }
                }
            }
        }
        let found = best.iter().filter(|(score, _)| score.is_finite());
        found
            .map(|&(_, k)| k as usize)
            .filter(|&k| self.can_target(i, weapon, self.ids[k]))
            .find(|&k| is_arc || self.has_line(i, k))
            .map(|k| self.ids[k])
    }

    fn shoot(&mut self, i: usize, weapon: &'static Weapon, muzzle: Vec3, goal: Vec3) {
        let team = self.bodies[i].team;
        if self.bodies[i].kind == Kind::Stoker {
            // It bursts with its only attack.
            self.combat.damage.push((i as u32, f32::MAX, Cause::NOBODY));
            if self.is_skilled(i) {
                self.pour(
                    self.position[i],
                    team,
                    Cause {
                        player: self.bodies[i].owner,
                        ..Cause::NOBODY
                    },
                );
            }
        }
        let angle = weapon.spread * self.combat.random();
        let offset = Vec2::from_angle(angle).rotate(ground_plane(goal - muzzle));
        let distance = offset.length().max(0.1);
        let direction = offset / distance;
        // Start at the tip of the barrel.
        let tip = muzzle + Vec3::new(direction.x, 0.0, direction.y) * self.bodies[i].radius;
        let goal = Vec3::new(muzzle.x + offset.x, goal.y, muzzle.z + offset.y);
        let is_bastion = self.bodies[i].kind == Kind::Bastion;
        let cause = Cause {
            player: self.bodies[i].owner,
            part: match self.bodies[i].kind {
                kind if kind.is_commander() => ATTACK,
                Kind::Drone => DRONES,
                _ => ARMY,
            },
            is_bastion,
            is_burst: false,
            branch: branch_of_cause(ARMY, self.bodies[i].kind),
            master: self.bodies[i].master,
        };
        // Clients know themselves when a commander attacks.
        if cause.part != ATTACK {
            self.combat.effects.push(Effect {
                kind: EffectKind::Muzzle,
                position: tip,
                size: if is_bastion {
                    2.2
                } else {
                    0.3 + weapon.splash * 0.12
                },
                team,
                age: 0.0,
            });
        }
        let mut power = self.tier_bonus(i, crate::works::TIER_DAMAGE);
        if cause.part == ARMY && self.bodies[i].kind.is_mobile() {
            power *= self.steel[team as usize] * self.blessed_power(i);
        }
        if cause.part == ARMY {
            let gifts = self.teams[team as usize].gifts;
            power *= gifts.factor(Gift::Obedience, mission::DAMAGE);
        }
        let mut jumps = 0;
        let (velocity, gravity, life, look) = match weapon.flight {
            Flight::Beam => {
                let end = match self
                    .combat
                    .trace(muzzle, goal, 0.1, |t| t.unit as usize != i)
                {
                    Some((t, unit)) => {
                        self.hit(muzzle.lerp(goal, t), Some(unit), weapon, power, team, cause);
                        muzzle.lerp(goal, t)
                    }
                    None => {
                        self.hit(goal, None, weapon, power, team, cause);
                        goal
                    }
                };
                self.combat.beams.push(Beam {
                    from: tip,
                    to: end,
                    look: Look::Shell,
                    team,
                    width: 0.12 + weapon.splash * 0.12,
                    age: 0,
                });
                return;
            }
            Flight::Bullet(speed) | Flight::Rocket(speed) => {
                let look = match weapon.flight {
                    Flight::Rocket(_) => Look::Rocket,
                    _ if weapon.splash > 0.0 => Look::Shell,
                    _ => Look::Bullet,
                };
                let time = distance / speed;
                let gravity = 8.0 * LOB * distance / (time * time);
                let climb = (goal.y - muzzle.y) / time + 0.5 * gravity * time;
                let velocity = Vec3::new(direction.x * speed, climb, direction.y * speed);
                (velocity, gravity, weapon.range * 1.5 / speed, look)
            }
            Flight::Homing(speed) if is_bastion => {
                power = self.heat_bastion(i);
                let velocity = (goal - tip).normalize_or(Vec3::X) * speed;
                (velocity, 0.0, 5.0, Look::Judgement)
            }
            Flight::Homing(speed) => {
                let owner = self.bodies[i].owner as usize;
                power = self.attack_power(owner);
                let hero = &mut self.players[owner].hero;
                power *= hero.power();
                hero.attacked();
                jumps = hero.discharge();
                let look = match hero.kind {
                    Kind::Barrow => Look::Scrap,
                    Kind::Shrike => Look::Thorn,
                    Kind::Paragon => Look::Verse,
                    Kind::Tempest => Look::Spark,
                    Kind::Toll => Look::Bell,
                    Kind::Brood => Look::Sting,
                    _ if hero.meltdown > 0.0 => Look::HotIngot,
                    _ => Look::Ingot,
                };
                let way = goal - tip;
                let speed = speed.min(way.length() / SHORTEST_FLIGHT).max(10.0);
                (way.normalize_or(Vec3::X) * speed, 0.0, 5.0, look)
            }
            Flight::Arc(speed) => {
                let time = distance / speed;
                let climb = (goal.y - muzzle.y) / time + 0.5 * GRAVITY * time;
                let velocity = Vec3::new(direction.x * speed, climb, direction.y * speed);
                (velocity, GRAVITY, time * 2.0, Look::Mortar)
            }
        };
        self.combat.projectiles.push(Projectile {
            position: tip,
            previous: tip,
            velocity,
            look,
            team,
            gravity,
            life,
            owner: self.ids[i],
            weapon,
            target: self.units[i].gun.target,
            power,
            jumps,
            cause,
            has_arrived: false,
        });
    }

    fn fly_projectiles(&mut self) {
        let mut projectiles = std::mem::take(&mut self.combat.projectiles);
        let has_domes = self.bodies.iter().any(|body| body.kind == Kind::Rampart);
        projectiles.retain_mut(|shot| {
            shot.previous = shot.position;
            shot.life -= DT;
            if shot.life <= 0.0 {
                return false;
            }
            let next =
                shot.position + shot.velocity * DT - Vec3::Y * (0.5 * shot.gravity * DT * DT);
            shot.velocity.y -= shot.gravity * DT;
            let (a, b) = (ground_plane(shot.position), ground_plane(next));
            let dome = has_domes
                .then(|| self.dome_between(shot.team, a, b))
                .flatten();
            if let Some(rampart) = dome {
                let damage = shot.weapon.damage * shot.power * DOME_SHARE;
                self.combat
                    .damage
                    .push((rampart as u32, damage, shot.cause));
            }
            if dome.is_some() || self.is_stopped(shot.team, a, b) {
                let size = 0.8;
                self.combat.effects.push(Effect {
                    kind: EffectKind::ParagonHit,
                    position: next,
                    size,
                    team: 1 - shot.team,
                    age: 0.0,
                });
                return false;
            }

            if matches!(shot.weapon.flight, Flight::Homing(_)) {
                return self.follow_target(shot);
            }
            let owner = self.find(shot.owner).map_or(u32::MAX, |i| i as u32);
            let met = self
                .combat
                .trace(shot.position, next, 0.05, |t| t.unit != owner);
            if let Some((t, unit)) = met {
                let place = shot.position.lerp(next, t);
                self.hit(
                    place,
                    Some(unit),
                    shot.weapon,
                    shot.power,
                    shot.team,
                    shot.cause,
                );
                return false;
            }
            if self.is_solid(next) {
                self.hit(next, None, shot.weapon, shot.power, shot.team, shot.cause);
                return false;
            }
            shot.position = next;
            true
        });
        self.combat.projectiles = projectiles;
    }

    pub(crate) fn is_solid(&self, p: Vec3) -> bool {
        let at = ground_plane(p);
        let size = self.map.size();
        if at.cmplt(Vec2::ZERO).any() || at.cmpge(size).any() {
            return true;
        }
        let ground = self.map.ground().height(at);
        p.y < ground
            || (p.y < ground + BUILDING_HEIGHT && self.map.is_building(self.map.cell_at(at)))
    }

    /// Steer a homing shot. Returns whether it still flies.
    fn follow_target(&mut self, shot: &mut Projectile) -> bool {
        let Some(target) = shot.target.and_then(|id| self.find(id)) else {
            return false;
        };
        let q = self.position[target];
        let height = target_height(self.level[target], self.bodies[target].kind);
        let goal = Vec3::new(q.x, height, q.y);
        let way = goal - shot.position;
        let speed = shot.velocity.length();
        shot.velocity = way.normalize_or(Vec3::X) * speed;
        // It ends at the side that it came from, not in the middle.
        let skin = (self.bodies[target].radius * 0.5).min(0.9);
        let goal = goal - shot.velocity.normalize_or(Vec3::X) * skin;
        if !shot.has_arrived {
            // The last step ends exactly at the target. The hit follows one tick later, so that
            // everybody sees the shot arrive.
            shot.has_arrived = shot.position.distance(goal) <= speed * DT;
            if shot.has_arrived {
                shot.position = goal;
            } else {
                shot.position += shot.velocity * DT;
            }
            if shot.look == Look::Judgement {
                self.combat.effects.push(Effect {
                    kind: EffectKind::Ember,
                    position: shot.position,
                    size: 0.9,
                    team: shot.team,
                    age: 0.0,
                });
            }
            return true;
        }
        let mut power = shot.power;
        if shot.look == Look::Bell && !self.bodies[target].kind.is_mobile() {
            power *= AGAINST_BUILDINGS;
        }
        let damage = shot.weapon.damage * power;
        self.combat.damage.push((target as u32, damage, shot.cause));
        self.combat.effects.push(Effect {
            kind: shot.look.strike(),
            position: goal,
            // Stronger attacks hit with more of a show.
            size: shot.power.sqrt().clamp(0.9, 3.0),
            team: shot.team,
            age: 0.0,
        });
        if shot.jumps > 0 {
            self.jump(target, shot.jumps, damage, shot.cause);
        }
        // Unlike other explosions, those of commanders spare their allies.
        let burst = match shot.look {
            Look::HotIngot => Some((MELTDOWN_SPLASH, damage * MELTDOWN_SHARE)),
            Look::Scrap => Some((SCRAP_SPLASH, damage * SCRAP_SHARE)),
            Look::Judgement => Some((JUDGEMENT_SPLASH, shot.weapon.damage * JUDGEMENT_SHARE)),
            Look::Bell => Some((BELL_SPLASH, damage * BELL_SHARE)),
            _ => None,
        };
        if let Some((radius, damage)) = burst {
            let cause = Cause {
                is_burst: true,
                ..shot.cause
            };
            let mut hits = std::mem::take(&mut self.combat.damage);
            for near in self.combat.near_line(q, q, radius) {
                let edge = near.position.distance(q) - near.radius;
                let is_spared = shot.look == Look::Judgement
                    && self.bodies[near.unit as usize].kind.is_commander();
                if near.team != shot.team
                    && near.unit != target as u32
                    && edge < radius
                    && !is_spared
                {
                    hits.push((near.unit, damage, cause));
                }
            }
            self.combat.damage = hits;
            self.combat.effects.push(Effect {
                kind: EffectKind::Explosion,
                position: goal,
                size: radius * 0.6,
                team: shot.team,
                age: 0.0,
            });
        }
        false
    }

    /// A shot arrives, `power` times as strong as the weapon usually is.
    fn hit(
        &mut self,
        place: Vec3,
        direct: Option<u32>,
        weapon: &Weapon,
        power: f32,
        team: u8,
        cause: Cause,
    ) {
        let full = weapon.damage * power;
        let at = ground_plane(place);
        if cause.branch == CRUCIBLE {
            self.pour(at, team, cause);
        }
        let factor = |kind: Kind| {
            if kind.is_light() {
                weapon.against_light
            } else {
                1.0
            }
        };
        if let Some(unit) = direct {
            let kind = self.bodies[unit as usize].kind;
            self.combat.damage.push((unit, full * factor(kind), cause));
        }
        if weapon.splash > 0.0 {
            let mut hits = std::mem::take(&mut self.combat.damage);
            for target in self.combat.near_line(at, at, weapon.splash) {
                let edge = target.position.distance(at) - target.radius;
                // What happens on the ground does not reach aircraft, and the other way round.
                let is_apart =
                    target.bottom > place.y + weapon.splash || target.top < place.y - weapon.splash;
                if edge > weapon.splash || is_apart || Some(target.unit) == direct {
                    continue;
                }
                let k = target.unit as usize;
                let strength = 1.0 - 0.75 * (edge.max(0.0) / weapon.splash);
                let damage = full * strength * factor(self.bodies[k].kind);
                hits.push((target.unit, damage, cause));
                let push = full * strength * 0.03 / self.bodies[k].mass;
                self.knock[k] += (target.position - at).normalize_or_zero() * push.min(8.0);
            }
            self.combat.damage = hits;
        }
        self.combat.effects.push(Effect {
            kind: if weapon.splash > 0.0 {
                EffectKind::Explosion
            } else {
                EffectKind::Impact
            },
            position: place,
            size: weapon.splash.max(0.35),
            team,
            age: 0.0,
        });
    }

    /// What a commander takes from this much damage of a unit. The works do not count, and with
    /// every level it withstands units better. Otherwise it could go nowhere near the waves of
    /// a long match.
    fn withstood(&self, victim: usize, amount: f32, cause: Cause) -> f32 {
        let is_unit = cause.part == ARMY && !cause.is_bastion;
        match self.players.get(cause.player as usize) {
            Some(attacker) if is_unit && self.is_lanes => {
                let owner = &self.players[self.bodies[victim].owner as usize];
                amount / self.steel[attacker.team as usize] * owner.progress.against_units()
            }
            _ => amount,
        }
    }

    /// Remember what a commander hit, for the numbers that its player sees.
    fn note_hit(&mut self, unit: usize, amount: f32, cause: Cause) {
        let body = &self.bodies[unit];
        let is_attack = cause.part == ATTACK;
        // Abilities and bursts hit so many units that numbers for all of them would hide the
        // fight.
        let counts =
            is_attack && !cause.is_burst || body.kind.is_commander() || body.kind.is_giant();
        let player = self.players.get(cause.player as usize);
        if !counts || cause.part > ATTACK || player.is_none_or(|p| p.team == body.team) {
            return;
        }
        let p = self.position[unit];
        let top = self.level[unit] + body.kind.stats().height;
        self.hits.push((
            cause.player,
            Hit {
                unit: self.ids[unit],
                place: Spot3::new(Vec3::new(p.x, top, p.y)),
                amount,
                is_attack,
            },
        ));
    }

    /// Remember what hurt a commander and from where, for the marks that its player sees.
    fn note_wound(&mut self, unit: usize, amount: f32, cause: Cause) {
        let body = self.bodies[unit];
        if !body.kind.is_commander() || amount <= 0.0 {
            return;
        }
        let source = if cause.is_bastion {
            WoundSource::Bastion
        } else if cause.is_commander() {
            WoundSource::Commander
        } else if self.players.get(cause.player as usize).is_some() {
            WoundSource::Army
        } else {
            WoundSource::Other
        };
        let is_same =
            |(player, wound): &&mut (u8, Wound)| *player == body.owner && wound.source == source;
        if let Some((_, wound)) = self.wounds.iter_mut().find(is_same) {
            wound.amount += amount;
            return;
        }
        let p = self.position[unit];
        let from = match source {
            WoundSource::Commander => {
                let attacker = self.players[cause.player as usize].commander;
                attacker
                    .and_then(|id| self.find(id))
                    .map(|k| self.position[k])
            }
            WoundSource::Bastion | WoundSource::Army => {
                let id = Some(self.ids[unit]);
                let attackers = (0..self.units.len()).filter(|&k| {
                    let is_bastion = self.bodies[k].kind == Kind::Bastion;
                    self.units[k].gun.target == id && is_bastion == (source == WoundSource::Bastion)
                });
                let places = attackers.map(|k| self.position[k]);
                places.min_by(|a, b| a.distance(p).total_cmp(&b.distance(p)))
            }
            WoundSource::Other => None,
        };
        let wound = Wound::new(amount, source, from.map(|from| from - p));
        self.wounds.push((body.owner, wound));
    }

    pub(crate) fn wounds_of(&self, player: usize) -> Vec<Wound> {
        let mine = self.wounds.iter().filter(|(of, _)| *of as usize == player);
        mine.map(|&(_, wound)| wound).collect()
    }

    fn apply_damage(&mut self) {
        self.hits.clear();
        self.wounds.clear();
        let mut damage = std::mem::take(&mut self.combat.damage);
        let mut dead = Vec::new();
        for (unit, amount, cause) in damage.drain(..) {
            let unit = unit as usize;
            if self.bodies[unit].kind.is_commander() {
                self.call_bastions(unit, cause);
            }
            if self.is_untouchable(unit)
                || cause.is_ability() && withstands_abilities(self.bodies[unit].kind)
            {
                continue;
            }
            let was_alive = self.units[unit].health > 0.0;
            let kind = self.bodies[unit].kind;
            let is_crowd = self.is_lanes && kind.is_mobile() && !kind.is_commander();
            // Commanders have their own rule, see `withstood`.
            let amount = if is_crowd && kind != Kind::Drone && cause.part == ARMY {
                amount / self.steel[self.bodies[unit].team as usize]
            } else {
                amount
            };
            let amount = if is_crowd && cause.is_ability() {
                amount * self.against_waves(cause)
            } else if kind.is_commander() {
                self.withstood(unit, amount, cause)
            } else {
                amount
            };
            let victim = kind
                .is_commander()
                .then(|| self.bodies[unit].owner as usize);
            let amount = amount
                * self.team_factor(cause, victim)
                * self.units[unit].status.damage_taken(self.tick)
                * self.blessed_damage(unit, cause)
                * self.decay(unit)
                * self.friend_damage(unit);
            let owner = &mut self.players[self.bodies[unit].owner as usize];
            let amount = if owner.commander == Some(self.ids[unit]) {
                owner.hero.cloak = 0.0;
                owner.hero.recall = 0.0;
                owner.hero.since_hurt = 0.0;
                owner.hero.absorb(amount)
            } else {
                amount
            };
            if was_alive {
                self.note_hit(unit, amount, cause);
                self.note_wound(unit, amount, cause);
                self.blessed_hit(unit, amount, cause);
            }
            let left = self.units[unit].health.max(0.0);
            self.record_damage(cause, unit, amount.min(left));
            self.units[unit].health -= amount;
            self.units[unit].last_hit = self.tick;
            if was_alive && self.units[unit].health <= 0.0 {
                dead.push((unit, cause));
            }
        }
        self.combat.damage = damage;
        // From the back, because removing a unit moves the last one into its place.
        dead.sort_unstable_by(|a, b| b.0.cmp(&a.0));
        for (i, cause) in dead {
            self.record_death(cause, i);
            let (p, body) = (self.position[i], self.bodies[i]);
            self.combat.effects.push(Effect {
                kind: EffectKind::Death,
                position: Vec3::new(p.x, self.level[i] + body.radius * 0.6, p.y),
                size: body.radius * 1.6,
                team: body.team,
                age: 0.0,
            });
            let owner = &mut self.players[body.owner as usize];
            if owner.commander == Some(self.ids[i]) {
                owner.commander = None;
                let spilled = std::mem::take(&mut owner.hero.load);
                if spilled > 1.0 {
                    self.add_wreck(p + Vec2::splat(1.2), spilled, WRECK_SECONDS);
                }
                let owner = &mut self.players[body.owner as usize];
                let minutes = self.tick as f32 * DT / 60.0;
                let gifts = self.teams[body.team as usize].gifts;
                let seconds =
                    (6.0 + 1.5 * minutes).min(40.0) * gifts.factor(Gift::Undying, mission::RESPAWN);
                owner.respawn = Some(self.tick + (seconds * TICK_RATE as f32) as u32);
            }
            if body.kind == Kind::Core && self.winner.is_none() {
                self.winner = Some(1 - body.team);
            }
            self.open_host(i);
            self.taste_blood(cause, body.kind);
            let rises = self.blessed_death(i, cause);
            if !rises {
                let due = self.take_due(cause, p, body.kind);
                self.leave_wreck(p, body.kind, 1.0 - due);
            }
            self.award(body.kind, body.owner, p);
            if !rises
                && body.kind.wreck_metal() > 0.0
                && body.kind.is_mobile()
                && !body.kind.is_commander()
            {
                self.fallen.push(Fallen {
                    kind: body.kind,
                    owner: body.owner,
                    team: body.team,
                    position: p,
                    tick: self.tick,
                    patron: self.units[i].patron,
                });
            }
            self.remove(i);
        }
        self.settle_blessings();
    }

    fn respawn_commanders(&mut self) {
        for player in 0..self.players.len() {
            if self.players[player]
                .respawn
                .is_some_and(|due| due <= self.tick)
            {
                self.players[player].respawn = None;
                self.spawn_commander(player);
            }
        }
    }
}

fn target_height(ground: f32, kind: Kind) -> f32 {
    ground + kind.stats().height * 0.6
}

fn turn_gun(gun: &mut Gun, angle: f32, rate: f32) {
    let step = AIM_SPEED * rate * DT;
    gun.aim = wrap_angle(gun.aim + wrap_angle(angle - gun.aim).clamp(-step, step));
}
