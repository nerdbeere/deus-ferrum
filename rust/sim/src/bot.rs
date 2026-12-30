//! A simple computer player. It only knows what its team sees.

use crate::game::{Mode, march};
use crate::hero::{Ability, BASE_RADIUS};
use crate::kinds::Kind;
use crate::works::MAX_WORKS;
use crate::world::{TICK_RATE, UnitId, World};
use glam::Vec2;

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

/// The works it builds in Lanes matches, one after the other.
const WORKS: [Kind; 4] = [
    Kind::BotWorks,
    Kind::TankWorks,
    Kind::AirWorks,
    Kind::TankWorks,
];

pub(crate) struct Bot {
    pub player: usize,
    /// Which lane it cares about.
    lane: usize,
    is_retreating: bool,
    made: usize,
    attacks: usize,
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
        fight_as_commander(world, self.player);
        if turn.is_multiple_of(TICK_RATE / 2) {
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
        self.is_retreating = health < if self.is_retreating { 0.85 } else { 0.35 };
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
        if world.players[self.player].hero.plan.is_some() {
            if world.is_moving(id) {
                // On its way to build something.
                return;
            }
            world.players[self.player].hero.plan = None;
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
            Some(front) => front + (world.map().base(team) - front).clamp_length_max(7.0),
            // Alone, wait at the middle of the lane.
            None => lane[lane.len() / 2 - 1],
        };
        let target = careful(world, id, target);
        if p.distance(target) > 5.0 {
            world.order_attack_move(&[id], target, false);
        }
    }

    /// Spend points on abilities and metal on works.
    fn improve(&mut self, world: &mut World) {
        for slot in [3, 0, 2, 1] {
            world.learn(self.player, slot);
        }
        let team = world.players[self.player].team as usize;
        let core = world.map().core(team);
        let Some(id) = world.commander(self.player) else {
            return;
        };
        let kind = WORKS[self.made % WORKS.len()];
        let Some(price) = world.price(self.player, kind) else {
            return;
        };
        // On the way anyway, or with enough metal to make the way worth it.
        let is_near = world.position(id).distance(core) < BASE_RADIUS + 15.0;
        let wanted = if is_near { price } else { price * 1.3 };
        if world.players[self.player].hero.plan.is_some() || world.metal(self.player) < wanted {
            return;
        }
        if world.works_of(self.player).count() >= MAX_WORKS {
            let works: Vec<UnitId> = world.works_of(self.player).collect();
            if let Some(&id) = works.iter().min_by_key(|&&id| world.tier(id)) {
                let (kind, at) = (world.kind(id), world.position(id));
                world.build(self.player, kind, at);
            }
            return;
        }
        let back = (core - world.map().base(team)).normalize();
        for ring in [15.0f32, 21.0, 27.0, 33.0] {
            for step in 0..10 {
                let side = if step % 2 == 0 { 1.0 } else { -1.0 };
                let angle = side * (0.5 + (step / 2 + self.lane) as f32 * 0.45);
                let at = core + Vec2::from_angle(angle).rotate(back) * ring;
                if world.can_build(self.player, kind, at) {
                    world.build(self.player, kind, at);
                    self.made += 1;
                    return;
                }
            }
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
fn careful(world: &World, id: UnitId, goal: Vec2) -> Vec2 {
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

/// Use abilities where they pay off, and escape when it gets dangerous.
pub(crate) fn fight_as_commander(world: &mut World, player: usize) {
    let Some(id) = world.commander(player) else {
        return;
    };
    if !world.tick().is_multiple_of(10) {
        return;
    }
    let team = world.players[player].team as usize;
    let p = world.position(id);
    let near = seen_enemies(world, team, p, 26.0);
    let close = near.iter().filter(|q| q.distance(p) < 12.0).count();
    let middle = near.iter().sum::<Vec2>() / near.len().max(1) as f32;
    let kind = world.kind(id);
    if kind == Kind::Barrow {
        fight_as_barrow(world, id, &near, middle);
    } else if kind == Kind::Shrike {
        fight_as_shrike(world, id, &near, middle);
    } else if kind == Kind::Paragon {
        fight_as_paragon(world, id, &near, middle);
    } else if kind == Kind::Tempest {
        fight_as_tempest(world, id, &near, middle);
    } else if kind == Kind::Toll {
        fight_as_toll(world, id, &near, close);
    } else if kind == Kind::Brood {
        if !near.is_empty() {
            world.cast(id, Ability::Clutch, p);
            world.cast(id, Ability::Swarm, middle);
        }
        if near.len() >= 8 {
            world.cast(id, Ability::Hive, middle);
        }
    } else {
        if near.len() >= 4 {
            world.cast(id, Ability::SlagShot, middle);
        }
        if near.len() >= 12 {
            world.cast(id, Ability::Eruption, middle);
        }
        if close >= 4 {
            world.cast(id, Ability::Stoke, p);
        }
    }
    // Out of the reach of bastions, unless others take the shots.
    if world.locks().any(|lock| lock.victim == id) {
        let place = careful(world, id, p);
        if place != p {
            world.order_move(&[id], place, false);
        }
    }
    // Fall back to recover, like a careful player.
    if world.health(id) < 0.35 && !near.is_empty() {
        let home = world.home(team);
        // Whatever the commander has to get away.
        world.cast(id, Ability::of(kind)[2], home);
        world.order_move(&[id], home, false);
    }
}

fn fight_as_barrow(world: &mut World, id: UnitId, near: &[Vec2], middle: Vec2) {
    let p = world.position(id);
    let wrecks = world.wrecks().iter();
    let food: f32 = wrecks
        .filter(|wreck| wreck.position.distance(p) < Ability::Devour.radius())
        .map(|wreck| wreck.metal)
        .sum();
    let health = world.health(id);
    if health < 0.8 && food > 25.0 || health < 0.6 && !near.is_empty() {
        world.cast(id, Ability::Devour, p);
    }
    // Enemy commanders are the best catch.
    let team = world.team(id);
    let prey = world
        .ids()
        .iter()
        .filter(|&&other| world.team(other) != team && world.kind(other).is_commander())
        .filter(|&&other| world.is_seen(team as usize, other))
        .map(|&other| world.position(other))
        .find(|q| (6.0..Ability::Hook.range()).contains(&q.distance(p)));
    if let Some(prey) = prey {
        world.cast(id, Ability::Hook, prey);
    }
    if near.len() >= 6 {
        world.cast(id, Ability::Stampede, p);
    }
    let charge = world.charge(world.owner(id) as usize);
    if near.len() >= 10 && charge > 0.6 {
        world.cast(id, Ability::Avalanche, middle);
    }
}

fn fight_as_shrike(world: &mut World, id: UnitId, near: &[Vec2], middle: Vec2) {
    let (p, health) = (world.position(id), world.health(id));
    let team = world.team(id);
    let prey = world
        .ids()
        .iter()
        .copied()
        .filter(|&other| world.team(other) != team && world.is_seen(team as usize, other))
        .filter(|&other| world.kind(other).is_commander() || world.kind(other) == Kind::Colossus)
        .min_by(|&a, &b| {
            let distance = |other| world.position(other).distance(p);
            distance(a).total_cmp(&distance(b))
        });
    if let Some(prey) = prey {
        let (q, left) = (world.position(prey), world.health(prey));
        let distance = q.distance(p);
        if distance < Ability::Verdict.range() && left < 0.5 {
            world.cast(id, Ability::Verdict, q);
        }
        if distance < Ability::Lance.range() * 0.8 {
            world.cast(id, Ability::Lance, q);
        }
        // Only go in for the kill.
        if distance < Ability::Pounce.range() && left < 0.4 && health > 0.6 {
            world.cast(id, Ability::Pounce, q);
        }
    }
    if near.len() >= 6 {
        world.cast(id, Ability::Lance, middle);
    }
    // Slip away when it gets hurt.
    if !near.is_empty() && health < 0.6 {
        world.cast(id, Ability::Cloak, p);
    }
}

fn fight_as_paragon(world: &mut World, id: UnitId, near: &[Vec2], middle: Vec2) {
    let (p, team) = (world.position(id), world.team(id));
    let is_ally =
        |other: UnitId| world.team(other) == team && world.kind(other).is_mobile() && other != id;
    let allies = world.ids().iter().copied().filter(|&other| is_ally(other));
    let around = allies
        .filter(|&other| world.position(other).distance(p) < Ability::ShieldWall.radius())
        .count();
    if near.len() >= 4 {
        world.cast(id, Ability::Decree, middle);
    }
    if near.len() >= 6 && around >= 6 {
        world.cast(id, Ability::ShieldWall, p);
        world.cast(id, Ability::Advance, middle);
    }
    // Where most of the fallen lie.
    let (at, count) = world.best_miracle(id);
    if count >= 8 {
        world.cast(id, Ability::Miracle, at);
    }
}

fn fight_as_toll(world: &mut World, id: UnitId, near: &[Vec2], close: usize) {
    let (p, team) = (world.position(id), world.team(id) as usize);
    // It reaches further than the others look.
    let far = seen_enemies(world, team, p, Ability::Knell.range());
    let crowd = |at: &Vec2, radius: f32| far.iter().filter(|q| q.distance(*at) < radius).count();
    let best = far
        .iter()
        .step_by(3)
        .max_by_key(|at| crowd(at, 6.0))
        .copied();
    if let Some(at) = best {
        world.cast(id, Ability::Knell, at);
        if crowd(&at, Ability::LastHour.radius()) >= 10 {
            world.cast(id, Ability::LastHour, at);
        }
    }
    if close >= 5 || !near.is_empty() && world.health(id) < 0.4 {
        world.cast(id, Ability::Peal, p);
    }
}

fn fight_as_tempest(world: &mut World, id: UnitId, near: &[Vec2], middle: Vec2) {
    let p = world.position(id);
    if near.len() >= 4 {
        world.cast(id, Ability::BallLightning, middle);
    }
    if near.len() >= 10 {
        world.cast(id, Ability::Storm, middle);
    }
    let reach = Ability::StaticField.radius();
    let around = |at: Vec2| near.iter().filter(|q| q.distance(at) < reach).count();
    if around(p) >= 3 {
        world.cast(id, Ability::StaticField, p);
        return;
    }
    let landing = p + (middle - p).clamp_length_max(Ability::Flicker.range());
    let is_ready = world.cooldowns(world.owner(id) as usize)[1] == 0.0;
    let is_safe = world.health(id) > 0.85 && near.len() <= 14;
    if is_ready && is_safe && around(landing) >= 4 {
        // The field only reaches those close by, so go there first.
        world.cast(id, Ability::Flicker, landing);
    }
}
