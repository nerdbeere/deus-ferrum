//! The missions of the campaign: what each one changes about an ordinary match, the waves of
//! the defense, and the gifts that Kiln takes along from the embers of other saints.
//! `docs/campaign.md` tells the story.

use crate::bot::Skill;
use crate::game::{Mode, Rules, Seat, Setup, march};
use crate::kinds::Kind;
use crate::maps::MapId;
use crate::progress::Progress;
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum MissionId {
    /// A lane against Paragon.
    Ford,
    /// Waves of Brood against the own Core.
    Night,
    /// Factories and armies against Barrow.
    Foundry,
}

/// What an ember leaves to Kiln. Two for each saint, and the player takes one of them.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Gift {
    /// The commander returns in half the time.
    Undying,
    /// Units and buildings do more damage.
    Obedience,
    /// Everything next to the commander is repaired.
    Care,
    /// Units and buildings are finished sooner.
    Haste,
    /// The commander reclaims from further away.
    Maw,
    /// Wrecks are worth more.
    Thrift,
}

pub(crate) const RESPAWN: f32 = 0.5;
pub(crate) const DAMAGE: f32 = 1.15;
pub(crate) const SPEED: f32 = 1.3;
pub(crate) const REACH: f32 = 1.6;
pub(crate) const WORTH: f32 = 1.3;
/// Part of the health per second, and how far from the commander.
const CARE: f32 = 0.015;
const CARE_RADIUS: f32 = 18.0;

/// One bit for each gift.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug, Serialize, Deserialize)]
pub struct Gifts(pub u8);

impl Gifts {
    pub fn has(self, gift: Gift) -> bool {
        self.0 >> gift as u8 & 1 != 0
    }

    /// The factor of a gift, or 1 without it.
    pub(crate) fn factor(self, gift: Gift, factor: f32) -> f32 {
        if self.has(gift) { factor } else { 1.0 }
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
pub struct Mission {
    pub id: MissionId,
    pub gifts: Gifts,
}

/// What the player has to know about the state of a mission.
#[derive(Clone, Copy, PartialEq, Default, Debug, Serialize, Deserialize)]
pub struct MissionView {
    /// Waves that have come so far, and how many there are.
    pub wave: u8,
    pub waves: u8,
    /// Whether the saint on the other side has taken the field yet, and its health.
    pub has_come: bool,
    pub saint: f32,
}

/// Second, and what comes on each of the lanes.
struct Wave(u32, &'static [(Kind, usize)]);

static NIGHT: [Wave; 8] = [
    Wave(40, &[(Kind::Bot, 7)]),
    Wave(68, &[(Kind::Bot, 12)]),
    Wave(96, &[(Kind::Bot, 8), (Kind::Wasp, 4)]),
    Wave(124, &[(Kind::Bot, 14), (Kind::AntiArmor, 3)]),
    Wave(152, &[(Kind::Bot, 8), (Kind::Wasp, 10)]),
    Wave(180, &[(Kind::Tank, 5), (Kind::Bot, 14)]),
    Wave(
        208,
        &[(Kind::Bot, 20), (Kind::Wasp, 8), (Kind::AntiArmor, 4)],
    ),
    Wave(236, &[(Kind::Tank, 7), (Kind::Bot, 20), (Kind::Wasp, 8)]),
];
/// Brood comes this long after the last wave.
const BROOD_SECONDS: u32 = 32;

/// The faithful are already across the river; Paragon follows later.
const PARAGON_SECONDS: u32 = 60;
/// Factor on the waves of each team at the ford.
const FORD_WAVES: [f32; 2] = [1.45, 0.9];
/// The fight of the morning has left its marks on the enemy: health of bastions and Core.
const FORD_BASTIONS: f32 = 0.65;
const FORD_CORE: f32 = 0.6;
/// Metal per second that Barrow gets from its Core.
const BARROW_INCOME: f32 = 6.5;
/// The same for Kiln, who has fewer wrecks to live on.
const KILN_INCOME: f32 = 10.0;

impl MissionId {
    pub fn enemy(self) -> Kind {
        match self {
            MissionId::Ford => Kind::Paragon,
            MissionId::Night => Kind::Brood,
            MissionId::Foundry => Kind::Barrow,
        }
    }

    pub fn mode(self) -> Mode {
        match self {
            MissionId::Ford => Mode::Lanes,
            MissionId::Night => Mode::Defense,
            MissionId::Foundry => Mode::Rts,
        }
    }

    pub fn map(self) -> MapId {
        match self {
            MissionId::Ford => MapId::OneLane,
            MissionId::Night => MapId::TwoLanes,
            MissionId::Foundry => MapId::Duel,
        }
    }
}

impl Mission {
    /// The player is Kiln, in the west.
    pub fn setup(self) -> Setup {
        let seat = |team, commander, bot| Seat {
            team,
            commander,
            bot,
        };
        Setup {
            mode: self.id.mode(),
            map: self.id.map(),
            fog: true,
            rules: Rules::default(),
            seats: vec![
                seat(0, Kind::Kiln, None),
                seat(1, self.id.enemy(), Some(Skill::Normal)),
            ],
            mission: Some(self),
        }
    }

    /// Factor on the size of the waves of a team.
    pub(crate) fn wave_size(self, team: usize) -> f32 {
        match self.id {
            MissionId::Ford => FORD_WAVES[team],
            _ => 1.0,
        }
    }

    /// Change a fresh match into the start of the mission.
    pub(crate) fn prepare(self, world: &mut World) {
        world.teams[0].gifts = self.gifts;
        let enemy = 1;
        match self.id {
            MissionId::Ford => {
                world.dismiss(enemy, Some(PARAGON_SECONDS * TICK_RATE));
                let middle = world.map().size() * 0.5;
                let ids = world.ids().iter().copied();
                let own = ids.filter(|&id| world.kind(id) == Kind::Bastion && world.team(id) == 0);
                // The outer one fell this morning.
                let lost = own.min_by(|&a, &b| {
                    let way = |id| world.position(id).distance(middle);
                    way(a).total_cmp(&way(b))
                });
                if let Some(lost) = lost {
                    let i = world.slot(lost);
                    world.remove(i);
                }
                world.wear(1, Kind::Bastion, FORD_BASTIONS);
                world.wear(1, Kind::Core, FORD_CORE);
            }
            MissionId::Night => {
                world.dismiss(enemy, None);
                world.team_share = 0.0;
                world.players[0].metal = 450.0;
                // One for each road, to begin with.
                let core = world.map().core(0);
                for y in [-24.0, 24.0] {
                    world.spawn(Kind::Turret, 0, core + Vec2::new(40.0, y));
                }
                world.players[0].progress = veteran(6, [3, 2, 2, 2]);
                world.players[enemy].progress = veteran(8, [3, 2, 3, 3]);
            }
            MissionId::Foundry => {
                world.players[0].metal = 650.0;
                world.players[0].progress = veteran(8, [3, 3, 2, 3]);
                world.players[enemy].progress = veteran(6, [3, 2, 2, 2]);
                world.players[enemy].income = BARROW_INCOME;
                world.players[0].income = KILN_INCOME;
                let base = world.map().base(0);
                for (k, kind) in [Kind::Bot; 12]
                    .into_iter()
                    .chain([Kind::Tank; 3])
                    .enumerate()
                {
                    let at = Vec2::new((k / 5) as f32 * 2.6, (k % 5) as f32 * 2.6 - 5.2);
                    world.spawn(kind, 0, base + at);
                }
                // Barrow has been here for a while.
                let base = world.map().base(1);
                for (k, kind) in [Kind::Bot; 10]
                    .into_iter()
                    .chain([Kind::Tank; 4])
                    .enumerate()
                {
                    let at = Vec2::new((k / 5) as f32 * -2.6, (k % 5) as f32 * 2.6 - 5.2);
                    world.spawn(kind, 1, base + at);
                }
                scatter_wrecks(world);
            }
        }
    }
}

fn veteran(level: u8, ranks: [u8; 4]) -> Progress {
    Progress {
        level,
        ranks,
        ..Progress::default()
    }
}

/// The dead of older battles lie where the lanes cross the ridge, and nobody else is left
/// to claim them.
fn scatter_wrecks(world: &mut World) {
    let chokes: Vec<Vec2> = MissionId::Foundry.map().layout().chokes().collect();
    for choke in chokes {
        for k in 0..18 {
            let at = choke + Vec2::from_angle(k as f32 * 2.4) * (4.0 + k as f32 * 1.3);
            if world.map().clearance_at(at).0 > 1.0 {
                world.add_wreck(at, 45.0, f32::INFINITY);
            }
        }
    }
}

/// How far a running mission is.
pub(crate) struct Script {
    mission: Mission,
    wave: usize,
    has_come: bool,
}

impl Script {
    pub fn new(mission: Mission) -> Self {
        Self {
            mission,
            wave: 0,
            has_come: false,
        }
    }

    fn is_night(&self) -> bool {
        self.mission.id == MissionId::Night
    }

    /// Returns the units that have to march, with their lanes.
    pub fn step(&mut self, world: &mut World, lanes: &[Vec<Vec2>]) -> Vec<(UnitId, usize)> {
        if self.mission.gifts.has(Gift::Care) {
            world.care_for(0);
        }
        if self.mission.id == MissionId::Ford {
            // The works stay cold, and nothing makes the waves larger: Paragon has faith.
            world.players[1].metal = 0.0;
            world.teams[1].bank = 0.0;
        }
        let saint = world.commander(1);
        if self.is_night() && self.has_come && saint.is_none() {
            // Brood carries the ember, so there is no Core where she could rise.
            world.winner = Some(0);
        }
        let mut new = Vec::new();
        if self.is_night() {
            let second = world.tick() / TICK_RATE;
            if let Some(Wave(at, units)) = NIGHT.get(self.wave)
                && second >= *at
            {
                self.wave += 1;
                for (l, lane) in lanes.iter().enumerate() {
                    let ids = send(world, lane, units);
                    new.extend(ids.into_iter().map(|id| (id, l)));
                }
            }
            if !self.has_come && second >= brood_second() {
                let (gate, _) = gate(&lanes[0]);
                world.spawn(Kind::Brood, 1, gate);
            }
            self.lead_brood(world, &lanes[0]);
        }
        self.has_come |= world.commander(1).is_some();
        new
    }

    /// Brood has nowhere to go back to.
    fn lead_brood(&self, world: &mut World, lane: &[Vec2]) {
        if let Some(id) = world.commander(1)
            && world.tick().is_multiple_of(TICK_RATE / 2)
        {
            world.cast_well(1);
            march(world, &[id], lane);
        }
    }

    /// Seconds until the next wave of a mission with waves of its own.
    pub fn next_wave(&self, tick: u32) -> Option<f32> {
        if !self.is_night() || self.has_come {
            return None;
        }
        let next = NIGHT.get(self.wave).map_or(brood_second(), |wave| wave.0);
        Some((next as f32 - tick as f32 * DT).max(0.0))
    }

    pub fn view(&self, world: &World) -> MissionView {
        MissionView {
            wave: self.wave as u8,
            waves: if self.is_night() {
                NIGHT.len() as u8
            } else {
                0
            },
            has_come: self.has_come,
            saint: world.commander(1).map_or(0.0, |id| world.health(id)),
        }
    }
}

fn brood_second() -> u32 {
    NIGHT[NIGHT.len() - 1].0 + BROOD_SECONDS
}

/// Where the lane comes through the ridge, and the way from there. The enemies step out of
/// the dark behind it.
fn gate(lane: &[Vec2]) -> (Vec2, Vec2) {
    let k = lane.len() / 2 - 1;
    let ahead = (lane[k] - lane[k - 1]).normalize_or(Vec2::X);
    (lane[k] - ahead * 24.0, ahead)
}

fn send(world: &mut World, lane: &[Vec2], units: &[(Kind, usize)]) -> Vec<UnitId> {
    let (gate, ahead) = gate(lane);
    let kinds = units
        .iter()
        .flat_map(|&(kind, count)| std::iter::repeat_n(kind, count));
    let crew = world.players.len() as u8 - 1;
    let ids: Vec<UnitId> = kinds
        .enumerate()
        .filter_map(|(k, kind)| {
            let (row, column) = ((k / 6) as f32, (k % 6) as f32 - 2.5);
            let at = gate - ahead * row * 2.4 + ahead.perp() * column * 2.2;
            world.spawn(kind, crew, at)
        })
        .collect();
    march(world, &ids, lane);
    ids
}

impl World {
    /// Take the commander of a player off the field. It returns at that tick, if at all.
    fn dismiss(&mut self, player: usize, back: Option<u32>) {
        if let Some(i) = self.players[player]
            .commander
            .take()
            .and_then(|id| self.find(id))
        {
            self.remove(i);
        }
        self.players[player].respawn = back;
    }

    /// Leave only a part of the health of all buildings of a kind.
    fn wear(&mut self, team: u8, kind: Kind, share: f32) {
        for (body, unit) in self.bodies.iter().zip(&mut self.units) {
            if body.team == team && body.kind == kind {
                unit.health = kind.stats().health * share;
            }
        }
    }

    /// Repair everything around the commander, except the commander.
    fn care_for(&mut self, player: usize) {
        let Some(id) = self.players[player].commander else {
            return;
        };
        let (at, team) = (self.position(id), self.team(id));
        for i in 0..self.bodies.len() {
            let body = self.bodies[i];
            let is_near = self.position[i].distance_squared(at) < CARE_RADIUS * CARE_RADIUS;
            if body.team == team && is_near && !body.kind.is_commander() && body.kind != Kind::Core
            {
                self.heal(i, self.full_health(i) * CARE * DT);
            }
        }
    }
}
