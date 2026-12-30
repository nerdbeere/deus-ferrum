//! A match: how it starts, what players may do, and what each mode adds to the world.

use crate::battle::Battle;
use crate::bot::{Bot, closest_lane};
use crate::hero::Ability;
use crate::kinds::Kind;
use crate::maps::MapId;
use crate::world::{TICK_RATE, UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Mode {
    /// Players build factories and command every unit.
    Rts,
    /// Units arrive in waves and march down the lanes on their own.
    Lanes,
    /// Endless battle with thousands of units.
    Battle,
}

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Seat {
    pub team: u8,
    pub commander: Kind,
    pub is_bot: bool,
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Setup {
    pub mode: Mode,
    pub map: MapId,
    pub fog: bool,
    pub seats: Vec<Seat>,
}

/// Everything a player can ask for. Units are named by their ids.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub enum Command {
    Move {
        ids: Vec<UnitId>,
        target: Vec2,
        queue: bool,
        attack: bool,
    },
    Attack {
        ids: Vec<UnitId>,
        target: UnitId,
    },
    Stop {
        ids: Vec<UnitId>,
    },
    Cast {
        ability: Ability,
        target: Vec2,
    },
    Line {
        ids: Vec<UnitId>,
        points: Vec<Vec2>,
        queue: bool,
        attack: bool,
    },
    AttackArea {
        ids: Vec<UnitId>,
        center: Vec2,
        radius: f32,
    },
    Build {
        kind: Kind,
        at: Vec2,
    },
    /// Without a factory, whichever has the least to do.
    Produce {
        factory: Option<UnitId>,
        kind: Kind,
        count: u8,
    },
    Cancel {
        factory: Option<UnitId>,
        kind: Kind,
        count: u8,
    },
    Repeat {
        factory: Option<UnitId>,
        repeat: bool,
    },
    /// Without factories, all of them.
    Rally {
        factories: Vec<UnitId>,
        at: Vec2,
        attack: bool,
    },
    Upgrade,
    CancelUpgrade,
}

const WAVE_SECONDS: u32 = 20;
/// Metal worth of units per lane in the first wave, and how much it grows each time.
const WAVE_METAL: f32 = 70.0;
const WAVE_GROWTH: f32 = 3.0;
/// Part of the reclaimed metal that is spent with every wave.
const WAVE_SPENDING: f32 = 0.5;
/// Every so many waves a Colossus comes along.
const GIANT_WAVE: u32 = 15;
/// What a wave consists of, repeated until the metal is used up.
const WAVE_MIX: [Kind; 16] = [
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::AntiArmor,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Tank,
    Kind::Bot,
    Kind::Bot,
    Kind::AntiArmor,
    Kind::Tank,
    Kind::Bot,
    Kind::Artillery,
];
/// A guard of a Core stands again this long after its fall. All other bastions are lost
/// for good.
const GUARD_SECONDS: u32 = 120;

/// One of the bastions that protect a Core.
struct Guard {
    team: usize,
    place: Vec2,
    unit: Option<UnitId>,
    /// Tick at which it stands again.
    back: u32,
}

#[derive(Default)]
struct Waves {
    count: u32,
    /// Units on their own, with their lane.
    marching: Vec<(UnitId, usize)>,
    /// Metal that was left over, per team and lane.
    change: [Vec<f32>; 2],
}

pub struct Match {
    pub world: World,
    setup: Setup,
    bots: Vec<Bot>,
    /// Per team, from its own side.
    lanes: [Vec<Vec<Vec2>>; 2],
    waves: Waves,
    guards: Vec<Guard>,
    battle: Option<Battle>,
}

impl Match {
    pub fn new(setup: Setup) -> Self {
        let layout = setup.map.layout();
        let mut teams: Vec<u8> = setup.seats.iter().map(|seat| seat.team.min(1)).collect();
        // Units that nobody commands belong to an extra player per team.
        teams.extend([0, 1]);
        let mut world = World::with_players(layout.build(), &teams);
        let lanes = [layout.lanes(0), layout.lanes(1)];
        let is_rts = setup.mode == Mode::Rts;
        world.has_factories = is_rts;
        let players = setup.seats.len();
        for (i, player) in world.players.iter_mut().enumerate() {
            (player.metal, player.income) = match setup.mode {
                _ if i >= players => (0.0, 0.0),
                Mode::Rts => (500.0, player.income),
                Mode::Lanes => (150.0, 2.0),
                Mode::Battle => (400.0, 8.0),
            };
            player.max_units = if players > 2 { 500 } else { 1000 };
        }
        let mut guards = Vec::new();
        if setup.mode != Mode::Battle {
            for team in 0..2 {
                let crew = (players + team) as u8;
                world.spawn(Kind::Core, crew, world.map().core(team));
                if setup.mode == Mode::Lanes {
                    for at in layout.bastions(team) {
                        world.spawn(Kind::Bastion, crew, at);
                    }
                    // They appear in the first tick.
                    guards.extend(layout.guards(team).map(|place| Guard {
                        team,
                        place,
                        unit: None,
                        back: 0,
                    }));
                }
            }
        }
        if setup.mode == Mode::Lanes {
            world.team_share = 0.5;
        }
        for (player, seat) in setup.seats.iter().enumerate() {
            if seat.commander.is_commander() {
                world.players[player].hero.kind = seat.commander;
            }
            world.spawn_commander(player);
        }
        let bots = (0..players).filter(|&i| setup.seats[i].is_bot);
        world.reserved = guards.iter().map(|guard| guard.place).collect();
        Self {
            guards,
            bots: bots.map(|player| Bot::new(&world, player)).collect(),
            waves: Waves {
                change: [vec![0.0; lanes[0].len()], vec![0.0; lanes[1].len()]],
                ..Waves::default()
            },
            battle: (setup.mode == Mode::Battle).then(|| Battle::new(2500)),
            world,
            setup,
            lanes,
        }
    }

    pub fn setup(&self) -> &Setup {
        &self.setup
    }

    /// The team that won, once the match is decided.
    pub fn winner(&self) -> Option<u8> {
        self.world.winner()
    }

    /// Seconds until the next wave.
    pub fn next_wave(&self) -> Option<f32> {
        let interval = WAVE_SECONDS * TICK_RATE;
        let left = interval - (self.world.tick() + interval / 2) % interval;
        (self.setup.mode == Mode::Lanes).then(|| left as f32 / TICK_RATE as f32)
    }

    /// Let the computer play for someone who left.
    pub fn replace_by_bot(&mut self, player: usize) {
        if !self.setup.seats[player].is_bot {
            self.setup.seats[player].is_bot = true;
            self.bots.push(Bot::new(&self.world, player));
        }
    }

    pub fn step(&mut self) {
        if self.winner().is_none() {
            match self.setup.mode {
                Mode::Lanes => {
                    self.run_guards();
                    self.run_waves();
                }
                Mode::Battle => {
                    if let Some(battle) = &mut self.battle {
                        battle.update(&mut self.world);
                    }
                }
                Mode::Rts => {}
            }
            for bot in &mut self.bots {
                let team = self.world.players[bot.player].team as usize;
                bot.update(&mut self.world, self.setup.mode, &self.lanes[team]);
            }
        }
        self.world.step();
    }

    /// Guards return after a while, and as long as one stands, its Core is safe.
    fn run_guards(&mut self) {
        let tick = self.world.tick();
        let players = self.setup.seats.len();
        let mut is_guarded = [false; 2];
        for guard in &mut self.guards {
            if guard.unit.is_some_and(|id| !self.world.is_alive(id)) {
                guard.unit = None;
                guard.back = tick + GUARD_SECONDS * TICK_RATE;
            }
            if guard.unit.is_none() && tick >= guard.back {
                let crew = (players + guard.team) as u8;
                guard.unit = self.world.spawn(Kind::Bastion, crew, guard.place);
            }
            is_guarded[guard.team] |= guard.unit.is_some();
        }
        self.world.is_core_guarded = is_guarded;
    }

    /// Seconds until the first guard of a Core returns, if it has none.
    pub fn guard_return(&self, team: usize) -> Option<f32> {
        if self.setup.mode != Mode::Lanes || self.world.is_core_guarded(team) {
            return None;
        }
        let own = self.guards.iter().filter(|guard| guard.team == team);
        let first = own.map(|guard| guard.back).min()?;
        Some(first.saturating_sub(self.world.tick()) as f32 / TICK_RATE as f32)
    }

    fn run_waves(&mut self) {
        let tick = self.world.tick();
        // The first one is on its way after half of the interval.
        if (tick + WAVE_SECONDS * TICK_RATE / 2).is_multiple_of(WAVE_SECONDS * TICK_RATE) {
            for team in 0..2 {
                self.send_wave(team);
            }
            self.waves.count += 1;
        }
        if tick.is_multiple_of(TICK_RATE * 2) {
            let world = &mut self.world;
            for id in std::mem::take(&mut world.raised) {
                if world.is_alive(id) {
                    let lanes = &self.lanes[world.team(id) as usize];
                    let lane = closest_lane(lanes, world.position(id));
                    self.waves.marching.push((id, lane));
                }
            }
            self.waves.marching.retain(|&(id, _)| world.is_alive(id));
            for team in 0..2 {
                for (l, lane) in self.lanes[team].iter().enumerate() {
                    let idle: Vec<UnitId> = self
                        .waves
                        .marching
                        .iter()
                        .filter(|&&(id, lane)| {
                            lane == l && world.team(id) as usize == team && !world.is_moving(id)
                        })
                        .map(|&(id, _)| id)
                        .collect();
                    march(world, &idle, lane);
                }
            }
        }
    }

    fn send_wave(&mut self, team: usize) {
        let seats = &self.setup.seats;
        let players = seats.iter().filter(|seat| seat.team as usize == team);
        let players = players.count().max(1) as f32;
        let lanes = self.lanes[team].len() as f32;
        let growth = WAVE_METAL + WAVE_GROWTH * self.waves.count as f32;
        let base = growth * (1.0 + 0.35 * (players - 1.0)) / lanes.sqrt();
        let bank = &mut self.world.teams[team].bank;
        let extra = *bank * WAVE_SPENDING;
        *bank -= extra;

        let crew = (self.setup.seats.len() + team) as u8;
        for (l, lane) in self.lanes[team].iter().enumerate() {
            let mut metal = base + extra / lanes + self.waves.change[team][l];
            let mut kinds = Vec::new();
            if self.waves.count % GIANT_WAVE == GIANT_WAVE - 1 {
                kinds.push(Kind::Colossus);
            }
            for kind in WAVE_MIX.iter().copied().cycle() {
                let price = kind.production().map_or(0.0, |cost| cost.metal);
                if price > metal || kinds.len() >= 150 {
                    break;
                }
                metal -= price;
                kinds.push(kind);
            }
            self.waves.change[team][l] = metal.min(100.0);
            let start = lane[0];
            let ahead = (lane[1] - start).normalize();
            let ids: Vec<UnitId> = kinds
                .iter()
                .enumerate()
                .filter_map(|(i, &kind)| {
                    let (row, column) = ((i / 8) as f32, (i % 8) as f32 - 3.5);
                    let at = start + ahead * (6.0 - row * 1.8) + ahead.perp() * column * 1.8;
                    self.world.spawn(kind, crew, at)
                })
                .collect();
            march(&mut self.world, &ids, lane);
            self.waves.marching.extend(ids.iter().map(|&id| (id, l)));
        }
    }

    /// Do what a player asked for, as far as it is allowed.
    pub fn apply(&mut self, player: usize, command: Command) {
        let world = &mut self.world;
        let size = world.map().size();
        let inside = |p: Vec2| p.is_finite().then(|| p.clamp(Vec2::ZERO, size - 0.01));
        let own = |mut ids: Vec<UnitId>| {
            ids.sort_unstable();
            ids.dedup();
            ids.retain(|&id| world.is_alive(id) && world.owner(id) as usize == player);
            ids
        };
        match command {
            Command::Move {
                ids,
                target,
                queue,
                attack,
            } => {
                let ids = own(ids);
                match inside(target) {
                    Some(target) if attack => world.order_attack_at(&ids, target, queue),
                    Some(target) => world.order_move(&ids, target, queue),
                    None => {}
                }
            }
            Command::Attack { ids, target } => {
                let ids = own(ids);
                let team = world.players[player].team;
                if world.is_alive(target) && world.team(target) != team {
                    world.order_attack(&ids, target);
                }
            }
            Command::Stop { ids } => {
                let ids = own(ids);
                world.order_stop(&ids);
            }
            Command::Cast { ability, target } => {
                if let (Some(id), Some(target)) = (world.commander(player), inside(target)) {
                    world.cast(id, ability, target);
                }
            }
            Command::Line {
                ids,
                points,
                queue,
                attack,
            } => {
                let ids = own(ids);
                let points: Vec<Vec2> = points.into_iter().take(2000).filter_map(inside).collect();
                if points.len() > 1 {
                    world.order_line(&ids, &points, queue, attack);
                }
            }
            Command::AttackArea {
                ids,
                center,
                radius,
            } => {
                let ids = own(ids);
                if let Some(center) = inside(center)
                    && radius.is_finite()
                {
                    world.order_attack_area(&ids, center, radius.clamp(1.0, 100.0));
                }
            }
            Command::Build { kind, at } => {
                if let Some(at) = inside(at) {
                    world.build(player, kind, at);
                }
            }
            Command::Produce {
                factory,
                kind,
                count,
            } => world.produce(player, factory, kind, count as usize),
            Command::Cancel {
                factory,
                kind,
                count,
            } => world.cancel(player, factory, kind, count as usize),
            Command::Repeat { factory, repeat } => world.set_repeat(player, factory, repeat),
            Command::Rally {
                factories,
                at,
                attack,
            } => {
                if let Some(at) = inside(at) {
                    world.set_rally(player, &factories, at, attack);
                }
            }
            Command::Upgrade => world.start_upgrade(world.players[player].team as usize),
            Command::CancelUpgrade => world.cancel_upgrade(world.players[player].team as usize),
        }
    }
}

/// Send units along a lane from wherever they are, fighting everyone on the way.
pub(crate) fn march(world: &mut World, ids: &[UnitId], lane: &[Vec2]) {
    let mut groups: BTreeMap<usize, Vec<UnitId>> = BTreeMap::new();
    for &id in ids {
        groups
            .entry(next_corner(lane, world.position(id)))
            .or_default()
            .push(id);
    }
    for (next, ids) in groups {
        for (k, &corner) in lane[next..].iter().enumerate() {
            world.order_attack_move(&ids, corner, k > 0);
        }
    }
}

/// Index of the corner at the end of the closest part of a lane.
fn next_corner(lane: &[Vec2], p: Vec2) -> usize {
    let distance = |w: &[Vec2]| {
        let way = w[1] - w[0];
        let t = ((p - w[0]).dot(way) / way.length_squared()).clamp(0.0, 1.0);
        p.distance(w[0] + way * t)
    };
    let parts = lane.windows(2).map(distance).enumerate();
    // The later part when both are as close, or units would turn around at corners.
    let closest = parts.min_by(|a, b| (a.1.total_cmp(&b.1)).then(b.0.cmp(&a.0)));
    closest.map_or(0, |(i, _)| i) + 1
}
