//! A match: how it starts, what players may do, and what each mode adds to the world.

use crate::battle::Battle;
use crate::bot::{Bot, Skill, closest_lane, lane_distance};
use crate::hero::Ability;
use crate::kinds::Kind;
use crate::map::CLASS_RADIUS;
use crate::maps::MapId;
use crate::maps::SANCTUARY_RADIUS;
use crate::mission::{Mission, MissionId, MissionView, Script};
use crate::progress::Progress;
use crate::team_rule::TeamRule;
use crate::trial::Plan;
use crate::world::{DT, TICK_RATE, UnitId, World};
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
    /// Waves march against the only Core, and its commander builds what stops them.
    Defense,
}

/// Ticks between the end of a match and its standstill: the Core bursts in this time.
const FINALE: u32 = TICK_RATE * 2;

#[derive(Clone, Copy, PartialEq, Debug, Serialize, Deserialize)]
pub struct Seat {
    pub team: u8,
    pub commander: Kind,
    /// How well the computer plays here; `None` for a person.
    pub bot: Option<Skill>,
}

/// What commanders may build besides works and factories.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub struct Rules {
    pub turrets: bool,
    pub repair_pads: bool,
    /// Level of the commanders in Lanes at the start.
    pub start_level: u8,
    /// Lanes at a slower pace: a wave only sets out when the fight of the last one is over.
    pub has_rounds: bool,
}

impl Default for Rules {
    fn default() -> Self {
        Self {
            turrets: true,
            repair_pads: true,
            start_level: 1,
            has_rounds: false,
        }
    }
}

impl Rules {
    /// Minute from which on the Cores burn out.
    pub fn burnout_minute(self) -> u32 {
        if self.has_rounds {
            ROUNDS_BURNOUT_MINUTE
        } else {
            BURNOUT_MINUTE
        }
    }

    pub fn allow(self, kind: Kind) -> bool {
        match kind {
            Kind::Turret => self.turrets,
            Kind::RepairPad => self.repair_pads,
            _ => true,
        }
    }
}

#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Setup {
    pub mode: Mode,
    pub map: MapId,
    pub fog: bool,
    pub rules: Rules,
    pub seats: Vec<Seat>,
    /// Set in the campaign.
    pub mission: Option<Mission>,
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
    /// Whether the commander attacks on its own while it stands around.
    AutoAttack(bool),
    /// Improve an own building.
    UpgradeBuilding(UnitId),
    /// Take the commander home.
    Recall,
    /// Spend a point on the ability on Q, W, E or R (0 to 3).
    Learn(u8),
    /// Pick one of the three specializations (0 to 2), or change it.
    Specialize(u8),
    /// Take the first or the second choice (0 or 1) at a fork of the tree.
    Choose {
        fork: u8,
        option: u8,
    },
}

const WAVE_SECONDS: u32 = 20;
/// When the first wave sets out: time to look around and to pick a specialization. The stories
/// of the campaign start sooner.
const FIRST_WAVE: u32 = 30;
const FIRST_MISSION_WAVE: u32 = 10;
/// In a match with rounds, seconds between the end of a fight and the next wave.
const ROUND_BREAK: u32 = 30;
/// A fight is over when each team has lost all but this part of its wave.
const ROUND_REST: f32 = 0.15;
/// But it takes at least and at most so many seconds.
const SHORTEST_ROUND: u32 = 35;
const LONGEST_ROUND: u32 = 120;
/// Waves come less often, so they are larger.
const ROUND_SIZE: f32 = 1.9;
/// Metal worth of units per lane in the first wave, and how much it grows each time.
const WAVE_METAL: f32 = 70.0;
const WAVE_GROWTH: f32 = 2.0;
/// Grows with the square of the number, so that long matches come to an end.
const WAVE_ESCALATION: f32 = 0.08;
/// Every so many waves, one more tank comes with each of them for nothing.
const WAVES_PER_TANK: u32 = 8;
/// Every so many waves a Colossus comes along, and with every wave on lanes where the enemy
/// has no bastions any more.
const GIANT_WAVE: u32 = 15;
/// Size of the waves of a team that has lost all bastions on a lane.
const BROKEN_WAVE: f32 = 0.5;
/// What a wave consists of for nothing, repeated until its metal is used up. Everything else
/// comes from the specializations and the metal of the players.
const WAVE_MIX: [Kind; 14] = [
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Tank,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Artillery,
];
/// A guard of a Core stands again this long after its fall, until its team has lost all
/// bastions on a lane. All other bastions are lost for good.
const GUARD_SECONDS: u32 = 120;

/// From this minute on, the Cores burn out: they lose this part of their health per second,
/// as much again for each lost bastion on a lane, and half as much for whoever reclaimed
/// less.
const BURNOUT_MINUTE: u32 = 20;
const ROUNDS_BURNOUT_MINUTE: u32 = 30;
const BURNOUT: f32 = 0.0018;

/// It does not rise while enemies are this close.
const SIEGE_RADIUS: f32 = 26.0;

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
    /// Tick at which the next one sets out. `None` while a round is not over.
    next: Option<u32>,
    /// Tick at which the last one set out, and how many units it had per team.
    since: u32,
    sent: [usize; 2],
}

pub struct Match {
    pub world: World,
    setup: Setup,
    bots: Vec<Bot>,
    /// Ticks since the match was decided.
    finale: u32,
    /// Per team, from its own side.
    lanes: [Vec<Vec<Vec2>>; 2],
    waves: Waves,
    guards: Vec<Guard>,
    battle: Option<Battle>,
    script: Option<Script>,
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
        world.rules = setup.rules;
        let players = setup.seats.len();
        for (i, player) in world.players.iter_mut().enumerate() {
            (player.metal, player.income) = match setup.mode {
                _ if i >= players => (0.0, 0.0),
                Mode::Rts => (500.0, player.income),
                Mode::Lanes => (150.0, 2.0),
                Mode::Battle => (400.0, 8.0),
                Mode::Defense => (450.0, 6.0),
            };
            player.max_units = if players > 2 { 500 } else { 1000 };
            if setup.mode == Mode::Lanes && i < players {
                player.progress = Progress::at_level(setup.rules.start_level);
            }
        }
        let mut guards = Vec::new();
        if setup.mode != Mode::Battle {
            let sides = if setup.mode == Mode::Defense { 1 } else { 2 };
            for team in 0..sides {
                let crew = (players + team) as u8;
                world.spawn(Kind::Core, crew, world.map().core(team));
                if setup.mode == Mode::Lanes {
                    let bastions: Vec<_> = layout
                        .bastions(team)
                        .into_iter()
                        .map(|at| world.spawn(Kind::Bastion, crew, at))
                        .collect();
                    // Two bastions for each lane. The first one stands closer to the enemy.
                    for (pair, place) in bastions.chunks(2).zip(layout.healing_fires(team)) {
                        if let Some(first) = pair[0] {
                            world.light_healing_fire(first, place);
                        }
                    }
                    if team == 1 && setup.mission.is_some_and(|m| m.id == MissionId::Ford) {
                        // Paragon has sent every guard across the river.
                        continue;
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
            world.is_lanes = true;
        }
        world.has_fountains = setup.mode != Mode::Battle;
        let has_team_rules = TeamRule::counts_in(setup.mode, players, setup.mission.is_some());
        for (player, seat) in setup.seats.iter().enumerate() {
            if seat.commander.is_commander() {
                world.players[player].hero.kind = seat.commander;
            }
            // Players decide themselves whom to attack.
            world.players[player].hero.auto_attack = seat.bot.is_some();
            world.players[player].hero.skill = seat.bot.unwrap_or_default();
            world.players[player].plan = Plan::of(seat.commander);
            if has_team_rules {
                world.players[player].rule = TeamRule::of(seat.commander);
            }
            world.spawn_commander(player);
        }
        // In a defense, the script leads the enemy.
        let bots =
            (0..players).filter(|&i| setup.seats[i].bot.is_some() && setup.mode != Mode::Defense);
        let bastion = Kind::Bastion.stats().radius;
        world.reserved = guards.iter().map(|guard| (guard.place, bastion)).collect();
        if setup.mode != Mode::Battle {
            let places = [0, 1].map(|team| (world.map().fountain(team), SANCTUARY_RADIUS));
            world.reserved.extend(places);
        }
        if setup.mode == Mode::Lanes {
            (0..players).for_each(|player| world.place_works(player));
        }
        if let Some(mission) = setup.mission {
            mission.prepare(&mut world);
        }
        let first_wave = match setup.mission {
            Some(_) => FIRST_MISSION_WAVE,
            None => FIRST_WAVE,
        };
        Self {
            guards,
            bots: bots.map(|player| Bot::new(&world, player)).collect(),
            finale: 0,
            waves: Waves {
                change: [vec![0.0; lanes[0].len()], vec![0.0; lanes[1].len()]],
                next: Some(TICK_RATE * first_wave),
                ..Waves::default()
            },
            battle: (setup.mode == Mode::Battle).then(|| Battle::new(2500)),
            script: setup.mission.map(Script::new),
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

    /// Seconds until the next wave. `None` while the waves of a round fight.
    pub fn next_wave(&self) -> Option<f32> {
        if self.setup.mode == Mode::Defense {
            return self.script.as_ref()?.next_wave(self.world.tick());
        }
        let next = self.waves.next.filter(|_| self.setup.mode == Mode::Lanes)?;
        Some(next.saturating_sub(self.world.tick()) as f32 / TICK_RATE as f32)
    }

    /// In a match with rounds, how many have begun.
    pub fn round(&self) -> Option<u32> {
        self.has_rounds().then_some(self.waves.count)
    }

    fn has_rounds(&self) -> bool {
        self.setup.mode == Mode::Lanes && self.setup.rules.has_rounds
    }

    /// How far the mission is, in the campaign.
    pub fn mission(&self) -> Option<MissionView> {
        self.script.as_ref().map(|script| script.view(&self.world))
    }

    /// Let the computer play for someone who left.
    pub fn replace_by_bot(&mut self, player: usize) {
        if self.setup.seats[player].bot.is_none() {
            self.setup.seats[player].bot = Some(Skill::default());
            self.world.players[player].hero.auto_attack = true;
            self.bots.push(Bot::new(&self.world, player));
        }
    }

    /// The player is back.
    pub fn replace_bot(&mut self, player: usize) {
        self.setup.seats[player].bot = None;
        self.world.players[player].hero.auto_attack = false;
        self.bots.retain(|bot| bot.player != player);
    }

    /// The match is decided, and the Core had its time to burst. Nothing happens any more.
    pub fn is_over(&self) -> bool {
        self.finale >= FINALE
    }

    pub fn step(&mut self) {
        if self.is_over() {
            return;
        }
        self.finale += self.winner().is_some() as u32;
        if self.winner().is_none() {
            match self.setup.mode {
                Mode::Lanes => {
                    self.run_guards();
                    self.burn_out();
                    self.world.update_healing_fires();
                    self.run_waves();
                }
                Mode::Battle => {
                    if let Some(battle) = &mut self.battle {
                        battle.update(&mut self.world);
                    }
                }
                Mode::Defense => self.keep_marching(),
                Mode::Rts => {}
            }
            if let Some(script) = &mut self.script {
                let new = script.step(&mut self.world, &self.lanes[0], &self.lanes[1]);
                self.waves.marching.extend(new);
            }
            for bot in &mut self.bots {
                let team = self.world.players[bot.player].team as usize;
                bot.update(&mut self.world, self.setup.mode, &self.lanes[team]);
            }
        }
        self.world.step();
    }

    /// Long matches end in favor of whoever got further.
    fn burn_out(&mut self) {
        if self.world.tick() < self.setup.rules.burnout_minute() * 60 * TICK_RATE {
            return;
        }
        let layout = self.setup.map.layout();
        let lost = [0, 1].map(|team| {
            let places = layout.bastions(team);
            let world = &self.world;
            let ids = world.ids().iter().copied();
            let stand = ids
                .filter(|&id| world.kind(id) == Kind::Bastion && world.team(id) as usize == team)
                .map(|id| world.position(id))
                .filter(|p| places.iter().any(|place| place.distance(*p) < 3.0))
                .count();
            (places.len() - stand) as f32
        });
        let reclaimed = [0, 1].map(|team| {
            let players = self.world.players.iter();
            let own = players.filter(|player| player.team == team);
            own.map(|player| player.reclaimed).sum::<f32>()
        });
        let is_behind = [reclaimed[0] < reclaimed[1], reclaimed[0] >= reclaimed[1]];
        self.world.burn_cores([0, 1].map(|team| {
            let behind = if is_behind[team] { 0.5 } else { 0.0 };
            BURNOUT * (1.0 + lost[team] + behind)
        }));
    }

    /// Guards return after a while, and as long as one stands, its Core is safe.
    fn run_guards(&mut self) {
        let tick = self.world.tick();
        let players = self.setup.seats.len();
        if tick.is_multiple_of(TICK_RATE) {
            self.world.steel = self.world.measure_steel();
            self.world.blessings = self.world.measure_blessings();
            self.world.grow_works();
            self.world.is_broken = [0, 1].map(|team| {
                self.lanes[team]
                    .iter()
                    .any(|lane| self.is_breached(team, lane))
            });
        }
        let mut is_guarded = [false; 2];
        for guard in &mut self.guards {
            if guard.unit.is_some_and(|id| !self.world.is_alive(id)) {
                guard.unit = None;
                guard.back = tick + GUARD_SECONDS * TICK_RATE;
            }
            let can_return = !self.world.is_broken[guard.team] && tick >= guard.back;
            if guard.unit.is_none() && can_return {
                if self.world.is_besieged(guard.team as u8, guard.place) {
                    continue;
                }
                let crew = (players + guard.team) as u8;
                guard.unit = self.world.spawn(Kind::Bastion, crew, guard.place);
            }
            is_guarded[guard.team] |= guard.unit.is_some();
        }
        if self.setup.mission.is_some_and(|m| m.id == MissionId::Ford) {
            // Without guards, the bastions on the road have to do.
            is_guarded[1] = !self.world.is_broken[1];
        }
        self.world.is_core_guarded = is_guarded;
    }

    /// Seconds until the first guard of a Core returns, if it has none and one will.
    pub fn guard_return(&self, team: usize) -> Option<f32> {
        if self.setup.mode != Mode::Lanes
            || self.world.is_core_guarded(team)
            || self.world.is_broken(team)
        {
            return None;
        }
        let own = self.guards.iter().filter(|guard| guard.team == team);
        let first = own.map(|guard| guard.back).min()?;
        Some(first.saturating_sub(self.world.tick()) as f32 / TICK_RATE as f32)
    }

    /// Prepares one path of the waves per tick, so that no tick takes long.
    fn prepare_path(&mut self) {
        let corners = self.lanes.iter().flatten().flat_map(|lane| {
            let corners = lane[1..].iter();
            corners.map(|&corner| (lane[0], corner))
        });
        let classes = 0..CLASS_RADIUS.len();
        let mut paths = corners.flat_map(|path| classes.clone().map(move |class| (class, path)));
        if let Some((class, (start, corner))) = paths.nth(self.world.tick() as usize) {
            self.world.keep_path(class, start, corner);
        }
    }

    fn run_waves(&mut self) {
        let tick = self.world.tick();
        self.prepare_path();
        match self.waves.next {
            Some(next) if tick >= next => {
                for team in 0..2 {
                    self.waves.sent[team] = self.send_wave(team);
                }
                self.waves.count += 1;
                self.waves.since = tick;
                let has_rounds = self.has_rounds();
                self.waves.next = (!has_rounds).then_some(tick + WAVE_SECONDS * TICK_RATE);
            }
            None if tick.is_multiple_of(TICK_RATE) && self.is_round_over() => {
                self.waves.next = Some(tick + ROUND_BREAK * TICK_RATE);
            }
            _ => {}
        }
        self.keep_marching();
    }

    /// Both waves have fallen but for a few, or it took too long.
    fn is_round_over(&self) -> bool {
        let seconds = (self.world.tick() - self.waves.since) / TICK_RATE;
        let is_beaten = |team: usize| {
            let alive = self.waves.marching.iter().filter(|&&(id, _)| {
                self.world.is_alive(id) && self.world.team(id) as usize == team
            });
            alive.count() as f32 <= self.waves.sent[team] as f32 * ROUND_REST
        };
        seconds >= LONGEST_ROUND || seconds >= SHORTEST_ROUND && is_beaten(0) && is_beaten(1)
    }

    /// Send everyone on who has stopped on the way.
    fn keep_marching(&mut self) {
        if self.world.tick().is_multiple_of(TICK_RATE * 2) {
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

    /// How many bastions a team still has next to this lane.
    fn bastions_on(&self, team: usize, lane: &[Vec2]) -> usize {
        let world = &self.world;
        let ids = world.ids().iter().copied();
        ids.filter(|&id| world.kind(id) == Kind::Bastion && world.team(id) as usize == team)
            .filter(|&id| lane_distance(lane, world.position(id)) < 14.0)
            .count()
    }

    /// Has a team lost all bastions next to this lane? Those at its Core do not count.
    fn is_breached(&self, team: usize, lane: &[Vec2]) -> bool {
        let world = &self.world;
        let ids = world.ids().iter().copied();
        !ids.filter(|&id| world.kind(id) == Kind::Bastion && world.team(id) as usize == team)
            .map(|id| world.position(id))
            .filter(|p| self.guards.iter().all(|g| g.place.distance(*p) > 1.0))
            .any(|p| lane_distance(lane, p) < 14.0)
    }

    /// Returns how many units set out.
    fn send_wave(&mut self, team: usize) -> usize {
        let seats = &self.setup.seats;
        let players = seats.iter().filter(|seat| seat.team as usize == team);
        let players = players.count().max(1) as f32;
        let lanes = self.lanes[team].len() as f32;
        let size = if self.has_rounds() { ROUND_SIZE } else { 1.0 };
        let count = self.waves.count as f32;
        let growth = WAVE_METAL + (WAVE_GROWTH + WAVE_ESCALATION * count) * count;
        let base = size * growth * (1.0 + 0.35 * (players - 1.0)) / lanes.sqrt();
        let base = base * self.setup.mission.map_or(1.0, |m| m.wave_size(team));
        let base = if self.world.is_broken[team] {
            base * BROKEN_WAVE
        } else {
            base
        };
        let crew_player = (self.setup.seats.len() + team) as u8;
        // What the players bring, and whose it is.
        let wave = self.waves.count;
        let mut armies: Vec<(Kind, u8)> = Vec::new();
        for player in 0..self.setup.seats.len() {
            if self.world.players[player].team as usize == team {
                let bot = self.setup.seats[player].bot;
                let share = bot.map_or(1.0, |skill| skill.habits().spending);
                let mut kinds = self.world.raise_army(player, share);
                kinds.extend(self.world.extra_units(player, wave));
                armies.extend(kinds.into_iter().map(|kind| (kind, player as u8)));
            }
        }
        // They go where the team has lost most, or from lane to lane.
        let fewest = (0..self.lanes[team].len()).min_by_key(|&l| {
            let turn = (l + self.waves.count as usize) % self.lanes[team].len();
            (self.bastions_on(team, &self.lanes[team][l]), turn)
        });
        let mut sent = 0;
        for (l, lane) in self.lanes[team].iter().enumerate() {
            let mut metal = base + self.waves.change[team][l];
            let mut kinds = Vec::new();
            let is_giant_wave = wave % GIANT_WAVE == GIANT_WAVE - 1;
            if is_giant_wave || self.is_breached(1 - team, lane) {
                kinds.push(Kind::Colossus);
            }
            kinds.extend((0..wave / WAVES_PER_TANK).map(|_| Kind::Tank));
            for kind in WAVE_MIX.iter().copied().cycle() {
                let price = kind.production().map_or(0.0, |cost| cost.metal);
                if price > metal || kinds.len() >= 150 {
                    break;
                }
                metal -= price;
                kinds.push(kind);
            }
            self.waves.change[team][l] = metal.min(100.0);
            let mut all: Vec<(Kind, u8)> = kinds.iter().map(|&kind| (kind, u8::MAX)).collect();
            if fewest == Some(l) {
                all.append(&mut armies);
            }
            let start = lane[0];
            let ahead = (lane[1] - start).normalize();
            let mut ids: Vec<UnitId> = Vec::with_capacity(all.len());
            for (i, (kind, patron)) in all.into_iter().enumerate() {
                let (row, column) = ((i / 8) as f32, (i % 8) as f32 - 3.5);
                let at = start + ahead * (6.0 - row * 1.8) + ahead.perp() * column * 1.8;
                if let Some(id) = self.world.spawn(kind, crew_player, at) {
                    let k = self.world.slot(id);
                    self.world.enlist(k, patron);
                    ids.push(id);
                }
            }
            march(&mut self.world, &ids, lane);
            self.waves.marching.extend(ids.iter().map(|&id| (id, l)));
            sent += ids.len();
        }
        sent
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
                    Some(target) => {
                        let commander = world.commander(player).filter(|id| ids.contains(id));
                        if let Some(id) = commander.filter(|_| !queue) {
                            world.finish_attack_first(id);
                        }
                        world.order_move(&ids, target, queue);
                    }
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
                world.cancel_recall(player);
                if world.commander(player).is_some_and(|id| ids.contains(&id)) {
                    world.players[player].hero.is_engaged = false;
                }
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
            Command::UpgradeBuilding(id) => world.upgrade(player, id),
            Command::AutoAttack(on) => world.players[player].hero.auto_attack = on,
            Command::Recall => world.recall_commander(player),
            Command::Learn(slot) => world.learn(player, slot as usize),
            Command::Specialize(picked) => world.specialize(player, picked),
            Command::Choose { fork, option } => world.choose(player, fork as usize, option),
            Command::CancelUpgrade => world.cancel_upgrade(world.players[player].team as usize),
        }
    }
}

impl World {
    /// Take a part of their health per second from the Cores. This gets past their guards.
    fn burn_cores(&mut self, parts: [f32; 2]) {
        for i in 0..self.bodies.len() {
            let body = self.bodies[i];
            if body.kind != Kind::Core {
                continue;
            }
            let health = &mut self.units[i].health;
            *health -= body.kind.stats().health * parts[body.team as usize] * DT;
            if *health <= 0.0 && self.winner.is_none() {
                *health = 1.0;
                self.winner = Some(1 - body.team);
            }
        }
    }

    fn is_besieged(&self, team: u8, place: Vec2) -> bool {
        let units = self.bodies.iter().zip(&self.position);
        units
            .filter(|(body, _)| body.team != team && body.kind.is_mobile())
            .any(|(_, p)| p.distance(place) < SIEGE_RADIUS)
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
