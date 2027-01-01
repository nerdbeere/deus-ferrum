//! A simple computer player. It only knows what its team sees.

use crate::game::{Mode, march};
use crate::hero::BASE_RADIUS;
use crate::kinds::Kind;
use crate::world::{TICK_RATE, UnitId, World};
use glam::Vec2;
use serde::{Deserialize, Serialize};

/// What its factories make, over and over.
const MIX: [Kind; 12] = [
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Bot,
    Kind::Tank,
    Kind::Bot,
    Kind::Bot,
    Kind::AntiArmor,
    Kind::Bot,
    Kind::Tank,
    Kind::AntiArmor,
    Kind::Artillery,
];

/// How well a bot plays.
#[derive(Clone, Copy, PartialEq, Eq, Debug, Default, Serialize, Deserialize)]
pub enum Skill {
    Easy,
    #[default]
    Normal,
    Hard,
}

/// What makes the difference between the levels. All bots have the same strength and metal.
pub(crate) struct Habits {
    /// Seconds until it does something about a danger, and how often it is much too late.
    pub reaction: f32,
    pub misses: f32,
    /// Error of its abilities in meters, and how much of the way of a target it foresees.
    pub error: f32,
    pub foresight: f32,
    /// Seconds between two abilities.
    pub pause: f32,
    /// Moves between two attacks.
    pub moves: bool,
    /// Goes home below this health.
    pub caution: f32,
    /// Metal it wants to have before it improves its works, as a multiple of the price.
    pub thrift: f32,
}

impl Skill {
    pub const ALL: [Skill; 3] = [Skill::Easy, Skill::Normal, Skill::Hard];

    pub(crate) fn habits(self) -> Habits {
        match self {
            Skill::Easy => Habits {
                reaction: 0.8,
                misses: 0.7,
                error: 3.5,
                foresight: 0.0,
                pause: 4.0,
                moves: false,
                caution: 0.2,
                thrift: 2.6,
            },
            Skill::Normal => Habits {
                reaction: 0.5,
                misses: 0.5,
                error: 2.2,
                foresight: 0.35,
                pause: 2.2,
                moves: true,
                caution: 0.27,
                thrift: 1.7,
            },
            Skill::Hard => Habits {
                reaction: 0.28,
                misses: 0.2,
                error: 0.4,
                foresight: 0.8,
                pause: 0.3,
                moves: true,
                caution: 0.32,
                thrift: 1.0,
            },
        }
    }
}

/// How much more metal than the price a bot wants to have before it goes home for its works.
const WORTH_A_TRIP: f32 = 1.2;
/// How much more a bot pays for an experimental than for a step of its works, as a share.
const GIANT_TASTE: f32 = 0.9;

pub(crate) struct Bot {
    pub player: usize,
    /// Which lane it cares about.
    lane: usize,
    is_retreating: bool,
    made: usize,
    attacks: usize,
    /// It has the metal for its works, but has to go home for that.
    wants_forge: bool,
    /// Experimentals that it has sent. Never more than steps of its works.
    giants: usize,
}

impl Bot {
    pub fn new(world: &World, player: usize) -> Self {
        let team = world.players[player].team;
        let earlier = world.players[..player].iter().filter(|p| p.team == team);
        Self {
            player,
            lane: earlier.count(),
            is_retreating: false,
            made: 0,
            attacks: 0,
            wants_forge: false,
            giants: 0,
        }
    }

    pub fn update(&mut self, world: &mut World, mode: Mode, lanes: &[Vec<Vec2>]) {
        // The endless battle has its own opponent.
        if mode == Mode::Battle {
            return;
        }
        let lane = &lanes[self.lane % lanes.len()];
        // Not all bots in the same tick.
        let turn = world.tick() + self.player as u32 * 3;
        let is_busy = world.fight_well(self.player, self.is_retreating);
        if !is_busy && turn.is_multiple_of(TICK_RATE / 2) {
            self.lead(world, lane);
        }
        if mode == Mode::Lanes && turn.is_multiple_of(TICK_RATE) {
            self.improve(world);
        }
        if mode == Mode::Rts && turn.is_multiple_of(TICK_RATE) {
            self.manage(world);
            self.send_army(world, lanes);
        }
    }

    /// Where the commander goes: back when hurt, to wrecks, or along with the army.
    fn lead(&mut self, world: &mut World, lane: &[Vec2]) {
        let Some(id) = world.commander(self.player) else {
            self.is_retreating = false;
            return;
        };
        let team = world.players[self.player].team as usize;
        let p = world.position(id);
        let health = world.health(id);
        let me = &world.players[self.player];
        let caution = me.hero.skill.habits().caution * me.plan.caution;
        self.is_retreating = health < if self.is_retreating { 0.85 } else { caution };
        if self.is_retreating {
            // Take the short way if nobody is near.
            let is_far = p.distance(world.home(team)) > 60.0;
            if is_far && seen_enemies(world, team, p, 34.0).is_empty() {
                world.recall_commander(self.player);
            }
            if world.recall_seconds(self.player) <= 0.0 {
                world.order_move(&[id], world.home(team), false);
            }
            return;
        }
        if self.wants_forge && !world.can_forge(self.player) {
            // On foot if an enemy could interrupt it, until nobody is near.
            if seen_enemies(world, team, p, 34.0).is_empty() {
                world.recall_commander(self.player);
            }
            if world.recall_seconds(self.player) <= 0.0 {
                world.order_move(&[id], world.home(team), false);
            }
            return;
        }
        if self.wants_sleeper(world, id)
            && let Some(sleeper) = world.sleeper()
        {
            let at = sleeper.position;
            let is_contested = !seen_enemies(world, team, at, 22.0).is_empty();
            if p.distance(at) > 4.0 {
                if is_contested && p.distance(at) < 26.0 {
                    world.order_attack_move(&[id], at, false);
                } else {
                    world.order_move(&[id], at, false);
                }
            }
            return;
        }
        let enemies = seen_enemies(world, team, p, 28.0);
        if enemies.len() < 6 {
            let wrecks = world.wrecks().iter().map(|wreck| wreck.position);
            let near = wrecks
                .filter(|w| (8.0..32.0).contains(&w.distance(p)))
                .min_by(|a, b| a.distance(p).total_cmp(&b.distance(p)));
            if let Some(wreck) = near
                && careful(world, id, wreck) == wreck
            {
                world.order_attack_move(&[id], wreck, false);
                return;
            }
        }
        // Close behind whoever is furthest ahead on this lane.
        let goal = lane[lane.len() - 1];
        let front = world
            .ids()
            .iter()
            .copied()
            .filter(|&other| world.team(other) as usize == team)
            .filter(|&other| world.kind(other).is_mobile() && !world.kind(other).is_commander())
            .map(|other| world.position(other))
            .filter(|&q| lane_distance(lane, q) < 30.0)
            .min_by(|a, b| a.distance(goal).total_cmp(&b.distance(goal)));
        let target = match front {
            Some(front) => {
                let plan = &world.players[self.player].plan;
                let back = distance_to_front(world.kind(id)) * plan.distance;
                front + (world.map().base(team) - front).clamp_length_max(back)
            }
            // Alone, wait at the middle of the lane.
            None => lane[lane.len() / 2 - 1],
        };
        let target = careful(world, id, target);
        if p.distance(target) > 5.0 {
            world.order_attack_move(&[id], target, false);
        }
    }

    /// The closest healthy commander of the team goes for the Sleeper.
    fn wants_sleeper(&self, world: &World, id: UnitId) -> bool {
        let Some(sleeper) = world.sleeper().filter(|sleeper| sleeper.wait < 6.0) else {
            return false;
        };
        let way = |id: UnitId| world.position(id).distance(sleeper.position);
        let team = world.team(id);
        let own = (0..world.players.len()).filter(|&k| world.players[k].team == team);
        let closest = own
            .filter_map(|k| world.commander(k))
            .filter(|&id| world.health(id) > 0.6)
            .min_by(|&a, &b| way(a).total_cmp(&way(b)));
        closest == Some(id) && way(id) < 130.0
    }

    /// Spend points on abilities and metal on works.
    fn improve(&mut self, world: &mut World) {
        let plan = world.players[self.player].plan;
        let first = plan.first;
        if !plan.is_focused {
            // Each ability once.
            let others = (0..4).filter(|&slot| slot != first);
            for slot in std::iter::once(first).chain(others) {
                if world.progress(self.player).ranks[slot] == 0 {
                    world.learn(self.player, slot);
                }
            }
        }
        let others = [2, 1, 0].into_iter().filter(|&slot| slot != first);
        let next = |world: &World| {
            let progress = world.progress(self.player);
            let new = others.clone().filter(|&slot| progress.ranks[slot] == 0);
            let mut order = [3, first].into_iter().chain(new).chain(others.clone());
            order.find(|&slot| progress.can_learn(slot))
        };
        while let Some(slot) = next(world) {
            world.learn(self.player, slot);
        }
        let wanted = plan.works[self.made % plan.works.len()];
        let works: Vec<UnitId> = world.works_of(self.player).collect();
        let is_wanted = |&&id: &&UnitId| world.kind(id) == wanted;
        let next = works.iter().find(is_wanted).copied();
        // At its best already: take whatever is left.
        let next = next.filter(|&id| world.upgrade_price(id).is_some());
        let open = works
            .into_iter()
            .filter(|&id| world.upgrade_price(id).is_some());
        let next = next.or_else(|| open.min_by_key(|&id| world.tier(id)));
        let thrift = world.players[self.player].hero.skill.habits().thrift;
        let can_spare = |&id: &UnitId| {
            let price = world.upgrade_price(id);
            price.is_some_and(|price| world.metal(self.player) >= price * thrift)
        };
        let next = next.filter(can_spare);
        let is_home = world.can_forge(self.player);
        // Steps get more expensive all the time. Then an experimental is the better deal.
        let minute = world.tick() as f32 / (60 * TICK_RATE) as f32;
        let giant = match minute {
            ..7.0 => Kind::Breaker,
            ..13.0 => Kind::Warden,
            _ => Kind::Colossus,
        };
        let giant_price = giant.send_price().unwrap_or(f32::INFINITY);
        let step = next.and_then(|id| world.upgrade_price(id));
        let prefers_giant = step.is_none_or(|step| step * GIANT_TASTE > giant_price);
        if prefers_giant && world.players[self.player].sent.is_none() {
            let has_enough = world.metal(self.player) >= giant_price * thrift;
            self.wants_forge = has_enough && !world.can_forge(self.player);
            if has_enough && self.giants < self.made {
                world.send_giant(self.player, giant);
                self.giants += world.players[self.player].sent.is_some() as usize;
                return;
            }
        }
        // A way home has to be worth it, unless it is there anyway.
        self.wants_forge = !is_home
            && next.is_some_and(|id| {
                let price = world.upgrade_price(id).unwrap_or(f32::INFINITY);
                world.metal(self.player) >= price * thrift * WORTH_A_TRIP
            });
        if let Some(id) = next.filter(|_| is_home) {
            let before = world.tier(id);
            world.upgrade(self.player, id);
            self.made += (world.tier(id) != before) as usize;
        }
    }

    fn manage(&mut self, world: &mut World) {
        let player = self.player;
        let team = world.players[player].team as usize;
        let own = world
            .factories
            .iter()
            .filter(|f| f.owner as usize == player);
        let (count, waiting) = own.fold((0, 0), |(n, q), f| (n + 1, q + f.queue.len()));
        let wanted = 1 + (world.tick() / (TICK_RATE * 150)) as usize;
        if count < wanted.min(3) && world.metal(player) > if count == 0 { 200.0 } else { 320.0 } {
            self.place_factory(world);
        }
        if count > 0 && waiting < count * 3 {
            for _ in 0..4 {
                world.produce(player, None, MIX[self.made % MIX.len()], 1);
                self.made += 1;
            }
        }
        if world
            .upgrade_cost(team)
            .is_some_and(|cost| world.bank(team) >= cost)
        {
            world.start_upgrade(team);
        }
    }

    fn place_factory(&self, world: &mut World) {
        let team = world.players[self.player].team as usize;
        let core = world.map().core(team);
        let ahead = (world.map().base(team) - core).normalize();
        for ring in [18.0f32, 26.0, 34.0, 42.0] {
            for step in 0..9 {
                // To both sides of the way out, but not on it.
                let side = if (step + self.lane).is_multiple_of(2) {
                    1.0
                } else {
                    -1.0
                };
                let angle = side * (0.7 + step as f32 * 0.16);
                let at = core + Vec2::from_angle(angle).rotate(ahead) * ring.min(BASE_RADIUS - 2.0);
                if world.can_build(self.player, Kind::Factory, at) {
                    world.build(self.player, Kind::Factory, at);
                    return;
                }
            }
        }
    }

    /// Gather at home until there are enough, then attack along one of the lanes.
    fn send_army(&mut self, world: &mut World, lanes: &[Vec<Vec2>]) {
        let team = world.players[self.player].team as usize;
        let home = world.map().base(team);
        let commander = world.commander(self.player);
        let idle: Vec<UnitId> = world
            .ids()
            .iter()
            .copied()
            .filter(|&id| world.owner(id) as usize == self.player && Some(id) != commander)
            .filter(|&id| world.kind(id).is_mobile() && !world.is_moving(id))
            .filter(|&id| world.kind(id) != Kind::Drone)
            .collect();
        let (waiting, abroad): (Vec<_>, Vec<_>) = idle
            .into_iter()
            .partition(|&id| world.position(id).distance(home) < 45.0);
        let enough = 14 + 4 * self.attacks.min(12);
        if waiting.len() >= enough {
            march(
                world,
                &waiting,
                &lanes[(self.lane + self.attacks) % lanes.len()],
            );
            self.attacks += 1;
        }
        for (l, lane) in lanes.iter().enumerate() {
            let here: Vec<UnitId> = abroad
                .iter()
                .copied()
                .filter(|&id| closest_lane(lanes, world.position(id)) == l)
                .collect();
            march(world, &here, lane);
        }
    }
}

/// How far behind its wave a commander feels well.
fn distance_to_front(kind: Kind) -> f32 {
    match kind {
        Kind::Toll => 15.0,
        Kind::Shrike | Kind::Brood => 10.0,
        Kind::Tempest => 8.0,
        _ => 6.0,
    }
}

pub(crate) fn lane_distance(lane: &[Vec2], p: Vec2) -> f32 {
    lane.windows(2)
        .map(|w| {
            let way = w[1] - w[0];
            let t = ((p - w[0]).dot(way) / way.length_squared()).clamp(0.0, 1.0);
            p.distance(w[0] + way * t)
        })
        .fold(f32::INFINITY, f32::min)
}

pub(crate) fn closest_lane(lanes: &[Vec<Vec2>], p: Vec2) -> usize {
    let distances = lanes.iter().map(|lane| lane_distance(lane, p)).enumerate();
    distances
        .min_by(|a, b| a.1.total_cmp(&b.1))
        .map_or(0, |(i, _)| i)
}

fn seen_enemies(world: &World, team: usize, p: Vec2, reach: f32) -> Vec<Vec2> {
    let ids = world.ids().iter().copied();
    ids.filter(|&id| world.team(id) as usize != team && world.is_seen(team, id))
        .map(|id| world.position(id))
        .filter(|q| q.distance(p) < reach)
        .collect()
}

/// Units that a bastion shoots at first, so that a commander can come along.
const ESCORT: usize = 3;

/// Where to go instead of `goal`, if that is too dangerous because of a bastion.
pub(crate) fn careful(world: &World, id: UnitId, goal: Vec2) -> Vec2 {
    let team = world.team(id);
    let p = world.position(id);
    let range = Kind::Bastion
        .stats()
        .weapon
        .as_ref()
        .map_or(0.0, |w| w.range);
    let ids = world.ids().iter().copied();
    let bastion = ids
        .filter(|&other| world.kind(other) == Kind::Bastion && world.team(other) != team)
        .map(|other| world.position(other))
        .filter(|q| q.distance(goal) < range + 2.0)
        .min_by(|a, b| a.distance(p).total_cmp(&b.distance(p)));
    let Some(bastion) = bastion else {
        return goal;
    };
    let escort = world.ids().iter().filter(|&&other| {
        let kind = world.kind(other);
        world.team(other) == team
            && kind.is_mobile()
            && !kind.is_commander()
            && world.position(other).distance(bastion) < range
    });
    if escort.count() >= ESCORT && world.health(id) > 0.6 {
        return goal;
    }
    bastion + (p - bastion).normalize_or_zero() * (range + 4.0)
}
