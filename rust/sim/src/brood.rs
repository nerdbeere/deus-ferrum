//! The commander "Brood, the Machine Mother".
//!
//! Brood builds drones all the time. They escort it, and it sends them ahead; without them
//! it is almost harmless, and when it dies they die with it.

use crate::catalog::{Fact, Facts};
use crate::combat::EffectKind;
use crate::hero::{Ability, Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::status::{HASTENED_SPEED, SLOWED_SPEED, Status};
use crate::world::{DT, TICK_RATE, UnitId, World};
use glam::Vec2;

/// How many drones it makes on its own, and how many can stay with it.
const ESCORT: usize = 8;
const SWARM: usize = 14;
const BUILD_SECONDS: f32 = 3.5;
/// In ticks.
const RECALL_INTERVAL: u32 = 15;
const LEASH: f32 = 9.0;
/// Drones that were sent somewhere come back after this many seconds.
const SWARM_SECONDS: f32 = 7.0;
/// Meanwhile, they run faster for this long.
const SWARM_HASTE_SECONDS: f32 = 3.0;
/// Part of its health that every drone beyond `SWARM` loses per second.
const DECAY: f32 = 0.12;
/// Health per second that a full swarm repairs.
pub(crate) const NURSED_RECOVERY: f32 = 95.0;
const WEB_SECONDS: f32 = 3.5;
/// When the web closes, and how long it holds.
const WEB_CLOSES: f32 = 1.3;
const WEB_ROOT: f32 = 1.4;
const WEB_DAMAGE: f32 = 260.0;
const INFEST_SECONDS: f32 = 8.0;
/// Part of the health of a victim that the brood eats per second. Commanders lose less.
const INFEST_RATE: f32 = 0.07;
const INFEST_COMMANDERS: f32 = 0.012;
const INFEST_MOST: usize = 6;
const INFEST_BURST: f32 = 150.0;
const INFEST_RADIUS: f32 = 3.5;
/// The swarm dives onto the place it is sent to.
const DIVE_DELAY: f32 = 0.8;
const DIVE_DAMAGE: f32 = 175.0;
const HIVE_INTERVAL: u32 = 18;
pub(crate) const HIVE_SECONDS: f32 = 9.0;

pub(crate) const FACTS: Facts = [
    &[],
    &[
        Fact::new("A drone every", BUILD_SECONDS, "s"),
        Fact::new("On its own up to", ESCORT as f32, "drones"),
        Fact::new("At most", SWARM as f32, "drones"),
        Fact::new("Full swarm: health per second", NURSED_RECOVERY, ""),
    ],
    &[
        Fact::new("Dive damage", DIVE_DAMAGE, "").grows(),
        Fact::new("Dives after", DIVE_DELAY, "s"),
        Fact::share("Fire rate of the drones", 1.0).grows(),
        Fact::share("Drones move faster", HASTENED_SPEED - 1.0),
        Fact::new("For", SWARM_HASTE_SECONDS, "s"),
        Fact::new("Back after", SWARM_SECONDS, "s"),
    ],
    &[
        Fact::share("Enemies move slower", 1.0 - SLOWED_SPEED),
        Fact::new("Closes after", WEB_CLOSES, "s"),
        Fact::new("Then roots for", WEB_ROOT, "s"),
        Fact::new("Damage when it closes", WEB_DAMAGE, "").grows(),
    ],
    &[
        Fact::new("Units at most", INFEST_MOST as f32, ""),
        Fact::new("For", INFEST_SECONDS, "s"),
        Fact::share("Units: health lost per second", INFEST_RATE),
        Fact::share("Commanders: health lost per second", INFEST_COMMANDERS),
        Fact::new("Burst damage when one falls", INFEST_BURST, "").grows(),
    ],
    &[
        Fact::new("Lasts", HIVE_SECONDS, "s"),
        Fact::new(
            "Drones made, about",
            HIVE_SECONDS / (HIVE_INTERVAL as f32 * DT),
            "drones",
        )
        .grows(),
        Fact::share("Health lost per second by those too many", DECAY),
    ],
];

impl World {
    fn drones(&self, player: usize) -> Vec<UnitId> {
        let bodies = self.bodies.iter().zip(&self.ids);
        bodies
            .filter(|(body, _)| body.owner as usize == player && body.kind == Kind::Drone)
            .map(|(_, &id)| id)
            .collect()
    }

    pub(crate) fn update_broods(&mut self) {
        self.eat_infested();
        for player in 0..self.players.len() {
            if self.players[player].hero.kind != Kind::Brood {
                continue;
            }
            let drones = self.drones(player);
            let most = self.most_drones(player);
            let hero = &mut self.players[player].hero;
            hero.swarm = (drones.len() as f32 / most as f32).min(1.0);
            let Some(i) = self.players[player].commander.and_then(|id| self.find(id)) else {
                for id in drones {
                    let k = self.slot(id) as u32;
                    self.combat.damage.push((k, f32::MAX, Cause::NOBODY));
                }
                continue;
            };
            let p = self.position[i];
            let hero = &mut self.players[player].hero;
            hero.swarming = (hero.swarming - DT).max(0.0);
            hero.assembly += DT / BUILD_SECONDS;
            if hero.assembly >= 1.0 {
                hero.assembly = 0.0;
                if drones.len() < ESCORT {
                    self.hatch(player, p, 1);
                }
            }
            for &id in drones.iter().skip(self.most_drones(player)) {
                let k = self.slot(id);
                let loss = self.bodies[k].kind.stats().health * DECAY * DT;
                self.combat.damage.push((k as u32, loss, Cause::NOBODY));
            }
            let is_swarming = self.players[player].hero.swarming > 0.0;
            if self.tick.is_multiple_of(RECALL_INTERVAL) && !is_swarming {
                self.recall(player, &drones, p);
            }
        }
    }

    /// Those that are idle and far away return to their mother.
    fn recall(&mut self, player: usize, drones: &[UnitId], to: Vec2) {
        let hives: Vec<Vec2> = self
            .zones
            .iter()
            .filter(|zone| zone.kind == crate::hero::ZoneKind::Hive && zone.owner == player as u8)
            .map(|zone| zone.position)
            .collect();
        let lost: Vec<UnitId> = drones
            .iter()
            .copied()
            .filter(|&id| {
                let unit = &self.units[self.slot(id)];
                let q = self.position(id);
                unit.orders.is_empty()
                    && unit.gun.target.is_none()
                    && q.distance(to) > LEASH
                    && hives.iter().all(|hive| hive.distance(q) > 14.0)
            })
            .collect();
        if !lost.is_empty() {
            self.order_attack_move(&lost, to, false);
        }
    }

    pub(crate) fn hatch(&mut self, player: usize, at: Vec2, count: usize) {
        let team = self.players[player].team;
        for n in 0..count {
            let angle = (self.tick + n as u32 * 5) as f32 * 1.3;
            let place = at + Vec2::from_angle(angle) * 2.6;
            self.spawn(Kind::Drone, player as u8, place);
        }
        self.effect(EffectKind::Hatch, at, 0.4, 2.8, team);
    }

    /// How many can stay with it. Higher levels make room for more.
    fn most_drones(&self, player: usize) -> usize {
        (SWARM as f32 * self.ability_power(player, 1)).round() as usize
    }

    /// How fast its drones shoot: the level counts, and `Swarm` while they are sent out.
    pub(crate) fn drone_rate(&self, player: usize) -> f32 {
        let is_swarming = self.players[player].hero.swarming > 0.0;
        let swarm = if is_swarming {
            self.ability_power(player, 0)
        } else {
            1.0
        };
        self.attack_power(player) * swarm
    }

    pub(crate) fn spin_web(&mut self, player: usize, at: Vec2) {
        let team = self.players[player].team;
        let damage = WEB_DAMAGE * self.ability_power(player, 1);
        let radius = Ability::Web.radius();
        let by = (team, player as u8);
        let mut web = Zone::new(ZoneKind::Web, at, radius, by, WEB_SECONDS, damage);
        web.slot = 1;
        self.zones.push(web);
        self.effect(EffectKind::Clutch, at, 0.2, radius, team);
    }

    /// The web slows, and closes once.
    pub(crate) fn close_web(&mut self, zone: &Zone) {
        let (at, team) = (zone.position, zone.team);
        let until = self.tick + TICK_RATE / 5;
        for k in self.enemies_in(at, zone.radius, team) {
            self.units[k].status.give(Status::Slowed, until);
        }
        if zone.age >= WEB_CLOSES && zone.age - DT < WEB_CLOSES {
            self.blast(at, zone.radius, zone.damage, zone.cause(), 0.0);
            self.root_all(at, zone.radius, team, WEB_ROOT);
            self.effect(EffectKind::Skitter, at, 0.2, zone.radius, team);
        }
    }

    /// Put drones into enemy units. The healthiest first, so that they have time to grow.
    pub(crate) fn infest(&mut self, player: usize, at: Vec2) {
        let team = self.players[player].team;
        let radius = Ability::Infest.radius();
        let mut hosts = self.enemies_in(at, radius, team);
        hosts.sort_by(|&a, &b| self.units[b].health.total_cmp(&self.units[a].health));
        let until = self.tick + (INFEST_SECONDS * TICK_RATE as f32) as u32;
        for &k in hosts.iter().take(INFEST_MOST) {
            self.units[k].status.give(Status::Infested, until);
            self.effect(EffectKind::Hatch, self.position[k], 1.0, 1.4, team);
        }
        self.effect(EffectKind::Swarm, at, 0.2, radius, team);
    }

    /// The Brood that fights against this team.
    fn mother_against(&self, team: u8) -> Option<usize> {
        let is_mother = |p: &crate::economy::Player| p.hero.kind == Kind::Brood && p.team != team;
        self.players.iter().position(is_mother)
    }

    fn eat_infested(&mut self) {
        for k in 0..self.units.len() {
            if !self.units[k].status.has(Status::Infested, self.tick) {
                continue;
            }
            let Some(mother) = self.mother_against(self.bodies[k].team) else {
                continue;
            };
            let rate = if self.bodies[k].kind.is_commander() {
                INFEST_COMMANDERS
            } else {
                INFEST_RATE
            };
            let damage = rate * self.full_health(k) * DT;
            let cause = Cause::ability(mother as u8, 2);
            self.combat.damage.push((k as u32, damage, cause));
        }
        for (mother, at) in std::mem::take(&mut self.hosts) {
            let damage = INFEST_BURST * self.ability_power(mother, 2);
            let cause = Cause::ability(mother as u8, 2);
            self.blast(at, INFEST_RADIUS, damage, cause, 3.0);
            self.hatch(mother, at, 1);
        }
    }

    /// A unit falls. If it is a host, its drones come out.
    pub(crate) fn open_host(&mut self, k: usize) {
        if self.units[k].status.has(Status::Infested, self.tick)
            && let Some(mother) = self.mother_against(self.bodies[k].team)
        {
            self.hosts.push((mother, self.position[k]));
        }
    }

    /// Send all drones at something.
    pub(crate) fn swarm(&mut self, player: usize, to: Vec2, seconds: f32) {
        let drones = self.drones(player);
        if drones.is_empty() {
            return;
        }
        let until = self.tick + (SWARM_HASTE_SECONDS * TICK_RATE as f32) as u32;
        for &id in &drones {
            let k = self.slot(id);
            self.units[k].status.give(Status::Hastened, until);
        }
        self.order_attack_move(&drones, to, false);
        self.players[player].hero.swarming = seconds;
    }

    pub(crate) fn send_swarm(&mut self, player: usize, to: Vec2) {
        self.swarm(player, to, SWARM_SECONDS);
        let (radius, team) = (Ability::Swarm.radius(), self.players[player].team);
        self.effect(EffectKind::Swarm, to, 0.2, radius, team);
        self.zones.push(Zone {
            kind: ZoneKind::Falling,
            position: to,
            radius,
            team,
            owner: player as u8,
            slot: 0,
            victim: None,
            direction: Vec2::ZERO,
            age: 0.0,
            duration: DIVE_DELAY,
            damage: DIVE_DAMAGE * self.ability_power(player, 0),
        });
    }

    pub(crate) fn run_hive(&mut self, zone: &Zone) {
        let power = self.ability_power(zone.owner as usize, 3);
        if self
            .tick
            .is_multiple_of((HIVE_INTERVAL as f32 / power) as u32)
        {
            self.hatch(zone.owner as usize, zone.position, 1);
        }
    }
}
