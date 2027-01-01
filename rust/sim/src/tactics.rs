//! How bots fight with their commander: whom they take on, how they move between attacks,
//! what they dodge, and where their abilities go. They only know what their team sees, and
//! need a moment to react.

use crate::bot::Habits;
use crate::hero::{Ability, Aim, ZoneKind};
use crate::kinds::Kind;
use crate::shrike::LANCE_WINDUP;
use crate::stats::{ATTACK, Cause};
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;

/// Ticks between two decisions.
const INTERVAL: u32 = 3;
/// How much longer it takes when a danger was overlooked at first.
const OVERLOOKED: f32 = 4.0;
/// Units this close to an attacked commander, and this close to the attacker, join in.
const HELPERS: f32 = 24.0;
const HELPERS_REACH: f32 = 25.0;
/// How often a unit really hits, and how often a commander does.
const UNIT_SHARE: f32 = 0.5;
/// Extra strength for each ability that is ready.
const READY: f32 = 0.18;
/// How many units a commander is worth as a target.
const WORTH: f32 = 6.0;
/// Enemies this close are worth the siege mode.
const SIEGE_FIELD: f32 = 34.0;

struct Foe {
    id: UnitId,
    place: Vec2,
    way: Vec2,
    /// Health points with the shield.
    health: f32,
    share: f32,
    range: f32,
    distance: f32,
}

struct Scene {
    id: UnitId,
    player: usize,
    team: u8,
    kind: Kind,
    place: Vec2,
    share: f32,
    range: f32,
    foe: Option<Foe>,
    /// Enemy units in sight, up to 45 m away.
    units: Vec<Vec2>,
    /// Seconds until one of the two would be dead if they fought now.
    to_kill: f32,
    to_die: f32,
}

impl Scene {
    fn count(&self, at: Vec2, radius: f32) -> usize {
        self.units
            .iter()
            .filter(|q| q.distance(at) < radius)
            .count()
    }

    /// It would win, with a little to spare.
    fn is_good(&self) -> bool {
        self.foe.is_some() && self.to_kill * 1.15 < self.to_die && self.share > 0.3
    }

    fn is_bad(&self) -> bool {
        self.foe.is_some() && self.to_die < self.to_kill
    }

    /// The enemy commander, if it is close enough.
    fn foe_within(&self, range: f32) -> Option<&Foe> {
        self.foe.as_ref().filter(|foe| foe.distance < range)
    }
}

/// Damage per second of its attacks.
fn attack(kind: Kind) -> f32 {
    let weapon = kind.stats().weapon.as_ref();
    weapon.map_or(0.0, |weapon| weapon.damage / weapon.reload)
}

fn range(kind: Kind) -> f32 {
    kind.stats().weapon.as_ref().map_or(0.0, |w| w.range)
}

impl World {
    /// Health points, with the shield.
    fn toughness(&self, id: UnitId) -> f32 {
        let i = self.slot(id);
        self.units[i].health.max(0.0) + self.players[self.owner(id) as usize].hero.shield
    }

    fn survey(&self, player: usize) -> Option<Scene> {
        let id = self.commander(player)?;
        let (i, place, team) = (self.slot(id), self.position(id), self.team(id));
        let kind = self.kind(id);
        let mut units = Vec::new();
        let mut foe: Option<Foe> = None;
        for (k, &other) in self.ids.iter().enumerate() {
            let body = &self.bodies[k];
            let q = self.position[k];
            let distance = q.distance(place);
            if body.team == team || distance > 45.0 || !self.is_seen(team as usize, other) {
                continue;
            }
            if !body.kind.is_commander() {
                if body.kind.is_mobile() {
                    units.push(q);
                }
                continue;
            }
            if foe.as_ref().is_none_or(|foe| distance < foe.distance) {
                foe = Some(Foe {
                    id: other,
                    place: q,
                    way: self.velocity[k],
                    health: self.toughness(other),
                    share: self.health(other),
                    range: range(body.kind),
                    distance,
                });
            }
        }
        let weapon = kind.stats().weapon.as_ref()?;
        let (mut to_kill, mut to_die) = (f32::INFINITY, f32::INFINITY);
        if let Some(foe) = &foe {
            let hero = &self.players[player].hero;
            let progress = &self.players[player].progress;
            let ready = hero.cooldowns.iter().zip(progress.ranks);
            let ready = ready
                .filter(|&(&left, rank)| left <= 0.5 && rank > 0)
                .count() as f32;
            let owner = self.owner(foe.id) as usize;
            let duel = |by: usize, victim: usize| {
                let cause = Cause::ability(by as u8, ATTACK);
                self.attack_power(by) * self.team_factor(cause, Some(victim))
            };
            let mine = attack(kind) * hero.power().max(1.0) * duel(player, owner);
            to_kill = foe.health / (mine * (1.0 + READY * ready));
            let theirs = attack(self.kind(foe.id)) * duel(owner, player);
            // Nobody knows what the other one has ready.
            let mut danger = theirs * (1.0 + READY * 2.0);
            for (k, body) in self.bodies.iter().enumerate() {
                let q = self.position[k];
                let joins = body.team != team
                    && body.kind.is_wave_unit()
                    && q.distance(foe.place) < HELPERS
                    && q.distance(place) < HELPERS_REACH;
                if joins {
                    danger += attack(body.kind) * UNIT_SHARE;
                } else if body.team != team
                    && body.kind == Kind::Bastion
                    && q.distance(foe.place) < range(Kind::Bastion) + 2.0
                {
                    danger += 2000.0;
                }
            }
            to_die = self.toughness(id) / danger * self.players[player].plan.nerve;
        }
        Some(Scene {
            id,
            player,
            team,
            kind,
            place,
            share: self.health(id),
            range: self.weapon_range(i, weapon),
            foe,
            units,
            to_kill,
            to_die,
        })
    }

    /// Where to step to get out of something dangerous.
    fn escape(&self, scene: &Scene) -> Option<Vec2> {
        let (p, radius) = (scene.place, scene.kind.stats().radius);
        let zones = self.zones.iter().filter(|zone| zone.team != scene.team);
        for zone in zones {
            let is_harmful = matches!(
                zone.kind,
                ZoneKind::Warning
                    | ZoneKind::Falling
                    | ZoneKind::Storm
                    | ZoneKind::LastHour
                    | ZoneKind::Ball
                    | ZoneKind::Lava
                    | ZoneKind::Hammer
                    | ZoneKind::Echo
                    | ZoneKind::Web
            );
            let out = zone.radius + radius + 0.8;
            if is_harmful && zone.position.distance(p) < out {
                let way = (p - zone.position).normalize_or(self.homeward(scene));
                return Some(zone.position + way * (out + 2.0));
            }
        }
        for shot in self.ability_shots() {
            if shot.team == scene.team {
                continue;
            }
            let from = Vec2::new(shot.position.x, shot.position.z);
            let velocity = Vec2::new(shot.velocity.x, shot.velocity.z);
            let way = velocity.normalize_or_zero();
            let ahead = (p - from).dot(way);
            let side = (p - from).perp_dot(way);
            let seconds = ahead / velocity.length().max(1.0);
            // What is about to hit cannot be dodged any more.
            if ahead > 0.0 && (0.12..0.9).contains(&seconds) && side.abs() < radius + 2.2 {
                let step = if side > 0.0 { -way.perp() } else { way.perp() };
                return Some(p + step * (radius + 4.0));
            }
        }
        None
    }

    /// Nobody sees every danger at once, and some only when it is too late.
    fn react(&mut self, scene: &Scene) -> Option<Vec2> {
        let way = self.escape(scene);
        let hero = &mut self.players[scene.player].hero;
        if way.is_none() {
            hero.alert = 0.0;
            return None;
        }
        if hero.alert == 0.0 {
            let habits = hero.skill.habits();
            let is_overlooked = self.combat.random() * 0.5 + 0.5 < habits.misses;
            hero.notice = habits.reaction * if is_overlooked { OVERLOOKED } else { 1.0 };
        }
        hero.alert += INTERVAL as f32 * DT;
        way.filter(|_| hero.alert > hero.notice)
    }

    fn habits(&self, scene: &Scene) -> Habits {
        self.players[scene.player].hero.skill.habits()
    }

    /// Cast with the error of a human hand.
    fn cast_roughly(&mut self, scene: &Scene, ability: Ability, at: Vec2) {
        let error = self.habits(scene).error;
        let off = Vec2::new(self.combat.random(), self.combat.random()) * error;
        self.cast(scene.id, ability, at + off);
    }

    fn homeward(&self, scene: &Scene) -> Vec2 {
        (self.home(scene.team as usize) - scene.place).normalize_or(Vec2::X)
    }

    /// The best place for an ability: as many units as possible, or a commander that is
    /// aimed at where it will be. With how much is hit there.
    fn best_place(&self, scene: &Scene, ability: Ability, delay: f32) -> Option<(Vec2, f32)> {
        let (p, reach) = (scene.place, ability.range());
        let is_line = ability.aim() == Aim::Line;
        let radius = ability.radius() + if is_line { 1.0 } else { 0.5 };
        let foresight = self.habits(scene).foresight;
        let foe = scene.foe.as_ref().map(|foe| {
            let delay = if is_line { foe.distance * delay } else { delay };
            (foe.place + foe.way * delay * foresight, WORTH)
        });
        let value = |at: Vec2| {
            let hits = |q: Vec2| {
                if is_line {
                    let way = (at - p).normalize_or(Vec2::X);
                    let along = (q - p).dot(way);
                    (0.0..reach).contains(&along) && (q - p).perp_dot(way).abs() < radius
                } else {
                    q.distance(at) < radius
                }
            };
            let units = scene.units.iter().filter(|&&q| hits(q)).count() as f32;
            units
                + foe
                    .filter(|&(q, _)| hits(q))
                    .map_or(0.0, |(_, worth)| worth)
        };
        let step = 1 + scene.units.len() / 24;
        let spots = scene.units.iter().step_by(step).copied();
        spots
            .chain(foe.map(|(q, _)| q))
            .filter(|q| q.distance(p) < reach)
            .map(|q| (q, value(q)))
            .max_by(|a, b| a.1.total_cmp(&b.1))
    }

    /// Cast at the best place if that is worth it.
    fn cast_at_best(&mut self, scene: &Scene, ability: Ability, delay: f32, worth: f32) -> bool {
        let player = &self.players[scene.player];
        if player.hero.cooldowns[ability.slot()] > 0.0 || player.progress.ranks[ability.slot()] == 0
        {
            return false;
        }
        let Some((at, value)) = self.best_place(scene, ability, delay) else {
            return false;
        };
        if value >= worth {
            self.cast_roughly(scene, ability, at);
        }
        value >= worth
    }

    /// Toll: stand where the enemies are far away, and walk on when there is nothing to hit.
    fn besiege(&mut self, scene: &Scene, is_leaving: bool) {
        let hero = &self.players[scene.player].hero;
        let me = self.slot(scene.id);
        // It may have died since.
        let target = self.units[me]
            .gun
            .target
            .filter(|&id| self.find(id).is_some());
        let reach = scene.range.max(SIEGE_FIELD);
        let is_near = |range: f32| scene.foe_within(range).is_some();
        let is_pressed = is_leaving || scene.is_bad() && is_near(16.0);
        let has_prey = scene.count(scene.place, reach) >= 3 || is_near(reach);
        let wants = if hero.is_sieging {
            !is_pressed && (has_prey || target.is_some())
        } else {
            // A bastion or a Core is worth it as well.
            let is_at_wall = target.is_some_and(|id| !self.kind(id).is_mobile());
            !is_pressed && !is_near(13.0) && (has_prey || is_at_wall)
        };
        if wants != hero.is_sieging {
            self.cast(scene.id, Ability::Siege, scene.place);
        }
    }

    fn use_abilities(&mut self, scene: &Scene, is_leaving: bool) {
        let since_cast = self.players[scene.player].hero.since_cast;
        if since_cast < self.habits(scene).pause && !is_leaving {
            return;
        }
        let (id, p) = (scene.id, scene.place);
        let home = p + self.homeward(scene) * 18.0;
        let is_hit = self.seconds_since_hit(id) < 0.6;
        let foe = scene.foe.as_ref().map(|foe| (foe.place, foe.distance));
        let foe_share = scene.foe.as_ref().map_or(1.0, |foe| foe.share);
        let is_close = |range: f32| foe.is_some_and(|(_, distance)| distance < range);
        let is_good = scene.is_good() && !is_leaving;
        // Going after someone who gets away, or finishing it.
        let chases = |range: f32| {
            is_good && foe.is_some_and(|(_, d)| d < range && (d > scene.range || foe_share < 0.35))
        };
        let foe_at = foe.map_or(p, |(q, _)| q);
        // The big one: for a fight that counts, or a crowd.
        let big = if is_good && foe_share < 0.8 {
            5.0
        } else {
            11.0
        };
        match scene.kind {
            Kind::Kiln => {
                self.cast_at_best(scene, Ability::SlagShot, 1.0 / 44.0, 3.0);
                self.cast_at_best(scene, Ability::Eruption, 0.9, big);
                let reach = Ability::Hammer.range();
                if is_close(reach) {
                    self.cast_roughly(scene, Ability::Hammer, foe_at);
                } else if scene.count(p, reach) >= 4 {
                    self.cast_at_best(scene, Ability::Hammer, 0.0, 3.0);
                }
                if is_close(10.0) || scene.count(p, 11.0) >= 4 {
                    self.cast(id, Ability::Breath, p);
                }
            }
            Kind::Barrow => {
                let follows = is_leaving && is_close(24.0);
                if follows {
                    self.cast(id, Ability::ScrapWall, p + (foe_at - p) * 0.5);
                } else if chases(20.0) {
                    // Behind the enemy, so that it cannot get away.
                    let way = (foe_at - p).normalize_or(Vec2::X);
                    self.cast(id, Ability::ScrapWall, foe_at + way * 4.0);
                }
                if is_good
                    && let Some(foe) = scene.foe_within(Ability::Hook.range() - 1.0)
                    && foe.distance > 7.0
                {
                    let lead = self.habits(scene).foresight / 0.8;
                    let at = foe.place + foe.way * lead * foe.distance / 42.0;
                    self.cast_roughly(scene, Ability::Hook, at);
                }
                if is_close(Ability::Maw.radius() + 1.0) {
                    self.cast(id, Ability::Maw, p);
                }
                if self.charge(scene.player) > 0.5 {
                    self.cast_at_best(scene, Ability::Avalanche, 0.9, big);
                }
            }
            Kind::Shrike => {
                let patience = self.charge(scene.player);
                if patience > 0.55 || foe_share < 0.25 {
                    self.cast_at_best(scene, Ability::Lance, LANCE_WINDUP / 20.0 + 1.0 / 80.0, 5.0);
                }
                if let Some(foe) = scene.foe_within(Ability::Verdict.range())
                    && foe.share < 0.5
                {
                    self.cast(id, Ability::Verdict, foe.place);
                }
                if chases(Ability::Pounce.range()) {
                    self.cast(id, Ability::Pounce, foe_at);
                } else if !is_leaving && scene.share > 0.6 && !scene.is_bad() {
                    self.cast_at_best(scene, Ability::Pounce, 0.0, 5.0);
                } else if is_leaving && is_close(22.0) {
                    self.cast(id, Ability::Pounce, home);
                }
                if is_close(20.0) {
                    // Where it will step: behind itself when it flees, or under the enemy.
                    let at = if is_leaving { p } else { foe_at };
                    self.cast_roughly(scene, Ability::Trap, at);
                }
            }
            Kind::Paragon => {
                let around = self.allies_around(scene, 20.0);
                if is_close(Ability::Decree.range()) {
                    self.cast(id, Ability::Decree, foe_at);
                } else if around >= 5
                    && let Some(at) = self.bastion_near(scene, Ability::Decree.range())
                {
                    self.cast(id, Ability::Decree, at);
                }
                if is_hit && is_close(30.0) {
                    self.cast(
                        id,
                        Ability::LightWall,
                        p + (foe_at - p).clamp_length_max(5.0),
                    );
                }
                let hero = &self.players[scene.player].hero;
                match hero.banner {
                    Some((at, _)) => {
                        let hits = foe.is_some_and(|(q, _)| q.distance(at) < 6.0);
                        if hits || is_leaving && at.distance(p) > 10.0 && !is_close(6.0) {
                            self.cast(id, Ability::Banner, p);
                        }
                    }
                    None if around >= 5 && (!scene.units.is_empty() || is_close(30.0)) => {
                        self.cast(id, Ability::Banner, p);
                    }
                    None => {}
                }
                let (at, count) = self.best_miracle(id);
                if count >= 8 {
                    self.cast(id, Ability::Miracle, at);
                }
            }
            Kind::Tempest => {
                match self
                    .ball_of(scene.player)
                    .map(|ball| self.zones[ball].position)
                {
                    Some(at) => {
                        let hits = foe.is_some_and(|(q, _)| q.distance(at) < 6.0);
                        if hits {
                            self.cast(id, Ability::BallLightning, p);
                        }
                    }
                    None => {
                        self.cast_at_best(scene, Ability::BallLightning, 0.6, 3.0);
                    }
                }
                self.cast_at_best(scene, Ability::Storm, 0.5, big - 2.0);
                if is_close(Ability::Chain.range()) {
                    self.cast(id, Ability::Chain, foe_at);
                }
                if is_leaving && is_close(26.0) {
                    self.cast(id, Ability::Flicker, home);
                } else if chases(scene.range + 10.0) {
                    let to = p + (foe_at - p).clamp_length_max(10.0);
                    self.cast(id, Ability::Flicker, to);
                }
            }
            Kind::Toll => {
                self.cast_at_best(scene, Ability::Knell, 1.0, 3.0);
                self.cast_at_best(scene, Ability::LastHour, 1.0, big);
                if is_close(14.0) || scene.count(p, 14.0) >= 3 {
                    self.cast(id, Ability::Peal, p);
                }
                self.besiege(scene, is_leaving);
            }
            Kind::Brood => {
                if is_good && is_close(Ability::Swarm.range()) {
                    self.cast(id, Ability::Swarm, foe_at);
                } else {
                    self.cast_at_best(scene, Ability::Swarm, 0.5, 3.0);
                }
                self.cast_at_best(scene, Ability::Infest, 0.0, 3.0);
                if is_leaving && is_close(22.0) {
                    self.cast(id, Ability::Web, p + (foe_at - p) * 0.6);
                } else {
                    self.cast_at_best(scene, Ability::Web, 0.6, 5.0);
                }
                self.cast_at_best(scene, Ability::Hive, 0.0, big - 4.0);
            }
            _ => {}
        }
    }

    /// The closest bastion of the enemy.
    fn bastion_near(&self, scene: &Scene, reach: f32) -> Option<Vec2> {
        let bodies = self.bodies.iter().zip(&self.position);
        bodies
            .filter(|(body, _)| body.team != scene.team && body.kind == Kind::Bastion)
            .map(|(_, &q)| q)
            .find(|q| q.distance(scene.place) < reach)
    }

    fn allies_around(&self, scene: &Scene, radius: f32) -> usize {
        let bodies = self.bodies.iter().zip(&self.position);
        bodies
            .filter(|(body, q)| {
                body.team == scene.team
                    && body.kind.is_wave_unit()
                    && q.distance(scene.place) < radius
            })
            .count()
    }

    /// Fight with the commander of a player. True if that decides where it goes.
    pub(crate) fn fight_well(&mut self, player: usize, is_leaving: bool) -> bool {
        if !(self.tick + player as u32).is_multiple_of(INTERVAL) {
            // Keep doing the same.
            return self.players[player].hero.is_in_fight;
        }
        let is_in_fight = self.decide_fight(player, is_leaving);
        self.players[player].hero.is_in_fight = is_in_fight;
        is_in_fight
    }

    /// Only the abilities, for whoever has another plan about where to go.
    pub(crate) fn cast_well(&mut self, player: usize) {
        if let Some(scene) = self.survey(player) {
            self.use_abilities(&scene, false);
        }
    }

    fn decide_fight(&mut self, player: usize, is_leaving: bool) -> bool {
        let Some(scene) = self.survey(player) else {
            return false;
        };
        if self.is_dashing(player) || self.recall_seconds(player) > 0.0 {
            return true;
        }
        self.use_abilities(&scene, is_leaving);
        if self.is_dashing(player) {
            return true;
        }
        let (id, p) = (scene.id, scene.place);
        if let Some(place) = self.react(&scene) {
            self.order_move(&[id], place, false);
            return true;
        }
        let home = self.homeward(&scene);
        // Out of the reach of bastions, unless others take the shots.
        if self.locks().any(|lock| lock.victim == id) {
            let place = crate::bot::careful(self, id, p);
            if place != p {
                self.order_move(&[id], place, false);
                return true;
            }
        }
        if is_leaving {
            return false;
        }
        // A whole wave is angry: let it calm down.
        let angry = self.units.iter().zip(&self.bodies);
        let angry = angry
            .filter(|(unit, body)| {
                body.team != scene.team && body.kind.is_wave_unit() && unit.gun.target == Some(id)
            })
            .count();
        let Some(foe) = &scene.foe else {
            if angry >= 5 && self.allies_around(&scene, 18.0) < angry {
                self.order_move(&[id], p + home * 10.0, false);
                return true;
            }
            return false;
        };
        let weapon = scene.kind.stats().weapon.as_ref();
        let reload = weapon.map_or(1.0, |weapon| weapon.reload);
        let since = self.players[player].hero.since_attack;
        // Time to walk between two attacks. Toll has to stand.
        let has_time = self.habits(&scene).moves
            && since > 0.05
            && since < reload - 0.3
            && scene.kind != Kind::Toll;
        let is_finish = foe.share < 0.3 && scene.to_kill < scene.to_die * 1.5;
        if (scene.is_good() || is_finish) && foe.distance < scene.range + 14.0 {
            let goal = crate::bot::careful(self, id, foe.place);
            if goal != foe.place && scene.to_kill > 2.5 {
                // Not worth a dive.
                return false;
            }
            if has_time && foe.distance < scene.range + 1.0 {
                let away = (p - foe.place).normalize_or(home);
                // Around it, and as far as the own weapon allows.
                let side = if (self.tick / (TICK_RATE * 3 / 2)).is_multiple_of(2) {
                    1.0
                } else {
                    -1.0
                };
                let wanted = if scene.range > foe.range + 1.0 {
                    scene.range - 1.0
                } else {
                    (scene.range - 2.0).min(foe.distance)
                };
                let step = away * (wanted - foe.distance) + away.perp() * side * 3.0;
                self.order_move(&[id], p + step.clamp_length(2.0, 5.0), false);
            } else {
                self.order_attack(&[id], foe.id);
            }
            return true;
        }
        if scene.is_bad() && foe.distance < foe.range + 4.0 {
            // Shoot back only from where it cannot be hit.
            if scene.range > foe.range + 2.0 && foe.distance > foe.range + 0.5 && !has_time {
                self.order_attack(&[id], foe.id);
            } else {
                let away = (p - foe.place).normalize_or(home) + home;
                let place = p + away.normalize_or(home) * 7.0;
                self.order_move(&[id], place, false);
            }
            return true;
        }
        false
    }
}
