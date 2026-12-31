//! Turns what the client knows about a tick into buffers that Godot only has to upload.

use godot::prelude::Vector3;
use hb_sim::glam::{Vec2, Vec3};
use hb_sim::view::{Known, PlayerView, StatsView, UnitView};
use hb_sim::{
    DT, EffectKind, FOUNTAIN_RADIUS, Ground, Kind, Look, MAX_WARMTH, SLEEPER_RADIUS, SleeperView,
    UnitId, VISION_CELL, climb, max_tier,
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
pub const BUFFERS: usize = SHOTS + 10;

const NOWHERE: u32 = u32::MAX;
const MAX_SCORCHES: usize = 700;
const SCORCH_SECONDS: f32 = 30.0;

/// The last picture in `icons.svg`; the others are in the order of `Kind`.
const BLIP_ICON: f32 = 31.0;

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
    /// Bastions that still stand: ours and theirs.
    pub bastions: [u8; 2],
    pub is_reclaiming: bool,
    /// Whether the Cores cannot be hurt, and when that is so again: ours and theirs.
    pub is_core_guarded: [bool; 2],
    pub guard_return: [Option<f32>; 2],
    pub is_broken: [bool; 2],
    /// Bastions that shoot at our commander, and how hot the hottest is, from 0 to 1.
    pub hunters: u8,
    pub stats: Vec<StatsView>,
    pub sleeper: Option<SleeperView>,
    pub dread: f32,
    /// Radar contacts.
    pub blips: Vec<Vec2>,
    /// What starts to make a noise in this tick: kind, place and size.
    pub heard: Vec<(u8, Vec3, f32)>,
}

/// Kind of noise for the attack of a commander, after those of `EffectKind`.
pub const COMMANDER_SHOT: u8 = 20;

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
    last: Option<UnitView>,
}

pub struct SnapshotMaker {
    ground: Arc<Ground>,
    team: u8,
    player: u8,
    /// Units that just died or went out of sight, still fading.
    fading: Vec<UnitView>,
    visible: Vec<UnitView>,
    /// By unit id.
    looks: Vec<Look3d>,
    sight: Vec<f32>,
    radar: Vec<f32>,
    scorches: VecDeque<Scorch>,
    /// Of both teams, if there are any.
    fountains: Vec<Vec2>,
}

/// Half a step in meters. The unit meshes use the same values.
fn stride(kind: Kind) -> f32 {
    match kind {
        _ if kind.is_commander() => 1.1,
        Kind::Bot => 0.3,
        Kind::AntiArmor => 0.35,
        Kind::Colossus => 1.2,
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
        Kind::RadarTower | Kind::Turret | Kind::RepairPad => 26.0,
        Kind::Factory => 34.0,
        Kind::Bastion => 38.0,
        Kind::Core => 60.0,
        // Commanders.
        _ => 46.0,
    }
}

fn emission(is_friendly: bool) -> Vec3 {
    if is_friendly {
        Vec3::new(0.12, 0.6, 1.5)
    } else {
        Vec3::new(1.6, 0.38, 0.06)
    }
}

/// `axes` are the scaled basis vectors; `motion` is the way back to the last tick.
fn push(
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
const FIRE: Vec3 = Vec3::new(1.7, 0.55, 0.08);
/// Scrap in flight, still warm.
const STEEL: Vec3 = Vec3::new(0.95, 0.72, 0.5);
/// Marks a puff from Kiln's chimneys, after the kinds of `EffectKind`.
const SMOKE: f32 = 9.0;

fn uniform(scale: f32) -> [Vec3; 3] {
    [Vec3::X * scale, Vec3::Y * scale, Vec3::Z * scale]
}

/// Axes of something long and thin that points along `direction`.
fn along(direction: Vec3, length: f32, width: f32) -> [Vec3; 3] {
    let x = direction.normalize_or(Vec3::X);
    let z = x.cross(Vec3::Y).normalize_or(Vec3::Z);
    [x * length, z.cross(x) * width, z * width]
}

impl SnapshotMaker {
    pub fn new(
        ground: Arc<Ground>,
        map_size: Vec2,
        fountains: Vec<Vec2>,
        team: u8,
        player: u8,
    ) -> Self {
        let columns = (map_size.x as usize).div_ceil(VISION_CELL);
        let cells = columns * (map_size.y as usize).div_ceil(VISION_CELL);
        Self {
            ground,
            team,
            player,
            fading: Vec::new(),
            visible: Vec::new(),
            looks: Vec::new(),
            sight: vec![0.0; cells],
            radar: vec![0.0; cells],
            scorches: VecDeque::new(),
            fountains,
        }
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
        let mut units = Vec::with_capacity(known.units.len());
        let highest = known.units.iter().map(|unit| unit.id).max();
        let mut by_id = vec![NOWHERE; highest.map_or(0, |id| id as usize + 1)];
        let mut big_icons = Vec::new();

        let gone = self.visible.iter();
        let gone = gone.filter(|unit| known.unit(unit.id).is_none()).copied();
        self.fading.extend(gone);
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

        shots(known, self.team, &mut buffers[SHOTS]);
        effects(known, self.team, &mut buffers);
        self.scorch(known, &mut buffers[SCORCHES]);
        self.zones(known, &mut buffers[ZONES]);
        self.reaches(known, me, &mut buffers[ZONES]);
        self.locks(known, &mut buffers[SHOTS]);
        self.recalls(known, &mut buffers[SHOTS]);
        self.wrecks(known, &mut buffers);

        let team = self.team as usize;
        fn swap<T: Copy>([west, east]: [T; 2], is_east: bool) -> [T; 2] {
            if is_east { [east, west] } else { [west, east] }
        }
        let commander = me.commander;
        let hero = commander.and_then(|id| known.hero(id));
        Snapshot {
            fog: self.fog(known),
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
            bastions,
            is_core_guarded: swap(known.now.is_core_guarded, team == 1),
            guard_return: swap(known.now.guard_return, team == 1),
            is_broken: swap(known.now.is_broken, team == 1),
            stats: known.stats.clone(),
            sleeper: known.now.sleeper,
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
            is_reclaiming: commander
                .is_some_and(|id| known.now.reclaiming.iter().any(|(unit, _)| *unit == id)),
            blips: known.now.blips.iter().map(|blip| blip.get()).collect(),
            heard: heard(known, &self.ground),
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
                last: None,
            };
            self.looks.resize(id as usize + 1, new);
        }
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
        look.phase = (look.phase + moved * PI / (2.0 * stride(kind))) % TAU;
        let walking = (moved / (stats.speed * DT * 0.4).max(1e-3)).min(1.0);
        look.walk += (walking - look.walk) * 0.3;
        let step = 0.2;
        look.reveal = (look.reveal + if is_visible { step } else { -step }).clamp(0.0, 1.0);

        let lift = if kind.flies() {
            climb(ground.height(q) + look.lift, ground.height(p)) - ground.height(p)
        } else {
            known.hero(id).map_or(0.0, |hero| hero.height)
        };
        let old_lift = std::mem::replace(&mut look.lift, lift);
        let position = Vec3::new(p.x, ground.height(p) + lift, p.y);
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
            let axes = [up.cross(z), up, z];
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
                    unit.tier.saturating_sub(1) as f32 / (max_tier(kind) - 1) as f32
                }
                None if unit.is_stoked => 0.6,
                None => 0.0,
            };
            let action = hero.map_or(0.0, |hero| (1.0 - hero.since_attack * 4.0).max(0.0));
            if kind == Kind::Kiln {
                let tick = known.now.tick;
                chimney_smoke(tick, unit.aim(), position, back, heat, &mut buffers[BURSTS]);
            }
            let grown = match unit.tier {
                // Cold works lie low.
                0 => 0.7,
                1 if kind.structure().is_some() => 0.8,
                2 => 0.87,
                3 => 0.94,
                _ => 1.0,
            };
            let shown = look.reveal * (0.25 + 0.75 * unit.built()) * grown;
            // Commanders get hit all the time, and still have to be recognized.
            let flash = unit.flash() * if kind.is_commander() { 0.3 } else { 1.0 };
            // Small numbers packed into one float; see `unit.gdshader`.
            let packed = (side as u32 & 1)
                | ((flash * 15.0) as u32) << 1
                | ((shown * 15.0) as u32) << 5
                | ((look.walk * 31.0) as u32) << 9
                | ((heat * 31.0) as u32) << 14
                | ((action * 15.0) as u32) << 19
                | (side as u32 >> 1) << 23;
            let (aim, old_aim) = (unit.aim(), last.aim());
            let turn = wrap(old_heading - heading);
            let relative = wrap(aim - heading);
            let relative_back = wrap(wrap(old_aim - old_heading) - relative);
            // The condition is in the hundreds, far beyond a full turn.
            let phase = look.phase + unit.condition as u8 as f32 * 100.0;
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
            let important = is_hero || matches!(kind, Kind::Colossus | Kind::Bastion | Kind::Core);
            let is_hurt = health < 1.0 && (selected || stats.radius >= 1.0);
            if is_visible && (important || is_hurt) {
                let top = position + Vec3::Y * (stats.height + if is_hero { 2.6 } else { 0.5 });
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
                        _ => pixels,
                    },
                    match kind {
                        _ if is_hero => 11.0,
                        Kind::Core => 11.0,
                        Kind::Colossus | Kind::Bastion => 7.0,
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
        if kind == Kind::Core && settings.models && known.now.is_core_guarded[unit.team as usize] {
            // Faint, or it would hide the Core all the time.
            let color = [(side == ENEMY) as u8 as f32, 0.12, 1.0, 0.0];
            let middle = position + Vec3::Y;
            push(
                &mut buffers[SHIELDS],
                uniform(9.5),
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
                if is_shared { OWN } else { side } as f32,
                kind as u8 as f32,
                icon_pixels(kind),
                selected as u8 as f32,
            ];
            let out = match kind {
                Kind::Colossus => big_icons,
                _ if kind.is_commander() => big_icons,
                _ if !kind.is_mobile() => big_icons,
                _ => &mut buffers[ICONS],
            };
            push(out, uniform(1.0), position, color, back, 0.0);
        }

        UnitState {
            id,
            kind,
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

    /// Debris, and the metal that flows from it to a commander.
    fn wrecks(&self, known: &Known, buffers: &mut [Vec<f32>; BUFFERS]) {
        for wreck in &known.wrecks {
            let p = wreck.position.get();
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let size = 0.45 + (wreck.metal as f32).sqrt() * 0.11;
            let (sin, cos) = (p.x * 7.3 + p.y * 3.1).sin_cos();
            let axes = [
                Vec3::new(cos, 0.0, sin) * size,
                Vec3::Y * size,
                Vec3::new(-sin, 0.0, cos) * size,
            ];
            push(&mut buffers[WRECKS], axes, place, [1.0; 4], Vec3::ZERO, 0.0);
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

    fn zones(&self, known: &Known, out: &mut Vec<f32>) {
        /// Kind of zone, after those of `ZoneKind` and the reach of bastions.
        const FOUNTAIN: f32 = 9.0;
        for (team, p) in self.fountains.iter().enumerate() {
            let place = Vec3::new(p.x, self.ground.height(*p), p.y);
            let axes = [
                Vec3::X * FOUNTAIN_RADIUS,
                Vec3::Y,
                Vec3::Z * FOUNTAIN_RADIUS,
            ];
            let is_enemy = (team != self.team as usize) as u8 as f32;
            let color = [FOUNTAIN, 0.0, is_enemy, 1.0];
            push(out, axes, place, color, Vec3::ZERO, 0.0);
        }
        if let Some(sleeper) = known.now.sleeper {
            /// Kind of zone, like above. The strength is how far it is claimed.
            const SLEEPER: f32 = 10.0;
            let p = sleeper.position;
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let axes = [Vec3::X * SLEEPER_RADIUS, Vec3::Y, Vec3::Z * SLEEPER_RADIUS];
            let is_enemy = (sleeper.team != self.team) as u8 as f32;
            // Asleep, its ring is dim.
            let claim = if sleeper.wait > 0.0 {
                -1.0
            } else {
                sleeper.claim
            };
            push(
                out,
                axes,
                place,
                [SLEEPER, claim, is_enemy, 1.0],
                Vec3::ZERO,
                0.0,
            );
        }
        for zone in &known.now.zones {
            let height = self.ground.height(zone.position);
            let place = Vec3::new(zone.position.x, height, zone.position.y);
            let axes = [Vec3::X * zone.radius, Vec3::Y, Vec3::Z * zone.radius];
            let is_enemy = (zone.team != self.team) as u8 as f32;
            let color = [zone.kind as u8 as f32, 0.0, is_enemy, zone.duration];
            push(out, axes, place, color, Vec3::ZERO, zone.age);
        }
    }

    /// How far enemy bastions near our commander reach.
    fn reaches(&self, known: &Known, me: &PlayerView, out: &mut Vec<f32>) {
        /// Kind of zone, after those of `ZoneKind`.
        const REACH: f32 = 8.0;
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
    fn recalls(&self, known: &Known, out: &mut Vec<f32>) {
        for hero in &known.now.heroes {
            let Some(unit) = known.unit(hero.unit).filter(|_| hero.recall > 0.0) else {
                continue;
            };
            let p = unit.position.get();
            let place = Vec3::new(p.x, self.ground.height(p), p.y);
            let color = emission(unit.team == self.team) * (0.5 + 1.2 * hero.recall);
            let time = known.now.tick as f32 * DT;
            for k in 0..6 {
                let angle = k as f32 / 6.0 * TAU + time * (1.0 + 3.0 * hero.recall);
                let height = 1.0 + 7.0 * hero.recall;
                let side = Vec3::new(angle.cos(), 0.0, angle.sin()) * 2.6;
                let axes = along(Vec3::Y, height * 0.5, 0.09);
                let color = [color.x, color.y, color.z, 0.0];
                let middle = place + side + Vec3::Y * height * 0.5;
                push(out, axes, middle, color, Vec3::ZERO, 0.0);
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
        for (cell, (sight, radar)) in self.sight.iter_mut().zip(&mut self.radar).enumerate() {
            let (sees, has_radar) = known.vision(cell);
            *sight += (sees as u8 as f32 - *sight) * 0.2;
            *radar += (has_radar as u8 as f32 - *radar) * 0.2;
            out.extend([(*sight * 255.0) as u8, (*radar * 255.0) as u8]);
        }
        out
    }
}

fn heard(known: &Known, ground: &Ground) -> Vec<(u8, Vec3, f32)> {
    const NEW: f32 = DT * 1.5;
    let effects = known.now.effects.iter();
    let effects = effects.filter(|effect| effect.age() < NEW && effect.kind != EffectKind::Ember);
    let effects = effects.map(|e| (e.kind as u8, e.position.get(), e.size()));
    let heroes = known.now.heroes.iter();
    let attacks = heroes
        .filter(|hero| hero.since_attack < NEW)
        .filter_map(|hero| {
            let p = known.unit(hero.unit)?.position.get();
            let place = Vec3::new(p.x, ground.height(p), p.y);
            Some((COMMANDER_SHOT, place, 1.0))
        });
    effects.chain(attacks).collect()
}

fn wrap(angle: f32) -> f32 {
    (angle + PI).rem_euclid(TAU) - PI
}

fn shots(known: &Known, team: u8, out: &mut Vec<f32>) {
    for shot in &known.now.shots {
        let glow = emission(shot.team == team);
        let (length, width, color) = match shot.look {
            Look::Bullet => (0.75, 0.07, glow * 1.5),
            Look::Shell => (0.8, 0.14, glow * 1.7),
            Look::Rocket => (1.1, 0.13, glow * 0.8 + Vec3::new(0.9, 0.6, 0.3)),
            Look::Mortar => (0.55, 0.26, glow * 1.6),
            Look::Ingot => (0.9, 0.3, FIRE * 1.3),
            Look::HotIngot => (1.3, 0.5, FIRE * 2.2),
            Look::Slag => (2.4, 1.2, FIRE * 2.0),
            Look::Scrap => (0.9, 0.42, STEEL),
            Look::Hook => (1.5, 0.6, STEEL * 1.4),
            Look::Thorn => (1.6, 0.16, glow * 1.8),
            Look::Lance => (4.5, 0.42, glow * 2.2),
            Look::Judgement => (2.6, 0.8, glow * 1.2 + FIRE * 1.4),
            Look::Verse => (1.2, 0.2, glow * 1.7 + FIRE * 0.4),
            Look::Decree => (3.4, 0.7, glow * 1.6 + FIRE * 0.7),
            Look::Spark => (1.8, 0.14, glow * 2.0 + Vec3::splat(0.4)),
            Look::Orb => (1.3, 1.3, glow * 1.8 + Vec3::splat(0.5)),
            Look::Bell => (1.2, 0.5, FIRE * 1.2 + STEEL * 0.5),
            Look::Sting => (1.0, 0.14, glow * 1.8),
        };
        let velocity = shot.velocity.get();
        let axes = along(velocity, length, width);
        let back = -velocity * DT;
        push(
            out,
            axes,
            shot.position.get(),
            [color.x, color.y, color.z, 0.0],
            back,
            0.0,
        );
    }
    for beam in &known.now.beams {
        let from = beam.from.get();
        let way = beam.to.get() - from;
        let strength = 1.0 - beam.age as f32 / 5.0;
        let color = emission(beam.team == team) * 2.6 * strength;
        let axes = along(way, way.length() * 0.5, beam.width * strength);
        let middle = from + way * 0.5;
        push(
            out,
            axes,
            middle,
            [color.x, color.y, color.z, 0.0],
            Vec3::ZERO,
            0.0,
        );
    }
}

fn effects(known: &Known, team: u8, buffers: &mut [Vec<f32>; BUFFERS]) {
    for effect in &known.now.effects {
        let (position, size, age) = (effect.position.get(), effect.size(), effect.age());
        let seed = (position.x * 12.99 + position.z * 78.23).fract();
        let color = [
            effect.kind as u8 as f32,
            seed,
            (effect.team != team) as u8 as f32,
            effect.kind.duration(),
        ];
        let is_ring = matches!(effect.kind, EffectKind::Stoke | EffectKind::Repair);
        let is_shock = is_ring || matches!(effect.kind, EffectKind::Eruption | EffectKind::Crash);
        if !is_ring {
            let axes = uniform(size);
            push(&mut buffers[BURSTS], axes, position, color, Vec3::ZERO, age);
        }
        if is_shock || size > 2.4 && age < 0.4 {
            let axes = uniform(if is_shock { size } else { size * 1.5 });
            push(&mut buffers[SHOCKS], axes, position, color, Vec3::ZERO, age);
        }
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
