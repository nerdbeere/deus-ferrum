//! What one team knows about a tick, small enough to send over a network. This is where
//! the fog of war is applied: whatever a team must not know never leaves this file.

use crate::combat::{EffectKind, Look};
use crate::fountain::RECALL_SECONDS;
use crate::game::Match;
use crate::healing_fire::HealingFireView;
use crate::hero::{Ability, ZoneKind};
use crate::kills::Kill;
use crate::kinds::Kind;
use crate::mission::MissionView;
use crate::progress::Progress;
use crate::stats::Tally;
use crate::status::Status;
use crate::tree::FORKS;
use crate::world::{DT, UnitId, World};
use glam::{Vec2, Vec3};
use serde::{Deserialize, Serialize};
use std::f32::consts::PI;
use std::sync::Arc;

/// Centimeters.
#[derive(Clone, Copy, PartialEq, Default, Debug, Serialize, Deserialize)]
pub struct Spot2(u16, u16);

impl Spot2 {
    fn new(p: Vec2) -> Self {
        Self((p.x * 100.0).round() as u16, (p.y * 100.0).round() as u16)
    }

    pub fn get(self) -> Vec2 {
        Vec2::new(self.0 as f32, self.1 as f32) * 0.01
    }
}

/// Centimeters.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Spot3(i32, i16, i32);

impl Spot3 {
    pub(crate) fn new(p: Vec3) -> Self {
        let round = |v: f32| (v * 100.0).round();
        Self(round(p.x) as i32, round(p.y) as i16, round(p.z) as i32)
    }

    pub fn get(self) -> Vec3 {
        Vec3::new(self.0 as f32, self.1 as f32, self.2 as f32) * 0.01
    }
}

fn pack_angle(angle: f32) -> i16 {
    (crate::world::wrap_angle(angle) / PI * 32767.0) as i16
}

pub fn unpack_angle(angle: i16) -> f32 {
    angle as f32 / 32767.0 * PI
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct UnitView {
    pub id: UnitId,
    pub kind: Kind,
    pub team: u8,
    pub owner: u8,
    pub position: Spot2,
    heading: i16,
    aim: i16,
    health: u8,
    /// How far a building is, and how recently the unit was hit, in 15ths.
    built: u8,
    flash: u8,
    pub is_stoked: bool,
    pub condition: Condition,
    /// Level of a building, starting at 1.
    pub tier: u8,
    /// Player whose army it belongs to, or `NO_PATRON`.
    pub patron: u8,
}

/// The most important thing that is going on with a unit, as far as it can be seen.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Condition {
    Normal,
    /// Only its own team, and whoever is very close, gets to see it.
    Cloaked,
    /// Protected: takes less damage.
    Walled,
    Branded,
    Slowed,
    Rooted,
    Stunned,
    Poisoned,
}

impl Condition {
    const ALL: [Condition; 8] = [
        Condition::Normal,
        Condition::Cloaked,
        Condition::Walled,
        Condition::Branded,
        Condition::Slowed,
        Condition::Rooted,
        Condition::Stunned,
        Condition::Poisoned,
    ];

    /// Seconds until the unit at this index has another one.
    fn seconds_left(world: &World, i: usize) -> f32 {
        let status = match Self::of(world, i) {
            Condition::Stunned => Status::Stunned,
            Condition::Rooted => Status::Rooted,
            Condition::Poisoned => Status::Poisoned,
            Condition::Walled => Status::Plated,
            Condition::Branded => Status::Branded,
            Condition::Slowed => Status::Slowed,
            Condition::Normal | Condition::Cloaked => return 0.0,
        };
        world.units[i].status.ticks_left(status, world.tick) as f32 * DT
    }

    /// Of the unit at this index.
    fn of(world: &World, i: usize) -> Self {
        let has = |status| world.units[i].status.has(status, world.tick);
        if world.is_cloaked_at(i) {
            Condition::Cloaked
        } else if has(Status::Stunned) {
            Condition::Stunned
        } else if has(Status::Rooted) {
            Condition::Rooted
        } else if has(Status::Poisoned) {
            Condition::Poisoned
        } else if has(Status::Plated) {
            Condition::Walled
        } else if has(Status::Branded) {
            Condition::Branded
        } else if has(Status::Slowed) {
            Condition::Slowed
        } else {
            Condition::Normal
        }
    }
}

/// For units of no player's army.
pub const NO_PATRON: u8 = u8::MAX;

/// `UnitView` as plain numbers, for packing: the first four change evenly while it moves.
pub const UNIT_WORDS: usize = 10;

impl UnitView {
    pub fn to_words(&self) -> [u16; UNIT_WORDS] {
        [
            self.position.0,
            self.position.1,
            self.heading as u16,
            self.aim as u16,
            self.health as u16,
            self.flash as u16,
            self.condition as u16 | (self.patron as u16) << 8,
            self.kind as u16,
            self.team as u16 | (self.owner as u16) << 8,
            self.built as u16 | (self.is_stoked as u16) << 8 | (self.tier as u16) << 9,
        ]
    }

    /// `None` if this never came from `to_words`.
    pub fn from_words(id: UnitId, words: [u16; UNIT_WORDS]) -> Option<Self> {
        let [
            x,
            y,
            heading,
            aim,
            health,
            flash,
            condition,
            kind,
            side,
            state,
        ] = words;
        Some(Self {
            id,
            kind: *Kind::ALL.get(kind as usize)?,
            team: side as u8,
            owner: (side >> 8) as u8,
            position: Spot2(x, y),
            heading: heading as i16,
            aim: aim as i16,
            health: health as u8,
            built: state as u8,
            flash: flash as u8,
            is_stoked: state >> 8 & 1 != 0,
            condition: *Condition::ALL.get(condition as u8 as usize)?,
            patron: (condition >> 8) as u8,
            tier: (state >> 9) as u8,
        })
    }
}

impl UnitView {
    /// The unit at this index. All units are looked at in each tick, so nothing in here may
    /// search for them by their ids.
    fn new(world: &World, i: usize) -> Self {
        let (unit, body) = (&world.units[i], &world.bodies[i]);
        // At least a sliver, so that nobody looks dead before being dead.
        let health = (unit.health / world.full_health(i) * 255.0).ceil() as u8;
        let since_hit = (world.tick - unit.last_hit.min(world.tick)) as f32 * DT;
        let seconds = body.kind.structure().map_or(1.0, |s| s.seconds);
        let built = 1.0 - (unit.build_left / seconds).clamp(0.0, 1.0);
        Self {
            id: world.ids[i],
            kind: body.kind,
            team: body.team,
            owner: body.owner,
            position: Spot2::new(world.position[i]),
            heading: pack_angle(world.heading[i]),
            aim: pack_angle(unit.gun.aim),
            health,
            built: (built * 15.0) as u8,
            flash: ((1.0 - since_hit * 6.0).max(0.0) * 15.0) as u8,
            is_stoked: unit.status.has(Status::Stoked, world.tick),
            condition: Condition::of(world, i),
            patron: unit.patron,
            tier: unit.tier,
        }
    }

    pub fn heading(&self) -> f32 {
        unpack_angle(self.heading)
    }

    pub fn aim(&self) -> f32 {
        unpack_angle(self.aim)
    }

    /// From 0 to 1.
    pub fn health(&self) -> f32 {
        self.health as f32 / 255.0
    }

    pub fn built(&self) -> f32 {
        self.built as f32 / 15.0
    }

    pub fn flash(&self) -> f32 {
        self.flash as f32 / 15.0
    }
}

/// The special state of a commander that can be seen from outside.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct HeroView {
    pub unit: UnitId,
    /// From 0 to 1: what its passive has built up.
    pub charge: f32,
    /// In relation to full health.
    pub shield: f32,
    pub is_melting_down: bool,
    pub since_attack: f32,
    /// From 0 to 15: how far the windup of its next attack is. 0 without one.
    pub windup: u8,
    /// Ticks since it used an ability, and which one. Enough for its gesture.
    pub since_cast: u8,
    pub last_cast: u8,
    /// Above the ground, while it leaps.
    pub height: f32,
    pub level: u8,
    /// How far it is with its way home, from 0 to 1.
    pub recall: f32,
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct ShotView {
    pub look: Look,
    pub team: u8,
    pub position: Spot3,
    /// Centimeters per second.
    pub velocity: Spot3,
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct BeamView {
    pub look: Look,
    pub team: u8,
    pub from: Spot3,
    pub to: Spot3,
    pub width: f32,
    /// In ticks.
    pub age: u8,
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct EffectView {
    pub kind: EffectKind,
    pub team: u8,
    pub position: Spot3,
    size: u16,
    /// In ticks.
    age: u8,
}

impl EffectView {
    pub fn size(&self) -> f32 {
        self.size as f32 * 0.01
    }

    /// Seconds.
    pub fn age(&self) -> f32 {
        self.age as f32 * DT
    }
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct ZoneView {
    pub kind: ZoneKind,
    /// The commander that made it.
    pub by: Kind,
    pub team: u8,
    pub position: Vec2,
    pub radius: f32,
    /// Of a wall: where it faces.
    pub direction: Vec2,
    pub age: f32,
    pub duration: f32,
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct WreckView {
    pub position: Spot2,
    /// Whole metal.
    pub metal: u16,
}

/// A bastion that shoots at a commander.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct LockView {
    pub bastion: UnitId,
    pub victim: UnitId,
    /// Up to `MAX_WARMTH`.
    pub warmth: u8,
}

/// How a player is doing, for everyone to see.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct StatsView {
    pub level: u8,
    pub reclaimed: f32,
    pub tally: Tally,
}

/// What changed for a team since the last update.
#[derive(Clone, PartialEq, Debug, Default, Serialize, Deserialize)]
pub struct TeamUpdate {
    pub tick: u32,
    pub step_ms: f32,
    /// New units, and those that are different now.
    pub units: Vec<UnitView>,
    /// Dead or out of sight.
    pub gone: Vec<UnitId>,
    /// All the following lists are complete.
    pub blips: Vec<Spot2>,
    pub heroes: Vec<HeroView>,
    pub shots: Vec<ShotView>,
    pub beams: Vec<BeamView>,
    pub effects: Vec<EffectView>,
    pub zones: Vec<ZoneView>,
    /// Ramparts, and the radius of their domes.
    pub domes: Vec<(UnitId, f32)>,
    pub locks: Vec<LockView>,
    /// Commander that reclaims, and the wreck.
    pub reclaiming: Vec<(UnitId, Spot2)>,
    /// Of all players, once per second.
    pub stats: Option<Vec<StatsView>>,
    /// Only now and then.
    pub wrecks: Option<Vec<WreckView>>,
    /// Two bits per vision cell, sight and radar. Only if it changed.
    pub fog: Option<Vec<u8>>,
    pub winner: Option<u8>,
    /// Seconds until the next wave. `None` while the waves of a round fight.
    pub next_wave: Option<f32>,
    /// See `Match::round`.
    pub round: Option<u32>,
    /// Per team: whether its Core cannot be hurt, and otherwise the seconds until that
    /// is so again.
    pub is_core_guarded: [bool; 2],
    pub guard_return: [Option<f32>; 2],
    pub is_broken: [bool; 2],
    pub healing_fires: Vec<HealingFireView>,
    pub mission: Option<MissionView>,
    /// Since the last update.
    pub kills: Vec<Kill>,
}

#[derive(Clone, PartialEq, Debug, Default, Serialize, Deserialize)]
pub struct FactoryView {
    pub unit: UnitId,
    /// Runs of the same kind.
    pub queue: Vec<(Kind, u8)>,
    pub progress: f32,
    pub repeat: bool,
    pub rally: Vec2,
    pub rally_attack: bool,
}

/// What only the player knows.
#[derive(Clone, PartialEq, Debug, Default, Serialize, Deserialize)]
pub struct PlayerView {
    pub commander: Option<UnitId>,
    pub respawn: f32,
    pub cooldowns: [f32; 4],
    pub metal: f32,
    pub income: f32,
    pub reclaimed: f32,
    pub units: u16,
    pub bank: f32,
    pub level: u8,
    pub upgrade_cost: Option<f32>,
    /// Seconds left to cancel.
    pub upgrade: Option<f32>,
    pub factories: Vec<FactoryView>,
    pub progress: Progress,
    /// Of the commander, whether it is alive or not.
    pub full_health: f32,
    /// How far it reclaims wrecks.
    pub reach: f32,
    /// Seconds until the commander is home, or 0.
    pub recall: f32,
    /// 0 for none yet, then 1 to 3.
    pub specialization: u8,
    /// Seconds until a new one works.
    pub relight: f32,
    /// At each fork of the tree: 0 as long as it is open, then 1 or 2.
    pub choices: [u8; FORKS.len()],
    /// One bit for each ability that waits for its second use.
    pub second_uses: u8,
    /// What the commander attacks, and what it hit in this tick: the hardest hits first.
    pub target: Option<UnitId>,
    pub hits: Vec<Hit>,
    /// What hurt the commander in this tick.
    pub wounds: Vec<Wound>,
    /// Seconds until the status ends that others see on the commander, see `Condition`.
    pub condition_left: f32,
}

/// Damage that a commander did to one unit, to show it as a number.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Hit {
    pub unit: UnitId,
    /// Above the head of the unit.
    pub place: Spot3,
    pub amount: f32,
    /// Not by an ability.
    pub is_attack: bool,
}

/// Damage that the own commander took in this tick, from one kind of attacker.
#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Wound {
    pub amount: f32,
    pub source: WoundSource,
    /// Where it came from. `None` for burning ground, or if nobody can tell.
    angle: Option<i16>,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum WoundSource {
    Commander,
    Bastion,
    Army,
    Other,
}

impl Wound {
    pub(crate) fn new(amount: f32, source: WoundSource, way: Option<Vec2>) -> Self {
        Self {
            amount,
            source,
            angle: way.map(|way| pack_angle(way.to_angle())),
        }
    }

    pub fn angle(&self) -> Option<f32> {
        self.angle.map(unpack_angle)
    }
}

/// More numbers at once would hide the fight.
const MOST_HITS: usize = 5;

impl PlayerView {
    pub fn new(world: &World, player: usize) -> Self {
        let me = &world.players[player];
        let team = &world.teams[me.team as usize];
        let factories = world.factories.iter();
        Self {
            commander: me.commander,
            respawn: world.respawn_seconds(player).unwrap_or(0.0),
            cooldowns: world.cooldowns(player),
            metal: me.metal,
            income: me.income,
            reclaimed: me.reclaimed,
            reach: world.reclaim_reach(player),
            units: world
                .bodies
                .iter()
                .filter(|b| b.owner as usize == player && b.kind.is_mobile())
                .count() as u16,
            bank: team.bank,
            level: team.level as u8,
            upgrade_cost: world.upgrade_cost(me.team as usize),
            upgrade: team.upgrade,
            progress: me.progress,
            recall: me.hero.recall,
            full_health: me.hero.kind.stats().health * me.progress.health(),
            specialization: me.path.specialization,
            relight: world.relight_seconds(player),
            choices: me.path.choices,
            second_uses: Ability::of(me.hero.kind)
                .into_iter()
                .filter(|&ability| world.can_use_again(player, ability))
                .map(|ability| 1 << ability.slot())
                .sum(),
            target: world.attacked_by(player),
            hits: world.hits_of(player, MOST_HITS),
            wounds: world.wounds_of(player),
            condition_left: me
                .commander
                .and_then(|id| world.find(id))
                .map_or(0.0, |i| Condition::seconds_left(world, i)),
            factories: factories
                .filter(|f| f.owner as usize == player)
                .map(|f| {
                    let mut queue: Vec<(Kind, u8)> = Vec::new();
                    for &kind in &f.queue {
                        match queue.last_mut() {
                            Some((last, count)) if *last == kind && *count < u8::MAX => *count += 1,
                            _ => queue.push((kind, 1)),
                        }
                    }
                    FactoryView {
                        unit: f.unit,
                        queue,
                        progress: f.progress,
                        repeat: f.repeat,
                        rally: f.rally,
                        rally_attack: f.rally_attack,
                    }
                })
                .collect(),
        }
    }
}

/// Makes the updates for one team, and remembers what it already knows.
pub struct Observer {
    team: usize,
    round: u32,
    /// By unit id: round in which it was last visible, and what was sent.
    known: Vec<Option<(u32, UnitView)>>,
    visible: Vec<UnitId>,
    fog: Vec<u8>,
    /// How many were sent.
    kills: usize,
}

const WRECK_INTERVAL: u32 = 6;
const STATS_INTERVAL: u32 = 30;

impl Observer {
    pub fn new(team: usize) -> Self {
        Self {
            team,
            round: 0,
            known: Vec::new(),
            visible: Vec::new(),
            fog: Vec::new(),
            kills: 0,
        }
    }

    pub fn observe(&mut self, game: &Match, step_ms: f32) -> TeamUpdate {
        let world = &game.world;
        let has_fog = game.setup().fog;
        let team = self.team;
        self.round += 1;
        let mut update = TeamUpdate {
            tick: world.tick(),
            step_ms,
            winner: game.winner(),
            next_wave: game.next_wave(),
            round: game.round(),
            is_core_guarded: [0, 1].map(|team| world.is_core_guarded(team)),
            guard_return: [0, 1].map(|team| game.guard_return(team)),
            is_broken: [0, 1].map(|team| world.is_broken(team)),
            healing_fires: world.healing_fires().collect(),
            mission: game.mission(),
            kills: world.kills()[self.kills..].to_vec(),
            ..TeamUpdate::default()
        };
        self.kills = world.kills().len();

        let mut visible = Vec::with_capacity(self.visible.len());
        for (i, &id) in world.ids().iter().enumerate() {
            let can_hide = has_fog || world.is_cloaked_at(i);
            if can_hide && world.known[i].seen & (1 << team) == 0 {
                if world.known[i].radar & (1 << team) != 0 {
                    let edge = world.map().size();
                    let place = world.radar_position(id).clamp(Vec2::ZERO, edge);
                    update.blips.push(Spot2::new(place));
                }
                continue;
            }
            let unit = UnitView::new(world, i);
            if self.known.len() <= id as usize {
                self.known.resize(id as usize + 1, None);
            }
            let known = &mut self.known[id as usize];
            if *known != Some((self.round - 1, unit)) {
                update.units.push(unit);
            }
            *known = Some((self.round, unit));
            visible.push(id);
        }
        for &id in &self.visible {
            if self.known[id as usize].is_some_and(|(round, _)| round != self.round) {
                update.gone.push(id);
                self.known[id as usize] = None;
            }
        }
        self.visible = visible;

        let vision = world.vision();
        let sees = |p: Vec2| !has_fog || vision.sees(team, vision.cell_at(p));
        let sees_high = |p: Vec3| sees(Vec2::new(p.x, p.z));
        for (player, state) in world.players.iter().enumerate() {
            if let Some(unit) = state.commander
                && (!has_fog && !world.is_cloaked(unit) || world.is_seen(team, unit))
            {
                update.heroes.push(HeroView {
                    unit,
                    charge: world.charge(player),
                    shield: world.shield(player) / world.full_health(world.slot(unit)),
                    level: world.progress(player).level,
                    recall: match world.recall_seconds(player) {
                        0.0 => 0.0,
                        left => 1.0 - left / RECALL_SECONDS,
                    },
                    is_melting_down: world.is_melting_down(player),
                    since_attack: world.since_actions(player).1.min(10.0),
                    windup: (world.windup(player) * 15.0).ceil() as u8,
                    since_cast: (world.since_actions(player).0 / DT).round().min(255.0) as u8,
                    last_cast: world.last_cast(player),
                    height: world.leap_height(player),
                });
            }
        }
        for &(player, wreck) in world.reclaiming() {
            if let Some(unit) = world.commander(player as usize)
                && (!has_fog && !world.is_cloaked(unit) || world.is_seen(team, unit))
            {
                update.reclaiming.push((unit, Spot2::new(wreck)));
            }
        }
        update.locks = world
            .locks()
            .filter(|lock| !has_fog || world.is_seen(team, lock.victim))
            .map(|lock| LockView {
                bastion: lock.bastion,
                victim: lock.victim,
                warmth: lock.warmth,
            })
            .collect();
        let shots = world.projectiles().iter().chain(world.ability_shots());
        update.shots = shots
            .filter(|shot| shot.team as usize == team || sees_high(shot.position))
            .map(|shot| ShotView {
                look: shot.look,
                team: shot.team,
                position: Spot3::new(shot.position),
                velocity: Spot3::new((shot.position - shot.previous) / DT),
            })
            .collect();
        let beams = world.beams().iter();
        update.beams = beams
            .filter(|beam| sees_high(beam.from) || sees_high(beam.to))
            .map(|beam| BeamView {
                look: beam.look,
                team: beam.team,
                from: Spot3::new(beam.from),
                to: Spot3::new(beam.to),
                width: beam.width,
                age: beam.age,
            })
            .collect();
        let effects = world.effects().iter();
        update.effects = effects
            .filter(|effect| sees_high(effect.position))
            .map(|effect| EffectView {
                kind: effect.kind,
                team: effect.team,
                position: Spot3::new(effect.position),
                size: (effect.size * 100.0) as u16,
                age: (effect.age / DT).round() as u8,
            })
            .collect();
        update.domes = (0..world.bodies.len())
            .filter(|&i| world.bodies[i].kind == Kind::Rampart)
            .filter(|&i| !has_fog || world.known[i].seen & (1 << team) != 0)
            .map(|i| (world.ids()[i], world.dome_radius(i)))
            .collect();
        let zones = world.zones().iter();
        update.zones = zones
            .filter(|zone| {
                let is_hidden = zone.kind == ZoneKind::Mine;
                zone.team as usize == team || !is_hidden && sees(zone.position)
            })
            .map(|zone| ZoneView {
                kind: zone.kind,
                by: world.players[zone.owner as usize].hero.kind,
                team: zone.team,
                position: zone.position,
                radius: zone.radius,
                direction: zone.direction,
                age: zone.age,
                duration: zone.duration,
            })
            .collect();
        if self.round % STATS_INTERVAL == 1 || game.winner().is_some() {
            let stats = (0..game.setup().seats.len()).map(|player| StatsView {
                level: world.progress(player).level,
                reclaimed: world.players[player].reclaimed,
                tally: *world.tally(player),
            });
            update.stats = Some(stats.collect());
        }
        if self.round % WRECK_INTERVAL == 1 {
            let wrecks = world.wrecks().iter();
            let seen = wrecks.filter(|wreck| sees(wreck.position));
            update.wrecks = Some(
                seen.map(|wreck| WreckView {
                    position: Spot2::new(wreck.position),
                    metal: wreck.metal.ceil() as u16,
                })
                .collect(),
            );
        }

        let cells = vision.columns * vision.rows;
        let mut fog = vec![0u8; cells.div_ceil(4)];
        for cell in 0..cells {
            let sight = !has_fog || vision.sees(team, cell);
            let bits = sight as u8 | (vision.has_radar(team, cell) as u8) << 1;
            fog[cell / 4] |= bits << (cell % 4 * 2);
        }
        if fog != self.fog {
            update.fog = Some(fog.clone());
            self.fog = fog;
        }
        update
    }
}

const NOWHERE: u32 = u32::MAX;

/// Everything a client knows, put together from the updates.
#[derive(Default)]
pub struct Known {
    pub units: Vec<UnitView>,
    /// Index into `units` by id, or `NOWHERE`.
    by_id: Vec<u32>,
    pub wrecks: Vec<WreckView>,
    pub stats: Vec<StatsView>,
    /// All of the match.
    pub kills: Arc<Vec<Kill>>,
    pub fog: Vec<u8>,
    /// The latest update, without the parts above.
    pub now: TeamUpdate,
}

impl Known {
    pub fn unit(&self, id: UnitId) -> Option<&UnitView> {
        let index = *self.by_id.get(id as usize)?;
        (index != NOWHERE).then(|| &self.units[index as usize])
    }

    pub fn hero(&self, id: UnitId) -> Option<&HeroView> {
        self.now.heroes.iter().find(|hero| hero.unit == id)
    }

    pub fn apply(&mut self, mut update: TeamUpdate) {
        for unit in update.units.drain(..) {
            let id = unit.id as usize;
            if self.by_id.len() <= id {
                self.by_id.resize(id + 1, NOWHERE);
            }
            if self.by_id[id] == NOWHERE {
                self.by_id[id] = self.units.len() as u32;
                self.units.push(unit);
            } else {
                self.units[self.by_id[id] as usize] = unit;
            }
        }
        for id in update.gone.drain(..) {
            let index = std::mem::replace(&mut self.by_id[id as usize], NOWHERE);
            self.units.swap_remove(index as usize);
            if let Some(moved) = self.units.get(index as usize) {
                self.by_id[moved.id as usize] = index;
            }
        }
        if let Some(wrecks) = update.wrecks.take() {
            self.wrecks = wrecks;
        }
        if let Some(stats) = update.stats.take() {
            self.stats = stats;
        }
        // After a new beginning, the server sends the old ones again.
        for kill in update.kills.drain(..) {
            if kill.number as usize == self.kills.len() {
                Arc::make_mut(&mut self.kills).push(kill);
            }
        }
        if let Some(fog) = update.fog.take() {
            self.fog = fog;
        }
        self.now = update;
    }

    /// Sight and radar of a vision cell.
    pub fn vision(&self, cell: usize) -> (bool, bool) {
        let bits = self.fog.get(cell / 4).copied().unwrap_or(0) >> (cell % 4 * 2);
        (bits & 1 != 0, bits & 2 != 0)
    }
}
