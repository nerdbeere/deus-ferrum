//! Players, metal, factories and wrecks.

use crate::army::Army;
use crate::hero::Hero;
use crate::kills::Run;
use crate::kinds::Kind;
use crate::mission::{self, Gift, Gifts};
use crate::progress::Progress;
use crate::stats::{Cause, Tally};
use crate::team_rule::TeamRule;
use crate::tree::Path;
use crate::trial::{Plan, Strength};
use crate::world::{DT, UnitId, World};
use glam::Vec2;
use std::collections::VecDeque;

/// Metal per second for every player, by level of the Core.
pub const INCOME: [f32; 4] = [8.0, 11.0, 14.0, 18.0];
/// Metal per player of the team to get from each level to the next.
const UPGRADE_COST: [f32; 3] = [250.0, 500.0, 900.0];
/// Most extra metal for a team that is behind.
const UNDERDOG_METAL: f32 = 0.6;
/// Part of the metal of a wreck that is worth something in Lanes matches.
const LANES_WORTH: f32 = 0.6;
/// Teammates can still cancel an upgrade for this long.
pub const CANCEL_SECONDS: f32 = 5.0;
/// Metal per second and player that the Core puts into the bank.
const TRICKLE: f32 = 1.0;

/// Metal per second from each wreck, and how many at once.
const RECLAIM_RATE: f32 = 12.0;
const RECLAIM_WRECKS: usize = 5;
pub(crate) const WRECK_SECONDS: f32 = 45.0;
/// Wrecks closer together than this become one pile.
const PILE: f32 = 1.6;
const PILE_METAL: f32 = 60.0;
const MAX_WRECKS: usize = 1200;
const LONGEST_QUEUE: usize = 200;

/// How far a commander reclaims. Metal decides matches more than anything else, so this is
/// where commanders are balanced against each other, see `docs/balance.md`.
pub fn reclaim_radius(kind: Kind) -> f32 {
    match kind {
        Kind::Paragon => 17.0,
        Kind::Brood => 20.0,
        Kind::Kiln => 19.0,
        Kind::Barrow => 13.0,
        Kind::Toll => 12.0,
        Kind::Tempest => 18.0,
        _ => 14.0,
    }
}

pub(crate) struct Player {
    pub team: u8,
    pub commander: Option<UnitId>,
    /// Tick at which a dead commander returns.
    pub respawn: Option<u32>,
    pub hero: Hero,
    pub progress: Progress,
    pub tally: Tally,
    /// Players whose commanders hurt this one, with what, and when; the latest last.
    pub hurt_by: Vec<(Cause, u32)>,
    pub run: Run,
    pub metal: f32,
    /// Metal per second.
    pub income: f32,
    pub reclaimed: f32,
    pub max_units: usize,
    pub strength: Strength,
    pub rule: TeamRule,
    /// What comes with every wave, see `army.rs`.
    pub army: Army,
    /// Its specialization, and the choices in its tree.
    pub path: Path,
    /// Of bots.
    pub plan: Plan,
}

impl Player {
    pub fn new(team: u8) -> Self {
        Self {
            team,
            commander: None,
            respawn: None,
            hero: Hero::new(Kind::Kiln),
            progress: Progress::default(),
            tally: Tally::default(),
            hurt_by: Vec::new(),
            run: Run::default(),
            metal: 400.0,
            income: INCOME[0],
            reclaimed: 0.0,
            max_units: 1000,
            strength: Strength::default(),
            rule: TeamRule::NONE,
            army: Army::default(),
            path: Path::default(),
            plan: Plan::default(),
        }
    }
}

/// What a team owns together.
#[derive(Default)]
pub(crate) struct Team {
    pub bank: f32,
    /// Index into `INCOME`.
    pub level: usize,
    /// Seconds until an upgrade is final.
    pub upgrade: Option<f32>,
    /// From the campaign.
    pub gifts: Gifts,
}

pub(crate) struct Factory {
    pub unit: UnitId,
    pub owner: u8,
    pub queue: VecDeque<Kind>,
    /// Of the first in the queue, from 0 to 1.
    pub progress: f32,
    /// Finished units go back to the end of the queue.
    pub repeat: bool,
    pub rally: Vec2,
    pub rally_attack: bool,
}

impl Factory {
    pub fn new(unit: UnitId, owner: u8, rally: Vec2) -> Self {
        Self {
            unit,
            owner,
            queue: VecDeque::new(),
            progress: 0.0,
            repeat: false,
            rally,
            rally_attack: false,
        }
    }
}

#[derive(Clone, Copy)]
pub struct Wreck {
    pub position: Vec2,
    pub metal: f32,
    /// Seconds until it is gone.
    pub left: f32,
}

impl World {
    pub fn wrecks(&self) -> &[Wreck] {
        &self.wrecks
    }

    /// Player and wreck position of everything being reclaimed right now.
    pub fn reclaiming(&self) -> &[(u8, Vec2)] {
        &self.reclaiming
    }

    /// The shared metal of a team.
    pub fn bank(&self, team: usize) -> f32 {
        self.teams[team].bank
    }

    /// Price of the next Core upgrade; `None` at the highest level.
    pub fn upgrade_cost(&self, team: usize) -> Option<f32> {
        let players = self
            .players
            .iter()
            .filter(|p| p.team as usize == team && p.income > 0.0);
        let players = players.count() as f32;
        UPGRADE_COST
            .get(self.teams[team].level)
            .map(|cost| cost * players)
    }

    pub fn set_metal(&mut self, player: usize, metal: f32) {
        self.players[player].metal = metal;
    }

    pub fn add_wreck(&mut self, position: Vec2, metal: f32, seconds: f32) {
        self.wrecks.push(Wreck {
            position,
            metal,
            left: seconds,
        });
    }

    /// `part` of the metal is still there.
    pub(crate) fn leave_wreck(&mut self, at: Vec2, kind: Kind, part: f32) {
        let metal = kind.wreck_metal() * part;
        if metal <= 0.0 {
            return;
        }
        let pile = self.wrecks.iter_mut().find(|wreck| {
            wreck.metal + metal < PILE_METAL && wreck.position.distance_squared(at) < PILE * PILE
        });
        if let Some(pile) = pile {
            pile.metal += metal;
            pile.left = WRECK_SECONDS;
            return;
        }
        if self.wrecks.len() >= MAX_WRECKS {
            // The oldest one.
            self.wrecks.remove(0);
        }
        self.add_wreck(at, metal, WRECK_SECONDS);
    }

    pub(crate) fn run_economy(&mut self) {
        for player in &mut self.players {
            player.metal += player.income * DT;
            if player.income > 0.0 {
                self.teams[player.team as usize].bank += TRICKLE * DT;
            }
        }
        for t in 0..self.teams.len() {
            let team = &mut self.teams[t];
            if let Some(left) = &mut team.upgrade {
                *left -= DT;
                if *left <= 0.0 {
                    team.upgrade = None;
                    team.level += 1;
                    let income = INCOME[team.level];
                    let players = self.players.iter_mut();
                    players
                        .filter(|p| p.team as usize == t && p.income > 0.0)
                        .for_each(|p| p.income = income);
                }
            }
        }
        self.reclaim();
        self.run_factories();
    }

    pub(crate) fn reclaim_reach(&self, player: usize) -> f32 {
        let player = &self.players[player];
        let gifts = self.teams[player.team as usize].gifts;
        reclaim_radius(player.hero.kind)
            * player.strength.reach
            * gifts.factor(Gift::Maw, mission::REACH)
    }

    /// Commanders take apart the closest wrecks around them, even while fighting.
    fn reclaim(&mut self) {
        self.reclaiming.clear();
        for wreck in &mut self.wrecks {
            wreck.left -= DT;
        }
        for player in 0..self.players.len() {
            let Some(id) = self.players[player].commander else {
                continue;
            };
            let p = self.position(id);
            let reach = self.reclaim_reach(player);
            let mut near: Vec<(f32, usize)> = self
                .wrecks
                .iter()
                .enumerate()
                .map(|(k, wreck)| (wreck.position.distance(p), k))
                .filter(|(distance, _)| *distance < reach)
                .collect();
            near.sort_by(|a, b| a.0.total_cmp(&b.0));
            let mut metal = 0.0;
            for &(_, k) in near.iter().take(RECLAIM_WRECKS) {
                let wreck = &mut self.wrecks[k];
                let part = (RECLAIM_RATE * DT).min(wreck.metal);
                wreck.metal -= part;
                metal += part;
                self.reclaiming.push((player as u8, wreck.position));
            }
            let gifts = self.teams[self.players[player].team as usize].gifts;
            let worth = gifts.factor(Gift::Thrift, mission::WORTH);
            self.eat(player, metal * worth);
            self.earn_reclaimed(player, metal * worth);
        }
        self.wrecks.retain(|w| w.metal > 0.0 && w.left > 0.0);
    }

    /// Metal from wrecks goes to everyone in the team.
    pub(crate) fn earn_reclaimed(&mut self, player: usize, metal: f32) {
        let bonus = self.underdog_bonus(self.players[player].team);
        let player = &mut self.players[player];
        let metal = metal * player.strength.metal;
        player.reclaimed += metal;
        let metal = metal * bonus;
        if self.is_lanes {
            let team = player.team;
            self.share_metal(team, metal * LANES_WORTH);
            return;
        }
        player.metal += metal * (1.0 - self.team_share);
        self.teams[player.team as usize].bank += metal * self.team_share;
    }

    /// Everyone in the team gets the same.
    pub(crate) fn share_metal(&mut self, team: u8, metal: f32) {
        let plays =
            |p: &&mut Player| p.team == team && (p.commander.is_some() || p.respawn.is_some());
        let count = self.players.iter_mut().filter(plays).count().max(1) as f32;
        for player in self.players.iter_mut().filter(plays) {
            player.metal += metal / count;
        }
    }

    /// In Lanes matches, metal is worth more to the team that got less of it so far.
    pub fn underdog_bonus(&self, team: u8) -> f32 {
        if !self.is_lanes {
            return 1.0;
        }
        let sum = |own: bool| {
            let players = self.players.iter().filter(|p| (p.team == team) == own);
            players.map(|p| p.reclaimed).sum::<f32>()
        };
        let (own, other) = (sum(true), sum(false));
        1.0 + UNDERDOG_METAL * ((other - own) / other.max(400.0)).clamp(0.0, 1.0)
    }

    fn run_factories(&mut self) {
        let mut factories = std::mem::take(&mut self.factories);
        factories.retain_mut(|factory| {
            let Some(i) = self.find(factory.unit) else {
                return false;
            };
            let Some(&kind) = factory.queue.front() else {
                return true;
            };
            if self.units[i].build_left > 0.0 {
                return true;
            }
            let cost = kind.production().expect("only products are queued");
            let owner = factory.owner as usize;
            // Paid bit by bit; without enough metal it just takes longer.
            let gifts = self.teams[self.players[owner].team as usize].gifts;
            let speed = self.tier_bonus(i, crate::works::TIER_SPEED)
                * gifts.factor(Gift::Haste, mission::SPEED);
            let step = (speed * DT / cost.seconds).min(1.0 - factory.progress);
            let paid = (step * cost.metal).min(self.players[owner].metal);
            self.players[owner].metal -= paid;
            factory.progress += paid / cost.metal;
            if factory.progress < 0.9999 || self.is_army_full(owner, kind) {
                return true;
            }
            let ahead = (factory.rally - self.position[i]).normalize_or(Vec2::X);
            let exit = self.position[i] + ahead * (3.2 + kind.stats().radius);
            if let Some(id) = self.spawn(kind, factory.owner, exit) {
                if factory.rally_attack {
                    self.order_attack_move(&[id], factory.rally, false);
                } else {
                    self.order_move(&[id], factory.rally, false);
                }
            }
            factory.progress = 0.0;
            factory.queue.pop_front();
            if factory.repeat {
                factory.queue.push_back(kind);
            }
            true
        });
        self.factories = factories;
    }

    fn is_army_full(&self, player: usize, next: Kind) -> bool {
        let bodies = self.bodies.iter();
        let team = self.players[player].team;
        if next == Kind::Colossus {
            // One giant per team, so that they stay special.
            return bodies
                .filter(|b| b.team == team && b.kind == Kind::Colossus)
                .count()
                >= 1;
        }
        bodies
            .filter(|b| b.owner as usize == player && b.kind.is_mobile())
            .count()
            >= self.players[player].max_units
    }

    /// The chosen factory of a player, or the one with the least to do.
    fn factory(&mut self, player: usize, wanted: Option<UnitId>) -> Option<&mut Factory> {
        let own = self
            .factories
            .iter_mut()
            .filter(|f| f.owner as usize == player);
        match wanted {
            Some(id) => own.into_iter().find(|f| f.unit == id),
            None => own.min_by_key(|f| f.queue.len()),
        }
    }

    pub fn produce(&mut self, player: usize, factory: Option<UnitId>, kind: Kind, count: usize) {
        if kind.production().is_none() {
            return;
        }
        // Spread over all factories if none is chosen.
        for _ in 0..count.min(LONGEST_QUEUE) {
            if let Some(factory) = self.factory(player, factory)
                && factory.queue.len() < LONGEST_QUEUE
            {
                factory.queue.push_back(kind);
            }
        }
    }

    /// Take back the last `count` units of a kind.
    pub fn cancel(&mut self, player: usize, factory: Option<UnitId>, kind: Kind, count: usize) {
        for _ in 0..count.min(LONGEST_QUEUE) {
            let found = self
                .factories
                .iter_mut()
                .filter(|f| f.owner as usize == player && factory.is_none_or(|id| f.unit == id))
                .filter_map(|f| f.queue.iter().rposition(|&k| k == kind).map(|at| (at, f)))
                .max_by_key(|(at, _)| *at);
            let Some((at, factory)) = found else { return };
            factory.queue.remove(at);
            if at == 0 {
                let paid = factory.progress * kind.production().map_or(0.0, |cost| cost.metal);
                factory.progress = 0.0;
                self.players[player].metal += paid;
            }
        }
    }

    pub fn set_repeat(&mut self, player: usize, factory: Option<UnitId>, repeat: bool) {
        for f in &mut self.factories {
            if f.owner as usize == player && factory.is_none_or(|id| f.unit == id) {
                f.repeat = repeat;
            }
        }
    }

    /// Where new units go. Without a list, for all of the player's factories.
    pub fn set_rally(&mut self, player: usize, factories: &[UnitId], at: Vec2, attack: bool) {
        for f in &mut self.factories {
            let chosen = factories.is_empty() || factories.contains(&f.unit);
            if f.owner as usize == player && chosen {
                f.rally = at;
                f.rally_attack = attack;
            }
        }
    }

    pub fn start_upgrade(&mut self, team: usize) {
        let Some(cost) = self.upgrade_cost(team) else {
            return;
        };
        let team = &mut self.teams[team];
        if self.has_factories && team.upgrade.is_none() && team.bank >= cost {
            team.bank -= cost;
            team.upgrade = Some(CANCEL_SECONDS);
        }
    }

    pub fn cancel_upgrade(&mut self, team: usize) {
        if let Some(cost) = self.upgrade_cost(team)
            && self.teams[team].upgrade.take().is_some()
        {
            self.teams[team].bank += cost;
        }
    }
}
