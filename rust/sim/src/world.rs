//! World state, orders and the order of things within a tick.
//! Movement is in `movement.rs`, weapons are in `combat.rs`.

use crate::combat::{Combat, Gun};
use crate::control::Toss;
use crate::economy::{Factory, Player, Team, Wreck};
use crate::field::{Field, Traffic};
use crate::formation::{self, Member, Spot};
use crate::fountain::FOUNTAIN_RADIUS;
use crate::game::Rules;
use crate::grid::Grid;
use crate::healing_fire::HealingFire;
use crate::hero::{Slag, Zone};
use crate::kills::Kill;
use crate::kinds::Kind;
use crate::map::{Map, size_class};
use crate::movement::{Contact, Decision, Room, path_margin};
use crate::paragon::Fallen;
use crate::shrike::Lance;
use crate::stats::Cause;
use crate::status::{Status, Statuses};
use crate::tempest::Orb;
use crate::timing::{Phase, Timing};
use crate::tree::{Blessings, Rising};
use crate::view::{Hit, Wound};
use crate::vision::{TEAMS, Vision};
use crate::works::TIER_RADAR;
use glam::{IVec2, Vec2};
use std::collections::VecDeque;

pub const TICK_RATE: u32 = 30;
pub const DT: f32 = 1.0 / TICK_RATE as f32;

const VISION_INTERVAL: u32 = 3;
const TRAFFIC_INTERVAL: u32 = 10;
/// Smaller groups never fill a route on their own.
const TRAFFIC_GROUP: usize = 120;
/// How much further than its units the path of a group is solved again. Units leave their
/// path to fight whoever they see.
const TRAFFIC_MARGIN: f32 = 80.0;
/// Along a drawn line, units share a path if their places are this close to its end.
const LINE_SECTION: f32 = 12.0;
/// How often units chasing a target get a new path.
const CHASE_INTERVAL: u32 = 12;
/// Splitting work into smaller pieces than this costs more than it saves.
pub(crate) const PARALLEL_CHUNK: usize = 256;
/// With fewer units there is only one piece. To wake another thread for it costs more time than
/// the work itself.
pub(crate) const CROWD: usize = 2 * PARALLEL_CHUNK;
const DEAD: u32 = u32::MAX;

/// Stays valid for the whole match and is never used again after a unit's death.
pub type UnitId = u32;

/// What a unit does about enemies on its way.
#[derive(Clone, Copy, PartialEq)]
pub(crate) enum Stance {
    /// Keep going, and shoot at whatever is in range.
    Pass,
    /// Stop and fight whoever is in sight.
    Engage,
    /// Only care about this one.
    Hunt(UnitId),
    /// Only care about enemies in this circle. Artillery shells it even without any.
    Area { center: Vec2, radius: f32 },
}

enum Destination<'a> {
    Point(Vec2),
    Line(&'a [Vec2]),
}

pub(crate) struct MoveOrder {
    pub field: usize,
    pub stance: Stance,
    /// Where this unit should end up, and which way it should face there.
    pub place: Vec2,
    pub facing: f32,
    /// The group's shared target and roughly how much room the group takes there.
    pub center: Vec2,
    pub crowd_radius: f32,
}

pub(crate) struct Unit {
    pub orders: VecDeque<MoveOrder>,
    /// Where an idle unit wants to stand and face.
    pub anchor: Vec2,
    pub facing: f32,
    pub clear_line: bool,
    pub closest: f32,
    pub impatience: u16,
    pub calm: u16,
    pub gun: Gun,
    pub health: f32,
    pub last_hit: u32,
    pub status: Statuses,
    /// Seconds until a building is finished.
    pub build_left: f32,
    /// Level of a building, starting at 1.
    pub tier: u8,
    /// It fell before and came back, see `Boon::Rise`.
    pub is_risen: bool,
    /// Player whose army it belongs to, or `u8::MAX`.
    pub(crate) patron: u8,
    /// Tick at which it falls apart, or 0.
    pub(crate) expires: u32,
    /// Whom a Cherub follows, or whom a Grapnel pulls next.
    pub(crate) fellow: Option<UnitId>,
    /// Tick until which no Grapnel pulls it again.
    pub(crate) free_until: u32,
}

impl Unit {
    pub fn restart_progress(&mut self) {
        self.closest = f32::INFINITY;
        self.impatience = 0;
        self.clear_line = false;
    }

    /// Stay here from now on.
    pub fn settle(&mut self, anchor: Vec2, facing: f32) {
        self.anchor = anchor;
        self.facing = facing;
        self.calm = 0;
        self.restart_progress();
    }
}

/// What contact handling needs to know about a unit, packed for fast access.
#[derive(Clone, Copy)]
pub(crate) struct Body {
    pub radius: f32,
    pub mass: f32,
    pub kind: Kind,
    pub team: u8,
    /// Index of the player it belongs to.
    pub owner: u8,
    /// On its way with an order, which gives it the right of way.
    pub pushing: bool,
    /// Factor on the speed.
    pub boost: f32,
    /// Player whose specialization this unit belongs to, or `u8::MAX`.
    pub master: u8,
}

/// One bit per team for each.
#[derive(Clone, Copy, Default)]
pub(crate) struct Known {
    pub seen: u8,
    pub radar: u8,
}

/// Unit, position and radius.
pub(crate) type Neighbor = (u32, Vec2, f32);

struct Hunt {
    target: UnitId,
    team: usize,
    hunters: Vec<UnitId>,
    /// Where to go on fighting afterwards.
    then: Option<Vec2>,
}

pub struct World {
    pub(crate) map: Map,
    pub(crate) tick: u32,
    pub(crate) timing: Timing,
    pub(crate) combat_enabled: bool,

    // Per living unit, in no particular order.
    pub(crate) ids: Vec<UnitId>,
    pub(crate) units: Vec<Unit>,
    pub(crate) bodies: Vec<Body>,
    pub(crate) position: Vec<Vec2>,
    pub(crate) previous: Vec<Vec2>,
    pub(crate) velocity: Vec<Vec2>,
    /// Actual movement averaged over a few ticks; decides where walking units look.
    pub(crate) drift: Vec<Vec2>,
    /// Being thrown around by explosions.
    pub(crate) knock: Vec<Vec2>,
    pub(crate) heading: Vec<f32>,
    pub(crate) previous_heading: Vec<f32>,
    pub(crate) level: Vec<f32>,
    pub(crate) known: Vec<Known>,
    /// Index of each unit ever made, or `DEAD`.
    slots: Vec<u32>,

    pub(crate) fields: Vec<Option<Field>>,
    field_users: Vec<usize>,
    /// Fields that stay, although nobody uses them at the moment.
    kept_fields: Vec<usize>,
    next_field: usize,
    pub(crate) traffic: Traffic,
    hunts: Vec<Hunt>,
    pub(crate) vision: Vision,
    pub(crate) combat: Combat,
    /// What commanders hit in this tick, for the players who own them.
    pub(crate) hits: Vec<(u8, Hit)>,
    /// What hurt the commanders in this tick, and the player of each.
    pub(crate) wounds: Vec<(u8, Wound)>,
    pub(crate) players: Vec<Player>,
    pub(crate) teams: [Team; TEAMS],
    pub(crate) factories: Vec<Factory>,
    pub(crate) wrecks: Vec<Wreck>,
    /// Player and wreck position of everything being reclaimed right now.
    pub(crate) reclaiming: Vec<(u8, Vec2)>,
    /// Part of the reclaimed metal that goes to the team.
    pub(crate) team_share: f32,
    /// Whether players may build factories.
    pub(crate) has_factories: bool,
    pub(crate) rules: Rules,
    /// Whether commanders gain levels, and works add to the waves.
    pub(crate) is_lanes: bool,
    pub(crate) healing_fires: Vec<HealingFire>,
    pub(crate) winner: Option<u8>,
    /// In the campaign: those who stay with Kiln.
    pub(crate) friends: [Option<UnitId>; 3],
    /// Nobody on the other side fires at them.
    pub(crate) spares_friends: bool,
    pub(crate) kills: Vec<Kill>,
    /// Whether each team's Core cannot be hurt right now.
    pub(crate) is_core_guarded: [bool; TEAMS],
    /// Teams that have lost all bastions on a lane.
    pub(crate) is_broken: [bool; TEAMS],
    /// How much stronger the level makes the units of each team, see `measure_steel`.
    pub(crate) steel: [f32; TEAMS],
    /// See `measure_blessings`.
    pub(crate) blessings: [Blessings; TEAMS],
    pub(crate) risings: Vec<Rising>,
    /// Places, damage and causes of units that burst.
    pub(crate) ember_blasts: Vec<(Vec2, f32, Cause)>,
    /// Places where nothing may be built.
    pub(crate) reserved: Vec<(Vec2, f32)>,
    pub(crate) has_fountains: bool,
    /// Hit by a storm a moment ago.
    pub(crate) struck: Vec<(UnitId, u32)>,
    pub(crate) slags: Vec<Slag>,
    pub(crate) lances: Vec<Lance>,
    pub(crate) orbs: Vec<Orb>,
    pub(crate) fallen: Vec<Fallen>,
    /// Came back from the dead and have no orders yet.
    pub(crate) raised: Vec<UnitId>,
    pub(crate) zones: Vec<Zone>,
    pub(crate) tosses: Vec<Toss>,
    /// Infested units that fell: whose drones come out, and where.
    pub(crate) hosts: Vec<(usize, Vec2)>,

    // Scratch buffers reused between ticks.
    pub(crate) desired: Vec<Vec2>,
    pub(crate) intent: Vec<Vec2>,
    pub(crate) pairs: Vec<(u32, u32)>,
    pub(crate) contacts: Vec<Contact>,
    pub(crate) rooms: Vec<Room>,
    pub(crate) paces: Vec<f32>,
    pub(crate) row_pairs: Vec<Vec<(u32, u32)>>,
    pub(crate) decisions: Vec<Decision>,
    pub(crate) neighbors: Vec<Neighbor>,
    pub(crate) large: Vec<Neighbor>,
    pub(crate) grid: Grid<Neighbor>,
}

impl World {
    /// One player in each team.
    pub fn new(map: Map) -> Self {
        Self::with_players(map, &[0, 1])
    }

    /// `teams` holds the team of each player.
    pub fn with_players(map: Map, teams: &[u8]) -> Self {
        Self {
            tick: 0,
            timing: Timing::new(),
            combat_enabled: true,
            ids: Vec::new(),
            units: Vec::new(),
            bodies: Vec::new(),
            position: Vec::new(),
            previous: Vec::new(),
            velocity: Vec::new(),
            drift: Vec::new(),
            knock: Vec::new(),
            heading: Vec::new(),
            previous_heading: Vec::new(),
            level: Vec::new(),
            known: Vec::new(),
            slots: Vec::new(),
            fields: Vec::new(),
            field_users: Vec::new(),
            kept_fields: Vec::new(),
            next_field: 0,
            traffic: Traffic::new(&map),
            hunts: Vec::new(),
            vision: Vision::new(&map),
            combat: Combat::new(),
            hits: Vec::new(),
            wounds: Vec::new(),
            players: teams.iter().map(|&team| Player::new(team)).collect(),
            teams: Default::default(),
            factories: Vec::new(),
            wrecks: Vec::new(),
            reclaiming: Vec::new(),
            team_share: 0.25,
            has_factories: true,
            rules: Rules::default(),
            is_lanes: false,
            healing_fires: Vec::new(),
            winner: None,
            friends: [None; 3],
            spares_friends: false,
            kills: Vec::new(),
            is_core_guarded: [false; TEAMS],
            is_broken: [false; TEAMS],
            steel: [1.0; TEAMS],
            blessings: Default::default(),
            risings: Vec::new(),
            ember_blasts: Vec::new(),
            reserved: Vec::new(),
            has_fountains: false,
            struck: Vec::new(),
            slags: Vec::new(),
            lances: Vec::new(),
            orbs: Vec::new(),
            fallen: Vec::new(),
            raised: Vec::new(),
            zones: Vec::new(),
            tosses: Vec::new(),
            hosts: Vec::new(),
            desired: Vec::new(),
            intent: Vec::new(),
            pairs: Vec::new(),
            contacts: Vec::new(),
            rooms: Vec::new(),
            paces: Vec::new(),
            row_pairs: Vec::new(),
            decisions: Vec::new(),
            neighbors: Vec::new(),
            large: Vec::new(),
            grid: Grid::new(),
            map,
        }
    }

    /// Peaceful worlds are for testing movement.
    pub fn set_combat(&mut self, enabled: bool) {
        self.combat_enabled = enabled;
    }

    pub fn map(&self) -> &Map {
        &self.map
    }

    pub fn vision(&self) -> &Vision {
        &self.vision
    }

    pub fn tick(&self) -> u32 {
        self.tick
    }

    /// Milliseconds that each phase of the latest tick took, in the order of `Phase::ALL`.
    pub fn phase_ms(&self) -> &[f32] {
        &self.timing.spent
    }

    /// A number for the exact state of all units and shots. Two runs with the same orders
    /// have the same number in each tick.
    pub fn checksum(&self) -> u64 {
        let mut sum = self.tick as u64;
        let mut add = |value: u32| {
            sum = (sum ^ value as u64).wrapping_mul(0x0000_0100_0000_01B3);
            sum ^= sum >> 29;
        };
        for (i, unit) in self.units.iter().enumerate() {
            add(self.ids[i]);
            add(unit.orders.len() as u32);
            add(unit.gun.target.unwrap_or(UnitId::MAX));
            let (p, v) = (self.position[i], self.velocity[i]);
            for value in [
                p.x,
                p.y,
                v.x,
                v.y,
                self.heading[i],
                self.level[i],
                unit.gun.aim,
                unit.health,
            ] {
                add(value.to_bits());
            }
        }
        for shot in self.projectiles() {
            for value in shot.position.to_array() {
                add(value.to_bits());
            }
        }
        sum
    }

    pub fn len(&self) -> usize {
        self.ids.len()
    }

    pub fn is_empty(&self) -> bool {
        self.ids.is_empty()
    }

    /// Ids of all living units.
    pub fn ids(&self) -> &[UnitId] {
        &self.ids
    }

    pub fn is_alive(&self, id: UnitId) -> bool {
        self.find(id).is_some()
    }

    pub(crate) fn find(&self, id: UnitId) -> Option<usize> {
        let slot = *self.slots.get(id as usize)?;
        (slot != DEAD).then_some(slot as usize)
    }

    pub(crate) fn slot(&self, id: UnitId) -> usize {
        self.find(id).expect("the unit is alive")
    }

    pub fn kind(&self, id: UnitId) -> Kind {
        self.bodies[self.slot(id)].kind
    }

    pub fn team(&self, id: UnitId) -> u8 {
        self.bodies[self.slot(id)].team
    }

    /// Index of the player this unit belongs to.
    pub fn owner(&self, id: UnitId) -> u8 {
        self.bodies[self.slot(id)].owner
    }

    /// The team whose enemy lost its Core.
    pub fn winner(&self) -> Option<u8> {
        self.winner
    }

    /// While its guards stand, a Core cannot be hurt.
    pub fn is_core_guarded(&self, team: usize) -> bool {
        self.is_core_guarded[team]
    }

    /// Whether a team has lost all bastions on a lane. From then on its end is near.
    pub fn is_broken(&self, team: usize) -> bool {
        self.is_broken[team]
    }

    pub fn is_moving(&self, id: UnitId) -> bool {
        !self.units[self.slot(id)].orders.is_empty()
    }

    pub fn position(&self, id: UnitId) -> Vec2 {
        self.position[self.slot(id)]
    }

    pub fn heading(&self, id: UnitId) -> f32 {
        self.heading[self.slot(id)]
    }

    /// Position and heading one tick ago. The heading may differ by a full turn.
    pub fn previous(&self, id: UnitId) -> (Vec2, f32) {
        let i = self.slot(id);
        (self.previous[i], self.previous_heading[i])
    }

    /// Which way the weapon points, now and one tick ago.
    pub fn aim(&self, id: UnitId) -> (f32, f32) {
        let gun = &self.units[self.slot(id)].gun;
        (gun.aim, gun.previous_aim)
    }

    /// Remaining health from 0 to 1.
    pub fn health(&self, id: UnitId) -> f32 {
        let i = self.slot(id);
        self.units[i].health / self.full_health(i)
    }

    pub fn seconds_since_hit(&self, id: UnitId) -> f32 {
        (self.tick - self.units[self.slot(id)].last_hit.min(self.tick)) as f32 * DT
    }

    /// From 0 to 1; 1 for everything that is not under construction.
    pub fn build_progress(&self, id: UnitId) -> f32 {
        let i = self.slot(id);
        let seconds = self.bodies[i].kind.structure().map_or(1.0, |s| s.seconds);
        1.0 - (self.units[i].build_left / seconds).clamp(0.0, 1.0)
    }

    /// Level of a building, from 1 to `MAX_TIER`. 1 for everything else.
    pub fn tier(&self, id: UnitId) -> u8 {
        self.units[self.slot(id)].tier
    }

    pub fn has_status(&self, id: UnitId, status: Status) -> bool {
        self.units[self.slot(id)].status.has(status, self.tick)
    }

    pub fn is_stoked(&self, id: UnitId) -> bool {
        self.has_status(id, Status::Stoked)
    }

    /// Does the team see this unit with its own eyes?
    pub fn is_seen(&self, team: usize, id: UnitId) -> bool {
        self.known[self.slot(id)].seen & (1 << team) != 0
    }

    pub fn is_on_radar(&self, team: usize, id: UnitId) -> bool {
        self.known[self.slot(id)].radar & (1 << team) != 0
    }

    pub fn commander(&self, player: usize) -> Option<UnitId> {
        self.players[player].commander
    }

    /// Which commander a player has, whether it is alive or not.
    pub fn commander_kind(&self, player: usize) -> Kind {
        self.players[player].hero.kind
    }

    /// Seconds until a dead commander returns.
    pub fn respawn_seconds(&self, player: usize) -> Option<f32> {
        let due = self.players[player].respawn;
        due.map(|due| due.saturating_sub(self.tick) as f32 * DT)
    }

    /// Bring a player's commander into the game, next to those of the teammates.
    pub fn spawn_commander(&mut self, player: usize) -> Option<UnitId> {
        let at = self.spawn_place(player);
        self.spawn(self.players[player].hero.kind, player as u8, at)
    }

    /// Add a unit at the closest place to `at` where it fits.
    /// `None` if the map has no room for this size at all.
    pub fn spawn(&mut self, kind: Kind, owner: u8, at: Vec2) -> Option<UnitId> {
        let team = self.players[owner as usize].team;
        let stats = kind.stats();
        let position = if kind == Kind::Core {
            // Stands on its own foundation, where nobody can walk.
            at
        } else {
            let class = size_class(stats.radius);
            let cell = self.map.nearest_passable(class, at, None)?;
            if cell == self.map.cell_at(at) {
                at
            } else {
                self.map.cell_center(cell)
            }
        };
        let heading = if team == 0 { 0.0 } else { std::f32::consts::PI };
        let id = self.slots.len() as UnitId;
        self.slots.push(self.ids.len() as u32);
        self.ids.push(id);
        self.units.push(Unit {
            orders: VecDeque::new(),
            anchor: position,
            facing: heading,
            clear_line: false,
            closest: f32::INFINITY,
            impatience: 0,
            calm: 0,
            gun: Gun::new(heading, id),
            health: stats.health,
            last_hit: 0,
            status: Statuses::default(),
            build_left: 0.0,
            tier: 1,
            is_risen: false,
            patron: u8::MAX,
            expires: 0,
            fellow: None,
            free_until: 0,
        });
        self.bodies.push(Body {
            radius: stats.radius,
            mass: stats.mass,
            kind,
            team,
            owner,
            pushing: false,
            boost: 1.0,
            master: u8::MAX,
        });
        self.position.push(position);
        self.previous.push(position);
        self.velocity.push(Vec2::ZERO);
        self.drift.push(Vec2::ZERO);
        self.knock.push(Vec2::ZERO);
        self.heading.push(heading);
        self.previous_heading.push(heading);
        self.level.push(self.map.ground().height(position));
        self.known.push(Known {
            seen: 1 << team,
            radar: 0,
        });
        if kind.is_commander() {
            let player = &mut self.players[owner as usize];
            player.commander = Some(id);
            player.hero.kind = kind;
            let i = self.ids.len() - 1;
            self.units[i].health = self.full_health(i);
        }
        if kind == Kind::Factory {
            let ahead = Vec2::new(if team == 0 { 9.0 } else { -9.0 }, 0.0);
            self.factories
                .push(Factory::new(id, owner, position + ahead));
        }
        Some(id)
    }

    pub(crate) fn remove(&mut self, i: usize) {
        self.slots[self.ids[i] as usize] = DEAD;
        self.ids.swap_remove(i);
        self.units.swap_remove(i);
        self.bodies.swap_remove(i);
        self.position.swap_remove(i);
        self.previous.swap_remove(i);
        self.velocity.swap_remove(i);
        self.drift.swap_remove(i);
        self.knock.swap_remove(i);
        self.heading.swap_remove(i);
        self.previous_heading.swap_remove(i);
        self.level.swap_remove(i);
        self.known.swap_remove(i);
        if let Some(&moved) = self.ids.get(i) {
            self.slots[moved as usize] = i as u32;
        }
    }

    /// Send units to `target`. With `queue`, after their current orders.
    pub fn order_move(&mut self, ids: &[UnitId], target: Vec2, queue: bool) {
        self.send(ids, Destination::Point(target), queue, Stance::Pass);
    }

    /// Spread the units along a line instead of gathering them at a point.
    /// With `attack`, they fight every enemy on the way.
    pub fn order_line(&mut self, ids: &[UnitId], points: &[Vec2], queue: bool, attack: bool) {
        let stance = if attack { Stance::Engage } else { Stance::Pass };
        if !points.is_empty() {
            self.send(ids, Destination::Line(points), queue, stance);
        }
    }

    /// Attack everything within a circle, and nothing else.
    pub fn order_attack_area(&mut self, ids: &[UnitId], center: Vec2, radius: f32) {
        let stance = Stance::Area { center, radius };
        self.send(ids, Destination::Point(center), false, stance);
    }

    /// Like `order_move`, but fight every enemy on the way.
    pub fn order_attack_move(&mut self, ids: &[UnitId], target: Vec2, queue: bool) {
        self.send(ids, Destination::Point(target), queue, Stance::Engage);
    }

    /// Like `order_attack_move`, but a commander first takes on the enemy closest to that
    /// place, if it can reach one from where it stands.
    pub fn order_attack_at(&mut self, ids: &[UnitId], place: Vec2, queue: bool) {
        self.order_attack_move(ids, place, queue);
        if queue {
            return;
        }
        for &id in ids {
            let victim = self
                .find(id)
                .filter(|&i| self.bodies[i].kind.is_commander())
                .and_then(|i| self.closest_victim(i, place));
            if let Some(victim) = victim {
                self.hunt(&[id], victim, Some(place));
            }
        }
    }

    /// Follow and destroy one enemy.
    pub fn order_attack(&mut self, ids: &[UnitId], target: UnitId) {
        self.hunt(ids, target, None);
    }

    fn hunt(&mut self, ids: &[UnitId], target: UnitId, then: Option<Vec2>) {
        let (Some(place), Some(&first)) =
            (self.find(target), ids.iter().find(|&&id| self.is_alive(id)))
        else {
            return;
        };
        let team = self.team(first) as usize;
        let place = Destination::Point(self.position[place]);
        self.send(ids, place, false, Stance::Hunt(target));
        self.hunts.push(Hunt {
            target,
            team,
            hunters: ids.to_vec(),
            then,
        });
    }

    pub fn order_stop(&mut self, ids: &[UnitId]) {
        for i in ids
            .iter()
            .filter_map(|&id| self.find(id))
            .collect::<Vec<_>>()
        {
            self.units[i].orders.clear();
            self.units[i].gun.promised = 0;
            self.units[i].settle(self.position[i], self.heading[i]);
        }
    }

    fn send(&mut self, ids: &[UnitId], to: Destination, queue: bool, stance: Stance) {
        // In siege mode, a commander attacks what it is told to, but walks nowhere.
        let stays = |world: &Self, i: usize| stance == Stance::Pass && world.is_rooted(i);
        // Any other order replaces a building that the commander was walking to.
        for player in &mut self.players {
            if player.commander.is_some_and(|id| ids.contains(&id)) {
                player.hero.plan = None;
                player.hero.recall = 0.0;
                player.hero.is_engaged = stance != Stance::Pass;
            }
        }
        let movers: Vec<(usize, Kind, Vec2)> = ids
            .iter()
            .filter_map(|&id| self.find(id))
            .filter(|&i| self.bodies[i].kind.is_mobile() && !stays(self, i))
            .map(|i| {
                let start = match self.units[i].orders.back() {
                    Some(last) if queue => last.place,
                    _ => self.position[i],
                };
                (i, self.bodies[i].kind, start)
            })
            .collect();
        if movers.is_empty() {
            return;
        }
        // With a line, everyone's place is known from the start.
        let spots = match to {
            Destination::Point(_) => None,
            Destination::Line(points) => {
                let units: Vec<_> = movers.iter().map(|&(_, kind, p)| (kind, p)).collect();
                Some(formation::along_line(&self.map, points, &units))
            }
        };

        // Units that cannot share a path (different size, cut off from each other, or
        // far apart on a line) are routed separately.
        struct Route {
            class: usize,
            component: u16,
            goal: usize,
            center: Vec2,
            starts: Vec<usize>,
        }
        let mut routes: Vec<Route> = Vec::new();
        // Mover and route.
        let mut sent: Vec<(usize, usize)> = Vec::with_capacity(movers.len());
        for (m, &(_, kind, start)) in movers.iter().enumerate() {
            let class = size_class(kind.stats().radius);
            let target = match (&spots, &to) {
                (Some(spots), _) => spots[m].place,
                (None, &Destination::Point(target)) => target,
                (None, Destination::Line(_)) => unreachable!("lines have spots"),
            };
            // Aircraft need no path, so theirs starts where it ends.
            let from = if kind.flies() { target } else { start };
            let Some(cell) = self.map.nearest_passable(class, from, None) else {
                continue;
            };
            let component = self.map.component(class, cell);
            let known = routes.iter().position(|r| {
                (r.class, r.component) == (class, component)
                    // On a line, everyone must see their place from the end of the path.
                    && (spots.is_none()
                        || r.center.distance(target) < LINE_SECTION
                            && self.map.clear_line(r.center, target, kind.stats().radius))
            });
            let route = known.unwrap_or_else(|| {
                let goal = self
                    .map
                    .nearest_passable(class, target, Some(component))
                    .expect("a unit stands in this component");
                routes.push(Route {
                    class,
                    component,
                    goal,
                    center: if goal == self.map.cell_at(target) {
                        target
                    } else {
                        self.map.cell_center(goal)
                    },
                    starts: Vec::new(),
                });
                routes.len() - 1
            });
            routes[route].starts.push(cell);
            sent.push((m, route));
        }

        let area: f32 = movers
            .iter()
            .map(|(_, kind, _)| kind.stats().radius.powi(2) * 4.0)
            .sum();
        let crowd_radius = if spots.is_some() {
            LINE_SECTION
        } else {
            (area / std::f32::consts::PI).sqrt() + 1.0
        };
        let requests: Vec<(usize, usize, &[usize])> = routes
            .iter()
            .map(|r| (r.goal, r.class, r.starts.as_slice()))
            .collect();
        let is_straight = matches!(to, Destination::Point(target)
            if !queue && movers.len() == 1 && self.is_straight(movers[0].0, routes.first().map(|r| r.goal), target));
        let fields = self.acquire_fields(&requests, path_margin(crowd_radius), is_straight);

        let spots = match (spots, to) {
            (Some(spots), _) => sent.iter().map(|&(m, _)| spots[m]).collect(),
            (None, Destination::Point(target)) => {
                let members: Vec<Member> = sent
                    .iter()
                    .map(|&(m, route)| Member {
                        kind: movers[m].1,
                        start: movers[m].2,
                        center: routes[route].center,
                    })
                    .collect();
                let heading = movers.iter().map(|m| Vec2::from_angle(self.heading[m.0]));
                self.gather(target, crowd_radius, heading.sum(), &members, |member| {
                    fields[sent[member].1]
                })
            }
            (None, Destination::Line(_)) => unreachable!("lines have spots"),
        };
        for (&(m, route), spot) in sent.iter().zip(spots) {
            let unit = &mut self.units[movers[m].0];
            if !queue {
                unit.orders.clear();
            }
            if unit.orders.is_empty() {
                unit.restart_progress();
            }
            unit.orders.push_back(MoveOrder {
                field: fields[route],
                stance,
                place: spot.place,
                facing: spot.facing.to_angle(),
                center: routes[route].center,
                crowd_radius,
            });
        }
    }

    /// Whether this unit sees the place where it will stand, so that it needs no path. The
    /// orders of a player who holds the mouse button are mostly like this, 30 per second.
    fn is_straight(&self, i: usize, goal: Option<usize>, target: Vec2) -> bool {
        let radius = self.bodies[i].radius;
        goal == Some(self.map.cell_at(target))
            && target.cmpge(Vec2::ZERO).all()
            && target.cmplt(self.map.size()).all()
            && self.map.clearance_at(target).0 >= radius
            && (self.bodies[i].kind.flies()
                || self.map.clear_line(self.position[i], target, radius))
    }

    /// A formation around one point, facing the direction of travel.
    fn gather(
        &self,
        target: Vec2,
        crowd_radius: f32,
        heading: Vec2,
        members: &[Member],
        field_of: impl Fn(usize) -> usize,
    ) -> Vec<Spot> {
        let average = members.iter().map(|m| m.start).sum::<Vec2>() / members.len() as f32;
        // A short shuffle keeps the formation where it looks instead of turning it around.
        let facing = if average.distance(target) > crowd_radius * 0.5 {
            (target - average).normalize()
        } else {
            heading.normalize_or(Vec2::X)
        };
        let size = self.map.size();
        let fits = |member: usize, place: Vec2| {
            let field = self.fields[field_of(member)].as_ref().expect("acquired");
            let direct = place.distance(members[member].center);
            place.cmpge(Vec2::ZERO).all()
                && place.cmplt(size).all()
                && self.map.clearance_at(place).0 >= members[member].kind.stats().radius
                // Close by foot as well, not just on the other side of a wall.
                && field.distance(&self.map, self.map.cell_at(place)) <= direct * 2.0 + 4.0
        };
        formation::plan(target, facing, members, fits)
            .into_iter()
            .map(|place| Spot { place, facing })
            .collect()
    }

    /// Place or remove a building footprint. Units reroute at once.
    pub fn set_building(&mut self, min: IVec2, max: IVec2, present: bool) {
        self.map.set_building(min, max, present);
        self.vision.obstacle_changed(&self.map, min, max);
        self.free_unused();
        let (map, traffic) = (&self.map, &self.traffic);
        std::thread::scope(|scope| {
            for field in self.fields.iter_mut().flatten() {
                scope.spawn(move || {
                    let goal = map.cell_center(field.goal);
                    if let Some(goal) = map.nearest_passable(field.class, goal, None) {
                        *field = if field.is_solved() {
                            Field::solve(map, goal, field.class, None, traffic)
                        } else {
                            Field::unsolved(goal, field.class)
                        };
                    }
                });
            }
        });
        let mobile = |body: &Body| body.kind.is_mobile();
        let units = self.units.iter_mut().zip(&self.bodies);
        for (unit, body) in units.filter(|(_, body)| mobile(body)) {
            let class = size_class(body.radius);
            let fix = |p: &mut Vec2| {
                if self.map.clearance_at(*p).0 < body.radius
                    && let Some(cell) = self.map.nearest_passable(class, *p, None)
                {
                    *p = self.map.cell_center(cell);
                }
            };
            fix(&mut unit.anchor);
            unit.orders
                .iter_mut()
                .for_each(|order| fix(&mut order.place));
            unit.restart_progress();
        }
    }

    pub fn step(&mut self) {
        self.timing.start();
        self.previous.copy_from_slice(&self.position);
        self.previous_heading.copy_from_slice(&self.heading);
        if self.tick.is_multiple_of(TICK_RATE) {
            self.free_unused();
        }
        if self.tick.is_multiple_of(CHASE_INTERVAL) {
            self.refresh_hunts();
        }
        if self.tick.is_multiple_of(TRAFFIC_INTERVAL) {
            self.reroute_traffic();
        }
        self.timing.end(Phase::Paths);
        self.look_around();
        self.timing.end(Phase::Vision);
        self.update_heroes();
        self.move_units();
        for ((level, &p), body) in self.level.iter_mut().zip(&self.position).zip(&self.bodies) {
            let ground = self.map.ground().height(p);
            *level = if body.kind.flies() {
                climb(*level, ground)
            } else {
                ground
            };
        }
        self.timing.end(Phase::Collide);
        if self.combat_enabled {
            self.fight();
        }
        self.run_economy();
        self.timing.end(Phase::Economy);
        self.tick += 1;
    }

    fn look_around(&mut self) {
        if self.tick.is_multiple_of(VISION_INTERVAL) {
            for team in 0..TEAMS {
                let sources = self
                    .bodies
                    .iter()
                    .zip(&self.position)
                    .zip(&self.units)
                    .filter(|((body, _), _)| body.team as usize == team)
                    .map(|((body, &p), unit)| {
                        let stats = body.kind.stats();
                        // Nobody could look out from inside of its foundation.
                        let p = if body.kind == Kind::Core {
                            self.map.base(team)
                        } else {
                            p
                        };
                        if unit.build_left > 0.0 {
                            (p, 12.0, 0.0)
                        } else {
                            (
                                p,
                                stats.sight,
                                stats.radar
                                    * (1.0 + TIER_RADAR * unit.tier.saturating_sub(1) as f32),
                            )
                        }
                    });
                // Nobody hides at someone else's fountain.
                let home = (self.map.fountain(team), FOUNTAIN_RADIUS + 10.0, 0.0);
                let sources = sources.chain(self.has_fountains.then_some(home));
                self.vision.update(&self.map, team, sources);
            }
        }
        for ((known, body), &p) in self.known.iter_mut().zip(&self.bodies).zip(&self.position) {
            let cell = self.vision.cell_at(p);
            *known = Known {
                seen: 1 << body.team,
                radar: 0,
            };
            if body.kind.is_landmark() {
                known.seen = (1 << TEAMS) - 1;
                continue;
            }
            for team in 0..TEAMS {
                known.seen |= (self.vision.sees(team, cell) as u8) << team;
                known.radar |= (self.vision.has_radar(team, cell) as u8) << team;
            }
        }
        self.hide_cloaked();
    }

    fn refresh_hunts(&mut self) {
        let mut hunts = std::mem::take(&mut self.hunts);
        hunts.retain_mut(|hunt| {
            hunt.hunters.retain(|&id| {
                self.find(id).is_some_and(|i| {
                    let order = self.units[i].orders.front();
                    order.is_some_and(|o| o.stance == Stance::Hunt(hunt.target))
                })
            });
            if hunt.hunters.is_empty() {
                return false;
            }
            match self.find(hunt.target) {
                Some(target) if self.known[target].seen & (1 << hunt.team) != 0 => {
                    let place = self.position[target];
                    let place = Destination::Point(place);
                    self.send(&hunt.hunters, place, false, Stance::Hunt(hunt.target));
                    true
                }
                _ => {
                    match hunt.then {
                        Some(then) => self.order_attack_move(&hunt.hunters, then, false),
                        None => self.order_stop(&hunt.hunters),
                    }
                    false
                }
            }
        });
        self.hunts = hunts;
    }

    /// Solve the paths of one large group again, around current traffic jams.
    fn reroute_traffic(&mut self) {
        self.traffic.update(&self.map, TRAFFIC_INTERVAL as f32);
        let count = self.fields.len();
        let due = (0..count)
            .map(|k| (self.next_field + k) % count)
            .find(|&i| self.field_users.get(i).is_some_and(|&n| n >= TRAFFIC_GROUP));
        if let Some(i) = due {
            if let Some(field) = &self.fields[i] {
                let (goal, class) = (field.goal, field.class);
                let starts = self.starts_of(i, class);
                // The next wave needs all of a path that stays.
                let needed =
                    (!self.kept_fields.contains(&i)).then_some((starts.as_slice(), TRAFFIC_MARGIN));
                self.fields[i] = Some(Field::solve(&self.map, goal, class, needed, &self.traffic));
            }
            self.next_field = i + 1;
        }
    }

    /// The cells from which units follow a field, now or after their earlier orders.
    fn starts_of(&self, field: usize, class: usize) -> Vec<usize> {
        let units = self.units.iter().zip(&self.position);
        let starts = units.flat_map(|(unit, &p)| {
            let before = std::iter::once(p).chain(unit.orders.iter().map(|order| order.place));
            let orders = unit.orders.iter().zip(before);
            orders.filter_map(move |(order, start)| (order.field == field).then_some(start))
        });
        starts
            .filter_map(|p| self.map.nearest_passable(class, p, None))
            .collect()
    }

    /// Fields for the given (goal, class, starts), solving the missing ones in parallel. With
    /// `is_straight`, nobody needs a path yet, so new ones stay unsolved.
    fn acquire_fields(
        &mut self,
        requests: &[(usize, usize, &[usize])],
        margin: f32,
        is_straight: bool,
    ) -> Vec<usize> {
        let mut jobs = Vec::new();
        let mut result = Vec::with_capacity(requests.len());
        for &(goal, class, starts) in requests {
            let existing = self.fields.iter().position(|f| {
                f.as_ref().is_some_and(|f| {
                    let reaches = |&c: &usize| f.distance(&self.map, c).is_finite();
                    (f.goal, f.class) == (goal, class)
                        // Not one that would have to be solved further.
                        && (!is_straight || !f.is_solved() || starts.iter().all(reaches))
                })
            });
            let index = match existing {
                Some(i) => {
                    let field = self.fields[i].as_ref().expect("found above");
                    let unsolved = |&c: &usize| field.distance(&self.map, c).is_infinite();
                    if !is_straight && !field.is_solved() {
                        jobs.push((i, goal, class, Some((starts, margin))));
                    } else if !is_straight && !field.complete && starts.iter().any(unsolved) {
                        jobs.push((i, goal, class, None));
                    }
                    i
                }
                None => {
                    let used = |i: usize| jobs.iter().any(|j: &(usize, _, _, _)| j.0 == i);
                    let free = (0..self.fields.len())
                        .find(|&i| self.fields[i].is_none() && !used(i))
                        .unwrap_or_else(|| {
                            self.fields.push(None);
                            self.fields.len() - 1
                        });
                    if is_straight {
                        self.fields[free] = Some(Field::unsolved(goal, class));
                    } else {
                        jobs.push((free, goal, class, Some((starts, margin))));
                    }
                    free
                }
            };
            result.push(index);
        }
        let (map, traffic) = (&self.map, &self.traffic);
        if let [(i, goal, class, needed)] = jobs[..] {
            self.fields[i] = Some(Field::solve(map, goal, class, needed, traffic));
        } else {
            let solved: Vec<(usize, Field)> = std::thread::scope(|scope| {
                let threads: Vec<_> = jobs
                    .into_iter()
                    .map(|(i, goal, class, needed)| {
                        scope.spawn(move || (i, Field::solve(map, goal, class, needed, traffic)))
                    })
                    .collect();
                threads
                    .into_iter()
                    .map(|t| t.join().expect("path solving does not panic"))
                    .collect()
            });
            for (i, field) in solved {
                self.fields[i] = Some(field);
            }
        }
        result
    }

    /// Solves the path from `start` to `target` for all units of one size, and keeps it. A
    /// wave then finds its paths instead of solving all of them in one tick.
    pub(crate) fn keep_path(&mut self, class: usize, start: Vec2, target: Vec2) {
        let Some(cell) = self.map.nearest_passable(class, start, None) else {
            return;
        };
        let component = self.map.component(class, cell);
        let goal = self
            .map
            .nearest_passable(class, target, Some(component))
            .expect("the start is in this component");
        let is_it = |f: &Option<Field>| {
            f.as_ref()
                .is_some_and(|f| (f.goal, f.class) == (goal, class))
        };
        let known = self.fields.iter().position(is_it);
        let free = || self.fields.iter().position(Option::is_none);
        let index = known.or_else(free).unwrap_or_else(|| {
            self.fields.push(None);
            self.fields.len() - 1
        });
        if !self.fields[index].as_ref().is_some_and(|f| f.complete) {
            let field = Field::solve(&self.map, goal, class, None, &self.traffic);
            self.fields[index] = Some(field);
        }
        if !self.kept_fields.contains(&index) {
            self.kept_fields.push(index);
        }
    }

    fn free_unused(&mut self) {
        self.field_users.clear();
        self.field_users.resize(self.fields.len(), 0);
        for order in self.units.iter().flat_map(|u| &u.orders) {
            self.field_users[order.field] += 1;
        }
        let fields = self.fields.iter_mut().zip(&self.field_users);
        for (i, (field, &users)) in fields.enumerate() {
            if users == 0 && !self.kept_fields.contains(&i) {
                *field = None;
            }
        }
    }
}

/// How far above the ground aircraft stay.
const ALTITUDE: f32 = 7.5;

/// The next height of an aircraft; it takes a while to follow the ground.
pub fn climb(height: f32, ground: f32) -> f32 {
    height + (ground.max(0.0) + ALTITUDE - height) * 0.07
}

pub(crate) fn wrap_angle(angle: f32) -> f32 {
    use std::f32::consts::{PI, TAU};
    let turned = angle + PI;
    // Most angles are in range already, and the remainder is a slow function call.
    if (0.0..TAU).contains(&turned) {
        turned - PI
    } else {
        turned.rem_euclid(TAU) - PI
    }
}
