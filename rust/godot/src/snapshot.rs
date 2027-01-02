//! Turns what the client knows about a tick into buffers that Godot only has to upload.

use crate::attacks::{self, Attacks};
use godot::prelude::Vector3;
use hb_sim::glam::{Vec2, Vec3};
use hb_sim::view::{Condition, EffectView, Known, NO_PATRON, PlayerView, StatsView, UnitView};
use hb_sim::{
    DT, EffectKind, Ground, HEALING_FIRE_RADIUS, HEALING_FIRE_SECONDS, HealingFireView, Kill, Kind,
    Look, MAX_TIER, MAX_WARMTH, MissionView, RECALL_SECONDS, SIEGE_RANGE, Setup, UnitId,
    VISION_CELL, ZoneKind, climb,
};
use std::collections::{HashSet, VecDeque};
use std::f32::consts::{PI, TAU};
use std::sync::Arc;
use std::time::Instant;

/// Transform (12), color (4) and custom data (4) of one MultiMesh instance.
pub const INSTANCE_FLOATS: usize = 20;

/// Whose something is, seen from the local player. Also the index of its color.
pub const OWN: u8 = 0;
pub const ENEMY: u8 = 1;
pub const ALLY: u8 = 2;

/// Colors after those three: players of our team, and then those of the other one. See
/// `WorldView.TEAM_COLORS`.
const OUR_SHADES: u8 = 3;
const THEIR_SHADES: u8 = 8;
const SHADES: u8 = 5;
/// One more in the walk phase of a unit is one more shade. See `unit.gdshader`.
const SHADE_STEP: f32 = 32000.0;

/// The color of a player, seen from the player `you`.
pub fn shade(setup: &Setup, you: u8, player: u8) -> u8 {
    let team = setup.seats[player as usize].team;
    let others = setup.seats[..player as usize].iter().enumerate();
    let earlier = others.filter(|(k, seat)| seat.team == team && *k != you as usize);
    let place = earlier.count() as u8 % SHADES;
    if player == you {
        OWN
    } else if team == setup.seats[you as usize].team {
        OUR_SHADES + place
    } else {
        THEIR_SHADES + place
    }
}

/// Buffers after the one per unit kind.
pub const SHOTS: usize = Kind::ALL.len();
pub const BURSTS: usize = SHOTS + 1;
pub const SHOCKS: usize = SHOTS + 2;
pub const RINGS: usize = SHOTS + 3;
pub const BARS: usize = SHOTS + 4;
pub const ICONS: usize = SHOTS + 5;
pub const SCORCHES: usize = SHOTS + 6;
pub const ZONES: usize = SHOTS + 7;
pub const SHIELDS: usize = SHOTS + 8;
pub const WRECKS: usize = SHOTS + 9;
pub const SPELLS: usize = SHOTS + 10;
/// Lines of light that always face the camera: tracers and beams.
pub const TRACERS: usize = SHOTS + 11;
pub const MISSILES: usize = SHOTS + 12;
pub const PUFFS: usize = SHOTS + 13;
pub const FLASHES: usize = SHOTS + 14;
/// Walls of light.
pub const WALLS: usize = SHOTS + 15;
/// What is left of dead units: one buffer for each kind, in the order of `Kind`.
pub const HUSKS: usize = SHOTS + 16;
pub const BUFFERS: usize = HUSKS + Kind::ALL.len();

const NOWHERE: u32 = u32::MAX;
/// `SIZE` and `STACKS` in works_mesh.gd: two stacks for each step.
const WORKS_SIZE: f32 = 1.6;
const WORKS_STACKS: [f32; 6] = [-0.37, 0.37, -1.11, 1.11, -1.85, 1.85];
/// How long the gesture of an ability takes.
/// The circle around the commander appears this far before it reaches a wreck.
const STEPS_TO_WRECK: f32 = 10.0;

const GESTURE_TICKS: u8 = 30;
const MAX_SCORCHES: usize = 700;
/// The oldest husks go first if there are more.
const MAX_HUSKS: usize = 420;
/// Seconds that a husk takes to sink into the crust, once its metal is gone.
const SINKING: f32 = 1.8;
/// A husk belongs to a wreck this close to it. Wrecks that are close together become one pile.
const HUSK_REACH: f32 = 4.5;
const SCORCH_SECONDS: f32 = 30.0;
/// Marks of abilities on the ground.
const MAX_MARKS: usize = 60;
const MARK_SECONDS: f32 = 7.0;
/// Kinds of areas on the ground, after the kinds of `ZoneKind`. See `zone.gdshader`.
const REACH: f32 = 20.0;
const HEALING_FIRE: f32 = 21.0;
const SIEGE: f32 = 22.0;
const BALL_LIGHT: f32 = 31.0;
const WAVES: f32 = 32.0;
const MARKS: f32 = 512.0;

/// One shot of an artillery is shown as this many rockets.
const SALVO: usize = 5;
const MAX_PUFFS: usize = 3600;
/// How long a gun takes to come back after a shot.
const RECOIL_TICKS: f32 = 9.0;
/// Kinds of flashes in `flash.gdshader`.
const FLASH_MUZZLE: f32 = 0.0;
const FLASH_SPARK: f32 = 1.0;
const FLASH_GLOW: f32 = 2.0;

/// The last picture in `icons.svg`; the others are in the order of `Kind`.
const BLIP_ICON: f32 = 47.0;

#[derive(Clone)]
pub struct ViewSettings {
    /// Draw units as models.
    pub models: bool,
    /// Draw units as icons.
    pub icons: bool,
    pub selection: HashSet<UnitId>,
}

impl Default for ViewSettings {
    fn default() -> Self {
        Self {
            models: true,
            icons: false,
            selection: HashSet::new(),
        }
    }
}

pub struct UnitState {
    pub id: UnitId,
    pub kind: Kind,
    pub owner: u8,
    /// `OWN`, `ENEMY` or `ALLY`.
    pub side: u8,
    pub health: f32,
    /// Of commanders.
    pub level: u8,
    pub condition: Condition,
    /// Of buildings.
    pub tier: u8,
    /// From 0 to 1.
    pub built: f32,
    pub previous: Vector3,
    pub position: Vector3,
}

/// One finished tick, as far as the local player may know it.
pub struct Snapshot {
    /// When this tick was supposed to happen, and how many seconds after that it is shown.
    pub due: Instant,
    pub delay: f32,
    pub tick: u32,
    pub step_ms: f32,
    pub units: Vec<UnitState>,
    /// Index into `units` by id, or `NOWHERE`.
    by_id: Vec<u32>,
    pub buffers: [Vec<f32>; BUFFERS],
    /// Two bytes per vision cell: sight and radar.
    pub fog: Vec<u8>,
    pub me: PlayerView,
    pub commander_health: f32,
    /// Of the commander's passive, from 0 to 1.
    pub charge: f32,
    pub is_melting_down: bool,
    pub shield: f32,
    /// Health of both Cores: ours and theirs.
    pub cores: [f32; 2],
    /// Whether we won, once the match is decided.
    pub victory: Option<bool>,
    pub next_wave: Option<f32>,
    pub round: Option<u32>,
    /// Bastions that still stand: ours and theirs.
    pub bastions: [u8; 2],
    pub is_reclaiming: bool,
    pub is_wreck_near: bool,
    /// Whether the Cores cannot be hurt, and when that is so again: ours and theirs.
    pub is_core_guarded: [bool; 2],
    pub guard_return: [Option<f32>; 2],
    pub is_broken: [bool; 2],
    /// Bastions that shoot at our commander, and how hot the hottest is, from 0 to 1.
    pub hunters: u8,
    pub stats: Vec<StatsView>,
    pub kills: Arc<Vec<Kill>>,
    pub healing_fires: Vec<HealingFireView>,
    pub mission: MissionView,
    pub dread: f32,
    /// Radar contacts.
    pub blips: Vec<Vec2>,
    /// What starts to make a noise in this tick: kind, place and size.
    pub heard: Vec<(u8, Vec3, f32)>,
}

/// Kind of noise for the attack of a commander, after those of `EffectKind`.
pub const COMMANDER_SHOT: u8 = 200;
/// The same for its four abilities.
pub const COMMANDER_CAST: u8 = COMMANDER_SHOT + 1;
pub const GIANT_STEP: u8 = COMMANDER_SHOT - 1;
/// An attack of a commander hits. Its size is the kind of the commander, plus `OWN_HIT` if it is
/// the own one.
pub const COMMANDER_HIT: u8 = COMMANDER_SHOT - 2;
pub const OWN_HIT: f32 = 100.0;

impl Snapshot {
    pub fn unit(&self, id: UnitId) -> Option<&UnitState> {
        let index = *self.by_id.get(id as usize)?;
        (index != NOWHERE).then(|| &self.units[index as usize])
    }
}

/// Burnt ground, left behind by explosions.
struct Scorch {
    position: Vec3,
    size: f32,
    born: u32,
}

/// The mark of an ability on the ground.
struct Mark {
    saint: Kind,
    /// Left by an ultimate ability or something as heavy.
    is_great: bool,
    place: Vec3,
    size: f32,
    seed: f32,
    born: u32,
}

/// Smoke. It stays where it was made; `puff.gdshader` lets it rise and fade.
struct Puff {
    place: Vec3,
    size: f32,
    born: u32,
    seconds: f32,
    /// From 0 to 1: how much fire is in it at first.
    heat: f32,
    seed: f32,
}

/// How the pieces of an ability move. `spells/colors.gdshaderinc` has the same numbers.
#[derive(Clone, Copy, PartialEq)]
#[repr(u8)]
pub(crate) enum Motion {
    /// Damage: the pieces fly away from the center.
    Burst,
    /// Help: signs rise around the commander.
    Bless,
    /// Pieces behind a fast commander.
    Trail,
    /// A hit on one unit.
    Hit,
    /// The pieces fly to the center.
    Inward,
    /// An object falls. It lands at the end of the duration.
    Fall,
    /// The pieces stay in the area for the full duration.
    Hover,
    /// Shields rise at the edge.
    Wall,
    /// The pieces fly around the edge.
    Storm,
    /// An attack hits: the pieces fly on in the direction of the shot.
    Strike,
    /// A blow that runs through the ground to the edge.
    Ring,
    /// The hit of an ultimate ability, or of something as heavy.
    Great,
    /// Something stands or lies in the area for the full duration: a banner, a trap, a web.
    Stand,
    /// A shot in flight. The first axis is its direction.
    Fly,
    /// Fire licks over this place.
    Fire,
}

/// The commander of an ability, and how its pieces move.
fn spell(kind: EffectKind) -> Option<(Kind, Motion)> {
    Some(match kind {
        EffectKind::Slag => (Kind::Kiln, Motion::Burst),
        EffectKind::Eruption => (Kind::Kiln, Motion::Great),
        EffectKind::Slam => (Kind::Kiln, Motion::Ring),
        EffectKind::Forge => (Kind::Kiln, Motion::Bless),
        EffectKind::Piston => (Kind::Kiln, Motion::Trail),
        EffectKind::Bite => (Kind::Barrow, Motion::Hit),
        EffectKind::Devour => (Kind::Barrow, Motion::Inward),
        EffectKind::Dust | EffectKind::Crash => (Kind::Barrow, Motion::Trail),
        EffectKind::Trample => (Kind::Barrow, Motion::Burst),
        EffectKind::Avalanche => (Kind::Barrow, Motion::Great),
        EffectKind::Pierce => (Kind::Shrike, Motion::Hit),
        EffectKind::Hunt => (Kind::Shrike, Motion::Bless),
        EffectKind::Pounce => (Kind::Shrike, Motion::Burst),
        EffectKind::Verdict => (Kind::Shrike, Motion::Great),
        EffectKind::Brand => (Kind::Paragon, Motion::Hit),
        EffectKind::Wall => (Kind::Paragon, Motion::Wall),
        EffectKind::Advance => (Kind::Paragon, Motion::Bless),
        EffectKind::Miracle => (Kind::Paragon, Motion::Great),
        EffectKind::Stride => (Kind::Paragon, Motion::Trail),
        EffectKind::Spark => (Kind::Tempest, Motion::Hit),
        EffectKind::Flicker => (Kind::Tempest, Motion::Burst),
        EffectKind::Static => (Kind::Tempest, Motion::Ring),
        EffectKind::Discharge => (Kind::Tempest, Motion::Great),
        EffectKind::Knell => (Kind::Toll, Motion::Great),
        EffectKind::Peal => (Kind::Toll, Motion::Ring),
        EffectKind::Drag => (Kind::Toll, Motion::Trail),
        EffectKind::Plant => (Kind::Toll, Motion::Burst),
        EffectKind::Swarm => (Kind::Brood, Motion::Inward),
        EffectKind::Dive => (Kind::Brood, Motion::Burst),
        EffectKind::Skitter => (Kind::Brood, Motion::Ring),
        EffectKind::Hatch => (Kind::Brood, Motion::Hit),
        EffectKind::Clutch => (Kind::Brood, Motion::Bless),
        _ => return None,
    })
}

/// Whether the ability helps all allies in its radius.
fn helps(kind: EffectKind) -> bool {
    matches!(
        kind,
        EffectKind::Forge
            | EffectKind::Devour
            | EffectKind::Hunt
            | EffectKind::Wall
            | EffectKind::Advance
            | EffectKind::Static
            | EffectKind::Peal
            | EffectKind::Clutch
    )
}

/// The kind of noise where an ability hits, and the factor for its size. The use of an ability
/// has its own sound, see `COMMANDER_CAST`.
fn noise(kind: EffectKind) -> (EffectKind, f32) {
    match kind {
        EffectKind::Slag | EffectKind::Slam => (EffectKind::Explosion, 0.8),
        EffectKind::Verdict | EffectKind::Discharge | EffectKind::Flicker => {
            (EffectKind::Explosion, 0.5)
        }
        EffectKind::Avalanche | EffectKind::Dive => (EffectKind::Crash, 1.0),
        EffectKind::Pounce | EffectKind::Skitter | EffectKind::Knell => (EffectKind::Crash, 0.7),
        _ => (kind, 1.0),
    }
}

/// Number of a commander in `spells/colors.gdshaderinc`.
pub(crate) fn saint_index(saint: Kind) -> f32 {
    match saint {
        Kind::Barrow => 1.0,
        Kind::Shrike => 2.0,
        Kind::Paragon => 3.0,
        Kind::Tempest => 4.0,
        Kind::Toll => 5.0,
        Kind::Brood => 6.0,
        _ => 0.0,
    }
}

/// The colors of the embers in `spells/colors.gdshaderinc`, for thin lines.
pub(crate) fn saint_glow(saint: Kind) -> Vec3 {
    match saint {
        Kind::Barrow => Vec3::new(0.75, 1.5, 0.12),
        Kind::Shrike => Vec3::new(1.7, 0.12, 0.06),
        Kind::Paragon => Vec3::new(1.7, 1.0, 0.32),
        Kind::Tempest => Vec3::new(1.15, 0.7, 2.2),
        Kind::Toll => Vec3::new(1.65, 0.95, 0.24),
        Kind::Brood => Vec3::new(1.65, 0.85, 0.06),
        _ => FIRE,
    }
}

pub(crate) fn spell_code(saint: Kind, motion: Motion) -> f32 {
    motion as u8 as f32 * 16.0 + saint_index(saint)
}

pub(crate) fn seed(at: Vec3) -> f32 {
    (at.x * 12.99 + at.z * 78.23).fract().abs()
}

/// A random number from -1 to 1 for each input.
pub(crate) fn jitter(number: u32) -> f32 {
    let mut n = number.wrapping_mul(0x9E37_79B1);
    n ^= n >> 15;
    n = n.wrapping_mul(0x85EB_CA77);
    n ^= n >> 13;
    n as f32 / u32::MAX as f32 * 2.0 - 1.0
}

/// Animation state that only matters for looks.
#[derive(Clone, Copy)]
struct Look3d {
    /// Position in the walk cycle, in radians.
    phase: f32,
    /// 0 standing, 1 walking.
    walk: f32,
    /// 0 hidden, 1 fully there.
    reveal: f32,
    up: Vec3,
    /// How the unit was in the last tick; `None` if it was not there.
    /// Height above the ground, for leaps.
    lift: f32,
    /// How firmly it stands, which looks smoother than it is.
    footing: f32,
    /// 1 right after a shot.
    recoil: f32,
    last: Option<UnitView>,
}

/// A dead unit that still lies there.
struct Husk {
    kind: Kind,
    place: Vec3,
    heading: f32,
    /// Height above the ground at which it died.
    fall: f32,
    born: u32,
    /// Since when its metal is gone.
    gone: Option<u32>,
}

pub struct SnapshotMaker {
    ground: Arc<Ground>,
    team: u8,
    player: u8,
    shades: Vec<u8>,
    /// Units that just died or went out of sight, still fading.
    fading: Vec<UnitView>,
    visible: Vec<UnitView>,
    /// By unit id.
    looks: Vec<Look3d>,
    sight: Vec<f32>,
    radar: Vec<f32>,
    scorches: VecDeque<Scorch>,
    husks: VecDeque<Husk>,
    marks: VecDeque<Mark>,
    puffs: VecDeque<Puff>,
    /// Muzzles that flash in this tick, by square meter.
    muzzles: HashSet<(i32, i32)>,
    /// Feet of giants that touch the ground in this tick.
    steps: Vec<Vec3>,
    attacks: Attacks,
    /// At the first look, everything is there at once. Nothing fades in.
    is_first: bool,
}

/// Whether a unit that is not there any more died in sight, and is made of metal.
fn leaves_husk(known: &Known, unit: &UnitView) -> bool {
    // Everybody knows where these are, so they can only have fallen.
    if unit.kind.is_landmark() {
        return true;
    }
    let p = unit.position.get();
    unit.kind.wreck_metal() > 0.0
        && known.now.effects.iter().any(|effect| {
            let q = effect.position.get();
            effect.kind == EffectKind::Death
                && effect.age() < 0.3
                && Vec2::new(q.x, q.z).distance(p) < 1.5
        })
}

/// How much larger a unit looks than its model.
fn enlarged(kind: Kind) -> f32 {
    if kind.saint().is_some() {
        UNIQUE_SIZE
    } else {
        1.0
    }
}

/// Half a step in meters. The unit meshes use the same values.
fn stride(kind: Kind) -> f32 {
    enlarged(kind)
        * match kind {
            // As `gait` of their models.
            Kind::Barrow | Kind::Brood => 0.62,
            Kind::Toll => 0.66,
            _ if kind.is_commander() => 1.1,
            Kind::Bot => 0.3,
            Kind::AntiArmor => 0.35,
            Kind::Colossus => 1.2,
            Kind::Warden => 0.9,
            // As in saint_units_one.gd and saint_units_two.gd.
            Kind::Stoker => 0.32,
            Kind::Ghoul => 0.36,
            Kind::Gravedigger => 0.5,
            Kind::Stalker => 0.55,
            Kind::Templar | Kind::Coil | Kind::Hatchery => 0.45,
            Kind::Weaver => 0.3,
            Kind::Smith => 0.55,
            Kind::Sower => 0.42,
            Kind::Leech => 0.22,
            _ => 1.0,
        }
}

fn icon_pixels(kind: Kind) -> f32 {
    match kind {
        Kind::Drone => 12.0,
        Kind::Wasp => 21.0,
        Kind::BotWorks | Kind::TankWorks | Kind::AirWorks => 30.0,
        Kind::Bot => 15.0,
        Kind::AntiArmor => 19.0,
        Kind::Tank => 23.0,
        Kind::Artillery => 23.0,
        Kind::Colossus => 50.0,
        Kind::Breaker | Kind::Warden => 40.0,
        Kind::RadarTower | Kind::Turret | Kind::RepairPad => 26.0,
        Kind::Factory => 34.0,
        Kind::Stoker | Kind::Ghoul | Kind::Stalker | Kind::Weaver | Kind::Leech => 28.0,
        Kind::Scrap => 22.0,
        Kind::Cherub | Kind::Falcon | Kind::Sapper => 31.0,
        Kind::Sower | Kind::Zephyr | Kind::Grapnel => 31.0,
        Kind::Crucible | Kind::Gravedigger | Kind::Templar | Kind::Coil => 33.0,
        Kind::Smith | Kind::Rampart | Kind::Seraph => 36.0,
        Kind::Thunderhead | Kind::Bombard | Kind::Hatchery => 36.0,
        Kind::Bastion => 38.0,
        Kind::Core => 60.0,
        // Commanders.
        _ => 46.0,
    }
}

/// The light of a healing fire.
const HEALING: Vec3 = Vec3::new(0.25, 1.5, 0.5);

fn emission(is_friendly: bool) -> Vec3 {
    if is_friendly {
        Vec3::new(0.12, 0.6, 1.5)
    } else {
        Vec3::new(1.6, 0.38, 0.06)
    }
}

/// `axes` are the scaled basis vectors; `motion` is the way back to the last tick.
pub(crate) fn push(
    out: &mut Vec<f32>,
    axes: [Vec3; 3],
    position: Vec3,
    color: [f32; 4],
    motion: Vec3,
    last: f32,
) {
    let [x, y, z] = axes;
    // Shaders work in the instance's own frame, before the transform is applied.
    let local = |axis: Vec3| motion.dot(axis) / axis.length_squared().max(1e-9);
    out.extend_from_slice(&[
        x.x, y.x, z.x, position.x, x.y, y.y, z.y, position.y, x.z, y.z, z.z, position.z,
    ]);
    out.extend_from_slice(&color);
    out.extend_from_slice(&[local(x), local(y), local(z), last]);
}

/// Molten metal, whatever the team.
pub(crate) const FIRE: Vec3 = Vec3::new(1.7, 0.55, 0.08);
/// Scrap in flight, still warm.
pub(crate) const STEEL: Vec3 = Vec3::new(0.95, 0.72, 0.5);
/// Smoke from the chimneys of Kiln. This number is free in `burst.gdshader`.
const SMOKE: f32 = 9.0;
/// Signs below commanders and giants, see `zone.gdshader`.
const SIGN_STUNNED: f32 = 23.0;
const SIGN_ROOTED: f32 = 24.0;
const SIGN_SLOWED: f32 = 25.0;
const SIGN_BRANDED: f32 = 26.0;
/// The seal below the own units of a saint.
const SEAL: f32 = 27.0;
const SIGN_POISONED: f32 = 28.0;
/// The circle of a commander who returns to the fountain.
const RETURN: f32 = 29.0;
/// They look larger than they are, because they must stand out from the plain units.
const UNIQUE_SIZE: f32 = 1.35;
/// Height of a wall of light.
const LIGHT_HEIGHT: f32 = 4.6;
/// Height of a ball of lightning above the ground.
const BALL_HEIGHT: f32 = 2.4;
/// Lightning changes its line after this number of ticks.
const FLICKER: u32 = 2;

pub(crate) fn uniform(scale: f32) -> [Vec3; 3] {
    [Vec3::X * scale, Vec3::Y * scale, Vec3::Z * scale]
}

/// Stars that turn over the head of someone who is stunned. `back` is the way of the unit to
/// where it was in the last tick.
fn stars(middle: Vec3, size: f32, time: f32, back: Vec3, out: &mut Vec<f32>) {
    const COUNT: usize = 5;
    const SPEED: f32 = 6.0;
    for k in 0..COUNT {
        let at = |time: f32| {
            let angle = k as f32 * TAU / COUNT as f32 + time * SPEED;
            let bob = (angle * 2.0).sin() * 0.15;
            Vec3::new(angle.cos(), bob, angle.sin()) * (0.6 + size * 0.75)
        };
        let here = at(time);
        let back = back + at(time - DT) - here;
        // Two lines across each other look like a star.
        let arm = 0.24 + size * 0.07;
        for way in [Vec3::new(1.0, 1.0, 0.0), Vec3::new(-1.0, 1.0, 0.0)] {
            let (from, to) = (middle + here - way * arm, middle + here + way * arm);
            streak(out, from, to, 0.13, Vec3::new(2.2, 1.7, 0.5), back);
        }
    }
}

/// Chains around the feet of someone who is rooted.
fn bonds(middle: Vec3, size: f32, back: Vec3, out: &mut Vec<f32>) {
    for k in 0..6 {
        let at = |turn: f32| {
            let angle = (k as f32 + turn) * TAU / 6.0;
            middle + Vec3::new(angle.cos(), 0.25, angle.sin()) * (size + 0.45)
        };
        let color = Vec3::new(0.5, 1.5, 0.9);
        streak(out, at(0.0), at(0.8), 0.14, color, back);
    }
}

/// Axes of an area on the ground.
fn flat(radius: f32) -> [Vec3; 3] {
    [Vec3::X * radius, Vec3::Y, Vec3::Z * radius]
}

/// Axes of something long and thin that points along `direction`.
pub(crate) fn along(direction: Vec3, length: f32, width: f32) -> [Vec3; 3] {
    let x = direction.normalize_or(Vec3::X);
    let z = x.cross(Vec3::Y).normalize_or(Vec3::Z);
    [x * length, z.cross(x) * width, z * width]
}

impl SnapshotMaker {
    /// `shades` are the colors of the players, see `shade`.
    pub fn new(ground: Arc<Ground>, map_size: Vec2, team: u8, player: u8, shades: Vec<u8>) -> Self {
        let columns = (map_size.x as usize).div_ceil(VISION_CELL);
        let cells = columns * (map_size.y as usize).div_ceil(VISION_CELL);
        Self {
            ground,
            team,
            player,
            shades,
            fading: Vec::new(),
            visible: Vec::new(),
            looks: Vec::new(),
            sight: vec![0.0; cells],
            radar: vec![0.0; cells],
            scorches: VecDeque::new(),
            husks: VecDeque::new(),
            marks: VecDeque::new(),
            puffs: VecDeque::new(),
            muzzles: HashSet::new(),
            steps: Vec::new(),
            attacks: Attacks::default(),
            is_first: true,
        }
    }

    /// The color of a unit: that of its player, whose army it belongs to, or that of its team.
    fn shade(&self, unit: &UnitView) -> u8 {
        let player = if unit.patron == NO_PATRON {
            unit.owner
        } else {
            unit.patron
        };
        let shade = self.shades.get(player as usize).copied();
        shade.unwrap_or(if unit.team == self.team { ALLY } else { ENEMY })
    }

    fn side(&self, team: u8, owner: u8) -> u8 {
        match (team == self.team, owner == self.player) {
            (false, _) => ENEMY,
            (true, true) => OWN,
            (true, false) => ALLY,
        }
    }

    pub fn make(
        &mut self,
        known: &Known,
        me: &PlayerView,
        settings: &ViewSettings,
        due: Instant,
        delay: f32,
    ) -> Snapshot {
        let mut buffers: [Vec<f32>; BUFFERS] = std::array::from_fn(|_| Vec::new());
        self.find_muzzles(known);
        self.attacks.update(known, &self.ground, self.team, me);
        self.steps.clear();
        let mut units = Vec::with_capacity(known.units.len());
        let highest = known.units.iter().map(|unit| unit.id).max();
        let mut by_id = vec![NOWHERE; highest.map_or(0, |id| id as usize + 1)];
        let mut big_icons = Vec::new();

        let gone = self.visible.iter();
        let gone = gone.filter(|unit| known.unit(unit.id).is_none()).copied();
        // Whoever died breaks apart. Whoever only went out of sight fades.
        let (dead, hidden): (Vec<_>, Vec<_>) = gone.partition(|unit| leaves_husk(known, unit));
        self.fading.extend(hidden);
        for unit in &dead {
            self.leave_husk(known, unit);
        }
        self.fading.retain(|unit| known.unit(unit.id).is_none());
        let mut fading = std::mem::take(&mut self.fading);
        fading.retain(|unit| {
            self.unit(known, settings, unit, false, &mut buffers, &mut big_icons);
            self.looks[unit.id as usize].reveal > 0.0
        });
        self.fading = fading;
        self.visible.clone_from(&known.units);

        let mut cores = [0.0; 2];
        let mut bastions = [0; 2];
        for unit in &known.units {
            if unit.kind == Kind::Core {
                cores[(unit.team != self.team) as usize] = unit.health();
            }
            if unit.kind == Kind::Bastion {
                bastions[(unit.team != self.team) as usize] += 1;
            }
            by_id[unit.id as usize] = units.len() as u32;
            units.push(self.unit(known, settings, unit, true, &mut buffers, &mut big_icons));
        }
        // Later instances are drawn on top.
        let mut icons = Vec::new();
        for blip in &known.now.blips {
            let p = blip.get();
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let color = [1.0, BLIP_ICON, 13.0, 2.0];
            push(&mut icons, uniform(1.0), place, color, Vec3::ZERO, 0.0);
        }
        icons.append(&mut buffers[ICONS]);
        icons.append(&mut big_icons);
        buffers[ICONS] = icons;

        self.shots(known, &mut buffers);
        self.attacks.draw(&mut buffers);
        if let Some(victim) = me.target.and_then(|id| known.unit(id)) {
            // Whom the own commander attacks.
            let p = victim.position.get();
            let last = by_id
                .get(victim.id as usize)
                .map(|&k| units[k as usize].previous);
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let back = last.map_or(Vec3::ZERO, |q| Vec3::new(q.x - p.x, 0.0, q.z - p.y));
            let axes = uniform(victim.kind.stats().radius * 1.3 + 0.25);
            let color = [2.2, 0.3, 0.12, 1.0];
            push(&mut buffers[RINGS], axes, place, color, back, 0.0);
        }
        self.trails(known, &mut buffers[PUFFS]);
        self.scorch(known, &mut buffers[SCORCHES]);
        // The marks come first, because Godot draws later instances on top.
        self.marks(known, &mut buffers[ZONES]);
        self.effects(known, &mut buffers);
        self.zones(known, &mut buffers);
        self.reaches(known, me, &mut buffers[ZONES]);
        self.locks(known, &mut buffers[SHOTS]);
        self.recalls(known, &mut buffers);
        self.husks(known, &mut buffers);
        self.wrecks(known, &mut buffers);

        let team = self.team as usize;
        fn swap<T: Copy>([west, east]: [T; 2], is_east: bool) -> [T; 2] {
            if is_east { [east, west] } else { [west, east] }
        }
        let commander = me.commander;
        let hero = commander.and_then(|id| known.hero(id));
        let fog = self.fog(known);
        self.is_first = false;
        Snapshot {
            fog,
            due,
            delay,
            tick: known.now.tick,
            step_ms: known.now.step_ms,
            units,
            by_id,
            buffers,
            commander_health: commander
                .and_then(|id| known.unit(id))
                .map_or(0.0, UnitView::health),
            charge: hero.map_or(0.0, |hero| hero.charge),
            is_melting_down: hero.is_some_and(|hero| hero.is_melting_down),
            shield: hero.map_or(0.0, |hero| hero.shield),
            cores,
            victory: known.now.winner.map(|winner| winner == self.team),
            next_wave: known.now.next_wave,
            round: known.now.round,
            bastions,
            is_core_guarded: swap(known.now.is_core_guarded, team == 1),
            guard_return: swap(known.now.guard_return, team == 1),
            is_broken: swap(known.now.is_broken, team == 1),
            stats: known.stats.clone(),
            kills: known.kills.clone(),
            healing_fires: known.now.healing_fires.clone(),
            mission: known.now.mission.unwrap_or_default(),
            hunters: known
                .now
                .locks
                .iter()
                .filter(|lock| Some(lock.victim) == commander)
                .count() as u8,
            dread: known
                .now
                .locks
                .iter()
                .filter(|lock| Some(lock.victim) == commander)
                .map(|lock| lock.warmth as f32 / MAX_WARMTH as f32)
                .fold(0.0, f32::max),
            is_wreck_near: commander.and_then(|id| known.unit(id)).is_some_and(|unit| {
                let reach = me.reach + STEPS_TO_WRECK;
                let place = unit.position.get();
                let mut wrecks = known.wrecks.iter();
                wrecks.any(|wreck| wreck.position.get().distance(place) < reach)
            }),
            is_reclaiming: commander
                .is_some_and(|id| known.now.reclaiming.iter().any(|(unit, _)| *unit == id)),
            blips: known.now.blips.iter().map(|blip| blip.get()).collect(),
            heard: heard(known, me, &self.ground, &self.steps),
            me: me.clone(),
        }
    }

    /// Adds a unit to all buffers it belongs in.
    fn unit(
        &mut self,
        known: &Known,
        settings: &ViewSettings,
        unit: &UnitView,
        is_visible: bool,
        buffers: &mut [Vec<f32>; BUFFERS],
        big_icons: &mut Vec<f32>,
    ) -> UnitState {
        let id = unit.id;
        let side = self.side(unit.team, unit.owner);
        if self.looks.len() <= id as usize {
            let new = Look3d {
                phase: 0.0,
                walk: 0.0,
                reveal: 0.0,
                up: Vec3::Y,
                lift: 0.0,
                footing: 0.0,
                recoil: 0.0,
                last: None,
            };
            self.looks.resize(id as usize + 1, new);
        }
        let is_struck = unit.kind.is_commander() && self.attacks.is_struck(unit.position.get());
        let look = &mut self.looks[id as usize];
        let ground = &self.ground;
        let kind = unit.kind;
        let stats = kind.stats();
        let p = unit.position.get();
        let heading = unit.heading();
        // Whoever went home did not run there.
        let is_near = |last: &UnitView| last.position.get().distance(unit.position.get()) < 25.0;
        let last = look.last.filter(is_near).unwrap_or(*unit);
        look.last = is_visible.then_some(*unit);
        let (q, old_heading) = (last.position.get(), last.heading());

        let moved = p.distance(q);
        let old_phase = look.phase;
        look.phase = (look.phase + moved * PI / (2.0 * stride(kind))) % TAU;
        let half = |phase: f32| (phase / PI) as u32;
        let has_stepped = kind == Kind::Colossus && half(look.phase) != half(old_phase);
        look.recoil = (look.recoil - 1.0 / RECOIL_TICKS).max(0.0);
        if !self.muzzles.is_empty() && !kind.is_commander() && stats.weapon.is_some() {
            // Shots leave from the edge of the unit, where the gun points.
            let tip = p + Vec2::from_angle(unit.aim()) * stats.radius;
            let near = [Vec2::splat(-0.1), Vec2::splat(0.1), Vec2::new(-0.1, 0.1)];
            if near
                .iter()
                .any(|&off| self.muzzles.contains(&square(tip + off)))
            {
                look.recoil = 1.0;
            }
        }
        let walking = (moved / (stats.speed * DT * 0.4).max(1e-3)).min(1.0);
        look.walk += (walking - look.walk) * 0.3;
        let step = if self.is_first { 1.0 } else { 0.2 };
        look.reveal = (look.reveal + if is_visible { step } else { -step }).clamp(0.0, 1.0);

        let lift = if kind.flies() {
            climb(ground.height(q) + look.lift, ground.height(p)) - ground.height(p)
        } else {
            known.hero(id).map_or(0.0, |hero| hero.height)
        };
        let old_lift = std::mem::replace(&mut look.lift, lift);
        let position = Vec3::new(p.x, ground.height(p) + lift, p.y);
        if has_stepped {
            self.steps.push(position);
        }
        let previous = Vec3::new(q.x, ground.height(q) + old_lift, q.y);
        let back = previous - position;
        let selected = settings.selection.contains(&id);

        let forward = Vec2::from_angle(heading);
        if stats.vehicle {
            // Lie on the slope; averaged, or facets of the terrain would show as jerks.
            let side = Vec2::new(-forward.y, forward.x);
            let slope = |axis: Vec2| {
                let reach = axis * stats.radius;
                let rise = ground.height(p + reach) - ground.height(p - reach);
                Vec3::new(reach.x * 2.0, rise, reach.y * 2.0)
            };
            let normal = slope(side).cross(slope(forward)).normalize();
            look.up = look.up.lerp(normal, 0.2).normalize();
        }

        if settings.models {
            let up = look.up;
            let z = Vec3::new(forward.x, 0.0, forward.y).cross(up).normalize();
            let axes = [up.cross(z), up, z].map(|axis| axis * enlarged(kind));
            let hero = known.hero(id);
            let heat = match hero {
                Some(hero) if kind == Kind::Toll => {
                    // Digs in as fast as it really does, but gets up in a moment.
                    look.footing = hero.charge.max(look.footing - 0.14);
                    look.footing
                }
                Some(hero) => hero.charge,
                None if kind == Kind::Bastion => {
                    let mut locks = known.now.locks.iter();
                    let lock = locks.find(|lock| lock.bastion == id);
                    lock.map_or(0.15, |lock| {
                        0.4 + 0.6 * lock.warmth as f32 / MAX_WARMTH as f32
                    })
                }
                // Better buildings burn brighter.
                None if kind.structure().is_some() => {
                    unit.tier.saturating_sub(1) as f32 / (MAX_TIER - 1) as f32
                }
                None if unit.is_stoked => 0.6,
                None => 0.0,
            };
            let recoil = hero.map_or(look.recoil, |hero| (1.0 - hero.since_attack * 4.0).max(0.0));
            let is_rig = hero.is_some() || kind == Kind::Bastion || kind.is_giant();
            // Saints wind up before an attack: 1 to 5. From 6 on, the recoil.
            let action = match hero {
                _ if !is_rig => (recoil * 15.0) as u32,
                _ if recoil > 0.0 => 6 + (recoil * 9.0).round() as u32,
                Some(hero) if hero.windup > 0 => 1 + hero.windup as u32 * 4 / 15,
                _ => 0,
            };
            if kind == Kind::Kiln {
                let tick = known.now.tick;
                chimney_smoke(tick, unit.aim(), position, back, heat, &mut buffers[BURSTS]);
            }
            if kind == Kind::Core {
                for (x, z) in [(1.0, 1.0), (1.0, -1.0), (-1.0, 1.0), (-1.0, -1.0)] {
                    let high = if z > 0.0 { 6.6 } else { 11.0 };
                    let top = position + Vec3::new(x * 4.6, high, z * 4.6);
                    plume(known.now.tick, top, 1.8, &mut buffers[BURSTS]);
                }
            }
            let grown = match unit.tier {
                // Works grow with each step, up to what `SIZE` in works_mesh.gd says.
                tier if kind.is_works() => 0.54 + 0.115 * tier as f32,
                1 if kind.structure().is_some() => 0.8,
                2 => 0.87,
                3 => 0.94,
                _ => 1.0,
            };
            let shown = look.reveal * (0.25 + 0.75 * unit.built()) * grown;
            if kind.is_works() && unit.built() >= 1.0 {
                let side = Vec2::new(-forward.y, forward.x);
                for (i, z) in WORKS_STACKS.iter().take(unit.tier as usize * 2).enumerate() {
                    let at = (forward * -1.95 + side * *z) * shown * WORKS_SIZE;
                    let high = (4.9 - 0.4 * (i / 2) as f32) * shown * WORKS_SIZE;
                    let top = position + Vec3::new(at.x, high, at.y);
                    plume(known.now.tick, top, 1.0, &mut buffers[BURSTS]);
                }
            }
            // Commanders get hit all the time, and still have to be recognized. Only the attack
            // of another commander makes them flash.
            let flash = match unit.flash() {
                _ if is_struck => 0.9,
                flash if kind.is_commander() => flash * 0.3,
                flash => flash,
            };
            // Small numbers packed into one float; see `unit.gdshader`.
            let packed = ((flash * 15.0) as u32) << 1
                | ((shown * 15.0) as u32) << 5
                | ((look.walk * 31.0) as u32) << 9
                | ((heat * 31.0) as u32) << 14
                | action << 19;
            let (aim, old_aim) = (unit.aim(), last.aim());
            let turn = wrap(old_heading - heading);
            let relative = wrap(aim - heading);
            let relative_back = wrap(wrap(old_aim - old_heading) - relative);
            // Which ability, and how many ticks ago: 0 for none. Saints make a gesture.
            let gesture = hero.filter(|hero| hero.since_cast < GESTURE_TICKS);
            let gesture = gesture.map_or(0, |hero| {
                hero.last_cast as u32 * 32 + hero.since_cast as u32 + 1
            });
            // Far beyond a full turn, so that all three fit into one number.
            let condition = unit.condition as u8 as f32;
            let phase = look.phase + gesture as f32 * 8.0 + condition * 2000.0;
            let phase = phase + self.shade(unit) as f32 * SHADE_STEP;
            let color = [packed as f32, phase, relative, relative_back];
            push(
                &mut buffers[kind as usize],
                axes,
                position,
                color,
                back,
                turn,
            );

            // The player's own commander is always marked, so that it can be found in a crowd.
            let is_hero = kind.is_commander();
            let own_commander = is_hero && side == OWN;
            if is_visible && (selected || own_commander) {
                let scale = if own_commander { 1.5 } else { 1.25 };
                let axes = uniform(stats.radius * scale);
                let color = if selected {
                    [0.2, 1.0, 0.25, 1.0]
                } else {
                    [0.25, 0.7, 1.4, 1.0]
                };
                push(&mut buffers[RINGS], axes, position, color, back, 0.0);
            }
            let health = unit.health();
            let important =
                is_hero || kind.is_giant() || matches!(kind, Kind::Bastion | Kind::Core);
            let is_hurt = health < 1.0 && (selected || stats.radius >= 1.0);
            let is_unique = kind.saint().is_some();
            if is_visible && (important || is_hurt || is_unique) {
                let above = match kind {
                    _ if is_hero => 2.6,
                    // Not in front of its ember.
                    Kind::Core => 7.5,
                    _ => 0.5,
                };
                let top = position + Vec3::Y * (stats.height * enlarged(kind) + above);
                let pixels = if important { 64.0 } else { 26.0 };
                let shield = hero.map_or(0.0, |hero| hero.shield);
                let color = [
                    // The shield in hundredths, next to the team.
                    (side == ENEMY) as u8 as f32 + 2.0 * (shield * 100.0).round(),
                    health,
                    match kind {
                        _ if is_hero => 92.0,
                        Kind::Bastion => 80.0,
                        Kind::Core => 150.0,
                        _ if is_unique => 40.0,
                        _ => pixels,
                    },
                    match kind {
                        _ if is_hero => 11.0,
                        Kind::Core => 11.0,
                        _ if kind.is_giant() => 7.0,
                        Kind::Bastion => 7.0,
                        _ if is_unique => 6.0,
                        _ => 4.0,
                    },
                ];
                if shield > 0.0 {
                    let middle = position + Vec3::Y * 2.3;
                    let color = [(side == ENEMY) as u8 as f32, shield, 0.0, 0.0];
                    push(
                        &mut buffers[SHIELDS],
                        uniform(3.7),
                        middle,
                        color,
                        back,
                        0.0,
                    );
                }
                push(&mut buffers[BARS], uniform(1.0), top, color, back, 0.0);
            }
        }
        if is_visible && settings.models {
            let is_enemy = (side == ENEMY) as u8 as f32;
            let size = stats.radius;
            if let Some(saint) = kind.saint() {
                let color = [SEAL, saint_index(saint), is_enemy, 1.0];
                let (out, wide) = (&mut buffers[ZONES], size * UNIQUE_SIZE + 0.7);
                push(out, flat(wide), position, color, back, 0.0);
            }
            let tick = known.now.tick as f32;
            match unit.condition {
                Condition::Stunned => {
                    let above = position + Vec3::Y * (stats.height + 0.5);
                    stars(above, size, tick * DT, back, &mut buffers[SHOTS]);
                }
                Condition::Rooted => {
                    bonds(position + Vec3::Y * 0.2, size, back, &mut buffers[SHOTS]);
                }
                _ => {}
            }
            // A sign on the ground, but not below everyone in a crowd.
            let sign = match unit.condition {
                Condition::Stunned => Some(SIGN_STUNNED),
                Condition::Rooted => Some(SIGN_ROOTED),
                Condition::Slowed => Some(SIGN_SLOWED),
                Condition::Branded => Some(SIGN_BRANDED),
                Condition::Poisoned => Some(SIGN_POISONED),
                _ => None,
            };
            if let Some(sign) = sign.filter(|_| kind.is_commander() || kind.is_giant()) {
                let color = [sign, 0.0, is_enemy, 1.0];
                let out = &mut buffers[ZONES];
                push(out, flat(size + 2.4), position, color, back, 0.0);
            }
        }
        if settings.models
            && kind == Kind::Rampart
            && let Some(&(_, radius)) = known.now.domes.iter().find(|(id, _)| *id == unit.id)
        {
            let color = [(side == ENEMY) as u8 as f32, 0.16, 1.0, 0.0];
            let middle = position + Vec3::Y * 0.4;
            push(
                &mut buffers[SHIELDS],
                uniform(radius),
                middle,
                color,
                back,
                0.0,
            );
        }
        if kind == Kind::Core && settings.models && known.now.is_core_guarded[unit.team as usize] {
            // Faint, or it would hide the Core all the time.
            let color = [(side == ENEMY) as u8 as f32, 0.07, 1.0, 0.0];
            let middle = position + Vec3::Y;
            push(
                &mut buffers[SHIELDS],
                uniform(13.0),
                middle,
                color,
                Vec3::ZERO,
                0.0,
            );
        }
        if settings.icons && is_visible {
            // The own Core belongs to everyone in the team.
            let is_shared = kind == Kind::Core && side == ALLY;
            let color = [
                if is_shared { OWN } else { self.shade(unit) } as f32,
                kind as u8 as f32,
                icon_pixels(kind),
                selected as u8 as f32,
            ];
            let out = match kind {
                _ if kind.is_giant() => big_icons,
                _ if kind.is_commander() => big_icons,
                _ if !kind.is_mobile() => big_icons,
                _ => &mut buffers[ICONS],
            };
            push(out, uniform(1.0), position, color, back, 0.0);
        }

        UnitState {
            id,
            kind,
            condition: unit.condition,
            owner: unit.owner,
            side,
            health: unit.health(),
            level: known.hero(id).map_or(1, |hero| hero.level),
            tier: unit.tier,
            built: unit.built(),
            previous: Vector3::new(previous.x, previous.y, previous.z),
            position: Vector3::new(position.x, position.y, position.z),
        }
    }

    fn leave_husk(&mut self, known: &Known, unit: &UnitView) {
        let p = unit.position.get();
        let ground = self.ground.height(p);
        self.husks.push_back(Husk {
            kind: unit.kind,
            place: Vec3::new(p.x, ground, p.y),
            heading: unit.heading(),
            fall: self.looks[unit.id as usize].lift,
            born: known.now.tick,
            gone: None,
        });
        if self.husks.len() > MAX_HUSKS {
            self.husks.pop_front();
        }
    }

    /// Dead units lie there as long as their metal does. Ruins of bastions and Cores stay, until
    /// the building is back.
    fn husks(&mut self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        let now = known.now.tick;
        let since = |tick: u32| now.saturating_sub(tick) as f32 * DT;
        self.husks.retain_mut(|husk| {
            let at = Vec2::new(husk.place.x, husk.place.z);
            let stays = if husk.kind.is_landmark() {
                let mut units = known.units.iter();
                !units.any(|unit| unit.kind == husk.kind && unit.position.get().distance(at) < 1.0)
            } else {
                // The list of wrecks comes only now and then.
                let mut wrecks = known.wrecks.iter();
                since(husk.born) < 2.0
                    || wrecks.any(|wreck| wreck.position.get().distance(at) < HUSK_REACH)
            };
            husk.gone = if stays { None } else { husk.gone.or(Some(now)) };
            husk.gone.is_none_or(|tick| since(tick) < SINKING)
        });
        for husk in &self.husks {
            let size = enlarged(husk.kind);
            let (sin, cos) = husk.heading.sin_cos();
            let axes = [
                Vec3::new(cos, 0.0, sin) * size,
                Vec3::Y * size,
                Vec3::new(-sin, 0.0, cos) * size,
            ];
            let sunk = husk.gone.map_or(0.0, |tick| since(tick) / SINKING);
            let seed = (husk.place.x * 0.37 + husk.place.z * 0.71).fract().abs();
            let color = [since(husk.born), seed, husk.fall / size, sunk];
            let out = &mut buffers[HUSKS + husk.kind as usize];
            push(out, axes, husk.place, color, Vec3::ZERO, 0.0);
        }
    }

    /// Debris, and the metal that flows from it to a commander.
    fn wrecks(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        for wreck in &known.wrecks {
            let p = wreck.position.get();
            let is_husk = |husk: &Husk| {
                husk.gone.is_none()
                    && Vec2::new(husk.place.x, husk.place.z).distance(p) < HUSK_REACH * 0.6
            };
            if self.husks.iter().any(is_husk) {
                continue;
            }
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let size = 0.45 + (wreck.metal as f32).sqrt() * 0.11;
            let (sin, cos) = (p.x * 7.3 + p.y * 3.1).sin_cos();
            let axes = [
                Vec3::new(cos, 0.0, sin) * size,
                Vec3::Y * size,
                Vec3::new(-sin, 0.0, cos) * size,
            ];
            let seed = (p.x * 0.37 + p.y * 0.71).fract().abs();
            // Cold since long ago.
            let color = [60.0, seed, 0.0, 0.0];
            push(&mut buffers[WRECKS], axes, place, color, Vec3::ZERO, 0.0);
        }
        const SPARKS: usize = 3;
        let time = known.now.tick as f32 * DT * 1.6;
        for (commander, wreck) in &known.now.reclaiming {
            let Some(commander) = known.unit(*commander) else {
                continue;
            };
            let (p, q) = (wreck.get(), commander.position.get());
            let from = Vec3::new(p.x, self.ground.height(p) + 0.4, p.y);
            let to = Vec3::new(q.x, self.ground.height(q) + 3.4, q.y);
            let at = |t: f32| from.lerp(to, t * t) + Vec3::Y * (6.0 * t * (1.0 - t));
            for k in 0..SPARKS {
                let t = (time + p.x * 0.37 + k as f32 / SPARKS as f32).fract();
                let before = (t - DT * 1.6).max(0.0);
                let (place, previous) = (at(t), at(before));
                let color = Vec3::new(1.5, 0.9, 0.25);
                let axes = along(place - previous, 0.4, 0.13 * (1.2 - t));
                let color = [color.x, color.y, color.z, 0.0];
                push(
                    &mut buffers[SHOTS],
                    axes,
                    place,
                    color,
                    previous - place,
                    0.0,
                );
            }
        }
    }

    fn scorch(&mut self, known: &Known, out: &mut Vec<f32>) {
        let now = known.now.tick;
        for effect in &known.now.effects {
            let (position, size) = (effect.position.get(), effect.size());
            let burns = match effect.kind {
                EffectKind::Explosion => size > 1.8,
                EffectKind::Death => true,
                _ => false,
            };
            // Each effect counts once, in its first tick.
            if !burns || effect.age() > DT * 1.5 {
                continue;
            }
            let height = self.ground.height(Vec2::new(position.x, position.z));
            // Not on cliffs, where a flat mark would stick out.
            if height < 1.2 {
                self.scorches.push_back(Scorch {
                    position: Vec3::new(position.x, height + 0.06, position.z),
                    size: size * 0.9,
                    born: now,
                });
            }
        }
        while self.scorches.len() > MAX_SCORCHES {
            self.scorches.pop_front();
        }
        self.scorches
            .retain(|s| ((now - s.born) as f32 * DT) < SCORCH_SECONDS);
        for (i, scorch) in self.scorches.iter().enumerate() {
            let age = (now - scorch.born) as f32 * DT;
            // The oldest ones fade early when there are too many.
            let crowding = (i as f32 + (MAX_SCORCHES - self.scorches.len()) as f32) / 80.0;
            let strength = (1.0 - age / SCORCH_SECONDS).min(crowding).min(1.0);
            let angle = scorch.position.x * 7.3 + scorch.position.z * 3.1;
            let (sin, cos) = angle.sin_cos();
            let axes = [
                Vec3::new(cos, 0.0, sin) * scorch.size,
                Vec3::Y,
                Vec3::new(-sin, 0.0, cos) * scorch.size,
            ];
            let color = [strength, 0.0, 0.0, 0.0];
            push(out, axes, scorch.position, color, Vec3::ZERO, 0.0);
        }
    }

    /// Marks of abilities on the ground.
    fn marks(&mut self, known: &Known, out: &mut Vec<f32>) {
        let now = known.now.tick;
        for effect in &known.now.effects {
            let Some((saint, motion)) = spell(effect.kind) else {
                continue;
            };
            if !matches!(motion, Motion::Burst | Motion::Ring | Motion::Great) {
                continue;
            }
            // Each effect counts once, in its first tick. The bell makes no mark.
            if effect.size() < 3.0 || effect.age() > DT * 1.5 || effect.kind == EffectKind::Peal {
                continue;
            }
            let position = effect.position.get();
            let height = self.ground.height(Vec2::new(position.x, position.z));
            self.marks.push_back(Mark {
                saint,
                is_great: motion == Motion::Great,
                place: Vec3::new(position.x, height, position.z),
                size: effect.size() * 0.9,
                seed: seed(position),
                born: now,
            });
        }
        while self.marks.len() > MAX_MARKS {
            self.marks.pop_front();
        }
        self.marks
            .retain(|mark| (now - mark.born) as f32 * DT < MARK_SECONDS);
        for mark in &self.marks {
            let age = (now - mark.born) as f32 * DT;
            let kind = MARKS + saint_index(mark.saint) + if mark.is_great { 16.0 } else { 0.0 };
            let color = [kind, mark.seed, 0.0, MARK_SECONDS];
            push(out, flat(mark.size), mark.place, color, Vec3::ZERO, age);
        }
    }

    fn effects(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        for effect in &known.now.effects {
            let (position, size, age) = (effect.position.get(), effect.size(), effect.age());
            let duration = effect.kind.duration();
            let is_enemy = (effect.team != self.team) as u8 as f32;
            let seed = seed(position);
            let color = [effect.kind as u8 as f32, seed, is_enemy, duration];
            if effect.kind == EffectKind::Raise {
                // Many units rise at the same time, so each unit gets only one ray.
                let t = age / duration;
                let top = position + Vec3::Y * (1.5 + 5.0 * t.sqrt());
                let color = saint_glow(Kind::Paragon) * (1.2 - 0.7 * t);
                let out = &mut buffers[SHOTS];
                streak(out, position, top, 0.2 * (1.0 - t), color, Vec3::ZERO);
                continue;
            }
            if matches!(effect.kind, EffectKind::Heal | EffectKind::Home) {
                let t = age / duration;
                let (light, high) = match effect.kind {
                    EffectKind::Heal => (HEALING, 4.5),
                    _ => (emission(effect.team == self.team), 15.0),
                };
                rise(&mut buffers[SHOTS], position, size, high, t, light, seed);
                if effect.kind == EffectKind::Home {
                    // The commander leaves in one ray of light.
                    let top = position + Vec3::Y * 26.0 * (t * 5.0).min(1.0);
                    let width = 1.3 * (1.0 - t).powi(2);
                    let out = &mut buffers[SHOTS];
                    streak(out, position, top, width, light * 0.9, Vec3::ZERO);
                }
                let ring = [light.x, light.y, light.z, 1.0 - t];
                let axes = uniform(size * (0.4 + 1.2 * t.sqrt()));
                push(&mut buffers[RINGS], axes, position, ring, Vec3::ZERO, 0.0);
                continue;
            }
            // See `Attacks`.
            if attacks::striker(effect.kind).is_some() {
                continue;
            }
            if let Some((saint, motion)) = spell(effect.kind) {
                let code = spell_code(saint, motion);
                let piece = [code, seed, is_enemy, duration];
                push(
                    &mut buffers[SPELLS],
                    uniform(size),
                    position,
                    piece,
                    Vec3::ZERO,
                    age,
                );
                if !matches!(motion, Motion::Trail | Motion::Hit) {
                    let wave = [WAVES + code, seed, is_enemy, duration];
                    push(
                        &mut buffers[ZONES],
                        flat(size),
                        position,
                        wave,
                        Vec3::ZERO,
                        age,
                    );
                }
                if helps(effect.kind) {
                    let place = Vec2::new(position.x, position.z);
                    let area = (place, size);
                    self.blessed(known, effect, saint, area, &mut buffers[SHOTS]);
                }
                continue;
            }
            let mut flash = |size: f32, kind: f32| {
                let color = [kind, seed, is_enemy, duration];
                let out = &mut buffers[FLASHES];
                push(out, uniform(size), position, color, Vec3::ZERO, age);
            };
            match effect.kind {
                EffectKind::Muzzle => {
                    flash(0.35 + size * 1.7, FLASH_MUZZLE);
                    continue;
                }
                // Only smoke, see `trails`.
                EffectKind::Ember => continue,
                EffectKind::Flame => {
                    flash(size * 1.3, FLASH_GLOW);
                    let code = spell_code(Kind::Kiln, Motion::Fire);
                    let piece = [code, seed, is_enemy, duration];
                    let axes = uniform(size);
                    push(&mut buffers[SPELLS], axes, position, piece, Vec3::ZERO, age);
                    let wave = [WAVES + code, seed, is_enemy, duration];
                    let axes = flat(size * 1.5);
                    push(&mut buffers[ZONES], axes, position, wave, Vec3::ZERO, age);
                    continue;
                }
                EffectKind::Bind => {
                    bonds(position, size, Vec3::ZERO, &mut buffers[SHOTS]);
                    continue;
                }
                EffectKind::Impact => flash(0.75, FLASH_SPARK),
                EffectKind::Explosion => flash(size * 1.9, FLASH_GLOW),
                EffectKind::Death => flash(size * 1.6, FLASH_GLOW),
                _ => {}
            }
            let is_ring = matches!(effect.kind, EffectKind::Stoke | EffectKind::Repair);
            if !is_ring {
                push(
                    &mut buffers[BURSTS],
                    uniform(size),
                    position,
                    color,
                    Vec3::ZERO,
                    age,
                );
            }
            if is_ring || size > 2.4 && age < 0.4 {
                let axes = uniform(if is_ring { size } else { size * 1.5 });
                push(&mut buffers[SHOCKS], axes, position, color, Vec3::ZERO, age);
            }
        }
    }

    /// Each ally gets a light when the wave reaches it.
    fn blessed(
        &self,
        known: &Known,
        effect: &EffectView,
        saint: Kind,
        (at, radius): (Vec2, f32),
        out: &mut Vec<f32>,
    ) {
        const SECONDS: f32 = 0.5;
        const RISE: f32 = 2.2;
        for unit in &known.units {
            let p = unit.position.get();
            let share = p.distance(at) / radius;
            if unit.team != effect.team || share >= 1.0 {
                continue;
            }
            // The inverse of `wave_front` in `spells/colors.gdshaderinc`.
            let reached = effect.kind.duration() * 0.8 * (1.0 - (1.0 - share).powf(0.4));
            let t = (effect.age() - reached) / SECONDS;
            if !(0.0..1.0).contains(&t) {
                continue;
            }
            let top = self.ground.height(p) + unit.kind.stats().height + 0.4;
            let place = Vec3::new(p.x, top + RISE * t, p.y);
            let color = saint_glow(saint) * (1.3 - 0.6 * t);
            let axes = along(Vec3::Y, 0.75 * (1.0 - t), 0.16 * (1.0 - t));
            let back = Vec3::Y * (-RISE * DT / SECONDS);
            push(
                out,
                axes,
                place,
                [color.x, color.y, color.z, 0.0],
                back,
                0.0,
            );
        }
    }

    fn find_muzzles(&mut self, known: &Known) {
        self.muzzles.clear();
        for effect in &known.now.effects {
            if effect.kind == EffectKind::Muzzle && effect.age() < DT * 1.5 {
                let at = effect.position.get();
                self.muzzles.insert(square(Vec2::new(at.x, at.z)));
            }
        }
    }

    /// Smoke behind rockets, from launchers and from explosions.
    fn trails(&mut self, known: &Known, out: &mut Vec<f32>) {
        let now = known.now.tick;
        let mut puffs = std::mem::take(&mut self.puffs);
        // In a huge battle, all trails become thinner instead of some that end early.
        let is_crowded = puffs.len() > MAX_PUFFS / 3;
        let mut puff = |place: Vec3, size: f32, seconds: f32, heat: f32| {
            let number = now.wrapping_mul(31).wrapping_add(puffs.len() as u32 * 7);
            puffs.push_back(Puff {
                place,
                size,
                born: now,
                seconds,
                heat,
                seed: jitter(number) * 0.5 + 0.5,
            });
        };
        for shot in &known.now.shots {
            let (place, velocity) = (shot.position.get(), shot.velocity.get());
            match shot.look {
                Look::Rocket => {
                    let ahead = velocity.normalize_or(Vec3::X);
                    // Two for each tick, so that they run into each other.
                    puff(place - ahead * 0.65, 0.17, 0.8, 0.9);
                    if !is_crowded {
                        puff(place - ahead * 0.65 - velocity * DT * 0.5, 0.17, 0.8, 0.7);
                    }
                }
                Look::Mortar => {
                    for (k, rocket) in salvo(place, velocity, now).into_iter().enumerate() {
                        if !is_crowded || (now as usize + k).is_multiple_of(3) {
                            let ahead = rocket.velocity.normalize_or(Vec3::X);
                            puff(rocket.place - ahead * 0.8, 0.22, 1.1, 0.9);
                        }
                    }
                }
                Look::Bell => {
                    puff(place, 0.3, 0.9, 0.5);
                    puff(place - velocity * DT * 0.5, 0.3, 0.9, 0.5);
                }
                _ => {}
            }
        }
        for effect in &known.now.effects {
            if effect.age() > DT * 1.5 {
                continue;
            }
            let (place, size) = (effect.position.get(), effect.size());
            let spread = |k: u32| {
                let number = seed(place).to_bits().wrapping_add(k * 13);
                Vec3::new(jitter(number), jitter(number + 1).abs(), jitter(number + 2))
            };
            match effect.kind {
                // The size tells the weapon, see `World::shoot`: rockets blow smoke backwards.
                EffectKind::Muzzle if (0.4..0.5).contains(&size) => {
                    for k in 0..3 {
                        puff(place + spread(k) * 0.35, 0.24, 0.8, 0.6);
                    }
                }
                EffectKind::Muzzle if (0.7..0.8).contains(&size) => {
                    for k in 0..7 {
                        puff(place + spread(k) * 0.9, 0.42, 1.5, 0.8);
                    }
                }
                EffectKind::Muzzle if size > 0.5 && size < 0.7 => {
                    puff(place + spread(0) * 0.2, 0.22, 0.6, 0.4);
                }
                EffectKind::Ember => puff(place, size * 0.36, 0.55, 1.0),
                EffectKind::Flame => {
                    // The flames are pieces, see `FIRE` of Kiln. This is their smoke.
                    puff(place + spread(0) * size * 0.4, size * 0.24, 0.5, 0.5);
                }
                EffectKind::Explosion if size > 1.4 => {
                    for k in 0..(size * 1.6) as u32 {
                        let at = place + spread(k) * size * 0.5;
                        puff(at, size * 0.17, 0.9 + size * 0.28, 1.0);
                    }
                }
                EffectKind::Death => {
                    for k in 0..(2.0 + size * 1.2) as u32 {
                        puff(
                            place + spread(k) * size * 0.4,
                            size * 0.16,
                            1.3 + size * 0.3,
                            0.8,
                        );
                    }
                }
                _ => {}
            }
        }
        while puffs.len() > MAX_PUFFS {
            puffs.pop_front();
        }
        puffs.retain(|puff| ((now - puff.born) as f32 * DT) < puff.seconds);
        for puff in &puffs {
            let age = (now - puff.born) as f32 * DT;
            let color = [puff.heat, puff.seed, 0.0, puff.seconds];
            push(out, uniform(puff.size), puff.place, color, Vec3::ZERO, age);
        }
        self.puffs = puffs;
    }

    fn zones(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        let out = &mut buffers[ZONES];
        for fire in &known.now.healing_fires {
            let p = fire.position;
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let is_enemy = (fire.team != self.team) as u8 as f32;
            let full = 1.0 - fire.wait / HEALING_FIRE_SECONDS as f32;
            let color = [HEALING_FIRE, full, is_enemy, 1.0];
            push(
                out,
                flat(HEALING_FIRE_RADIUS),
                place,
                color,
                Vec3::ZERO,
                0.0,
            );
        }
        for zone in &known.now.zones {
            let height = self.ground.height(zone.position);
            let place = Vec3::new(zone.position.x, height, zone.position.y);
            let is_enemy = (zone.team != self.team) as u8 as f32;
            let kind = zone.kind as u8 as f32;
            if zone.kind == ZoneKind::LightWall {
                let across = zone.direction.perp();
                let facing = Vec3::new(zone.direction.x, 0.0, zone.direction.y);
                let along = Vec3::new(across.x, 0.0, across.y) * zone.radius;
                let axes = [along, Vec3::Y * LIGHT_HEIGHT, facing];
                let color = [is_enemy, zone.duration, seed(place), 0.0];
                push(
                    &mut buffers[WALLS],
                    axes,
                    place,
                    color,
                    Vec3::ZERO,
                    zone.age,
                );
                continue;
            }
            let color = [kind, saint_index(zone.by), is_enemy, zone.duration];
            let out = &mut buffers[ZONES];
            push(out, flat(zone.radius), place, color, Vec3::ZERO, zone.age);

            let (saint, motion) = match zone.kind {
                ZoneKind::Warning => (Kind::Kiln, Motion::Fall),
                ZoneKind::Hammer => (Kind::Kiln, Motion::Stand),
                ZoneKind::Lava => (Kind::Kiln, Motion::Hover),
                ZoneKind::Falling => (zone.by, Motion::Fall),
                ZoneKind::Mark => (Kind::Shrike, Motion::Fall),
                ZoneKind::Trap | ZoneKind::Mine => (Kind::Shrike, Motion::Stand),
                ZoneKind::Miracle => (Kind::Paragon, Motion::Hover),
                ZoneKind::Banner => (Kind::Paragon, Motion::Stand),
                ZoneKind::LightWall => continue,
                ZoneKind::Storm => (Kind::Tempest, Motion::Storm),
                ZoneKind::Ball => (Kind::Tempest, Motion::Hover),
                ZoneKind::Chain => (Kind::Tempest, Motion::Stand),
                // Each shell has its own zone too.
                ZoneKind::LastHour => (Kind::Toll, Motion::Stand),
                ZoneKind::Echo => (Kind::Toll, Motion::Hover),
                ZoneKind::Hive => (Kind::Brood, Motion::Hover),
                ZoneKind::Web => (Kind::Brood, Motion::Stand),
            };
            let code = spell_code(saint, motion);
            let color = [code, seed(place), is_enemy, zone.duration];
            let is_ball = zone.kind == ZoneKind::Ball;
            let middle = place + Vec3::Y * if is_ball { BALL_HEIGHT } else { 0.0 };
            let axes = uniform(if is_ball { 1.0 } else { zone.radius });
            push(
                &mut buffers[SPELLS],
                axes,
                middle,
                color,
                Vec3::ZERO,
                zone.age,
            );
            if is_ball {
                self.earth(known.now.tick, middle, zone.radius, 3, &mut buffers[SHOTS]);
            }
        }
    }

    /// Lightning from a ball into the ground around it.
    fn earth(&self, tick: u32, from: Vec3, reach: f32, count: u32, out: &mut Vec<f32>) {
        for k in 0..count {
            let moment = tick / FLICKER + k;
            let number = moment.wrapping_mul(31).wrapping_add(k * 7);
            let way = Vec2::from_angle(jitter(number) * PI) * reach;
            let p = Vec2::new(from.x, from.z) + way * (0.6 + 0.35 * jitter(number ^ 5));
            let to = Vec3::new(p.x, self.ground.height(p) + 0.1, p.y);
            bolt(out, from, to, 0.09, saint_glow(Kind::Tempest), number);
        }
    }

    fn shots(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        let tick = known.now.tick;
        let mut lights = Vec::new();
        let mut missiles = Vec::new();
        for shot in &known.now.shots {
            let is_friendly = shot.team == self.team;
            let glow = emission(is_friendly);
            let (place, velocity) = (shot.position.get(), shot.velocity.get());
            if attacks::draw_shot(shot.look, place, velocity, glow, tick, buffers) {
                continue;
            }
            let back = -velocity * DT;
            let ahead = velocity.normalize_or(Vec3::X);
            let side = ahead.cross(Vec3::Y).normalize_or(Vec3::Z);
            let out = &mut buffers[SHOTS];
            let mut piece = |from: Vec3, to: Vec3, width: f32, color: Vec3| {
                streak(out, place + from, place + to, width, color, back);
            };
            let (length, width, color) = match shot.look {
                Look::Bullet => {
                    tracer(&mut lights, place, velocity, (1.7, 0.10), glow * 1.3);
                    continue;
                }
                Look::Shell => {
                    tracer(&mut lights, place, velocity, (3.2, 0.24), glow * 1.5);
                    (0.34, 0.12, Vec3::new(2.4, 1.9, 1.2))
                }
                Look::Rocket => {
                    let axes = along(ahead, 0.46, 0.085);
                    missile(&mut missiles, axes, place, glow, back);
                    continue;
                }
                Look::Mortar => {
                    for rocket in salvo(place, velocity, tick) {
                        let axes = along(rocket.velocity, 0.58, 0.115);
                        let back = rocket.previous - rocket.place;
                        missile(&mut missiles, axes, rocket.place, glow, back);
                    }
                    continue;
                }
                Look::Slag | Look::Hook | Look::Lance => {
                    // Solid things, see `FLY` in the file of each saint. A light follows them.
                    let (saint, size, trail) = match shot.look {
                        Look::Slag => (Kind::Kiln, 1.25, (7.0, 1.0)),
                        Look::Hook => (Kind::Barrow, 1.2, (3.0, 0.5)),
                        _ => (Kind::Shrike, 1.3, (15.0, 1.1)),
                    };
                    let axes = [ahead, side.cross(ahead), side].map(|axis| axis * size);
                    let code = spell_code(saint, Motion::Fly);
                    let age = tick as f32 % 900.0 * DT;
                    let color = [code, seed(velocity), (!is_friendly) as u8 as f32, 0.0];
                    push(&mut buffers[SPELLS], axes, place, color, back, age);
                    let light = saint_glow(saint) * 0.4;
                    tracer(&mut lights, place, velocity, trail, light);
                    // The team is around it.
                    let (length, width) = trail;
                    let size = (length * 0.7, width * 1.5);
                    tracer(&mut lights, place, velocity, size, glow * 0.2);
                    continue;
                }
                Look::Judgement => (1.7, 0.42, glow * 1.2 + FIRE * 1.4),
                Look::Decree => {
                    // A row of banners shows the width of the hit.
                    let gold = saint_glow(Kind::Paragon);
                    for k in [-2.0_f32, -1.0, 1.0, 2.0] {
                        let foot = side * (k * 0.75) - ahead * (k.abs() * 0.8);
                        let low = foot - Vec3::Y * 1.2;
                        let high = foot + Vec3::Y * (1.6 - 0.3 * k.abs());
                        piece(low, high, 0.2, gold * 0.9);
                        piece(foot, foot - ahead * 2.2, 0.12, glow * 1.3);
                    }
                    piece(Vec3::Y * -1.4, Vec3::Y * 2.4, 0.3, gold * 1.2);
                    (2.6, 0.3, glow * 1.3 + gold * 0.4)
                }
                Look::Orb => {
                    let p = Vec2::new(place.x, place.z);
                    let ground = self.ground.height(p);
                    self.earth(tick, place - ahead, 2.6, 2, out);
                    let color = lightning(is_friendly);
                    for k in 0..2 {
                        // Lightning behind the ball.
                        let number = (tick / FLICKER).wrapping_mul(13) + k * 5;
                        let end = place - ahead * 3.6 + side * jitter(number) * 1.6;
                        bolt(out, place, end, 0.1, color * 0.7, number);
                    }
                    let spell = spell_code(Kind::Tempest, Motion::Hover);
                    let age = tick as f32 % 900.0 * DT;
                    let color = [spell, 0.0, 0.0, 0.0];
                    push(&mut buffers[SPELLS], uniform(1.0), place, color, back, age);
                    let below = Vec3::new(p.x, ground, p.y);
                    let light = [BALL_LIGHT, 0.0, 0.0, 1.0];
                    push(&mut buffers[ZONES], flat(3.4), below, light, back, 0.5);
                    continue;
                }
                // The attacks of commanders, see `attacks::draw_shot`.
                _ => continue,
            };
            piece(ahead * -length, ahead * length, width, color);
            if shot.look == Look::Judgement {
                let size = (length * 2.0 + 1.6, width * 1.9);
                tracer(&mut lights, place, velocity, size, color * 0.55);
            }
        }
        let out = &mut buffers[SHOTS];
        for beam in &known.now.beams {
            let is_friendly = beam.team == self.team;
            let (from, to) = (beam.from.get(), beam.to.get());
            let strength = 1.0 - beam.age as f32 / 5.0;
            let glow = emission(is_friendly);
            match beam.look {
                Look::Spark => {
                    let start = tick.wrapping_sub(beam.age as u32);
                    let number = (to.x * 91.0 + to.z * 57.0) as u32 + start * 17;
                    let number = number.wrapping_add(beam.age as u32 / FLICKER * 101);
                    let color = lightning(is_friendly) * (0.4 + 0.8 * strength);
                    bolt(
                        out,
                        from,
                        to,
                        beam.width * (0.4 + 0.6 * strength),
                        color,
                        number,
                    );
                }
                Look::Hook => {
                    // Flat and upright links alternate.
                    let way = to - from;
                    let count = (way.length() / 0.62).ceil().max(1.0);
                    let link = way / count;
                    for k in 0..count as u32 {
                        let start = from + link * k as f32;
                        let is_flat = k % 2 == 0;
                        // Ochre iron, and dark where a link stands upright.
                        let iron = Vec3::new(0.15, 0.095, 0.025);
                        let color = iron * if is_flat { 1.0 } else { 0.35 } + glow * 0.03;
                        let width = if is_flat { 0.19 } else { 0.12 };
                        streak(
                            out,
                            start - link * 0.15,
                            start + link * 1.15,
                            width,
                            color,
                            Vec3::ZERO,
                        );
                    }
                }
                Look::Lance => {
                    // The verdict: a bright center with two red lines.
                    let red = saint_glow(Kind::Shrike) * (0.4 + strength);
                    let side = (to - from).cross(Vec3::Y).normalize_or(Vec3::Z);
                    for way in [side, -side] {
                        let apart = way * (1.1 - 0.7 * strength);
                        streak(
                            out,
                            from + apart,
                            to,
                            beam.width * 0.35 * strength,
                            red,
                            Vec3::ZERO,
                        );
                    }
                    let color = glow * strength + red;
                    streak(out, from, to, beam.width * strength, color, Vec3::ZERO);
                }
                _ => {
                    // A bright thread in a wide glow, and it stings where it ends.
                    let way = to - from;
                    // The order of Paragon is golden, and the color of the team is only around it.
                    let core = match beam.look {
                        Look::Decree => saint_glow(Kind::Paragon) * 1.2,
                        _ => Vec3::splat(1.6),
                    };
                    let mut line = |width: f32, color: Vec3| {
                        let axes = along(way, way.length() * 0.5, width);
                        let color = [color.x, color.y, color.z, 1.0];
                        push(&mut lights, axes, from + way * 0.5, color, Vec3::ZERO, 0.0);
                    };
                    let around = match beam.look {
                        Look::Decree => core + glow * 0.4,
                        _ => glow * 1.8,
                    };
                    line(beam.width * (0.6 + 1.6 * strength), around * strength);
                    line(beam.width * 0.45, core * strength + glow * 0.6);
                }
            }
        }
        buffers[TRACERS].append(&mut lights);
        buffers[MISSILES].append(&mut missiles);
    }

    /// How far enemy bastions near our commander reach.
    fn reaches(&self, known: &Known, me: &PlayerView, out: &mut Vec<f32>) {
        const NEAR: f32 = 14.0;
        let range = Kind::Bastion
            .stats()
            .weapon
            .as_ref()
            .map_or(0.0, |w| w.range);
        let Some(commander) = me.commander.and_then(|id| known.unit(id)) else {
            return;
        };
        let p = commander.position.get();
        let siege = known.hero(commander.id).map_or(0.0, |hero| hero.charge);
        if commander.kind == Kind::Toll && siege > 0.0 {
            // How far the siege mode reaches.
            let stats = commander.kind.stats();
            let range = stats.weapon.as_ref().map_or(0.0, |weapon| weapon.range);
            let axes = flat(range * (1.0 + SIEGE_RANGE * siege) + stats.radius);
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let color = [SIEGE, siege, 0.0, 1.0];
            push(out, axes, place, color, Vec3::ZERO, 0.0);
        }
        for unit in &known.units {
            if unit.kind != Kind::Bastion || unit.team == self.team {
                continue;
            }
            let q = unit.position.get();
            let gap = p.distance(q) - range;
            let strength = (1.0 - gap / NEAR).clamp(0.0, 1.0);
            if strength > 0.0 {
                let radius = range + commander.kind.stats().radius;
                let axes = [Vec3::X * radius, Vec3::Y, Vec3::Z * radius];
                let place = Vec3::new(q.x, self.ground.height(q), q.y);
                let mut locks = known.now.locks.iter();
                let is_hunting =
                    locks.any(|l| l.bastion == unit.id && Some(l.victim) == me.commander);
                let color = [REACH, strength, is_hunting as u8 as f32, 1.0];
                push(out, axes, place, color, Vec3::ZERO, 0.0);
            }
        }
    }

    /// Light around commanders on their way home, which rises until they are gone.
    /// A circle on the ground fills up, and light winds up around the commander, faster and faster.
    fn recalls(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        const RIBBONS: u32 = 3;
        const PIECES: u32 = 11;
        for hero in &known.now.heroes {
            let Some(unit) = known.unit(hero.unit).filter(|_| hero.recall > 0.0) else {
                continue;
            };
            let p = unit.position.get();
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let is_enemy = (unit.team != self.team) as u8 as f32;
            let share = hero.recall;
            let circle = [RETURN, share, is_enemy, 1.0];
            push(
                &mut buffers[ZONES],
                flat(4.2),
                place,
                circle,
                Vec3::ZERO,
                0.0,
            );

            let light = emission(unit.team == self.team);
            let spent = share * RECALL_SECONDS;
            // The angle grows with the square of the time, so nothing jumps.
            let turn = spent * 1.2 + spent * spent * 0.55;
            let high = 1.5 + 6.5 * share;
            let out = &mut buffers[SHOTS];
            for ribbon in 0..RIBBONS {
                let point = |k: u32| {
                    let t = k as f32 / PIECES as f32;
                    let angle = ribbon as f32 / RIBBONS as f32 * TAU + turn + t * 3.4;
                    let wide = 4.0 - 0.9 * t - 0.4 * share;
                    place + Vec3::new(angle.cos() * wide, 0.15 + high * t, angle.sin() * wide)
                };
                for k in 0..PIECES {
                    let fade = 1.0 - k as f32 / PIECES as f32;
                    let color = light * (1.3 + 1.2 * share) * (0.4 + 0.6 * fade);
                    let width = (0.16 + 0.12 * share) * (0.35 + 0.65 * fade);
                    streak(out, point(k), point(k + 1), width, color, Vec3::ZERO);
                }
            }
            if share > 0.75 {
                // Shortly before the end, a ray comes down.
                let near = (share - 0.75) * 4.0;
                let top = place + Vec3::Y * 26.0;
                streak(
                    out,
                    place,
                    top,
                    0.35 * near * near,
                    light * near,
                    Vec3::ZERO,
                );
            }
        }
    }

    /// A glowing line from every bastion to the commander it shoots at.
    fn locks(&self, known: &Known, out: &mut Vec<f32>) {
        for lock in &known.now.locks {
            let (Some(bastion), Some(victim)) = (known.unit(lock.bastion), known.unit(lock.victim))
            else {
                continue;
            };
            let place = |unit: &UnitView, height: f32| {
                let p = unit.position.get();
                Vec3::new(p.x, self.ground.height(p) + height, p.y)
            };
            let lift = known.hero(lock.victim).map_or(0.0, |hero| hero.height);
            let (from, to) = (place(bastion, 7.0), place(victim, 2.3 + lift));
            let heat = lock.warmth as f32 / MAX_WARMTH as f32;
            let beat = (known.now.tick as f32 * DT * (9.0 + 14.0 * heat)).sin() * 0.5 + 0.5;
            let color = emission(bastion.team == self.team) * (0.35 + (0.4 + heat) * beat);
            let way = to - from;
            let axes = along(way, way.length() * 0.5, 0.035 + 0.05 * heat);
            let color = [color.x, color.y, color.z, 0.0];
            push(out, axes, from + way * 0.5, color, Vec3::ZERO, 0.0);
        }
    }

    /// Smoothed over time, so that the edge of the fog glides instead of jumping.
    fn fog(&mut self, known: &Known) -> Vec<u8> {
        let mut out = Vec::with_capacity(self.sight.len() * 2);
        let step = if self.is_first { 1.0 } else { 0.2 };
        for (cell, (sight, radar)) in self.sight.iter_mut().zip(&mut self.radar).enumerate() {
            let (sees, has_radar) = known.vision(cell);
            *sight += (sees as u8 as f32 - *sight) * step;
            *radar += (has_radar as u8 as f32 - *radar) * step;
            out.extend([(*sight * 255.0) as u8, (*radar * 255.0) as u8]);
        }
        out
    }
}

fn heard(known: &Known, me: &PlayerView, ground: &Ground, steps: &[Vec3]) -> Vec<(u8, Vec3, f32)> {
    const NEW: f32 = DT * 1.5;
    let effects = known.now.effects.iter();
    let effects = effects.filter(|effect| effect.age() < NEW && effect.kind != EffectKind::Ember);
    // The attacks of commanders have sounds of their own.
    let shooters = known.now.heroes.iter();
    let shooters = shooters.filter(|hero| hero.since_attack < NEW);
    let shooters = shooters.filter_map(|hero| Some(known.unit(hero.unit)?.position.get()));
    let shooters: Vec<Vec2> = shooters.collect();
    let is_plain = |effect: &&EffectView| {
        let at = effect.position.get();
        let is_near = |p: &Vec2| p.distance(Vec2::new(at.x, at.z)) < 2.0;
        effect.kind != EffectKind::Muzzle || !shooters.iter().any(is_near)
    };
    let effects = effects.filter(is_plain);
    let effects = effects.map(|e| {
        let place = e.position.get();
        if let Some(saint) = attacks::striker(e.kind) {
            let own = if attacks::is_mine(me, place) {
                OWN_HIT
            } else {
                0.0
            };
            return (COMMANDER_HIT, place, saint as u8 as f32 + own);
        }
        let (kind, size) = noise(e.kind);
        (kind as u8, e.position.get(), e.size() * size)
    });
    let heroes = known.now.heroes.iter().filter_map(|hero| {
        let unit = known.unit(hero.unit)?;
        let p = unit.position.get();
        let place = Vec3::new(p.x, ground.height(p), p.y);
        Some((hero, unit.kind as u8 as f32, place))
    });
    let attacks = heroes.clone();
    let attacks = attacks
        .filter(|(hero, _, _)| hero.since_attack < NEW)
        .map(|(_, kind, place)| (COMMANDER_SHOT, place, kind));
    let casts = heroes
        .filter(|(hero, _, _)| hero.since_cast == 1)
        .map(|(hero, kind, place)| (COMMANDER_CAST + hero.last_cast, place, kind));
    let steps = steps.iter().map(|&place| (GIANT_STEP, place, 1.0));
    effects.chain(attacks).chain(casts).chain(steps).collect()
}

fn wrap(angle: f32) -> f32 {
    (angle + PI).rem_euclid(TAU) - PI
}

fn square(p: Vec2) -> (i32, i32) {
    // Half of a meter: two units never stand this close to each other.
    ((p.x * 2.0).round() as i32, (p.y * 2.0).round() as i32)
}

struct Rocket {
    place: Vec3,
    previous: Vec3,
    velocity: Vec3,
}

/// The rockets of one artillery shot. The first one flies where the shot really is. The
/// others circle around it, and all come together at the launcher and at the target.
fn salvo(place: Vec3, velocity: Vec3, tick: u32) -> [Rocket; SALVO] {
    let ahead = Vec3::new(velocity.x, 0.0, velocity.z).normalize_or(Vec3::X);
    let side = ahead.cross(Vec3::Y);
    let at = |place: Vec3, tick: f32, k: usize| {
        if k == 0 {
            return place;
        }
        let turn = tick * 0.16 + k as f32 * TAU / (SALVO - 1) as f32;
        let wide = ((place.y - 1.4) * 0.2).clamp(0.10, 1.15);
        // Nor do they fly in one plane.
        let along = ahead * (0.7 * (k as f32 * 2.4).sin() * wide);
        place + (side * turn.cos() + Vec3::Y * turn.sin() * 0.7) * wide + along
    };
    let last = place - velocity * DT;
    std::array::from_fn(|k| {
        let now = at(place, tick as f32, k);
        let previous = at(last, tick as f32 - 1.0, k);
        Rocket {
            place: now,
            previous,
            velocity: now - previous,
        }
    })
}

fn missile(out: &mut Vec<f32>, axes: [Vec3; 3], place: Vec3, glow: Vec3, back: Vec3) {
    push(out, axes, place, [glow.x, glow.y, glow.z, 0.0], back, 0.0);
}

/// A line of light behind something fast. `size` is its length and half of its width.
pub(crate) fn tracer(
    out: &mut Vec<f32>,
    place: Vec3,
    velocity: Vec3,
    size: (f32, f32),
    color: Vec3,
) {
    let ahead = velocity.normalize_or(Vec3::X);
    let axes = along(ahead, size.0 * 0.5, size.1);
    let middle = place - ahead * (size.0 * 0.5 - size.1);
    let color = [color.x, color.y, color.z, 0.0];
    push(out, axes, middle, color, -velocity * DT, 0.0);
}

/// A thin line of light between two places.
pub(crate) fn streak(
    out: &mut Vec<f32>,
    from: Vec3,
    to: Vec3,
    width: f32,
    color: Vec3,
    back: Vec3,
) {
    let way = to - from;
    let axes = along(way, way.length() * 0.5, width);
    let color = [color.x, color.y, color.z, 0.0];
    push(out, axes, from + way * 0.5, color, back, 0.0);
}

/// Sparks that rise in a circle and go out.
fn rise(out: &mut Vec<f32>, at: Vec3, wide: f32, high: f32, t: f32, color: Vec3, seed: f32) {
    const COUNT: u32 = 14;
    for k in 0..COUNT {
        let own = jitter((seed * 977.0) as u32 ^ (k * 31)) * 0.5 + 0.5;
        let t = (t * (1.0 + own) - 0.25 * own).clamp(0.0, 1.0);
        let angle = k as f32 / COUNT as f32 * TAU + t * 1.6;
        let side = Vec3::new(angle.cos(), 0.0, angle.sin()) * wide * (0.35 + 0.5 * own);
        let from = at + side + Vec3::Y * high * t;
        let length = (0.3 + 0.9 * own) * (1.0 - t);
        let color = color * (1.3 - t);
        streak(
            out,
            from,
            from + Vec3::Y * length,
            0.09 * (1.0 - t),
            color,
            Vec3::ZERO,
        );
    }
}

/// Lightning: a line with corners and one short branch.
pub(crate) fn bolt(out: &mut Vec<f32>, from: Vec3, to: Vec3, width: f32, color: Vec3, seed: u32) {
    let way = to - from;
    let length = way.length();
    let count = (length / 1.5).clamp(3.0, 9.0) as u32;
    let side = way.cross(Vec3::Y).normalize_or(Vec3::X);
    let up = side.cross(way).normalize_or(Vec3::Y);
    let swing = (length * 0.09).min(1.1);
    let mut last = from;
    for k in 1..=count {
        let bend = |n: u32| jitter(seed.wrapping_add(k * 2 + n)) * swing;
        let mut next = from + way * (k as f32 / count as f32);
        if k < count {
            next += side * bend(0) + up * bend(1);
        }
        // The pieces overlap, because gaps at the corners must not show.
        let more = (next - last) * 0.12;
        streak(out, last - more, next + more, width, color, Vec3::ZERO);
        if k == count / 2 {
            let end = next + way / count as f32 + side * swing * 2.5 * jitter(seed ^ 77).signum();
            streak(out, next, end, width * 0.6, color * 0.8, Vec3::ZERO);
        }
        last = next;
    }
}

/// The color of lightning for each team.
fn lightning(is_friendly: bool) -> Vec3 {
    if is_friendly {
        Vec3::new(1.2, 0.95, 2.6)
    } else {
        Vec3::new(2.2, 0.55, 1.5)
    }
}

/// Smoke that rises from the stack of a building.
fn plume(tick: u32, top: Vec3, scale: f32, out: &mut Vec<f32>) {
    const PUFFS: usize = 6;
    let time = tick as f32 * DT + top.x * 0.37 + top.z * 0.73;
    for i in 0..PUFFS {
        let age = (time * 0.3 + i as f32 / PUFFS as f32).fract();
        let sway = (time * 0.8 + i as f32 * 2.1).sin() * 0.3;
        let place = top + Vec3::new((0.9 + sway) * age, age * 2.6, 0.3 * age) * scale;
        let color = [SMOKE, i as f32 / PUFFS as f32, 0.0, 1.0];
        let size = uniform((0.10 + age * 0.26) * scale);
        push(out, size, place, color, Vec3::ZERO, age);
    }
}

/// Two stacks on Kiln's back that smoke all the time, and glow when it is hot.
fn chimney_smoke(tick: u32, aim: f32, position: Vec3, back: Vec3, heat: f32, out: &mut Vec<f32>) {
    const PUFFS: usize = 10;
    let forward = Vec2::from_angle(aim);
    let side = Vec2::new(-forward.y, forward.x);
    let time = tick as f32 * DT;
    for i in 0..PUFFS {
        let age = (time * (0.5 + heat * 0.5) + i as f32 / PUFFS as f32).fract();
        let stack = if i % 2 == 0 { 0.82 } else { -0.82 };
        let sway = (time * 1.3 + i as f32 * 2.1).sin() * 0.25 * age;
        let at = forward * (-1.9 - age * 1.0) + side * (stack + sway);
        let place = position + Vec3::new(at.x, 5.85 + age * 2.8, at.y);
        let size = 0.16 + age * 0.42;
        let color = [SMOKE, i as f32 / PUFFS as f32, heat, 1.0];
        push(out, uniform(size), place, color, back, age);
    }
}
