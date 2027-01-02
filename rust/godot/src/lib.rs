//! Exposes the simulation to Godot. Map (x, y) is Godot (x, z).

mod attacks;
mod discord;
mod patterns;
mod scenery;
mod session;
mod snapshot;
mod terrain;

use godot::prelude::*;
use hb_net::{Channel, MAX_CHAT, Performance};
use hb_sim::catalog::{commander_facts, unit_facts};
use hb_sim::glam::Vec2;
use hb_sim::maps::WATER_LEVEL;
use hb_sim::maps::{SANCTUARY_FLOOR, SANCTUARY_RADIUS};
use hb_sim::view::Condition;
use hb_sim::{
    Ability, Aim, BASE_RADIUS, BUILD_RANGE, Boon, CANCEL_SECONDS, Choice, Command, DT, EffectKind,
    FORKS, FOUNTAIN_RADIUS, Kind, MARGIN, MAX_LEVEL, MAX_RANKS, Mode, Progress, RECALL_SECONDS,
    RELIGHT_SECONDS, REPAIR_RADIUS, SLEEPER_RADIUS, Slayer, Specialization, TeamRule, UnitId,
    VISION_CELL, Victim, building_distance, level_for, specializations,
};
use session::Running;
use snapshot::{ALLY, ENEMY, INSTANCE_FLOATS, OWN, Snapshot, UnitState, shade};
use std::sync::Arc;
use std::time::Instant;

struct HigherBar;

#[gdextension]
unsafe impl ExtensionLibrary for HigherBar {}

/// A match as this player sees it. Everything read here comes from the latest update of
/// the server; what the player's team does not see does not exist here.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
struct GameSim {
    running: Arc<Running>,
    snapshot: Arc<Snapshot>,
    /// Set by a film, which has a clock of its own.
    film_alpha: Option<f32>,
    scenery: [Vec<f32>; scenery::KINDS],
    terrain: VarArray,
    /// The map from above; see `terrain::picture`.
    picture: Vec<u8>,
}

impl GameSim {
    fn create(running: Arc<Running>) -> Gd<Self> {
        let layout = running.start.setup.map.layout();
        let ground = running.map.ground();
        Gd::from_object(Self {
            snapshot: running.latest(),
            film_alpha: None,
            scenery: scenery::place(layout, ground),
            terrain: terrain::mesh_arrays(layout, ground),
            picture: terrain::picture(layout, ground),
            running,
        })
    }

    fn team(&self) -> u8 {
        self.running.start.setup.seats[self.running.start.you as usize].team
    }

    fn mode(&self) -> Mode {
        self.running.start.setup.mode
    }

    /// Who a player is, for the interface.
    fn person(&self, player: u8) -> VarDictionary {
        let start = &self.running.start;
        let seat = &start.setup.seats[player as usize];
        let side = match seat.team == self.team() {
            _ if player == start.you => OWN,
            true => ALLY,
            false => ENEMY,
        };
        vdict! {
            "side": side as i64,
            "shade": shade(&start.setup, start.you, player) as i64,
            "kind": "commander",
            "commander": seat.commander as i64,
            "name": start.names[player as usize].as_str(),
            "is_bot": seat.bot.is_some(),
        }
    }

    fn upgrade_price(&self, unit: &UnitState) -> f32 {
        hb_sim::upgrade_price(unit.kind, unit.tier).unwrap_or(-1.0)
    }

    fn my_commander(&self) -> Kind {
        self.running.start.setup.seats[self.running.start.you as usize].commander
    }

    fn ability(&self, slot: i64) -> Ability {
        Ability::of(self.my_commander())[slot as usize]
    }
}

#[godot_api]
impl GameSim {
    #[constant]
    const AIM_LINE: i64 = Aim::Line as i64;
    #[constant]
    const AIM_DASH: i64 = Aim::Dash as i64;
    #[constant]
    const AIM_AROUND: i64 = Aim::Around as i64;
    #[constant]
    const AIM_AREA: i64 = Aim::Area as i64;
    #[constant]
    const AIM_LEAP: i64 = Aim::Leap as i64;
    #[constant]
    const AIM_WALL: i64 = Aim::Wall as i64;

    #[constant]
    const KILN: i64 = Kind::Kiln as i64;
    #[constant]
    const BARROW: i64 = Kind::Barrow as i64;
    #[constant]
    const SHRIKE: i64 = Kind::Shrike as i64;
    #[constant]
    const PARAGON: i64 = Kind::Paragon as i64;
    #[constant]
    const TEMPEST: i64 = Kind::Tempest as i64;
    #[constant]
    const TOLL: i64 = Kind::Toll as i64;
    #[constant]
    const BROOD: i64 = Kind::Brood as i64;
    #[constant]
    const DRONE: i64 = Kind::Drone as i64;
    #[constant]
    const WASP: i64 = Kind::Wasp as i64;
    #[constant]
    const BOT_WORKS: i64 = Kind::BotWorks as i64;
    #[constant]
    const TANK_WORKS: i64 = Kind::TankWorks as i64;
    #[constant]
    const AIR_WORKS: i64 = Kind::AirWorks as i64;
    #[constant]
    const BREAKER: i64 = Kind::Breaker as i64;
    #[constant]
    const WARDEN: i64 = Kind::Warden as i64;
    #[constant]
    const STOKER: i64 = Kind::Stoker as i64;
    #[constant]
    const CRUCIBLE: i64 = Kind::Crucible as i64;
    #[constant]
    const GHOUL: i64 = Kind::Ghoul as i64;
    #[constant]
    const GRAVEDIGGER: i64 = Kind::Gravedigger as i64;
    #[constant]
    const STALKER: i64 = Kind::Stalker as i64;
    #[constant]
    const FALCON: i64 = Kind::Falcon as i64;
    #[constant]
    const CHERUB: i64 = Kind::Cherub as i64;
    #[constant]
    const TEMPLAR: i64 = Kind::Templar as i64;
    #[constant]
    const COIL: i64 = Kind::Coil as i64;
    #[constant]
    const THUNDERHEAD: i64 = Kind::Thunderhead as i64;
    #[constant]
    const BOMBARD: i64 = Kind::Bombard as i64;
    #[constant]
    const SAPPER: i64 = Kind::Sapper as i64;
    #[constant]
    const HATCHERY: i64 = Kind::Hatchery as i64;
    #[constant]
    const WEAVER: i64 = Kind::Weaver as i64;
    #[constant]
    const SCRAP: i64 = Kind::Scrap as i64;
    #[constant]
    const SMITH: i64 = Kind::Smith as i64;
    #[constant]
    const GRAPNEL: i64 = Kind::Grapnel as i64;
    #[constant]
    const SOWER: i64 = Kind::Sower as i64;
    #[constant]
    const SERAPH: i64 = Kind::Seraph as i64;
    #[constant]
    const ZEPHYR: i64 = Kind::Zephyr as i64;
    #[constant]
    const RAMPART: i64 = Kind::Rampart as i64;
    #[constant]
    const LEECH: i64 = Kind::Leech as i64;
    #[constant]
    const BOT: i64 = Kind::Bot as i64;
    #[constant]
    const ANTI_ARMOR: i64 = Kind::AntiArmor as i64;
    #[constant]
    const TANK: i64 = Kind::Tank as i64;
    #[constant]
    const ARTILLERY: i64 = Kind::Artillery as i64;
    #[constant]
    const COLOSSUS: i64 = Kind::Colossus as i64;
    #[constant]
    const RADAR_TOWER: i64 = Kind::RadarTower as i64;
    #[constant]
    const TURRET: i64 = Kind::Turret as i64;
    #[constant]
    const REPAIR_PAD: i64 = Kind::RepairPad as i64;
    #[constant]
    const FACTORY: i64 = Kind::Factory as i64;
    #[constant]
    const BASTION: i64 = Kind::Bastion as i64;
    #[constant]
    const CORE: i64 = Kind::Core as i64;

    #[constant]
    const OWN: i64 = OWN as i64;
    #[constant]
    const ENEMY: i64 = ENEMY as i64;
    #[constant]
    const ALLY: i64 = ALLY as i64;

    /// Letters in one line of the chat.
    #[constant]
    const CHAT_LENGTH: i64 = MAX_CHAT as i64;

    // Buffers for `buffer_size` and `buffer`; unit kinds are buffers as well.
    #[constant]
    const SHOTS: i64 = snapshot::SHOTS as i64;
    #[constant]
    const BURSTS: i64 = snapshot::BURSTS as i64;
    #[constant]
    const SHOCKS: i64 = snapshot::SHOCKS as i64;
    #[constant]
    const RINGS: i64 = snapshot::RINGS as i64;
    #[constant]
    const BARS: i64 = snapshot::BARS as i64;
    #[constant]
    const ICONS: i64 = snapshot::ICONS as i64;
    #[constant]
    const SCORCHES: i64 = snapshot::SCORCHES as i64;
    #[constant]
    const ZONES: i64 = snapshot::ZONES as i64;
    #[constant]
    const SHIELDS: i64 = snapshot::SHIELDS as i64;
    #[constant]
    const WALLS: i64 = snapshot::WALLS as i64;
    #[constant]
    const WRECKS: i64 = snapshot::WRECKS as i64;
    /// Plus the kind of the unit.
    #[constant]
    const HUSKS: i64 = snapshot::HUSKS as i64;
    #[constant]
    const SPELLS: i64 = snapshot::SPELLS as i64;
    #[constant]
    const TRACERS: i64 = snapshot::TRACERS as i64;
    #[constant]
    const MISSILES: i64 = snapshot::MISSILES as i64;
    #[constant]
    const PUFFS: i64 = snapshot::PUFFS as i64;
    #[constant]
    const FLASHES: i64 = snapshot::FLASHES as i64;

    // Kinds of noises, see `heard`.
    #[constant]
    const EXPLOSION: i64 = EffectKind::Explosion as i64;
    #[constant]
    const DEATH: i64 = EffectKind::Death as i64;
    #[constant]
    const STOKE: i64 = EffectKind::Stoke as i64;
    #[constant]
    const MUZZLE: i64 = EffectKind::Muzzle as i64;
    #[constant]
    const ERUPTION: i64 = EffectKind::Eruption as i64;
    #[constant]
    const CRASH: i64 = EffectKind::Crash as i64;
    #[constant]
    const COMMANDER_SHOT: i64 = snapshot::COMMANDER_SHOT as i64;
    #[constant]
    const COMMANDER_CAST: i64 = snapshot::COMMANDER_CAST as i64;
    #[constant]
    const GIANT_STEP: i64 = snapshot::GIANT_STEP as i64;
    #[constant]
    const COMMANDER_HIT: i64 = snapshot::COMMANDER_HIT as i64;
    /// Added to the kind if the own commander hit.
    #[constant]
    const OWN_HIT: i64 = snapshot::OWN_HIT as i64;
    #[constant]
    const IMPACT: i64 = EffectKind::Impact as i64;

    #[constant]
    const PIPE: i64 = scenery::PIPE as i64;
    #[constant]
    const GIRDER: i64 = scenery::GIRDER as i64;
    #[constant]
    const CABLE: i64 = scenery::CABLE as i64;
    #[constant]
    const CHIPS: i64 = scenery::CHIPS as i64;
    #[constant]
    const CRYSTAL: i64 = scenery::CRYSTAL as i64;
    #[constant]
    const WORKS: i64 = scenery::WORKS as i64;

    /// Take over the latest tick. True if there was a new one.
    #[func]
    fn poll(&mut self) -> bool {
        let latest = self.running.latest();
        if Arc::ptr_eq(&latest, &self.snapshot) {
            return false;
        }
        self.snapshot = latest;
        true
    }

    /// How far rendering is between the previous tick (0) and the latest one (1).
    #[func]
    fn alpha(&self) -> f32 {
        if let Some(alpha) = self.film_alpha {
            return alpha;
        }
        let age = Instant::now().saturating_duration_since(self.snapshot.due);
        ((age.as_secs_f32() - self.snapshot.delay) / DT).clamp(0.0, 1.0)
    }

    /// For films, instead of the real time.
    #[func]
    fn set_alpha(&mut self, alpha: f32) {
        self.film_alpha = Some(alpha);
    }

    /// The latest tick that has arrived, also if `poll` has not taken it over yet.
    #[func]
    fn latest_tick(&self) -> i64 {
        self.running.latest().tick as i64
    }

    /// Time the server needed for the latest tick.
    #[func]
    fn step_milliseconds(&self) -> f32 {
        self.snapshot.step_ms
    }

    /// How much later updates are shown, because they arrive unevenly.
    #[func]
    fn delay_milliseconds(&self) -> f32 {
        self.snapshot.delay * 1e3
    }

    /// To the server and back, or -1 if that is not known yet.
    #[func]
    fn ping_milliseconds(&self) -> i64 {
        self.running.connection().ping.map_or(-1, i64::from)
    }

    /// How often the picture stood still because an update was late.
    #[func]
    fn stalls(&self) -> i64 {
        self.running.connection().stalls as i64
    }

    #[func]
    fn longest_stall_milliseconds(&self) -> i64 {
        self.running.connection().longest_stall.as_millis() as i64
    }

    /// Tells the server how well the game runs, see `PerformanceRecorder`. Each time replaces
    /// the one before.
    #[func]
    fn share_performance(&self, values: VarDictionary) {
        fn get<T: FromGodot>(values: &VarDictionary, name: &str) -> T {
            values.at(name).to()
        }
        let number = |name| get::<f64>(&values, name) as f32;
        let count = |name| get::<i64>(&values, name);
        let text = |name| get::<GString>(&values, name).to_string();
        let is = |name| get::<bool>(&values, name);
        self.running.share(Some(Performance {
            seconds: number("seconds"),
            frame_usual: number("frame_usual"),
            frame_slow: number("frame_slow"),
            hitches: count("hitches") as u32,
            buffer: number("buffer"),
            processor: text("processor"),
            graphics: text("graphics"),
            memory: count("memory") as u32,
            system: text("system"),
            width: count("width") as u16,
            height: count("height") as u16,
            is_fullscreen: is("is_fullscreen"),
            render_scale: number("render_scale"),
            antialiasing: count("antialiasing") as u8,
            shadows: count("shadows") as u8,
            frame_limit: count("frame_limit") as u16,
            has_vsync: is("has_vsync"),
        }));
    }

    /// The server forgets what this game has shared in this match.
    #[func]
    fn take_back_performance(&self) {
        self.running.share(None);
    }

    /// Seconds until the match begins, or 0. Everybody already sees the map.
    #[func]
    fn countdown(&self) -> f32 {
        let left = self
            .running
            .begins
            .saturating_duration_since(Instant::now());
        left.as_secs_f32()
    }

    /// What the own commander hit in this tick, for the numbers. Six numbers each: unit, place,
    /// damage, and 1 for an attack or 0 for an ability.
    #[func]
    fn hits(&self) -> PackedFloat32Array {
        let hits = self.snapshot.me.hits.iter();
        hits.flat_map(|hit| {
            let p = hit.place.get();
            [
                hit.unit as f32,
                p.x,
                p.y,
                p.z,
                hit.amount,
                hit.is_attack as u8 as f32,
            ]
        })
        .collect()
    }

    /// Since the start of the match.
    #[func]
    fn seconds(&self) -> f32 {
        self.snapshot.tick as f32 * DT
    }

    #[func]
    fn map_size(&self) -> Vector2 {
        to_godot(self.running.map.size())
    }

    /// Where the own units enter the game.
    #[func]
    fn base(&self) -> Vector2 {
        to_godot(self.running.map.base(self.team() as usize))
    }

    /// Place of the own (0) or the enemy (1) Core.
    #[func]
    fn core(&self, side: i64) -> Vector2 {
        let team = (self.team() as i64 ^ side) as usize;
        to_godot(self.running.map.core(team))
    }

    /// Remaining health from 0 to 1 of the own (0) or the enemy (1) Core.
    #[func]
    fn core_health(&self, side: i64) -> f32 {
        self.snapshot.cores[side as usize]
    }

    /// Players and bots in the own (0) or the enemy (1) team.
    #[func]
    fn team_size(&self, side: i64) -> i64 {
        let seats = self.running.start.setup.seats.iter();
        let is_own = side == OWN as i64;
        seats
            .filter(|seat| (seat.team == self.team()) == is_own)
            .count() as i64
    }

    #[func]
    fn has_factories(&self) -> bool {
        self.mode() == Mode::Rts
    }

    #[func]
    fn has_cores(&self) -> bool {
        self.mode() != Mode::Battle
    }

    /// 1 for victory, -1 for defeat, 0 while the match is running.
    #[func]
    fn result(&self) -> i64 {
        match self.snapshot.victory {
            Some(true) => 1,
            Some(false) => -1,
            None => 0,
        }
    }

    /// Where Oda, Bram and Ilse are in a mission; infinite for who is not there.
    #[func]
    fn friends(&self, alpha: f32) -> PackedVector3Array {
        let friends = self.snapshot.mission.friends.iter();
        let places = friends.map(|friend| {
            friend
                .and_then(|id| self.snapshot.unit(id))
                .map_or(Vector3::INF, |unit| {
                    unit.previous.lerp(unit.position, alpha)
                })
        });
        places.collect()
    }

    /// Number of the mission in the campaign, or -1 in an ordinary match.
    #[func]
    fn mission(&self) -> i64 {
        let mission = self.running.start.setup.mission;
        mission.map_or(-1, |mission| mission.id as i64)
    }

    /// Waves of a defense that have come so far.
    #[func]
    fn mission_wave(&self) -> i64 {
        self.snapshot.mission.wave as i64
    }

    #[func]
    fn mission_waves(&self) -> i64 {
        self.snapshot.mission.waves as i64
    }

    /// Whether the enemy saint of a mission has taken the field.
    #[func]
    fn has_saint_come(&self) -> bool {
        self.snapshot.mission.has_come
    }

    /// Health of the enemy saint of a mission from 0 to 1, or 0 while it is not there.
    #[func]
    fn saint_health(&self) -> f32 {
        self.snapshot.mission.saint
    }

    /// Bastions of the own (0) or the enemy (1) team that still stand.
    #[func]
    fn bastions(&self, side: i64) -> i64 {
        self.snapshot.bastions[side as usize] as i64
    }

    /// While its guards stand, the own (0) or the enemy (1) Core cannot be hurt.
    #[func]
    fn is_core_guarded(&self, side: i64) -> bool {
        self.snapshot.is_core_guarded[side as usize]
    }

    /// Whether a side has lost all bastions on a lane.
    #[func]
    fn is_broken(&self, side: i64) -> bool {
        self.snapshot.is_broken[side as usize]
    }

    /// Seconds until the Core has a guard again, or -1 if none will come.
    #[func]
    fn guard_return(&self, side: i64) -> f32 {
        self.snapshot.guard_return[side as usize].unwrap_or(-1.0)
    }

    /// What starts to make a noise in this tick. Five numbers each: kind (see
    /// `EffectKind`, `COMMANDER_SHOT` and `COMMANDER_CAST`), place and size; for commanders
    /// their kind instead of the size.
    #[func]
    fn heard(&self) -> PackedFloat32Array {
        let heard = self.snapshot.heard.iter();
        heard
            .flat_map(|&(kind, p, size)| [kind as f32, p.x, p.y, p.z, size])
            .collect()
    }

    #[func]
    fn minimap_size(&self) -> Vector2i {
        let (columns, rows) = terrain::picture_size(self.running.map.size());
        Vector2i::new(columns as i32, rows as i32)
    }

    /// The map from above with everything the player knows, as RGB pixels.
    #[func]
    fn minimap(&self) -> PackedByteArray {
        const COLORS: [[u8; 3]; 3] = [[90, 165, 255], [255, 85, 60], [45, 215, 195]];
        let step = terrain::PICTURE_STEP;
        let (columns, rows) = terrain::picture_size(self.running.map.size());
        let mut out = self.picture.clone();
        let cells = self.fog_size().x as usize;
        let scale = VISION_CELL / step;
        for (i, pixel) in out.chunks_exact_mut(3).enumerate() {
            let cell = (i / columns / scale) * cells + i % columns / scale;
            let sight = self.snapshot.fog[cell * 2] as u32;
            for part in pixel {
                *part = (*part as u32 * (115 + sight * 140 / 255) / 255) as u8;
            }
        }
        let mut dot = |x: f32, y: f32, size: i32, color: [u8; 3]| {
            let (x, y) = ((x as i32) / step as i32, (y as i32) / step as i32);
            for dy in 0..size {
                for dx in 0..size {
                    let (x, y) = (x + dx - size / 2, y + dy - size / 2);
                    if (0..columns as i32).contains(&x) && (0..rows as i32).contains(&y) {
                        let at = (y as usize * columns + x as usize) * 3;
                        out[at..at + 3].copy_from_slice(&color);
                    }
                }
            }
        };
        for blip in &self.snapshot.blips {
            dot(blip.x, blip.y, 2, [190, 60, 45]);
        }
        // Large things last, so that armies do not cover them.
        for is_large in [false, true] {
            for unit in &self.snapshot.units {
                let size = match unit.kind {
                    Kind::Core => 9,
                    _ if unit.kind.is_commander() => 7,
                    Kind::Colossus | Kind::Warden | Kind::Bastion | Kind::Factory => 5,
                    _ if unit.kind.is_mobile() => 2,
                    _ => 3,
                };
                if (size > 4) != is_large {
                    continue;
                }
                let (x, y) = (unit.position.x, unit.position.z);
                if is_large {
                    dot(x, y, size + 2, [12, 10, 12]);
                }
                let is_own_core = unit.kind == Kind::Core && unit.side == ALLY;
                let color = if is_own_core { OWN } else { unit.side };
                dot(x, y, size, COLORS[color as usize]);
            }
        }
        PackedByteArray::from(out)
    }

    /// Seconds until the next wave, or -1 if there are none.
    #[func]
    fn next_wave(&self) -> f32 {
        self.snapshot.next_wave.unwrap_or(-1.0)
    }

    /// In a match with rounds, how many have begun. Otherwise -1.
    #[func]
    fn round(&self) -> i64 {
        self.snapshot.round.map_or(-1, |round| round as i64)
    }

    #[func]
    fn terrain_arrays(&self) -> VarArray {
        self.terrain.clone()
    }

    /// Size of the texture that `fog_data` fills, in RG8 format: sight and radar.
    #[func]
    fn fog_size(&self) -> Vector2i {
        let cells = self.map_size() / VISION_CELL as f32;
        Vector2i::new(cells.x.ceil() as i32, cells.y.ceil() as i32)
    }

    #[func]
    fn fog_data(&self) -> PackedByteArray {
        PackedByteArray::from(self.snapshot.fog.as_slice())
    }

    /// Own units, without buildings.
    #[func]
    fn army_size(&self) -> i64 {
        self.snapshot.me.units as i64
    }

    /// The player's commander, or -1 while it is dead.
    #[func]
    fn commander(&self) -> i64 {
        self.snapshot.me.commander.map_or(-1, i64::from)
    }

    #[func]
    fn commander_health(&self) -> f32 {
        self.snapshot.commander_health
    }

    #[func]
    fn full_health(&self) -> f32 {
        self.snapshot.me.full_health
    }

    #[func]
    fn respawn_seconds(&self) -> f32 {
        self.snapshot.me.respawn
    }

    #[func]
    fn cooldown(&self, ability: i64) -> f32 {
        self.snapshot.me.cooldowns[ability as usize]
    }

    #[func]
    fn full_cooldown(&self, ability: i64) -> f32 {
        self.ability(ability).cooldown() * self.snapshot.me.progress.cooldown(ability as usize)
    }

    #[func]
    fn ability_range(&self, ability: i64) -> f32 {
        self.ability(ability).range()
    }

    #[func]
    fn ability_radius(&self, ability: i64) -> f32 {
        self.ability(ability).radius()
    }

    /// How an ability is aimed: one of the `AIM_` constants.
    #[func]
    fn ability_aim(&self, ability: i64) -> i64 {
        self.ability(ability).aim() as i64
    }

    /// Which commander the player chose.
    #[func]
    fn commander_kind(&self) -> i64 {
        self.my_commander() as i64
    }

    /// What the commander's passive has built up, from 0 to 1: heat, load, patience, ...
    #[func]
    fn charge(&self) -> f32 {
        self.snapshot.charge
    }

    /// How many bastions shoot at the commander right now.
    #[func]
    fn hunters(&self) -> i64 {
        self.snapshot.hunters as i64
    }

    /// How hot they are, from 0 to 1.
    #[func]
    fn dread(&self) -> f32 {
        self.snapshot.dread
    }

    #[func]
    fn is_melting_down(&self) -> bool {
        self.snapshot.is_melting_down
    }

    /// Shield in relation to full health.
    #[func]
    fn shield(&self) -> f32 {
        self.snapshot.shield
    }

    /// Heights of the terrain, one float per texel, covering the map and its margin.
    #[func]
    fn height_data(&self) -> PackedByteArray {
        let ground = self.running.map.ground();
        let bytes: Vec<u8> = ground
            .heights()
            .iter()
            .flat_map(|height| height.to_le_bytes())
            .collect();
        PackedByteArray::from(bytes)
    }

    /// See `terrain::land_data`, in RGBAF format and as large as the heights.
    #[func]
    fn land_data(&self) -> PackedByteArray {
        let layout = self.running.start.setup.map.layout();
        PackedByteArray::from(terrain::land_data(layout, self.running.map.ground()))
    }

    /// See `patterns::plates`, in RGBA8 format.
    #[func]
    fn plates_data() -> PackedByteArray {
        PackedByteArray::from(patterns::plates())
    }

    /// See `patterns::clouds`, in RGBA8 format.
    #[func]
    fn clouds_data() -> PackedByteArray {
        PackedByteArray::from(patterns::clouds())
    }

    #[func]
    fn height_size(&self) -> Vector2i {
        let (columns, rows) = self.running.map.ground().size();
        Vector2i::new(columns as i32, rows as i32)
    }

    /// How far the terrain goes on beyond the map.
    #[func]
    fn margin(&self) -> f32 {
        MARGIN as f32
    }

    #[func]
    fn water_level(&self) -> f32 {
        WATER_LEVEL
    }

    /// Transforms and colors for one kind of plant or stone, see `scenery.rs`.
    #[func]
    fn scenery(&self, kind: i64) -> PackedFloat32Array {
        PackedFloat32Array::from(self.scenery[kind as usize].as_slice())
    }

    #[func]
    fn unit_radius(&self, kind: i64) -> f32 {
        Kind::ALL[kind as usize].stats().radius
    }

    #[func]
    fn order_move(&self, ids: PackedInt32Array, target: Vector2, queue: bool, attack: bool) {
        self.running.send(Command::Move {
            ids: unit_ids(&ids),
            target: to_sim(target),
            queue,
            attack,
        });
    }

    #[func]
    fn order_attack(&self, ids: PackedInt32Array, target: i64) {
        self.running.send(Command::Attack {
            ids: unit_ids(&ids),
            target: target as UnitId,
        });
    }

    #[func]
    fn order_stop(&self, ids: PackedInt32Array) {
        self.running.send(Command::Stop {
            ids: unit_ids(&ids),
        });
    }

    #[func]
    fn cast(&self, ability: i64, target: Vector2) {
        self.running.send(Command::Cast {
            ability: self.ability(ability),
            target: to_sim(target),
        });
    }

    /// Spread units along a line that the player drew. With `attack`, they fight on the way.
    #[func]
    fn order_line(
        &self,
        ids: PackedInt32Array,
        points: PackedVector2Array,
        queue: bool,
        attack: bool,
    ) {
        self.running.send(Command::Line {
            ids: unit_ids(&ids),
            points: points.as_slice().iter().map(|&p| to_sim(p)).collect(),
            queue,
            attack,
        });
    }

    /// Where `order_line` would send the units: a MultiMesh buffer of transforms, turned
    /// the way each unit will face and scaled to its size.
    #[func]
    fn preview_line(
        &self,
        ids: PackedInt32Array,
        points: PackedVector2Array,
    ) -> PackedFloat32Array {
        let units: Vec<_> = unit_ids(&ids)
            .into_iter()
            .filter_map(|id| self.snapshot.unit(id))
            .filter(|unit| unit.kind.is_mobile())
            .map(|unit| (unit.kind, Vec2::new(unit.position.x, unit.position.z)))
            .collect();
        let points: Vec<Vec2> = points.as_slice().iter().map(|&p| to_sim(p)).collect();
        if units.is_empty() || points.is_empty() {
            return PackedFloat32Array::new();
        }
        let spots = hb_sim::along_line(&self.running.map, &points, &units);
        let buffer = spots.iter().zip(&units).flat_map(|(spot, (kind, _))| {
            let size = kind.stats().radius;
            let (x, z) = (spot.facing.x * size, spot.facing.y * size);
            let (p, y) = (
                spot.place,
                self.running.map.ground().height(spot.place) + 0.12,
            );
            [x, 0.0, -z, p.x, 0.0, size, 0.0, y, z, 0.0, x, p.y]
        });
        buffer.collect()
    }

    #[func]
    fn order_attack_area(&self, ids: PackedInt32Array, center: Vector2, radius: f32) {
        self.running.send(Command::AttackArea {
            ids: unit_ids(&ids),
            center: to_sim(center),
            radius,
        });
    }

    /// Have the commander build something; it walks there first if necessary.
    #[func]
    fn build(&self, kind: i64, at: Vector2) {
        self.running.send(Command::Build {
            kind: Kind::ALL[kind as usize],
            at: to_sim(at),
        });
    }

    /// Is there enough metal and free ground? Factories have to be near the Core.
    #[func]
    fn can_build(&self, kind: i64, at: Vector2) -> bool {
        let kind = Kind::ALL[kind as usize];
        let radius = kind.stats().radius;
        let at = to_sim(at);
        let core = self.running.map.core(self.team() as usize);
        let is_payable = self.cost(kind as i64) <= self.snapshot.me.metal;
        let is_allowed = !self.has_works()
            && match kind {
                Kind::Factory => self.has_factories() && at.distance(core) < BASE_RADIUS,
                _ => self.is_allowed(kind as i64),
            };
        is_allowed
            && is_payable
            && self.running.map.clearance_at(at).0 > radius + 0.3
            && !(self.has_cores()
                && [0, 1].iter().any(|&team| {
                    let fountain = self.running.map.fountain(team);
                    fountain.distance(at) < SANCTUARY_RADIUS + radius + 1.0
                }))
            && self
                .snapshot
                .units
                .iter()
                .filter(|unit| !unit.kind.is_mobile())
                .all(|unit| {
                    let place = Vec2::new(unit.position.x, unit.position.z);
                    place.distance(at) > building_distance(unit.kind, kind)
                })
    }

    /// Whether the rules of this match have this building at all.
    #[func]
    fn is_allowed(&self, kind: i64) -> bool {
        self.running
            .start
            .setup
            .rules
            .allow(Kind::ALL[kind as usize])
    }

    /// Level, price of the next one (-1 if there is none), and whether it is finished, of an
    /// own building. Empty for everything else.
    #[func]
    fn building(&self, id: i64) -> VarDictionary {
        let unit = self.snapshot.unit(id as UnitId);
        let Some(unit) = unit.filter(|unit| unit.side == OWN && unit.kind.structure().is_some())
        else {
            return VarDictionary::new();
        };
        vdict! {
            "kind": unit.kind as i64,
            "max_level": hb_sim::MAX_TIER as i64,
            "level": unit.tier as i64,
            "price": self.upgrade_price(unit),
            "built": unit.built,
        }
    }

    /// The own building of a kind that only exists once, or -1.
    #[func]
    fn find_building(&self, kind: i64) -> i64 {
        let units = self.snapshot.units.iter();
        let mut own = units.filter(|unit| unit.side == OWN && unit.kind as i64 == kind);
        own.next().map_or(-1, |unit| unit.id as i64)
    }

    /// The giant that commanders can wake: where, seconds until that is possible, how far
    /// someone is (0 to 1), and which side. Empty if there is none.
    #[func]
    fn sleeper(&self) -> VarDictionary {
        let Some(sleeper) = self.snapshot.sleeper else {
            return VarDictionary::new();
        };
        vdict! {
            "place": to_godot(sleeper.position),
            "wait": sleeper.wait,
            "claim": sleeper.claim,
            "side": (sleeper.team != self.team()) as i64,
        }
    }

    #[func]
    fn sleeper_radius(&self) -> f32 {
        SLEEPER_RADIUS
    }

    #[func]
    fn upgrade_building(&self, id: i64) {
        self.running.send(Command::UpgradeBuilding(id as UnitId));
    }

    /// Whether buildings can add units to the waves.
    #[func]
    fn has_works(&self) -> bool {
        self.mode() == Mode::Lanes
    }

    /// Known buildings with a fire in them: place on the map and kind. The buffers would not do,
    /// because they are empty when the view shows only icons.
    #[func]
    fn fires(&self) -> PackedVector3Array {
        let burns = |unit: &&snapshot::UnitState| {
            let is_lit = unit.built >= 1.0 && !(unit.kind.is_works() && unit.tier == 0);
            is_lit && (unit.kind == Kind::Bastion || unit.kind.structure().is_some())
        };
        let units = self.snapshot.units.iter().filter(burns);
        units
            .map(|unit| Vector3::new(unit.position.x, unit.position.z, unit.kind as u8 as f32))
            .collect()
    }

    /// The specialization of the player: 0 for none yet, then 1 to 3.
    #[func]
    fn specialization(&self) -> i64 {
        self.snapshot.me.specialization as i64
    }

    /// Seconds until a new specialization works.
    #[func]
    fn relight_seconds(&self) -> f32 {
        self.snapshot.me.relight
    }

    /// Seconds that every change costs.
    #[func]
    fn relight_time() -> i64 {
        RELIGHT_SECONDS as i64
    }

    /// Pick a specialization (0 to 2), or change it.
    #[func]
    fn specialize(&self, picked: i64) {
        self.running.send(Command::Specialize(picked as u8));
    }

    /// At each fork of the tree: 0 as long as it is open, then 1 or 2.
    #[func]
    fn choices(&self) -> PackedByteArray {
        PackedByteArray::from(self.snapshot.me.choices)
    }

    /// The first fork where the player can choose now, or -1.
    #[func]
    fn open_fork(&self) -> i64 {
        let me = &self.snapshot.me;
        let mut forks = me.choices.iter().zip(&FORKS);
        let open = forks.position(|(&choice, &level)| choice == 0 && me.progress.level >= level);
        open.filter(|_| self.has_works() && me.specialization > 0 && me.relight <= 0.0)
            .map_or(-1, |fork| fork as i64)
    }

    #[func]
    fn choose(&self, fork: i64, option: i64) {
        self.running.send(Command::Choose {
            fork: fork as u8,
            option: option as u8,
        });
    }

    #[func]
    fn fork_levels() -> PackedInt32Array {
        FORKS.iter().map(|&level| level as i32).collect()
    }

    #[func]
    fn needs_victim(&self, ability: i64) -> bool {
        self.ability(ability).needs_victim()
    }

    /// The player can use this ability a second time now, without another cooldown.
    #[func]
    fn has_second_use(&self, ability: i64) -> bool {
        self.snapshot.me.second_uses >> ability & 1 != 0
    }

    /// Whom an ability would pick at this place: where it stands, and its radius. Zero if there
    /// is nobody. The same choice as `World::find_victim`.
    #[func]
    fn victim(&self, ability: i64, at: Vector2) -> Vector3 {
        let ability = self.ability(ability);
        if !ability.needs_victim() {
            return Vector3::ZERO;
        }
        let id = self.commander();
        if id < 0 {
            return Vector3::ZERO;
        }
        let own = self.unit_position(id, 1.0);
        let own = Vec2::new(own.x, own.z);
        let at = own + (Vec2::new(at.x, at.y) - own).clamp_length_max(ability.range());
        let gap = |unit: &UnitState| {
            let p = unit.position;
            Vec2::new(p.x, p.z).distance(at) - unit.kind.stats().radius
        };
        let is_small = |unit: &UnitState| !unit.kind.is_commander() && !unit.kind.is_giant();
        let units = self.snapshot.units.iter();
        units
            .filter(|unit| unit.side == ENEMY && ability.can_pick(unit.kind))
            .filter(|unit| gap(unit) < ability.radius())
            .min_by(|a, b| {
                let order = is_small(a).cmp(&is_small(b));
                order.then(gap(a).total_cmp(&gap(b)))
            })
            .map_or(Vector3::ZERO, |unit| {
                let p = unit.position;
                Vector3::new(p.x, p.z, unit.kind.stats().radius)
            })
    }

    /// The three specializations of a saint, each with its `unit` and `forks`. A fork has two
    /// choices, each with `is_own` (only for that unit) and a list of effects with `boon`,
    /// `amount` and, for more units, `kind`.
    #[func]
    fn specializations(saint: i64) -> VarArray {
        let Some(&saint) = Kind::ALL.get(saint as usize) else {
            return VarArray::new();
        };
        let effect = |&(boon, amount): &(Boon, f32)| {
            let kind = match boon {
                Boon::Extra(kind) => kind as i64,
                _ => -1,
            };
            vdict! { "boon": boon.number() as i64, "amount": amount, "kind": kind }.to_variant()
        };
        let choice = |choice: &Choice| {
            let effects: VarArray = choice.boons.iter().map(effect).collect();
            vdict! {
                "is_own": choice.is_own,
                "effects": effects,
            }
            .to_variant()
        };
        let fork = |fork: [Choice; 2]| fork.iter().map(choice).collect::<VarArray>().to_variant();
        let one = |one: Specialization| {
            let forks: VarArray = one.forks.into_iter().map(fork).collect();
            vdict! { "unit": one.unit as i64, "forks": forks }.to_variant()
        };
        specializations(saint).into_iter().map(one).collect()
    }

    /// Minute from which on the Cores burn out.
    #[func]
    fn burnout_minute(&self) -> i64 {
        self.running.start.setup.rules.burnout_minute() as i64
    }

    /// Stop the match for a moment, or let it go on.
    #[func]
    fn set_pause(&self, wanted: bool) {
        self.running.set_pause(wanted);
    }

    /// Empty if the match does not stand still. Without an end, `seconds` is -1.
    #[func]
    fn pause(&self) -> VarDictionary {
        let Some((by, ends)) = self.running.pause() else {
            return VarDictionary::new();
        };
        let left = |ends: Instant| ends.saturating_duration_since(Instant::now()).as_secs_f32();
        let name = self.running.start.names.get(by as usize);
        vdict! {
            "name": name.map_or("", String::as_str),
            "is_own": by == self.running.start.you,
            "seconds": ends.map_or(-1.0, left),
        }
    }

    /// Write to the own team, or to everybody in the match.
    #[func]
    fn write(&self, is_team: bool, text: GString) {
        let channel = if is_team { Channel::Team } else { Channel::All };
        self.running.write(channel, text.to_string());
    }

    /// The lines of the chat since the last call: who wrote it, see `person`, with `text` and
    /// `is_team`.
    #[func]
    fn take_chat(&self) -> Array<VarDictionary> {
        let lines = self.running.take_chat().into_iter();
        let lines = lines.map(|line| {
            let mut entry = self.person(line.by);
            entry.set("text", line.text.as_str());
            entry.set("is_team", line.channel == Channel::Team);
            entry
        });
        lines.collect()
    }

    /// Take the commander home. It has to stand still until then.
    #[func]
    fn recall(&self) {
        self.running.send(Command::Recall);
    }

    /// Seconds until the commander is home, or 0.
    #[func]
    fn recall_left(&self) -> f32 {
        self.snapshot.me.recall
    }

    #[func]
    fn recall_seconds(&self) -> f32 {
        RECALL_SECONDS
    }

    /// Whether the commander attacks on its own while it stands around.
    #[func]
    fn set_auto_attack(&self, on: bool) {
        self.running.send(Command::AutoAttack(on));
    }

    /// How far the pavement and the land around a fountain reach.
    #[func]
    fn sanctuary_size(&self) -> Vector2 {
        Vector2::new(SANCTUARY_FLOOR, SANCTUARY_RADIUS)
    }

    /// Middle of the fountain of our (0) or the enemy team (1).
    #[func]
    fn fountain(&self, side: i64) -> Vector2 {
        let team = (self.team() as usize + side as usize) % 2;
        to_godot(self.running.map.fountain(team))
    }

    #[func]
    fn fountain_radius(&self) -> f32 {
        FOUNTAIN_RADIUS
    }

    /// How everyone is doing, updated once per second. `damage` is by ability (Q, W, E, R),
    /// attacks, drones and army.
    #[func]
    fn statistics(&self) -> Array<VarDictionary> {
        let start = &self.running.start;
        let rows = self.snapshot.stats.iter().enumerate();
        let rows = rows.map(|(player, stats)| {
            let seat = &start.setup.seats[player];
            let tally = &stats.tally;
            vdict! {
                "name": start.names[player].as_str(),
                "side": (seat.team != self.team()) as i64,
                "shade": shade(&start.setup, start.you, player as u8) as i64,
                "is_me": player == start.you as usize,
                "is_bot": seat.bot.is_some(),
                "commander": seat.commander as i64,
                "level": stats.level as i64,
                "reclaimed": stats.reclaimed,
                "kills": tally.kills as i64,
                "deaths": tally.deaths as i64,
                "assists": tally.assists as i64,
                "units": tally.units as i64,
                "bastions": tally.bastions as i64,
                "sleepers": tally.sleepers as i64,
                "casts": PackedInt32Array::from(tally.casts.map(i32::from)).to_variant(),
                "damage": PackedFloat32Array::from(tally.damage).to_variant(),
                "to_commanders": tally.to_commanders,
                "to_buildings": tally.to_buildings,
                "taken": tally.taken,
                "healed": tally.healed,
            }
        });
        rows.collect()
    }

    #[func]
    fn kill_count(&self) -> i64 {
        self.snapshot.kills.len() as i64
    }

    /// Commanders and bastions that fell, without the first `from`. `slayer` and `victim`
    /// are players, see `person`, or have only a `side` and a `kind`.
    #[func]
    fn kills(&self, from: i64) -> Array<VarDictionary> {
        let thing = |team: u8, kind: &str| {
            let side = (team != self.team()) as i64;
            vdict! { "side": side, "kind": kind }
        };
        let seats = &self.running.start.setup.seats;
        let kills = self.snapshot.kills.iter().skip(from as usize);
        let kills = kills.map(|kill| {
            let (victim, team) = match kill.victim {
                Victim::Commander(player) => (self.person(player), seats[player as usize].team),
                Victim::Bastion(team) => (thing(team, "bastion"), team),
            };
            let (slayer, part) = match kill.slayer {
                Slayer::Player { player, part } => (self.person(player), part as i64),
                Slayer::Bastion => (thing(1 - team, "bastion"), -1),
                Slayer::Army => (thing(1 - team, "army"), -1),
                Slayer::Sanctuary => (thing(1 - team, "sanctuary"), -1),
            };
            let helpers: Array<VarDictionary> = kill
                .helpers
                .iter()
                .map(|&player| self.person(player))
                .collect();
            vdict! {
                "victim": victim,
                "slayer": slayer,
                "part": part,
                "helpers": helpers,
                "combo": kill.combo as i64,
                "streak": kill.streak as i64,
                "ended": kill.ended as i64,
                "is_first": kill.is_first,
                "is_last": kill.is_last,
            }
        });
        kills.collect()
    }

    // Levels of the commander. They only change in Lanes matches.

    #[func]
    fn commander_level(&self) -> i64 {
        self.snapshot.me.progress.level as i64
    }

    #[func]
    fn max_level(&self) -> i64 {
        MAX_LEVEL as i64
    }

    /// How far it is to the next level, from 0 to 1.
    #[func]
    fn experience(&self) -> f32 {
        self.snapshot.me.progress.share()
    }

    #[func]
    fn rank(&self, ability: i64) -> i64 {
        self.snapshot.me.progress.ranks[ability as usize] as i64
    }

    #[func]
    fn max_rank(&self, ability: i64) -> i64 {
        MAX_RANKS[ability as usize] as i64
    }

    /// Level that the next rank of an ability needs, or 0 at its highest rank.
    #[func]
    fn learn_level(&self, ability: i64) -> i64 {
        let rank = self.rank(ability) as u8;
        level_for(ability as usize, rank).unwrap_or(0) as i64
    }

    #[func]
    fn can_learn(&self, ability: i64) -> bool {
        self.snapshot.me.progress.can_learn(ability as usize)
    }

    /// Spend a point on an ability.
    #[func]
    fn learn(&self, ability: i64) {
        self.running.send(Command::Learn(ability as u8));
    }

    /// The values of an ability at its rank: `name`, `unit`, `now`, and `next` for the next rank,
    /// or -1 if that changes nothing. An ability that is not learned has those of its first rank.
    #[func]
    fn ability_facts(&self, slot: i64) -> Array<VarDictionary> {
        let ability = self.ability(slot);
        let slot = slot as usize;
        let now = Progress {
            ranks: self.snapshot.me.progress.ranks.map(|rank| rank.max(1)),
            ..self.snapshot.me.progress
        };
        let mut next = now;
        let is_open = self.has_works() && self.rank(slot as i64) > 0;
        if is_open && now.ranks[slot] < MAX_RANKS[slot] {
            next.ranks[slot] += 1;
        }
        let cooldown = |progress: &Progress| ability.cooldown() * progress.cooldown(slot);
        let mut list = Array::new();
        list.push(&fact("Cooldown", "s", cooldown(&now), cooldown(&next)));
        if ability.range() > 0.0 {
            list.push(&fact("Range", "m", ability.range(), ability.range()));
        }
        let facts = commander_facts(self.my_commander()).map_or(&[][..], |all| all[slot + 2]);
        for one in facts {
            let value = |progress: &Progress| {
                let value = one.value * if one.grows { progress.power(slot) } else { 1.0 };
                // There is no half of a drone.
                match one.unit {
                    "drones" | "traps" => value.round(),
                    _ => value,
                }
            };
            list.push(&fact(one.name, one.unit, value(&now), value(&next)));
        }
        list
    }

    /// The values of the passive ability, like `ability_facts`.
    #[func]
    fn passive_facts(&self) -> Array<VarDictionary> {
        let facts = commander_facts(self.my_commander()).map_or(&[][..], |all| all[1]);
        let facts = facts.iter();
        facts
            .map(|one| fact(one.name, one.unit, one.value, one.value))
            .collect()
    }

    /// The values of a unit, like `ability_facts`.
    #[func]
    fn unit_facts(kind: i64) -> Array<VarDictionary> {
        let kind = Kind::ALL[kind as usize];
        let stats = kind.stats();
        let plain = |name, unit, value| fact(name, unit, value, value);
        let mut list = Array::new();
        list.push(&plain("Health", "", stats.health));
        list.push(&plain("Speed", "m/s", stats.speed));
        if let Some(weapon) = &stats.weapon {
            list.push(&plain("Damage", "", weapon.damage));
            list.push(&plain("Time between shots", "s", weapon.reload));
            list.push(&plain("Range", "m", weapon.range));
        }
        for one in unit_facts(kind) {
            list.push(&plain(one.name, one.unit, one.value));
        }
        list
    }

    /// What hurt the own commander in this tick. Four numbers each: damage, where it came from as
    /// a way of length 1 (or zero if nobody can tell), and a number from `WoundSource`.
    #[func]
    fn wounds(&self) -> PackedFloat32Array {
        let wounds = self.snapshot.me.wounds.iter();
        wounds
            .flat_map(|wound| {
                let way = wound.angle().map_or(Vec2::ZERO, Vec2::from_angle);
                [wound.amount, way.x, way.y, wound.source as u8 as f32]
            })
            .collect()
    }

    /// Commanders that are slow, held or weakened: where, which `Condition`, and the seconds that
    /// are left for the own one, or -1.
    #[func]
    fn conditions(&self, alpha: f32) -> Array<VarDictionary> {
        let units = self.snapshot.units.iter();
        let marked = units.filter(|unit| {
            let is_shown = !matches!(unit.condition, Condition::Normal | Condition::Cloaked);
            unit.kind.is_commander() && is_shown
        });
        let marked = marked.map(|unit| {
            let is_own = unit.side == OWN;
            let left = if is_own {
                self.snapshot.me.condition_left
            } else {
                -1.0
            };
            vdict! {
                "id": unit.id as i64,
                "position": unit.previous.lerp(unit.position, alpha),
                "condition": unit.condition as i64,
                "is_own": is_own,
                "seconds": left,
            }
        });
        marked.collect()
    }

    /// Metal for a building or a unit.
    #[func]
    fn cost(&self, kind: i64) -> f32 {
        let kind = Kind::ALL[kind as usize];
        let cost = kind.structure().or(kind.production());
        cost.map_or(0.0, |cost| cost.metal)
    }

    #[func]
    fn base_radius(&self) -> f32 {
        BASE_RADIUS
    }

    // Factories. Everything with a `factory` of -1 is for all of them.

    /// Own factories: id, progress, repeat, rally, queue (pairs of kind and count).
    #[func]
    fn factories(&self) -> Array<VarDictionary> {
        let factories = self.snapshot.me.factories.iter().map(|factory| {
            let queue: PackedInt32Array = factory
                .queue
                .iter()
                .flat_map(|&(kind, count)| [kind as i32, count as i32])
                .collect();
            vdict! {
                "id": factory.unit as i64,
                "progress": factory.progress,
                "repeat": factory.repeat,
                "rally": to_godot(factory.rally),
                "queue": queue,
            }
        });
        factories.collect()
    }

    /// Queue units, or take them back with a negative count.
    #[func]
    fn produce(&self, factory: i64, kind: i64, count: i64) {
        let factory = UnitId::try_from(factory).ok();
        let kind = Kind::ALL[kind as usize];
        let amount = count.unsigned_abs().min(200) as u8;
        self.running.send(if count > 0 {
            Command::Produce {
                factory,
                kind,
                count: amount,
            }
        } else {
            Command::Cancel {
                factory,
                kind,
                count: amount,
            }
        });
    }

    #[func]
    fn set_repeat(&self, factory: i64, repeat: bool) {
        let factory = UnitId::try_from(factory).ok();
        self.running.send(Command::Repeat { factory, repeat });
    }

    #[func]
    fn set_rally(&self, factories: PackedInt32Array, at: Vector2, attack: bool) {
        self.running.send(Command::Rally {
            factories: unit_ids(&factories),
            at: to_sim(at),
            attack,
        });
    }

    // The team's bank and Core.

    #[func]
    fn bank(&self) -> f32 {
        self.snapshot.me.bank
    }

    #[func]
    fn core_level(&self) -> i64 {
        self.snapshot.me.level as i64 + 1
    }

    /// Metal for the next level, or -1 at the highest one.
    #[func]
    fn upgrade_cost(&self) -> f32 {
        self.snapshot.me.upgrade_cost.unwrap_or(-1.0)
    }

    /// Seconds left to cancel an upgrade, or -1.
    #[func]
    fn upgrade_seconds(&self) -> f32 {
        self.snapshot.me.upgrade.unwrap_or(-1.0)
    }

    #[func]
    fn cancel_window(&self) -> f32 {
        CANCEL_SECONDS
    }

    #[func]
    fn upgrade_core(&self) {
        self.running.send(Command::Upgrade);
    }

    #[func]
    fn cancel_upgrade(&self) {
        self.running.send(Command::CancelUpgrade);
    }

    #[func]
    fn income(&self) -> f32 {
        self.snapshot.me.income
    }

    #[func]
    fn reclaimed(&self) -> f32 {
        self.snapshot.me.reclaimed
    }

    /// Reach of a building: weapon, radar or repair range.
    #[func]
    fn reach(&self, kind: i64) -> f32 {
        let kind = Kind::ALL[kind as usize];
        let stats = kind.stats();
        let siege = match kind {
            Kind::Toll => 1.0 + hb_sim::SIEGE_RANGE * self.snapshot.charge,
            _ => 1.0,
        };
        match kind {
            Kind::RepairPad => REPAIR_RADIUS,
            _ => stats
                .weapon
                .as_ref()
                .map_or(stats.radar, |weapon| weapon.range * siege),
        }
    }

    #[func]
    fn build_range(&self) -> f32 {
        BUILD_RANGE
    }

    #[func]
    fn metal(&self) -> f32 {
        self.snapshot.me.metal
    }

    /// Which buffers are filled from the next tick on.
    #[func]
    fn set_view(&self, models: bool, icons: bool) {
        self.running.change_settings(|settings| {
            settings.models = models;
            settings.icons = icons;
        });
    }

    #[func]
    fn set_selection(&self, ids: PackedInt32Array) {
        let selection = unit_ids(&ids).into_iter().collect();
        self.running
            .change_settings(|settings| settings.selection = selection);
    }

    #[func]
    fn ground_height(&self, at: Vector2) -> f32 {
        self.running.map.ground().height(to_sim(at))
    }

    /// Does the player see this unit?
    #[func]
    fn has_unit(&self, id: i64) -> bool {
        self.snapshot.unit(id as UnitId).is_some()
    }

    /// What a unit is, or -1 if the player does not see it.
    #[func]
    fn unit_kind(&self, id: i64) -> i64 {
        let unit = self.snapshot.unit(id as UnitId);
        unit.map_or(-1, |unit| unit.kind as i64)
    }

    /// Factors on the damage that a commander of this kind does and takes in team matches, or in
    /// duels with rounds.
    #[func]
    fn team_rule(kind: i64, in_rounds: bool) -> Vector2 {
        let kind = Kind::ALL[kind as usize];
        let rule = if in_rounds {
            TeamRule::in_rounds(kind)
        } else {
            TeamRule::of(kind)
        };
        Vector2::new(rule.dealt, rule.taken)
    }

    /// How far a commander of this kind reclaims wrecks.
    #[func]
    fn reclaim_radius(kind: i64) -> f32 {
        hb_sim::reclaim_radius(Kind::ALL[kind as usize])
    }

    /// The same for the own commander in this match, with what it gained.
    #[func]
    fn own_reclaim_radius(&self) -> f32 {
        self.snapshot.me.reach
    }

    /// Whether a wreck is in the reach of the own commander, or a few steps outside.
    #[func]
    fn is_wreck_near(&self) -> bool {
        self.snapshot.is_wreck_near
    }

    #[func]
    fn is_reclaiming(&self) -> bool {
        self.snapshot.is_reclaiming
    }

    /// Remaining health from 0 to 1, or -1 if the player does not see the unit.
    #[func]
    fn unit_health(&self, id: i64) -> f32 {
        let unit = self.snapshot.unit(id as UnitId);
        unit.map_or(-1.0, |unit| unit.health)
    }

    /// Names of the commanders in sight, except the own one: position, name and side.
    #[func]
    fn commander_names(&self, alpha: f32) -> Array<VarDictionary> {
        let units = self.snapshot.units.iter();
        let commanders = units.filter(|unit| unit.kind.is_commander() && unit.side != OWN);
        let names = commanders.map(|unit| {
            vdict! {
                "position": unit.previous.lerp(unit.position, alpha),
                "name": self.running.start.names[unit.owner as usize].as_str(),
                "side": unit.side as i64,
                "level": unit.level as i64,
            }
        });
        names.collect()
    }

    /// Rendered position of a unit, or the origin if the player does not see it.
    #[func]
    fn unit_position(&self, id: i64, alpha: f32) -> Vector3 {
        self.snapshot
            .unit(id as UnitId)
            .map_or(Vector3::ZERO, |unit| {
                unit.previous.lerp(unit.position, alpha)
            })
    }

    /// The given units without the dead ones.
    #[func]
    fn living(&self, ids: PackedInt32Array) -> PackedInt32Array {
        let ids = ids.as_slice().iter().copied();
        ids.filter(|&id| self.has_unit(id as i64)).collect()
    }

    /// Number of MultiMesh instances in a buffer.
    #[func]
    fn buffer_size(&self, buffer: i64) -> i64 {
        (self.snapshot.buffers[buffer as usize].len() / INSTANCE_FLOATS) as i64
    }

    /// MultiMesh buffer (transform, color, custom data), padded to `capacity` instances.
    #[func]
    fn buffer(&self, buffer: i64, capacity: i64) -> PackedFloat32Array {
        let data = &self.snapshot.buffers[buffer as usize];
        let mut out = PackedFloat32Array::new();
        out.resize(capacity as usize * INSTANCE_FLOATS);
        out.as_mut_slice()[..data.len()].copy_from_slice(data);
        out
    }

    /// Like `buffer_size`, but only instances whose place is in `area` on the map.
    #[func]
    fn buffer_size_in(&self, buffer: i64, area: Rect2) -> i64 {
        self.instances_in(buffer, area).count() as i64
    }

    /// Like `buffer`, but only instances whose place is in `area` on the map.
    #[func]
    fn buffer_in(&self, buffer: i64, area: Rect2, capacity: i64) -> PackedFloat32Array {
        let mut out = PackedFloat32Array::new();
        out.resize(capacity as usize * INSTANCE_FLOATS);
        let places = out.as_mut_slice().chunks_exact_mut(INSTANCE_FLOATS);
        for (place, instance) in places.zip(self.instances_in(buffer, area)) {
            place.copy_from_slice(instance);
        }
        out
    }

    /// Own units whose center is inside a screen rectangle; with a `kind` other than -1
    /// only those. Buildings only come along when asked for.
    #[func]
    fn units_in_rect(
        &self,
        view: Projection,
        screen: Vector2,
        rect: Rect2,
        kind: i64,
    ) -> PackedInt32Array {
        self.on_screen(view, screen)
            .filter(|&(unit, p)| unit.side == OWN && rect.contains_point(p))
            .filter(|(unit, _)| match kind {
                -1 => unit.kind.is_mobile(),
                _ => unit.kind as i64 == kind,
            })
            .map(|(unit, _)| unit.id as i32)
            .collect()
    }

    /// The unit of a side closest to a screen point within `reach` pixels, or -1.
    /// Large ones can be clicked anywhere.
    #[func]
    fn unit_at(
        &self,
        view: Projection,
        screen: Vector2,
        point: Vector2,
        reach: f32,
        side: i64,
    ) -> i64 {
        let ground = view * Vector4::new(0.0, 0.0, 0.0, 1.0);
        // Pixels per meter at a distance of one meter.
        let scale = (view * Vector4::new(0.0, 1.0, 0.0, 1.0) - ground).y.abs() * 0.5 * screen.y;
        self.on_screen(view, screen)
            .filter(|(unit, _)| unit.side as i64 == side)
            .map(|(unit, p)| {
                let q = unit.position;
                let clip = view * Vector4::new(q.x, q.y, q.z, 1.0);
                let size = unit.kind.stats().radius * scale / clip.w.max(0.1);
                // All of it counts, from the feet to the top, not only its middle.
                let feet = Vector2::new(
                    (clip.x / clip.w + 1.0) * 0.5 * screen.x,
                    (1.0 - clip.y / clip.w) * 0.5 * screen.y,
                );
                let up = (p - feet) * 2.0;
                let along = ((point - feet).dot(up) / up.length_squared().max(1.0)).clamp(0.0, 1.0);
                let closest = feet + up * along;
                (unit.id, (closest.distance_to(point) - size).max(0.0), size)
            })
            .filter(|&(_, d, _)| d < reach)
            // Small ones in front of large ones win.
            .min_by(|a, b| (a.1.total_cmp(&b.1)).then(a.2.total_cmp(&b.2)))
            .map_or(-1, |(id, ..)| id as i64)
    }

    /// Where a camera ray hits the ground, on the map.
    #[func]
    fn raycast_ground(&self, origin: Vector3, direction: Vector3) -> Vector2 {
        let hit = self.raycast(origin, direction);
        let size = self.map_size();
        Vector2::new(hit.x.clamp(0.0, size.x), hit.y.clamp(0.0, size.y))
    }

    /// The same, but it can be next to the map. So the direction to it stays right.
    #[func]
    fn raycast(&self, origin: Vector3, direction: Vector3) -> Vector2 {
        let height = |t: f32| {
            let p = origin + direction * t;
            p.y - self.running.map.ground().height(Vec2::new(p.x, p.z))
        };
        let (mut low, mut high) = (0.0, 0.0);
        while high < 1000.0 && height(high) > 0.0 {
            low = high;
            high += 1.0;
        }
        for _ in 0..12 {
            let middle = (low + high) * 0.5;
            if height(middle) > 0.0 {
                low = middle
            } else {
                high = middle
            }
        }
        let hit = origin + direction * high;
        Vector2::new(hit.x, hit.z)
    }
}

/// One value for a tooltip, see `GameSim::ability_facts`.
fn fact(name: &str, unit: &str, now: f32, next: f32) -> VarDictionary {
    let next = if next == now { -1.0 } else { next };
    vdict! { "name": name, "unit": unit, "now": now, "next": next }
}

impl GameSim {
    fn instances_in(&self, buffer: i64, area: Rect2) -> impl Iterator<Item = &[f32]> {
        let instances = self.snapshot.buffers[buffer as usize].chunks_exact(INSTANCE_FLOATS);
        // The transform is stored row by row, with the position at the end of each row.
        instances
            .filter(move |instance| area.contains_point(Vector2::new(instance[3], instance[11])))
    }

    fn on_screen(
        &self,
        view: Projection,
        screen: Vector2,
    ) -> impl Iterator<Item = (&UnitState, Vector2)> {
        self.snapshot.units.iter().filter_map(move |unit| {
            let p = unit.position;
            let middle = p.y + unit.kind.stats().height * 0.5;
            let clip = view * Vector4::new(p.x, middle, p.z, 1.0);
            (clip.w > 0.0).then(|| {
                let x = (clip.x / clip.w + 1.0) * 0.5 * screen.x;
                let y = (1.0 - clip.y / clip.w) * 0.5 * screen.y;
                (unit, Vector2::new(x, y))
            })
        })
    }
}

fn to_sim(v: Vector2) -> Vec2 {
    Vec2::new(v.x, v.y)
}

fn to_godot(v: Vec2) -> Vector2 {
    Vector2::new(v.x, v.y)
}

fn unit_ids(ids: &PackedInt32Array) -> Vec<UnitId> {
    ids.as_slice().iter().map(|&id| id as UnitId).collect()
}
