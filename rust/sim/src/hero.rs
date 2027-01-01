//! What all commanders share, the commander "Kiln, the Walking Foundry", and building
//! structures. For the others see the files with their names.
//!
//! Kiln runs on heat: fighting heats it up, and at full heat it melts down, which makes
//! its attacks faster and explosive for a while.

use crate::barrow::{AVALANCHE_EMPTY, AVALANCHE_FULL, FULL_LOAD, Hook, STAMPEDE_SECONDS};
use crate::bot::Skill;
use crate::brood::{HIVE_SECONDS, NURSED_RECOVERY};
use crate::catalog::{Fact, Facts};
use crate::combat::{
    Effect, EffectKind, Look, MELTDOWN_FIRE, MELTDOWN_SHARE, MELTDOWN_SPLASH, Projectile,
    STOKED_FIRE, ground_plane,
};
use crate::kinds::{Kind, Structure};
use crate::mission::{self, Gift};
use crate::paragon::{ADVANCE_DAMAGE, MIRACLE_DELAY};
use crate::shrike::{CLOAK_SECONDS, LANCE_WINDUP, Leap, PATIENT_RECOVERY};
use crate::stats::Cause;
use crate::status::{STOKED_SPEED, Status};
use crate::tempest::STORM_SECONDS;
use crate::toll::{KNELL_DAMAGE, KNELL_DELAY, LAST_HOUR_SECONDS};
use crate::world::{DT, UnitId, World};
use glam::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Ability {
    /// Q: molten shot that goes through light units and bursts on heavy ones.
    SlagShot,
    /// W: shields Kiln and fires up the allies around it.
    Stoke,
    /// E: dash that throws enemies aside.
    PistonDash,
    /// R: the ground erupts after a short warning.
    Eruption,
    /// Barrow's Q: a claw on a chain that pulls the first enemy it meets.
    Hook,
    /// W: swallows the wrecks around it, which repairs it.
    Devour,
    /// E: runs faster for a while and tramples enemies.
    Stampede,
    /// R: hurls its whole load of scrap.
    Avalanche,
    /// Shrike's Q: goes through everything in a line, and hurts giants and commanders most.
    Lance,
    /// W: neither sight nor radar finds it until it strikes or gets hurt.
    Cloak,
    /// E: leaps, also over cliffs, and lands on whoever is there.
    Pounce,
    /// R: marks the greatest enemy in the circle, and executes it a moment later.
    Verdict,
    /// Paragon's Q: goes through everyone in a line, who then take more damage for a while.
    Decree,
    /// W: allies around it take much less damage for a moment.
    ShieldWall,
    /// E: charges ahead, and allies around it run faster.
    Advance,
    /// R: allied units that fell here come back.
    Miracle,
    /// Tempest's Q: a slow ball that strikes everyone it passes.
    BallLightning,
    /// W: hurts and slows everyone around it.
    StaticField,
    /// E: is somewhere else at once, and leaves a discharge behind.
    Flicker,
    /// R: lightning strikes again and again within an area.
    Storm,
    /// Toll's Q: a heavy shell with a long way to fall.
    Knell,
    /// W: rings its bell, which throws everyone back.
    Peal,
    /// E: starts or ends the siege mode, in which it reaches far but cannot move.
    Siege,
    /// R: shells rain on an area, very far away.
    LastHour,
    /// Brood's Q: sends all its drones.
    Swarm,
    /// W: several drones at once.
    Clutch,
    /// E: jumps, and calls its drones along.
    Skitter,
    /// R: a hive that makes one drone after the other.
    Hive,
}

/// How the player aims an ability.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
#[repr(u8)]
pub enum Aim {
    /// All the way in one direction.
    Line,
    /// In one direction, up to the cursor.
    Dash,
    /// Around the commander.
    Around,
    /// A circle at the cursor.
    Area,
    /// The same, and the commander jumps there.
    Leap,
}

impl Ability {
    /// The abilities of a commander, for the keys Q, W, E and R.
    pub fn of(commander: Kind) -> [Ability; 4] {
        match commander {
            Kind::Barrow => [
                Ability::Hook,
                Ability::Devour,
                Ability::Stampede,
                Ability::Avalanche,
            ],
            Kind::Shrike => [
                Ability::Lance,
                Ability::Cloak,
                Ability::Pounce,
                Ability::Verdict,
            ],
            Kind::Paragon => [
                Ability::Decree,
                Ability::ShieldWall,
                Ability::Advance,
                Ability::Miracle,
            ],
            Kind::Tempest => [
                Ability::BallLightning,
                Ability::StaticField,
                Ability::Flicker,
                Ability::Storm,
            ],
            Kind::Toll => [
                Ability::Knell,
                Ability::Peal,
                Ability::Siege,
                Ability::LastHour,
            ],
            Kind::Brood => [
                Ability::Swarm,
                Ability::Clutch,
                Ability::Skitter,
                Ability::Hive,
            ],
            _ => [
                Ability::SlagShot,
                Ability::Stoke,
                Ability::PistonDash,
                Ability::Eruption,
            ],
        }
    }

    /// Which of the four keys it is on.
    pub(crate) fn slot(self) -> usize {
        self as usize % 4
    }

    pub fn aim(self) -> Aim {
        match self {
            Ability::SlagShot | Ability::Hook | Ability::Lance | Ability::Decree => Aim::Line,
            Ability::PistonDash | Ability::Advance => Aim::Dash,
            Ability::Stoke
            | Ability::Devour
            | Ability::Stampede
            | Ability::Cloak
            | Ability::ShieldWall
            | Ability::StaticField
            | Ability::Peal
            | Ability::Siege
            | Ability::Clutch => Aim::Around,
            Ability::Eruption
            | Ability::Avalanche
            | Ability::Verdict
            | Ability::Miracle
            | Ability::BallLightning
            | Ability::Storm
            | Ability::Knell
            | Ability::LastHour
            | Ability::Swarm
            | Ability::Hive => Aim::Area,
            Ability::Pounce | Ability::Flicker | Ability::Skitter => Aim::Leap,
        }
    }

    /// Cooldown in seconds, range, and radius.
    fn numbers(self) -> (f32, f32, f32) {
        match self {
            Ability::SlagShot => (4.0, 30.0, 1.5),
            Ability::Stoke => (12.0, 0.0, 15.0),
            Ability::PistonDash => (7.0, 14.0, 2.6),
            Ability::Eruption => (45.0, 38.0, 8.0),
            Ability::Hook => (9.0, 24.0, 1.2),
            Ability::Devour => (14.0, 0.0, 12.0),
            Ability::Stampede => (11.0, 0.0, 4.6),
            Ability::Avalanche => (45.0, 34.0, 9.0),
            Ability::Lance => (5.0, 32.0, 1.8),
            Ability::Cloak => (14.0, 0.0, 3.0),
            Ability::Pounce => (11.0, 20.0, 6.0),
            Ability::Verdict => (42.0, 32.0, 4.0),
            Ability::Decree => (7.0, 32.0, 1.6),
            Ability::ShieldWall => (15.0, 0.0, 15.0),
            Ability::Advance => (10.0, 13.0, 3.0),
            Ability::Miracle => (75.0, 26.0, 12.0),
            Ability::BallLightning => (7.0, 30.0, 6.5),
            Ability::StaticField => (13.0, 0.0, 11.0),
            Ability::Flicker => (9.0, 16.0, 5.0),
            Ability::Storm => (48.0, 34.0, 12.0),
            Ability::Knell => (6.0, 44.0, 6.0),
            Ability::Peal => (12.0, 0.0, 13.0),
            Ability::Siege => (2.5, 0.0, 6.0),
            Ability::LastHour => (55.0, 75.0, 13.0),
            Ability::Swarm => (6.0, 40.0, 6.0),
            Ability::Clutch => (14.0, 0.0, 14.0),
            Ability::Skitter => (10.0, 15.0, 3.5),
            Ability::Hive => (50.0, 28.0, 5.0),
        }
    }

    /// Seconds between uses.
    pub fn cooldown(self) -> f32 {
        self.numbers().0
    }

    /// How far it reaches from the commander.
    pub fn range(self) -> f32 {
        self.numbers().1
    }

    /// Half the width of a line, or the radius of an area.
    pub fn radius(self) -> f32 {
        self.numbers().2
    }
}

pub const FULL_HEAT: f32 = 100.0;
const MELTDOWN_SECONDS: f32 = 6.0;
const HEAT_DECAY_DELAY: f32 = 4.0;
const HEAT_DECAY: f32 = 6.0;
const ATTACK_HEAT: f32 = 6.0;

const SLAG_SPEED: f32 = 44.0;
const SLAG_DAMAGE: f32 = 300.0;
const SLAG_BURST: f32 = 4.5;
const STOKE_SECONDS: f32 = 5.0;
const STOKE_SHIELD: f32 = 3000.0;
const DASH_SPEED: f32 = 46.0;
const DASH_DAMAGE: f32 = 320.0;
pub(crate) const ERUPTION_DELAY: f32 = 0.9;
const ERUPTION_DAMAGE: f32 = 1580.0;
/// Instead of `AGAINST_WAVES`: it must not wipe out a whole wave alone.
pub(crate) const ERUPTION_AGAINST_WAVES: f32 = 0.5;
const LAVA_DAMAGE: f32 = 140.0;
/// Of the burning ground that a slag shot and an eruption leave.
const SLAG_LAVA_SECONDS: f32 = 2.5;
const ERUPTION_LAVA_SECONDS: f32 = 4.0;

/// Of Kiln.
pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::share("Heat from every attack", ATTACK_HEAT / FULL_HEAT),
        Fact::new("Meltdown lasts", MELTDOWN_SECONDS, "s"),
        Fact::share("Meltdown: faster attacks", MELTDOWN_FIRE - 1.0),
        Fact::new("Meltdown: burst radius", MELTDOWN_SPLASH, "m"),
        Fact::share("Meltdown: burst damage", MELTDOWN_SHARE),
        Fact::new("Cools down after", HEAT_DECAY_DELAY, "s"),
    ],
    &[
        Fact::new("Damage", SLAG_DAMAGE, "").grows(),
        Fact::new("Burst radius", SLAG_BURST, "m"),
        Fact::new("Burning ground, damage per second", LAVA_DAMAGE, "").grows(),
        Fact::new("Burning ground lasts", SLAG_LAVA_SECONDS, "s"),
    ],
    &[
        Fact::new("Shield", STOKE_SHIELD, "").grows(),
        Fact::new("Lasts", STOKE_SECONDS, "s"),
        Fact::share("Allies move faster", STOKED_SPEED - 1.0),
        Fact::share("Allies fire faster", STOKED_FIRE - 1.0),
    ],
    &[Fact::new("Damage", DASH_DAMAGE, "").grows()],
    &[
        Fact::new("Damage", ERUPTION_DAMAGE, "").grows(),
        Fact::share("Against the units of a wave", ERUPTION_AGAINST_WAVES),
        Fact::new("Erupts after", ERUPTION_DELAY, "s"),
        Fact::new("Lava, damage per second", LAVA_DAMAGE, "").grows(),
        Fact::new("Lava lasts", ERUPTION_LAVA_SECONDS, "s"),
    ],
];

pub const BUILD_RANGE: f32 = 18.0;
/// Factories have to be this close to the Core.
pub const BASE_RADIUS: f32 = 48.0;
pub const REPAIR_RADIUS: f32 = 14.0;
const REPAIR_PER_SECOND: f32 = 70.0;

pub(crate) const REPAIR_FACTS: [Fact; 2] = [
    Fact::new("Repair radius", REPAIR_RADIUS, "m"),
    Fact::new("Health per second for each ally", REPAIR_PER_SECOND, ""),
];

pub(crate) struct Dash {
    pub direction: Vec2,
    pub way_left: f32,
    hit: Vec<UnitId>,
    radius: f32,
    damage: f32,
}

/// State of a player's commander beyond that of an ordinary unit.
pub(crate) struct Hero {
    pub kind: Kind,
    pub cooldowns: [f32; 4],
    pub heat: f32,
    /// Seconds left of the meltdown.
    pub meltdown: f32,
    since_heated: f32,
    pub shield: f32,
    shield_left: f32,
    pub dash: Option<Dash>,
    /// Seconds since the last ability or attack, for animation.
    pub since_cast: f32,
    pub since_attack: f32,
    /// Slot of the ability that it used last.
    pub last_cast: u8,
    /// Barrow's scrap, up to `FULL_LOAD`.
    pub load: f32,
    pub hook: Option<Hook>,
    /// Seconds left of the stampede.
    pub stampede: f32,
    /// Shrike: from 0 to 1, how long it held back.
    pub patience: f32,
    /// Seconds left of the cloak.
    pub cloak: f32,
    pub leap: Option<Leap>,
    /// Paragon: from 0 to 1, how many allies follow it, and what it draws from them.
    pub followers: f32,
    pub devotion: f32,
    /// Tempest: from 0 to 1, charged by moving.
    pub current: f32,
    /// Toll: whether it is in siege mode, and from 0 to 1, how far that is.
    pub is_sieging: bool,
    pub siege: f32,
    /// How much the rank of the ability adds to it.
    pub siege_strength: f32,
    /// From 0 to 1: how far the windup of its next attack is, for animation.
    pub windup: f32,
    /// Brood: from 0 to 1, how many drones it has, and how far the next one is.
    pub swarm: f32,
    pub assembly: f32,
    /// Seconds until its drones come back.
    pub swarming: f32,
    /// Building that the commander is on its way to.
    pub plan: Option<(Kind, Vec2)>,
    /// Whether it attacks on its own while it stands around without an order. Otherwise it
    /// only does so after an order to attack.
    pub auto_attack: bool,
    /// Its last order was to attack.
    pub is_engaged: bool,
    /// Of bots: how well it plays, how long it has seen something dangerous coming, and how
    /// long it takes to do something about it this time.
    pub skill: Skill,
    pub alert: f32,
    pub notice: f32,
    /// Of bots: the fight decides where it goes, not the lane.
    pub is_in_fight: bool,
    /// Seconds until it is home, or 0 when it is not on its way.
    pub recall: f32,
    /// Shrike stands and aims its lance: where to, and seconds until it flies.
    pub lance_aim: Option<(Vec2, f32)>,
}

impl Hero {
    pub fn new(kind: Kind) -> Self {
        Self {
            kind,
            cooldowns: [0.0; 4],
            heat: 0.0,
            meltdown: 0.0,
            since_heated: 0.0,
            shield: 0.0,
            shield_left: 0.0,
            dash: None,
            since_cast: 10.0,
            since_attack: 10.0,
            last_cast: 0,
            load: 0.0,
            hook: None,
            stampede: 0.0,
            patience: 0.0,
            cloak: 0.0,
            leap: None,
            followers: 0.0,
            devotion: 0.0,
            current: 0.0,
            is_sieging: false,
            siege: 0.0,
            siege_strength: 1.0,
            windup: 0.0,
            swarm: 0.0,
            assembly: 0.0,
            swarming: 0.0,
            plan: None,
            auto_attack: true,
            is_engaged: false,
            skill: Skill::default(),
            alert: 0.0,
            notice: 0.0,
            is_in_fight: false,
            recall: 0.0,
            lance_aim: None,
        }
    }

    pub fn add_heat(&mut self, amount: f32) {
        if self.meltdown > 0.0 {
            return;
        }
        self.since_heated = 0.0;
        self.heat = (self.heat + amount).min(FULL_HEAT);
        if self.heat >= FULL_HEAT {
            self.meltdown = MELTDOWN_SECONDS;
        }
    }

    /// An attack leaves the barrel.
    pub fn attacked(&mut self) {
        self.since_attack = 0.0;
        self.patience = 0.0;
        self.cloak = 0.0;
        if self.kind == Kind::Kiln {
            self.add_heat(ATTACK_HEAT);
        }
    }

    fn update(&mut self) {
        for cooldown in &mut self.cooldowns {
            *cooldown = (*cooldown - DT).max(0.0);
        }
        self.since_cast += DT;
        self.since_attack += DT;
        self.since_heated += DT;
        self.stampede = (self.stampede - DT).max(0.0);
        self.update_patience();
        self.shield_left -= DT;
        if self.shield_left <= 0.0 {
            self.shield = 0.0;
        }
        if self.meltdown > 0.0 {
            self.meltdown = (self.meltdown - DT).max(0.0);
            self.heat = FULL_HEAT * self.meltdown / MELTDOWN_SECONDS;
        } else if self.since_heated > HEAT_DECAY_DELAY {
            self.heat = (self.heat - HEAT_DECAY * DT).max(0.0);
        }
    }

    /// A new shield never takes away a stronger one.
    pub fn raise_shield(&mut self, strength: f32, seconds: f32) {
        self.shield = self.shield.max(strength);
        self.shield_left = seconds;
    }

    /// Health per second, on top of what every commander recovers. Only one of these is
    /// ever more than nothing.
    pub fn recovery(&self) -> f32 {
        PATIENT_RECOVERY * self.patience + NURSED_RECOVERY * self.swarm
    }

    /// What is left of the damage after armor and shield.
    pub fn absorb(&mut self, damage: f32) -> f32 {
        let damage = damage * self.armor() * self.siege_armor();
        let absorbed = damage.min(self.shield);
        self.shield -= absorbed;
        damage - absorbed
    }
}

/// The projectile of `SlagShot`.
pub(crate) struct Slag {
    pub shot: Projectile,
    owner: u8,
    way_left: f32,
    hit: Vec<UnitId>,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum ZoneKind {
    /// About to erupt.
    Warning,
    /// Burning ground.
    Lava,
    /// Scrap is about to come down.
    Falling,
    /// Follows the victim of a `Verdict`.
    Mark,
    /// The fallen are about to rise.
    Miracle,
    /// Lightning strikes in here.
    Storm,
    /// Shells are raining on this place.
    LastHour,
    /// Makes drones.
    Hive,
    /// A ball of lightning hovers over it.
    Ball,
}

#[derive(Clone, Copy)]
pub struct Zone {
    pub kind: ZoneKind,
    pub position: Vec2,
    pub radius: f32,
    pub team: u8,
    pub owner: u8,
    /// Ability that made it.
    pub slot: u8,
    pub victim: Option<UnitId>,
    /// Seconds.
    pub age: f32,
    pub duration: f32,
    /// At the end, or per second for lava.
    pub damage: f32,
}

impl Zone {
    pub(crate) fn cause(&self) -> Cause {
        Cause::ability(self.owner, self.slot)
    }
}

impl World {
    pub fn zones(&self) -> &[Zone] {
        &self.zones
    }

    /// Seconds until each ability is ready.
    pub fn cooldowns(&self, player: usize) -> [f32; 4] {
        self.players[player].hero.cooldowns
    }

    pub fn heat(&self, player: usize) -> f32 {
        self.players[player].hero.heat
    }

    /// What the commander's passive has built up, from 0 to 1: heat, scrap,
    /// patience, devotion, current, siege mode or drones.
    pub fn charge(&self, player: usize) -> f32 {
        let hero = &self.players[player].hero;
        match hero.kind {
            Kind::Barrow => hero.load / FULL_LOAD,
            Kind::Shrike => hero.patience,
            Kind::Paragon => hero.devotion,
            Kind::Tempest => hero.current,
            Kind::Toll => hero.siege,
            Kind::Brood => hero.swarm,
            _ => hero.heat / FULL_HEAT,
        }
    }

    pub fn is_melting_down(&self, player: usize) -> bool {
        self.players[player].hero.meltdown > 0.0
    }

    pub fn shield(&self, player: usize) -> f32 {
        self.players[player].hero.shield
    }

    /// Seconds since the commander's last ability and last attack.
    pub fn since_actions(&self, player: usize) -> (f32, f32) {
        let hero = &self.players[player].hero;
        (hero.since_cast, hero.since_attack)
    }

    /// From 0 to 1: how far the windup of its next attack is.
    pub fn windup(&self, player: usize) -> f32 {
        self.players[player].hero.windup
    }

    /// Slot of the ability that this commander used last.
    pub fn last_cast(&self, player: usize) -> u8 {
        self.players[player].hero.last_cast
    }

    pub fn is_dashing(&self, player: usize) -> bool {
        let hero = &self.players[player].hero;
        hero.dash.is_some() || hero.leap.is_some()
    }

    pub fn metal(&self, player: usize) -> f32 {
        self.players[player].metal
    }

    /// Use a commander ability. Does nothing while it is not ready.
    pub fn cast(&mut self, id: UnitId, ability: Ability, target: Vec2) {
        let Some(i) = self.find(id) else { return };
        let (team, owner) = (self.bodies[i].team, self.bodies[i].owner);
        let hero = &mut self.players[owner as usize].hero;
        let slot = ability.slot();
        let is_own = hero.kind == self.bodies[i].kind && Ability::of(hero.kind).contains(&ability);
        let is_learned = self.players[owner as usize].progress.ranks[slot] > 0;
        let hero = &self.players[owner as usize].hero;
        if !is_own || !is_learned || hero.cooldowns[slot] > 0.0 || hero.lance_aim.is_some() {
            return;
        }
        let victim = self.find_victim(i, target);
        if ability == Ability::Verdict && victim.is_none() {
            return;
        }
        let power = self.ability_power(owner as usize, slot);
        let player = &mut self.players[owner as usize];
        let hero = &mut player.hero;
        hero.cloak = 0.0;
        hero.recall = 0.0;
        hero.cooldowns[slot] = ability.cooldown() * player.progress.cooldown(slot);
        hero.since_cast = 0.0;
        hero.last_cast = slot as u8;
        player.tally.casts[slot] += 1;
        let p = self.position[i];
        let offset = target - p;
        let direction = offset.normalize_or(Vec2::from_angle(self.heading[i]));
        if ability.aim() != Aim::Around {
            // Turn at once; the shot leaves in the same moment.
            self.heading[i] = direction.to_angle();
            self.units[i].gun.aim = self.heading[i];
            self.units[i].facing = self.heading[i];
        }
        match ability {
            Ability::SlagShot => {
                let start = p + direction * self.bodies[i].radius;
                let position = Vec3::new(start.x, self.level[i] + 1.5, start.y);
                self.slags.push(Slag {
                    shot: Projectile::plain(
                        position,
                        Vec3::new(direction.x, 0.0, direction.y) * SLAG_SPEED,
                        Look::Slag,
                        team,
                    ),
                    owner,
                    way_left: ability.range(),
                    hit: Vec::new(),
                });
            }
            Ability::Stoke => {
                hero.raise_shield(STOKE_SHIELD * power, STOKE_SECONDS);
                hero.add_heat(12.0);
                let until = self.tick + (STOKE_SECONDS / DT) as u32;
                for k in 0..self.units.len() {
                    if self.bodies[k].team == team
                        && self.position[k].distance(p) < ability.radius()
                    {
                        self.units[k].status.give(Status::Stoked, until);
                    }
                }
                self.effect(EffectKind::Forge, p, 0.2, ability.radius(), team);
            }
            Ability::PistonDash => {
                hero.add_heat(10.0);
                hero.plan = None;
                hero.dash = Some(Dash {
                    direction,
                    way_left: ability.range().min(offset.length().max(5.0)),
                    hit: Vec::new(),
                    radius: ability.radius(),
                    damage: DASH_DAMAGE * power,
                });
                self.units[i].orders.clear();
            }
            Ability::Decree => self.decree(owner as usize, i, direction),
            Ability::ShieldWall => self.raise_wall(i),
            Ability::Advance => {
                hero.plan = None;
                hero.dash = Some(Dash {
                    direction,
                    way_left: ability.range().min(offset.length().max(5.0)),
                    hit: Vec::new(),
                    radius: ability.radius(),
                    damage: ADVANCE_DAMAGE * power,
                });
                self.units[i].orders.clear();
                self.hasten(i);
            }
            Ability::Siege => self.toggle_siege(i),
            Ability::BallLightning => {
                self.throw_orb(i, p + offset.clamp_length_max(ability.range()));
            }
            Ability::StaticField => self.static_field(i),
            Ability::Flicker => {
                let to = p + offset.clamp_length_max(ability.range());
                self.flicker(owner as usize, i, to);
            }
            Ability::Peal => self.peal(i),
            Ability::Swarm => {
                let to = p + offset.clamp_length_max(ability.range());
                self.send_swarm(owner as usize, to);
            }
            Ability::Clutch => self.clutch(owner as usize, i),
            Ability::Skitter => {
                let to = p + offset.clamp_length_max(ability.range());
                self.leap(owner as usize, i, to);
                self.swarm(owner as usize, to, 1.0);
            }
            Ability::Miracle
            | Ability::Storm
            | Ability::Knell
            | Ability::LastHour
            | Ability::Hive => {
                let (kind, duration, damage) = match ability {
                    Ability::Miracle => (ZoneKind::Miracle, MIRACLE_DELAY, 0.0),
                    Ability::Storm => (ZoneKind::Storm, STORM_SECONDS, 0.0),
                    Ability::LastHour => (ZoneKind::LastHour, LAST_HOUR_SECONDS, 0.0),
                    Ability::Hive => (ZoneKind::Hive, HIVE_SECONDS, 0.0),
                    _ => {
                        let damage = KNELL_DAMAGE * hero.siege_power() * power;
                        (ZoneKind::Falling, KNELL_DELAY, damage)
                    }
                };
                self.zones.push(Zone {
                    kind,
                    position: p + offset.clamp_length_max(ability.range()),
                    radius: ability.radius(),
                    team,
                    owner,
                    slot: slot as u8,
                    victim: None,
                    age: 0.0,
                    duration,
                    damage,
                });
            }
            Ability::Eruption => {
                hero.add_heat(20.0);
                self.zones.push(Zone {
                    kind: ZoneKind::Warning,
                    position: p + offset.clamp_length_max(ability.range()),
                    radius: ability.radius(),
                    team,
                    owner,
                    slot: slot as u8,
                    victim: None,
                    age: 0.0,
                    duration: ERUPTION_DELAY,
                    damage: ERUPTION_DAMAGE * power,
                });
            }
            Ability::Hook => hero.hook = Some(Hook::throw(p, self.level[i], direction, team)),
            Ability::Devour => self.devour(owner as usize, i),
            Ability::Stampede => hero.stampede = STAMPEDE_SECONDS * power,
            Ability::Lance => {
                hero.plan = None;
                hero.lance_aim = Some((direction, LANCE_WINDUP));
            }
            Ability::Cloak => {
                hero.cloak = CLOAK_SECONDS * power;
                self.call_hunt(i, power);
            }
            Ability::Pounce => {
                let to = p + offset.clamp_length_max(ability.range());
                self.leap(owner as usize, i, to);
            }
            Ability::Verdict => {
                if let Some(victim) = victim {
                    self.mark(owner as usize, victim);
                }
            }
            Ability::Avalanche => {
                let load = std::mem::take(&mut hero.load) / FULL_LOAD;
                self.zones.push(Zone {
                    kind: ZoneKind::Falling,
                    position: p + offset.clamp_length_max(ability.range()),
                    radius: ability.radius(),
                    team,
                    owner,
                    slot: slot as u8,
                    victim: None,
                    age: 0.0,
                    duration: ERUPTION_DELAY,
                    damage: power * (AVALANCHE_EMPTY + (AVALANCHE_FULL - AVALANCHE_EMPTY) * load),
                });
            }
        }
    }

    pub(crate) fn effect(&mut self, kind: EffectKind, at: Vec2, above: f32, size: f32, team: u8) {
        let height = self.map.ground().height(at) + above;
        self.combat.effects.push(Effect {
            kind,
            position: Vec3::new(at.x, height, at.y),
            size,
            team,
            age: 0.0,
        });
    }

    pub(crate) fn update_heroes(&mut self) {
        for player in 0..self.players.len() {
            self.players[player].hero.update();
            let commander = self.players[player].commander;
            let Some(i) = commander.and_then(|id| self.find(id)) else {
                self.players[player].hero.dash = None;
                self.players[player].hero.plan = None;
                self.players[player].hero.hook = None;
                self.players[player].hero.stampede = 0.0;
                self.players[player].hero.leap = None;
                self.players[player].hero.cloak = 0.0;
                self.players[player].hero.patience = 0.0;
                self.players[player].hero.recall = 0.0;
                self.players[player].hero.lance_aim = None;
                continue;
            };
            self.update_recall(player, i);
            self.aim_lance(player, i);
            if let Some((kind, at)) = self.players[player].hero.plan
                && self.position[i].distance(at) <= BUILD_RANGE
            {
                self.players[player].hero.plan = None;
                self.units[i].orders.clear();
                let (p, heading) = (self.position[i], self.heading[i]);
                self.units[i].settle(p, heading);
                self.place_structure(player, kind, at);
            }
        }
    }

    /// Move a dashing commander. True if it is dashing.
    pub(crate) fn dash(&mut self, i: usize) -> bool {
        let body = self.bodies[i];
        if !body.kind.is_commander() {
            return false;
        }
        if self.fly_leap(body.owner as usize, i) {
            return true;
        }
        let hero = &mut self.players[body.owner as usize].hero;
        let Some(dash) = &mut hero.dash else {
            return false;
        };
        let step = (DASH_SPEED * DT).min(dash.way_left);
        let direction = dash.direction;
        let from = self.position[i];
        let to = from + direction * step;
        dash.way_left -= step;
        let blocked = !self.map.clear_line(from, to, body.radius);
        if !blocked {
            self.position[i] = to;
        }
        let finished = blocked || dash.way_left <= 0.0;
        self.velocity[i] = direction * DASH_SPEED;
        self.heading[i] = direction.to_angle();

        let (dash_radius, dash_damage) = (dash.radius, dash.damage);
        // The trail of the dash, and the effect at its end.
        let (trail, stop) = match hero.kind {
            Kind::Paragon => (EffectKind::Stride, EffectKind::Stride),
            _ => (EffectKind::Piston, EffectKind::Slag),
        };
        let mut hit = std::mem::take(&mut dash.hit);
        for k in 0..self.units.len() {
            let offset = self.position[k] - self.position[i];
            let reach = dash_radius + self.bodies[k].radius;
            if self.bodies[k].team == body.team
                || offset.length_squared() > reach * reach
                || hit.contains(&self.ids[k])
            {
                continue;
            }
            hit.push(self.ids[k]);
            self.combat
                .damage
                .push((k as u32, dash_damage, Cause::ability(body.owner, 2)));
            // Throw them out of the way, to the side they are on.
            let side = direction.perp() * direction.perp_dot(offset).signum();
            let throw = 26.0 / self.bodies[k].mass.sqrt();
            self.knock[k] += (side + direction * 0.4).normalize() * throw.min(24.0);
        }
        if finished {
            self.effect(stop, self.position[i], 0.3, dash_radius * 1.2, body.team);
        } else {
            self.effect(trail, self.position[i], 0.3, 1.5, body.team);
        }
        if finished {
            self.players[body.owner as usize].hero.dash = None;
            let (p, heading) = (self.position[i], self.heading[i]);
            self.velocity[i] = Vec2::ZERO;
            self.units[i].settle(p, heading);
        } else if let Some(dash) = &mut self.players[body.owner as usize].hero.dash {
            dash.hit = hit;
        }
        true
    }

    pub(crate) fn fly_slags(&mut self) {
        let mut slags = std::mem::take(&mut self.slags);
        slags.retain_mut(|slag| {
            let team = slag.shot.team;
            let power = self.ability_power(slag.owner as usize, 0);
            slag.shot.previous = slag.shot.position;
            slag.shot.position += slag.shot.velocity * DT;
            slag.way_left -= SLAG_SPEED * DT;
            let (a, b) = (
                ground_plane(slag.shot.previous),
                ground_plane(slag.shot.position),
            );
            let mut heavy = None;
            let mut burnt = Vec::new();
            for target in self.combat.near_line(a, b, Ability::SlagShot.radius()) {
                let way = b - a;
                let along = (target.position - a).dot(way) / way.length_squared().max(1e-6);
                let closest = a + way * along.clamp(0.0, 1.0);
                let reach = target.radius + Ability::SlagShot.radius();
                let k = target.unit as usize;
                if target.team == team
                    || target.position.distance_squared(closest) > reach * reach
                    || slag.hit.contains(&self.ids[k])
                {
                    continue;
                }
                if self.bodies[k].kind.is_light() {
                    burnt.push(target.unit);
                    slag.hit.push(self.ids[k]);
                } else {
                    heavy = Some(closest);
                }
            }
            self.players[slag.owner as usize]
                .hero
                .add_heat(burnt.len() as f32 * 3.0);
            for unit in burnt {
                self.combat
                    .damage
                    .push((unit, SLAG_DAMAGE * power, Cause::ability(slag.owner, 0)));
            }
            self.effect(EffectKind::Piston, b, 1.0, 0.9, team);
            let solid = self.is_solid(slag.shot.position);
            if heavy.is_none() && !solid && slag.way_left > 0.0 {
                return true;
            }
            let at = heavy.unwrap_or(if solid { a } else { b });
            let hits = self.blast(
                at,
                SLAG_BURST,
                SLAG_DAMAGE * power,
                Cause::ability(slag.owner, 0),
                6.0,
            );
            self.players[slag.owner as usize]
                .hero
                .add_heat((hits as f32 * 4.0).min(20.0));
            self.effect(EffectKind::Slag, at, 0.3, SLAG_BURST, team);
            self.zones.push(Zone {
                kind: ZoneKind::Lava,
                position: at,
                radius: 3.2,
                team,
                owner: slag.owner,
                slot: 0,
                victim: None,
                age: 0.0,
                duration: SLAG_LAVA_SECONDS,
                damage: LAVA_DAMAGE * power,
            });
            false
        });
        self.slags = slags;
    }

    /// Damage all enemies of a player in a circle. Returns how many.
    pub(crate) fn blast(
        &mut self,
        at: Vec2,
        radius: f32,
        damage: f32,
        cause: Cause,
        throw: f32,
    ) -> usize {
        let team = self.players[cause.player as usize].team;
        let mut hits = 0;
        for k in 0..self.units.len() {
            let offset = self.position[k] - at;
            if self.bodies[k].team == team || offset.length() - self.bodies[k].radius > radius {
                continue;
            }
            hits += 1;
            self.combat.damage.push((k as u32, damage, cause));
            if throw > 0.0 {
                let push = throw * 3.0 / self.bodies[k].mass.sqrt();
                self.knock[k] += offset.normalize_or_zero() * push.min(24.0);
            }
        }
        hits
    }

    pub(crate) fn update_zones(&mut self) {
        let mut zones = std::mem::take(&mut self.zones);
        let mut new = Vec::new();
        zones.retain_mut(|zone| {
            zone.age += DT;
            if zone.kind == ZoneKind::Mark {
                return self.follow_victim(zone);
            }
            if zone.kind == ZoneKind::Miracle {
                if zone.age >= zone.duration {
                    self.raise_fallen(zone);
                }
                return zone.age < zone.duration;
            }
            match zone.kind {
                ZoneKind::Storm => self.storm(zone),
                ZoneKind::LastHour => new.extend(self.last_hour(zone)),
                ZoneKind::Hive => self.run_hive(zone),
                ZoneKind::Ball => self.shock(zone),
                _ => {}
            }
            if matches!(
                zone.kind,
                ZoneKind::Storm | ZoneKind::LastHour | ZoneKind::Hive | ZoneKind::Ball
            ) {
                return zone.age < zone.duration;
            }
            if zone.kind == ZoneKind::Lava {
                self.blast(
                    zone.position,
                    zone.radius,
                    zone.damage * DT,
                    zone.cause(),
                    0.0,
                );
            } else if zone.age >= zone.duration && zone.kind == ZoneKind::Falling {
                self.blast(zone.position, zone.radius, zone.damage, zone.cause(), 9.0);
                let (at, team) = (zone.position, zone.team);
                let kind = match self.players[zone.owner as usize].hero.kind {
                    Kind::Toll => EffectKind::Knell,
                    Kind::Brood => EffectKind::Dive,
                    _ => EffectKind::Avalanche,
                };
                self.effect(kind, at, 0.2, zone.radius, team);
            } else if zone.age >= zone.duration {
                let hits = self.blast(zone.position, zone.radius, zone.damage, zone.cause(), 7.0);
                self.players[zone.owner as usize]
                    .hero
                    .add_heat((hits as f32 * 2.0).min(40.0));
                self.effect(
                    EffectKind::Eruption,
                    zone.position,
                    0.2,
                    zone.radius,
                    zone.team,
                );
                new.push(Zone {
                    kind: ZoneKind::Lava,
                    age: 0.0,
                    duration: ERUPTION_LAVA_SECONDS,
                    radius: zone.radius * 0.85,
                    damage: LAVA_DAMAGE * self.ability_power(zone.owner as usize, 3),
                    ..*zone
                });
            }
            zone.age < zone.duration
        });
        zones.append(&mut new);
        self.zones = zones;
    }

    /// Build something. Factories go up near the Core on their own; for everything else
    /// the commander walks there first if it is too far away.
    pub fn build(&mut self, player: usize, kind: Kind, at: Vec2) {
        if !self.can_build(player, kind, at) {
            return;
        }
        if kind == Kind::Factory {
            self.place_structure(player, kind, at);
        } else if let Some(id) = self.players[player].commander {
            if self.position(id).distance(at) > BUILD_RANGE {
                self.order_move(&[id], at, false);
            }
            self.players[player].hero.plan = Some((kind, at));
            self.players[player].hero.recall = 0.0;
        }
    }

    /// Enough metal, and free ground. The commander may still have to walk there. In Lanes
    /// matches, nothing gets built.
    pub fn can_build(&self, player: usize, kind: Kind, at: Vec2) -> bool {
        let team = self.players[player].team as usize;
        let is_allowed = !self.is_lanes
            && !kind.is_works()
            && self.rules.allow(kind)
            && (kind != Kind::Factory
                || self.has_factories && at.distance(self.map.core(team)) < BASE_RADIUS);
        is_allowed
            && kind
                .structure()
                .is_some_and(|cost| self.players[player].metal >= cost.metal)
            && self.has_room(kind, at)
    }

    pub(crate) fn has_room(&self, kind: Kind, at: Vec2) -> bool {
        let is_reserved =
            |&(p, radius): &(Vec2, f32)| p.distance(at) < radius + kind.stats().radius + 1.0;
        let buildings = self.bodies.iter().zip(&self.position);
        !self.reserved.iter().any(is_reserved)
            && fits_structure(self.map.clearance_at(at).0, kind)
            && buildings
                .filter(|(body, _)| !body.kind.is_mobile())
                .all(|(body, p)| p.distance(at) > building_distance(body.kind, kind))
    }

    fn place_structure(&mut self, player: usize, kind: Kind, at: Vec2) {
        if !self.can_build(player, kind, at) {
            return;
        }
        let Some(Structure { metal, seconds }) = kind.structure() else {
            return;
        };
        self.players[player].metal -= metal;
        if let Some(id) = self.spawn(kind, player as u8, at)
            && let Some(i) = self.find(id)
        {
            self.units[i].build_left = seconds;
            self.units[i].health = kind.stats().health * 0.1;
        }
    }

    /// Structures build themselves up, and repair pads do their work.
    pub(crate) fn run_structures(&mut self) {
        for i in 0..self.units.len() {
            let kind = self.bodies[i].kind;
            let Some(structure) = kind.structure() else {
                continue;
            };
            let full = self.full_health(i);
            let gifts = self.teams[self.bodies[i].team as usize].gifts;
            let step = DT * gifts.factor(Gift::Haste, mission::SPEED);
            let unit = &mut self.units[i];
            if unit.build_left > 0.0 {
                unit.build_left -= step;
                unit.health = (unit.health + full * 0.9 * step / structure.seconds).min(full);
                continue;
            }
            if kind != Kind::RepairPad {
                continue;
            }
            let (p, team) = (self.position[i], self.bodies[i].team);
            let repaired = REPAIR_PER_SECOND * self.tier_bonus(i, crate::works::TIER_REPAIR) * DT;
            for k in 0..self.units.len() {
                let body = self.bodies[k];
                if body.team == team
                    && self.units[k].build_left <= 0.0
                    && self.position[k].distance_squared(p) < REPAIR_RADIUS * REPAIR_RADIUS
                {
                    let full = self.full_health(k);
                    let unit = &mut self.units[k];
                    unit.health = (unit.health + repaired).min(full);
                }
            }
            if (self.tick + self.ids[i]).is_multiple_of(60) {
                self.effect(EffectKind::Repair, p, 0.3, REPAIR_RADIUS, team);
            }
        }
    }
}

/// How far apart the centers of two buildings have to be. Every commander fits through
/// between works, or a full base would become a trap.
pub fn building_distance(a: Kind, b: Kind) -> f32 {
    let gap = if a.is_works() || b.is_works() {
        3.8
    } else {
        1.0
    };
    a.stats().radius + b.stats().radius + gap
}

fn fits_structure(clearance: f32, kind: Kind) -> bool {
    clearance > kind.stats().radius + 0.3
}
