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
    pub company: Company,
}

/// Oda, Bram and Ilse: they stay close to Kiln in every mission.
pub const FRIENDS: [Kind; 3] = [Kind::Wasp, Kind::Tank, Kind::Bot];
/// Part of the damage that reaches one of them.
pub(crate) const FRIEND_DAMAGE: f32 = 0.1;
/// Part of their health that they get back per second, this long after the last hit.
const FRIEND_MENDS: f32 = 0.06;
const FRIEND_REST: f32 = 3.0;
/// Where each of them walks, seen from Kiln: ahead, and to the side.
const FRIEND_PLACES: [Vec2; 3] = [
    Vec2::new(3.0, -5.0),
    Vec2::new(-4.0, 5.0),
    Vec2::new(-6.0, -3.5),
];
/// They come back when they are this far from their place, and they stop to fight only if
/// they are closer than the second distance.
const FRIEND_LEASH: f32 = 5.0;
const FRIEND_FIGHT: f32 = 20.0;
/// They do not come closer to enemy bastions and Cores, or they would take the fire for Kiln.
const FRIEND_DISTANCE: f32 = 36.0;
/// More than this many others do not come along.
pub const MOST_SAVED: u8 = 20;

/// Who comes along from the furnace.
#[derive(Clone, Copy, PartialEq, Eq, Default, Debug, Serialize, Deserialize)]
pub struct Company {
    /// Common engines.
    pub saved: u8,
    /// One bit for each of `FRIENDS` who is still alive.
    pub friends: u8,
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
    /// Those of `FRIENDS` who are alive.
    pub friends: [Option<UnitId>; 3],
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
/// She is half frozen herself.
const BROOD_HEALTH: f32 = 0.8;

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
const KILN_INCOME: f32 = 11.0;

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
        let crew = world.crew(0);
        let kiln = world
            .commander(0)
            .map_or(world.map().base(0), |id| world.position(id));
        for (k, kind) in FRIENDS.into_iter().enumerate() {
            if self.company.friends >> k & 1 != 0 {
                world.friends[k] = world.spawn(kind, crew, kiln + FRIEND_PLACES[k]);
            }
        }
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
                world.spares_friends = true;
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
    /// `own` are the lanes of the player, and `lanes` those of the enemy.
    pub fn step(
        &mut self,
        world: &mut World,
        own: &[Vec<Vec2>],
        lanes: &[Vec<Vec2>],
    ) -> Vec<(UnitId, usize)> {
        if self.mission.gifts.has(Gift::Care) {
            world.care_for(0);
        }
        if self.mission.id == MissionId::Ford {
            // The works stay cold, and nothing makes the waves larger: Paragon has faith.
            world.players[1].metal = 0.0;
            world.teams[1].bank = 0.0;
        }
        if world.tick().is_multiple_of(TICK_RATE / 2) {
            world.lead_friends();
        }
        world.mend_friends();
        let saint = world.commander(1);
        if self.is_night() && self.has_come && saint.is_none() {
            // Brood carries the ember, so there is no Core where she could rise.
            world.winner = Some(0);
        }
        let mut new = Vec::new();
        if world.tick() == 0 {
            let saved = self.mission.place_saved(world);
            if self.mission.id == MissionId::Ford {
                // They march with the first wave.
                march(world, &saved, &own[0]);
                new.extend(saved.into_iter().map(|id| (id, 0)));
            }
        }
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
                world.wear(1, Kind::Brood, BROOD_HEALTH);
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
            friends: world.friends.map(|id| id.filter(|&id| world.is_alive(id))),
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

impl Mission {
    /// Those who came out of the furnace with Kiln. In a war of armies they obey the player,
    /// at home they guard the Core.
    fn place_saved(self, world: &mut World) -> Vec<UnitId> {
        let owner = match self.id {
            MissionId::Foundry => 0,
            _ => world.crew(0),
        };
        let front = match self.id {
            MissionId::Night => world.map().core(0) + Vec2::new(24.0, 0.0),
            _ => world.map().base(0) + Vec2::new(8.0, 0.0),
        };
        (0..self.company.saved.min(MOST_SAVED))
            .filter_map(|k| {
                let (row, column) = ((k / 5) as f32, (k % 5) as f32 - 2.0);
                world.spawn(Kind::Bot, owner, front + Vec2::new(row * 2.2, column * 2.4))
            })
            .collect()
    }
}

impl World {
    /// The extra player who has the units of a team that nobody commands.
    fn crew(&self, team: usize) -> u8 {
        (self.players.len() - 2 + team) as u8
    }

    /// The children are harder to kill than other engines of their kind.
    pub(crate) fn friend_damage(&self, i: usize) -> f32 {
        if self.is_spared(i) {
            0.0
        } else if self.friends.contains(&Some(self.ids[i])) {
            FRIEND_DAMAGE
        } else {
            1.0
        }
    }

    /// Brood does not fire at her own children.
    pub(crate) fn spared_friends(&self) -> [Option<UnitId>; 3] {
        if self.spares_friends {
            self.friends
        } else {
            [None; 3]
        }
    }

    pub(crate) fn is_spared(&self, i: usize) -> bool {
        self.spared_friends().contains(&Some(self.ids[i]))
    }

    fn mend_friends(&mut self) {
        for id in self.friends.into_iter().flatten() {
            if self.is_alive(id) && self.seconds_since_hit(id) > FRIEND_REST {
                let i = self.slot(id);
                self.heal(i, self.full_health(i) * FRIEND_MENDS * DT);
            }
        }
    }

    /// The children stay with Kiln, and wait at the Core while he is gone.
    fn lead_friends(&mut self) {
        let (at, way) = match self.players[0].commander {
            Some(id) => (self.position(id), Vec2::from_angle(self.heading(id))),
            None => (self.map().base(0), Vec2::X),
        };
        let guns = self.bodies.iter().zip(&self.position);
        let guns = guns.filter(|(body, _)| body.team == 1 && body.kind.is_landmark());
        let guns: Vec<Vec2> = guns.map(|(_, &p)| p).collect();
        for (k, place) in FRIEND_PLACES.into_iter().enumerate() {
            let Some(id) = self.friends[k].filter(|&id| self.is_alive(id)) else {
                continue;
            };
            let mut target = at + way.rotate(place);
            for gun in &guns {
                let apart = target - *gun;
                if apart.length() < FRIEND_DISTANCE {
                    target = *gun + apart.normalize_or(-Vec2::X) * FRIEND_DISTANCE;
                }
            }
            let far = self.position(id).distance(target);
            let is_under_fire = guns
                .iter()
                .any(|gun| gun.distance(self.position(id)) < FRIEND_DISTANCE - 2.0);
            if far > FRIEND_FIGHT || is_under_fire {
                self.order_move(&[id], target, false);
            } else if far > FRIEND_LEASH {
                self.order_attack_move(&[id], target, false);
            }
        }
    }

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
