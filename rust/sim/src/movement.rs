//! Unit movement.
//!
//! Each tick: every unit picks a desired velocity (straight to its place when the way
//! is clear, otherwise along the flow field), adjusts it to pass others, and then
//! overlaps with units and walls are resolved on positions.

use crate::field::Field;
use crate::kinds::{Flight, Kind, LARGE, Stats};
use crate::shrike::CLOAK_SPEED;
use crate::status::Status;
use crate::timing::Phase;
use crate::tree::HASTE;
use crate::world::{
    Body, CROWD, DT, Neighbor, PARALLEL_CHUNK, Stance, TICK_RATE, Unit, World, wrap_angle,
};
use glam::Vec2;
use rayon::prelude::*;

/// Units notice each other when their edges are closer than this.
const SIGHT: f32 = 2.5;
const AVOID_TIME: f32 = 1.0;
const SOLVER_ITERATIONS: usize = 4;
/// Pairs further apart than this cannot touch within one tick.
const CONTACT_MARGIN: f32 = 0.6;
const ARRIVE_DISTANCE: f32 = 0.12;
const WAYPOINT_DISTANCE: f32 = 2.0;
/// Give up on an occupied place after this many ticks without getting closer.
const PATIENCE: u16 = TICK_RATE as u16;
/// A unit that was pushed aside waits this long before it walks back.
const CALM_TICKS: u16 = TICK_RATE as u16 / 2;
const LINE_CHECK_INTERVAL: u32 = 6;
/// Something idle that holds its ground only yields to units this many times heavier.
const OVERPOWER: f32 = 4.0;
/// Turn rate factor that is enough for any turn within one tick.
const INSTANT: f32 = 100.0;
/// Blocked by an ally this often in a row, a unit looks for another spot.
const PATIENT_SHOTS: u8 = 3;
/// How far from its place an idle unit goes to meet an enemy.
const LEASH: f32 = 14.0;

/// What a unit wants to do in this tick.
pub(crate) struct Decision {
    velocity: Vec2,
    /// This field ended before it reached the unit.
    unsolved_field: Option<usize>,
    /// Nobody needed that field until now, so the unit does not know yet where to go.
    is_waiting: bool,
}

impl Decision {
    fn go(velocity: Vec2) -> Self {
        Self {
            velocity,
            unsolved_field: None,
            is_waiting: false,
        }
    }
}

/// Two units that may touch in this tick, with what stays the same during all iterations.
pub(crate) struct Contact {
    a: u32,
    b: u32,
    /// They overlap below this distance.
    reach: f32,
    /// Part of an overlap that `a` resolves; `b` does the rest.
    share_a: f32,
    /// An idle unit that an ally pushes aside, or `NOBODY`.
    disturbed: u32,
}

const NOBODY: u32 = u32::MAX;

/// Where a unit was when its distance to the walls was measured, and how far it can move
/// from there before it can touch one.
#[derive(Clone, Copy)]
pub(crate) struct Room {
    from: Vec2,
    radius: f32,
}

/// The distance to the closest wall changes by at most this much per meter: by one along
/// each axis, because `Map::clearance_at` blends the distances of neighboring cells.
const STEEPEST: f32 = std::f32::consts::SQRT_2;
/// Far more than what rounding can add up to.
const ROUNDING: f32 = 0.01;

/// What a unit does about its current target.
enum Fight {
    None,
    Hold,
    Approach(Vec2),
}

impl Unit {
    /// Track progress toward a point; true once the unit hardly gets closer any more.
    fn is_stuck(&mut self, distance: f32, stats: &Stats) -> bool {
        // Heavy units push their way through a crowd slowly, but they get there.
        let share = if stats.mass > 5.0 { 0.08 } else { 0.25 };
        let progress = stats.speed * PATIENCE as f32 * DT * share;
        if distance < self.closest - progress {
            self.closest = distance;
            self.impatience = 0;
        } else {
            self.impatience += 1;
        }
        self.impatience > PATIENCE
    }
}

impl World {
    pub(crate) fn move_units(&mut self) {
        self.decide();
        self.timing.end(Phase::Decide);
        self.collect_pairs();
        self.timing.end(Phase::Pairs);
        self.avoid();
        self.timing.end(Phase::Avoid);
        self.accelerate();
        self.collect_contacts();
        self.rooms.clear();
        self.rooms.resize(
            self.position.len(),
            Room {
                from: Vec2::ZERO,
                radius: 0.0,
            },
        );
        for _ in 0..SOLVER_ITERATIONS {
            self.separate_units();
            self.separate_walls();
        }
        self.finish_movement();
    }

    /// Every unit picks its desired velocity. Units only change themselves here, so this
    /// runs on all cores; whatever concerns others is collected and applied in order.
    fn decide(&mut self) {
        let mut units = std::mem::take(&mut self.units);
        let mut decisions = std::mem::take(&mut self.decisions);
        let buildings: Vec<(Vec2, Body)> = self
            .bodies
            .iter()
            .zip(&self.position)
            .filter(|(body, _)| !body.kind.is_mobile())
            .map(|(&body, &p)| (p, body))
            .collect();
        let decide = |(i, unit): (usize, &mut Unit)| {
            let mut decision = self.desired_velocity(i, unit);
            if decision.velocity != Vec2::ZERO && !self.bodies[i].kind.flies() {
                let goal = unit.orders.front().map(|order| order.place);
                decision.velocity = self.go_around(i, decision.velocity, goal, &buildings);
            }
            decision
        };
        if units.len() < CROWD {
            decisions.clear();
            decisions.extend(units.iter_mut().enumerate().map(decide));
        } else {
            let all = units.par_iter_mut().enumerate();
            let all = all.with_min_len(PARALLEL_CHUNK).map(decide);
            all.collect_into_vec(&mut decisions);
        }
        for (i, decision) in decisions.iter_mut().enumerate() {
            if decision.is_waiting
                && let Some(index) = decision.unsolved_field
                && let Some(order) = units[i].orders.front()
            {
                self.solve_first(index, i, path_margin(order.crowd_radius));
                *decision = self.follow(i, index);
                decision.velocity =
                    self.go_around(i, decision.velocity, Some(order.place), &buildings);
            }
        }

        self.desired.clear();
        for ((decision, unit), body) in decisions.iter().zip(&units).zip(&mut self.bodies) {
            let hero = &self.players[body.owner as usize].hero;
            body.boost = if hero.cloak > 0.0 && body.kind.is_commander() {
                CLOAK_SPEED
            } else if self.is_lanes && body.kind.is_wave_unit() {
                let master = self.players.get(body.master as usize);
                let own = master.map_or(0.0, |player| player.path.own[HASTE]);
                1.0 + self.blessings[body.team as usize][HASTE] + own
            } else {
                1.0
            } * unit.status.speed(self.tick);
            self.desired.push(decision.velocity * body.boost);
            body.pushing = decision.velocity != Vec2::ZERO && !unit.orders.is_empty();
            if let Some(index) = decision.unsolved_field
                && let Some(field) = &self.fields[index]
                && !field.complete
            {
                let (goal, class) = (field.goal, field.class);
                let field = Field::solve(&self.map, goal, class, None, &self.traffic);
                self.fields[index] = Some(field);
            }
        }
        self.units = units;
        self.decisions = decisions;
    }

    /// Paths do not know about buildings, so whoever is about to run into one turns aside.
    fn go_around(
        &self,
        i: usize,
        velocity: Vec2,
        goal: Option<Vec2>,
        buildings: &[(Vec2, Body)],
    ) -> Vec2 {
        const NOTICE: f32 = 1.5;
        let p = self.position[i];
        let direction = velocity.normalize_or_zero();
        let radius = self.bodies[i].radius;
        let ahead = buildings.iter().find(|(q, building)| {
            let offset = *q - p;
            let reach = radius + building.radius;
            let along = offset.dot(direction);
            offset.length_squared() < (reach + NOTICE) * (reach + NOTICE)
                && along > 0.0
                && direction.perp_dot(offset).abs() < reach
                // Not if the goal is in front of it.
                && goal.is_none_or(|goal| goal.distance_squared(p) > along * along)
                && !walks_through(&self.bodies[i], building)
        });
        let Some(&(q, Body { radius: r, .. })) = ahead else {
            return velocity;
        };
        let offset = q - p;
        // To the side where the way around is shorter; straight ahead, always the same one.
        let side = if direction.perp_dot(offset) > 0.0 {
            -1.0
        } else {
            1.0
        };
        let away = offset.normalize_or_zero();
        let gap = (offset.length() - radius - r).max(0.0) / NOTICE;
        // Closer means less toward it, and along the wall instead.
        let along_wall = away.perp() * side;
        (along_wall + away * gap * 0.6).normalize_or_zero() * velocity.length()
    }

    // While `decide` runs, `self.units` is empty; use the passed unit.
    fn desired_velocity(&self, i: usize, unit: &mut Unit) -> Decision {
        let stats = self.bodies[i].kind.stats();
        if stats.speed == 0.0 {
            return Decision::go(Vec2::ZERO);
        }
        let status = &unit.status;
        if status.has(Status::Stunned, self.tick)
            || status.has(Status::Rooted, self.tick)
            || self.is_rooted(i)
            || self.bodies[i].kind.is_commander()
                && (unit.gun.windup > 0.0 || unit.gun.promised > self.tick)
        {
            return Decision::go(Vec2::ZERO);
        }
        if self.bodies[i].kind == Kind::Cherub {
            return Decision::go(self.stay_behind(i, unit));
        }
        let p = self.position[i];
        match self.fight_or_move(i, unit) {
            Fight::None => {}
            Fight::Hold => {
                unit.restart_progress();
                unit.calm = 0;
                return Decision::go(Vec2::ZERO);
            }
            Fight::Approach(target) => {
                unit.restart_progress();
                unit.calm = 0;
                return Decision::go((target - p).normalize_or_zero() * stats.speed);
            }
        }
        if unit.orders.is_empty() {
            return Decision::go(self.return_to_anchor(i, unit));
        }

        let recheck = (self.tick + i as u32).is_multiple_of(LINE_CHECK_INTERVAL);
        let order = &unit.orders[0];
        let (place, facing, field_index) = (order.place, order.facing, order.field);
        let near_target = p.distance(order.center) < order.crowd_radius * 1.5 + 2.0;
        let offset = place - p;
        let distance = offset.length();

        let is_waypoint = unit.orders.len() > 1;
        let reached = distance
            < if is_waypoint {
                WAYPOINT_DISTANCE
            } else {
                ARRIVE_DISTANCE
            };
        // Close to a crowded target, standing next to the place is good enough.
        if reached || (near_target && unit.is_stuck(distance, stats)) {
            unit.orders.pop_front();
            if is_waypoint {
                unit.restart_progress();
                // Do not slow down; the next tick steers toward the next point.
                return Decision::go(self.velocity[i]);
            }
            unit.settle(if reached { place } else { p }, facing);
            return Decision::go(Vec2::ZERO);
        }

        if recheck || unit.closest.is_infinite() || distance < 1.0 {
            unit.clear_line = self.map.clear_line(p, place, stats.radius);
        }
        unit.clear_line |= self.bodies[i].kind.flies();
        if unit.clear_line {
            let speed = if is_waypoint {
                stats.speed
            } else {
                arrival_speed(stats, distance)
            };
            return Decision::go(offset / distance * speed);
        }

        self.follow(i, field_index)
    }

    /// Solve a field that nobody needed before, as far as this unit.
    fn solve_first(&mut self, index: usize, i: usize, margin: f32) {
        let field = self.fields[index].as_ref().expect("in use");
        let (goal, class) = (field.goal, field.class);
        let start = self.map.nearest_passable(class, self.position[i], None);
        let needed = if !field.is_solved() {
            Some((start.as_slice(), margin))
        } else if start.is_some_and(|cell| field.distance(&self.map, cell).is_infinite()) {
            // Just solved for another unit, but not as far as this one.
            None
        } else {
            return;
        };
        let field = Field::solve(&self.map, goal, class, needed, &self.traffic);
        self.fields[index] = Some(field);
    }

    /// Along the path of a field.
    fn follow(&self, i: usize, field_index: usize) -> Decision {
        let p = self.position[i];
        let stats = self.bodies[i].kind.stats();
        let field = self.fields[field_index].as_ref().expect("in use");
        if !field.is_solved() {
            return Decision {
                unsolved_field: Some(field_index),
                is_waiting: true,
                ..Decision::go(Vec2::ZERO)
            };
        }
        if let Some(direction) = field.direction(&self.map, p) {
            return Decision::go(direction * stats.speed);
        }
        // Pushed off the solved area, or squeezed against a wall.
        let Some(cell) = self.map.nearest_passable(field.class, p, None) else {
            return Decision::go(Vec2::ZERO);
        };
        let direction = (self.map.cell_center(cell) - p).normalize_or_zero();
        Decision {
            unsolved_field: field
                .distance(&self.map, cell)
                .is_infinite()
                .then_some(field_index),
            ..Decision::go(direction * stats.speed)
        }
    }

    fn fight_or_move(&self, i: usize, unit: &Unit) -> Fight {
        let kind = self.bodies[i].kind;
        let stance = match unit.orders.front() {
            Some(order) => order.stance,
            // The commander only moves when told to.
            None if kind.is_commander() => Stance::Pass,
            None => Stance::Engage,
        };
        if unit.gun.ground.is_some() && unit.gun.in_range {
            return Fight::Hold;
        }
        let (Some(weapon), Some(target)) = (
            &kind.stats().weapon,
            unit.gun.target.and_then(|id| self.find(id)),
        ) else {
            return Fight::None;
        };
        if stance == Stance::Pass {
            return Fight::None;
        }
        let (p, q) = (self.position[i], self.position[target]);
        let distance = p.distance(q);
        let crowded = unit.gun.blocked >= PATIENT_SHOTS && distance > weapon.range * 0.15;
        // A commander stops in the tick in which the enemy comes into range, not one later.
        let edge = distance - self.bodies[target].radius;
        let is_there = kind.is_commander()
            && unit.gun.in_sight
            && edge <= self.weapon_range(i, weapon)
            && distance >= weapon.min_range;
        if (unit.gun.in_range || is_there) && !crowded {
            return Fight::Hold;
        }
        if unit.orders.is_empty() && unit.anchor.distance(q) > weapon.range + LEASH {
            return Fight::None;
        }
        let too_close = distance < weapon.min_range;
        if too_close || matches!(weapon.flight, Flight::Arc(_)) || !unit.gun.is_way_clear {
            return Fight::None;
        }
        if crowded {
            // Walk around whoever is in the way; half of the units go left, half right.
            let side = if self.ids[i].is_multiple_of(2) {
                0.8
            } else {
                -0.8
            };
            return Fight::Approach(p + Vec2::from_angle(side).rotate(q - p));
        }
        Fight::Approach(q)
    }

    /// A Cherub has no weapon that would stop it, so it does not march on its own. It flies
    /// behind its fellow, on the side of its own base.
    fn stay_behind(&self, i: usize, unit: &Unit) -> Vec2 {
        const GAP: f32 = 3.5;
        let Some(k) = unit.fellow.and_then(|id| self.find(id)) else {
            return Vec2::ZERO;
        };
        let (p, q) = (self.position[i], self.position[k]);
        let back = (self.map.base(self.bodies[i].team as usize) - q).normalize_or_zero();
        // Several of them do not want the same place.
        let side = (self.ids[i] % 3) as f32 - 1.0;
        let away = self.bodies[k].radius + GAP;
        let offset = q + back * away + back.perp() * side * 2.2 - p;
        let distance = offset.length();
        if distance < 0.5 {
            return Vec2::ZERO;
        }
        offset / distance * arrival_speed(self.bodies[i].kind.stats(), distance)
    }

    /// Idle units make way for others and walk back afterwards.
    fn return_to_anchor(&self, i: usize, unit: &mut Unit) -> Vec2 {
        let p = self.position[i];
        let stats = self.bodies[i].kind.stats();
        let offset = unit.anchor - p;
        let distance = offset.length();
        unit.calm = unit.calm.saturating_add(1);
        // Once on the way back, go all the way.
        let tolerance = if self.velocity[i] == Vec2::ZERO {
            stats.radius + 0.3
        } else {
            ARRIVE_DISTANCE
        };
        if distance < tolerance || unit.calm < CALM_TICKS {
            return Vec2::ZERO;
        }
        if unit.is_stuck(distance, stats) || !self.map.clear_line(p, unit.anchor, stats.radius) {
            unit.settle(p, unit.facing);
            return Vec2::ZERO;
        }
        offset / distance * arrival_speed(stats, distance)
    }

    /// Sidestep units on a collision course.
    fn avoid(&mut self) {
        // Read the undisturbed intentions so that the result does not depend on pair order.
        self.intent.clone_from(&self.desired);
        let intent = &self.intent;
        self.paces.clear();
        self.paces.extend(intent.iter().map(|v| v.length()));
        for &(a, b) in &self.pairs {
            let (a, b) = (a as usize, b as usize);
            let relative = intent[a] - intent[b];
            let closing = relative.length_squared();
            // Standing still or travelling together: contact handling is enough.
            if closing < 1.0 || intent[a].dot(intent[b]) > 0.5 * self.paces[a] * self.paces[b] {
                continue;
            }
            if walks_through(&self.bodies[a], &self.bodies[b]) {
                continue;
            }
            let offset = self.position[b] - self.position[a];
            let time = offset.dot(relative) / closing;
            if !(0.0..AVOID_TIME).contains(&time) {
                continue;
            }
            let (body_a, body_b) = (self.bodies[a], self.bodies[b]);
            let reach = body_a.radius + body_b.radius + 0.2;
            let miss = offset - relative * time;
            let gap = miss.length();
            if gap >= reach {
                continue;
            }
            // Head-on, both keep to their right, which sorts opposing groups into lanes.
            let right = Vec2::new(-relative.y, relative.x) / closing.sqrt();
            let side = (-miss / reach + right * (1.0 - gap / reach)).normalize_or(right);
            let urgency = (1.0 - time / AVOID_TIME) * (1.0 - gap / reach);
            let total = body_a.mass + body_b.mass;
            for (me, other, sign, other_body) in [(a, b, 1.0, body_b), (b, a, -1.0, body_a)] {
                // The commander goes exactly where the player clicks.
                if intent[me] == Vec2::ZERO || self.bodies[me].kind.is_commander() {
                    continue;
                }
                let share = other_body.mass / total;
                let weight = if intent[other] != Vec2::ZERO {
                    share
                } else if holds_ground(&other_body, self.bodies[me].team) {
                    1.0
                } else {
                    // It will get out of the way.
                    0.5 * share
                };
                let speed = self.bodies[me].kind.stats().speed;
                self.desired[me] += side * sign * urgency * weight * speed * 1.5;
            }
        }
    }

    fn accelerate(&mut self) {
        for i in 0..self.units.len() {
            if self.is_rooted(i) {
                self.knock[i] = Vec2::ZERO;
            }
            if self.knock[i] != Vec2::ZERO {
                self.position[i] += self.knock[i] * DT;
                self.knock[i] *= 0.86;
                if self.knock[i].length_squared() < 0.1 {
                    self.knock[i] = Vec2::ZERO;
                }
            }
            if self.dash(i) {
                continue;
            }
            let stats = self.bodies[i].kind.stats();
            let limit = stats.speed * self.bodies[i].boost;
            let mut wanted = self.desired[i].clamp_length_max(limit);
            if wanted == Vec2::ZERO {
                self.velocity[i] = Vec2::ZERO;
                continue;
            }
            if stats.vehicle {
                self.turn_toward(i, wanted.to_angle(), 1.0);
                let error = wrap_angle(wanted.to_angle() - self.heading[i]);
                wanted *= error.cos().max(0.0);
            }
            if self.bodies[i].kind.is_commander() {
                // Like a MOBA hero: full speed and new directions at once.
                self.velocity[i] = wanted;
            } else {
                let change = wanted - self.velocity[i];
                self.velocity[i] += change.clamp_length_max(stats.acceleration * DT);
            }
            self.position[i] += self.velocity[i] * DT;
        }
    }

    fn turn_toward(&mut self, i: usize, angle: f32, rate: f32) {
        let max_turn = self.bodies[i].kind.stats().turn_rate * rate * DT;
        let turn = wrap_angle(angle - self.heading[i]);
        self.heading[i] = wrap_angle(self.heading[i] + turn.clamp(-max_turn, max_turn));
    }

    fn collect_pairs(&mut self) {
        self.pairs.clear();
        self.neighbors.clear();
        self.large.clear();
        for (i, (&p, body)) in self.position.iter().zip(&self.bodies).enumerate() {
            let item = (i as u32, p, body.radius);
            // A few giants would make the cells too coarse for everyone else.
            if body.radius > LARGE {
                self.large.push(item);
            } else {
                self.neighbors.push(item);
            }
        }
        // Any two units that can notice each other are in adjacent cells.
        self.grid.rebuild(
            2.0 * LARGE + SIGHT,
            self.map.size(),
            &self.neighbors,
            |item| item.1,
        );
        let grid = &self.grid;
        let test = |pairs: &mut Vec<(u32, u32)>, item: Neighbor, others: &[Neighbor]| {
            let (a, pa, ra) = item;
            for &(b, pb, rb) in others {
                let reach = ra + rb + SIGHT;
                if pa.distance_squared(pb) < reach * reach {
                    pairs.push((a, b));
                }
            }
        };
        self.row_pairs.resize_with(grid.rows, Vec::new);
        let find = |(row, pairs): (usize, &mut Vec<(u32, u32)>)| {
            pairs.clear();
            for column in 0..grid.columns {
                let here = grid.span(row, column, column);
                if here.is_empty() {
                    continue;
                }
                // Half of the surrounding cells; the other half finds this one.
                let last = (column + 1).min(grid.columns - 1);
                let right = grid.span(row, column, last);
                let below = if row + 1 < grid.rows {
                    grid.span(row + 1, column.saturating_sub(1), last)
                } else {
                    &[]
                };
                for (k, &item) in here.iter().enumerate() {
                    test(pairs, item, &right[k + 1..]);
                    test(pairs, item, below);
                }
            }
        };
        if self.neighbors.len() < CROWD {
            self.row_pairs.iter_mut().enumerate().for_each(find);
        } else {
            let rows = self.row_pairs.par_iter_mut().enumerate();
            rows.with_min_len(4).for_each(find);
        }
        for pairs in &self.row_pairs {
            self.pairs.extend_from_slice(pairs);
        }
        for (k, &item) in self.large.iter().enumerate() {
            test(&mut self.pairs, item, &self.large[k + 1..]);
            let reach = Vec2::splat(item.2 + LARGE + SIGHT);
            for row in grid.row(item.1.y - reach.y)..=grid.row(item.1.y + reach.y) {
                let (first, last) = (
                    grid.column(item.1.x - reach.x),
                    grid.column(item.1.x + reach.x),
                );
                test(&mut self.pairs, item, grid.span(row, first, last));
            }
        }
    }

    fn collect_contacts(&mut self) {
        self.contacts.clear();
        for &(a, b) in &self.pairs {
            let (body_a, body_b) = (&self.bodies[a as usize], &self.bodies[b as usize]);
            let reach = body_a.radius + body_b.radius;
            let near = reach + CONTACT_MARGIN;
            let distance = self.position[a as usize].distance_squared(self.position[b as usize]);
            if distance >= near * near || walks_through(body_a, body_b) {
                continue;
            }
            let is_push = body_a.pushing != body_b.pushing && body_a.team == body_b.team;
            self.contacts.push(Contact {
                a,
                b,
                reach,
                share_a: push_share(body_a, body_b),
                disturbed: match (is_push, body_a.pushing) {
                    (false, _) => NOBODY,
                    (true, true) => b,
                    (true, false) => a,
                },
            });
        }
    }

    fn separate_units(&mut self) {
        for contact in &self.contacts {
            let (a, b) = (contact.a as usize, contact.b as usize);
            let offset = self.position[b] - self.position[a];
            let reach = contact.reach;
            let distance_squared = offset.length_squared();
            if distance_squared >= reach * reach {
                continue;
            }
            let distance = distance_squared.sqrt();
            let normal = if distance > 1e-4 {
                offset / distance
            } else {
                // Same spot: any direction works, as long as it varies between pairs.
                Vec2::from_angle((a * 7 + b * 13) as f32)
            };
            if contact.disturbed != NOBODY {
                self.units[contact.disturbed as usize].calm = 0;
            }
            let push = normal * (reach - distance);
            self.position[a] -= push * contact.share_a;
            self.position[b] += push * (1.0 - contact.share_a);
        }
    }

    fn separate_walls(&mut self) {
        let size = self.map.size();
        let units = self.position.iter_mut().zip(&self.bodies);
        for ((p, body), room) in units.zip(&mut self.rooms) {
            let is_free = p.distance_squared(room.from) < room.radius * room.radius;
            if !is_free && !body.kind.flies() {
                let (clearance, away) = self.map.clearance_at(*p);
                *room = Room {
                    from: *p,
                    radius: ((clearance - body.radius) / STEEPEST - ROUNDING).max(0.0),
                };
                if clearance < body.radius {
                    *p += away.normalize_or_zero() * (body.radius - clearance);
                }
            }
            // A crowd can push harder than the walls at the edge of the map push back.
            *p = p.clamp(Vec2::splat(body.radius), size - body.radius);
        }
    }

    fn finish_movement(&mut self) {
        for i in 0..self.units.len() {
            if let Some(p) = self.leap_position(i) {
                self.position[i] = p;
            }
            if self.is_hero_dashing(i) {
                continue;
            }
            let stats = self.bodies[i].kind.stats();
            let actual = (self.position[i] - self.previous[i]) / DT;
            if self.desired[i] == Vec2::ZERO {
                self.velocity[i] = Vec2::ZERO;
                self.drift[i] = Vec2::ZERO;
                if self.units[i].gun.in_range && !stats.vehicle {
                    let rate = if self.bodies[i].kind.is_commander() {
                        INSTANT
                    } else {
                        1.0
                    };
                    self.turn_toward(i, self.units[i].gun.aim, rate);
                } else if self.units[i].calm >= CALM_TICKS {
                    self.turn_toward(i, self.units[i].facing, 0.4);
                }
                continue;
            }
            self.velocity[i] = actual.clamp_length_max(stats.speed * self.bodies[i].boost);
            self.drift[i] = self.drift[i].lerp(self.velocity[i], 0.25);
            if self.bodies[i].kind.is_commander() {
                // The player's own unit answers at once.
                self.turn_toward(i, self.desired[i].to_angle(), INSTANT);
            } else if !stats.vehicle && self.drift[i].length() > stats.speed * 0.2 {
                // Looking along the smoothed path hides the jostling in a crowd.
                self.turn_toward(i, self.drift[i].to_angle(), 1.0);
            }
            if self.bodies[i].pushing
                && !self.bodies[i].kind.flies()
                && actual.length_squared() < self.desired[i].length_squared() * 0.16
                && let Some(order) = self.units[i].orders.front()
            {
                // Waiting at the destination is not a traffic jam.
                let p = self.position[i];
                if p.distance(order.center) > order.crowd_radius * 2.0 + 5.0 {
                    self.traffic.add_stuck(p, stats.radius);
                }
            }
        }
    }
}

/// How much further than its units the path of a group is solved.
pub(crate) fn path_margin(crowd_radius: f32) -> f32 {
    crowd_radius * 3.0 + 10.0
}

/// Whether two bodies never touch: one is in the air, or it is scrap that Barrow heaped up, and
/// that lets its own team pass.
fn walks_through(a: &Body, b: &Body) -> bool {
    let is_own_scrap = a.team == b.team && (a.kind == Kind::Scrap || b.kind == Kind::Scrap);
    a.kind.flies() != b.kind.flies() || is_own_scrap
}

/// Enemies, commanders and buildings do not step aside for others.
fn holds_ground(idle: &Body, other_team: u8) -> bool {
    idle.team != other_team || idle.kind.is_commander() || !idle.kind.is_mobile()
}

/// How much of an overlap `a` resolves by moving; `b` does the rest.
fn push_share(a: &Body, b: &Body) -> f32 {
    let firm = |me: &Body, other: &Body| {
        !me.pushing
            && (other.pushing || me.kind.is_commander() || !me.kind.is_mobile())
            && holds_ground(me, other.team)
            && other.mass < me.mass * OVERPOWER
    };
    match (firm(a, b), firm(b, a)) {
        (true, false) => return 0.0,
        (false, true) => return 1.0,
        _ => {}
    }
    // Only orders give right of way. Units walking back to their place have none, or a
    // settled crowd would keep displacing itself.
    let mass = |me: &Body, other: &Body| {
        if other.pushing && other.kind.is_commander() && other.team == me.team {
            // The army makes room for its commander.
            me.mass * 0.05
        } else if other.pushing && !me.pushing {
            me.mass * 0.2
        } else {
            me.mass
        }
    };
    let (mass_a, mass_b) = (mass(a, b), mass(b, a));
    mass_b / (mass_a + mass_b)
}

impl World {
    fn is_hero_dashing(&self, i: usize) -> bool {
        self.bodies[i].kind.is_commander() && self.is_dashing(self.bodies[i].owner as usize)
    }
}

fn arrival_speed(stats: &Stats, distance: f32) -> f32 {
    // Brake in time, and never step past the target within one tick.
    (2.0 * stats.acceleration * distance)
        .sqrt()
        .min(distance / DT)
        .min(stats.speed)
}
