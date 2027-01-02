//! Units that only one saint has, each with something that no other unit does. Those that are
//! about a hit are in `tree.rs`, next to `Cause::branch`.

use crate::catalog::Fact;
use crate::combat::{Beam, EffectKind, Look};
use crate::hero::{Zone, ZoneKind};
use crate::kinds::Kind;
use crate::stats::Cause;
use crate::status::Status;
use crate::tree::Boon;
use crate::world::{TICK_RATE, UnitId, World};
use glam::{Vec2, Vec3};

/// Rounds per second.
const ROUNDS: u32 = 2;
const MEAL_REACH: f32 = 6.0;
const MEAL: f32 = 0.85;
const MEAL_REPAIR: f32 = 8.0;
const GRAVE_REACH: f32 = 15.0;
const GRAVE_SECONDS: u32 = 6;
const CARE_REACH: f32 = 15.0;
const CARE: f32 = 70.0;
/// Part of it for a commander. All of it made Paragon win 88% of the duels with this unit.
const CARE_COMMANDER: f32 = 0.3;
const ORDER_REACH: f32 = 7.0;
const NEST_SECONDS: u32 = 7;
const NEST_MOST: usize = 4;
const MINE_SECONDS: u32 = 3;
const MINE_LASTS: f32 = 40.0;
const MINE_RADIUS: f32 = 3.0;
const MINE_DAMAGE: f32 = 570.0;
/// Of a team at the same time.
const MINES: usize = 24;
const DRINK: f32 = 60.0;
const DRINK_REACH: f32 = 7.0;
const GRAB_SECONDS: u32 = 7;
/// The chain aims for so long. Who gets out of its reach or behind something is not pulled.
const GRAB_WARNING: u32 = 1;
const GRAB_REACH: f32 = 20.0;
/// Who was pulled is safe from all Grapnels for so long.
const GRAB_PAUSE: u32 = 12;
/// How far a Cherub looks for somebody to follow, before it takes whoever is closest.
const FOLLOW_REACH: f32 = 45.0;
const DOME: f32 = 5.5;
/// Seconds without an attack until a Stalker is hidden, and who is this close sees it.
const STALK_SECONDS: f32 = 3.0;
pub(crate) const STALK_REVEAL: f32 = 9.0;
/// Its first hit out of hiding.
pub(crate) const STALK_POWER: f32 = 3.0;
const POOL_SECONDS: f32 = 3.0;
const POOL_RADIUS: f32 = 3.0;
const POOL_DAMAGE: f32 = 70.0;

pub(crate) fn facts(kind: Kind) -> &'static [Fact] {
    match kind {
        Kind::Crucible => {
            const F: [Fact; 2] = [
                Fact::new("Burning ground, damage per second", POOL_DAMAGE, ""),
                Fact::new("Burning ground lasts", POOL_SECONDS, "s"),
            ];
            &F
        }
        Kind::Ghoul => {
            const F: [Fact; 1] = [Fact::new("Repair for each metal it eats", MEAL_REPAIR, "")];
            &F
        }
        Kind::Gravedigger => {
            const F: [Fact; 1] = [Fact::new(
                "Raises a fallen unit every",
                GRAVE_SECONDS as f32,
                "s",
            )];
            &F
        }
        Kind::Stalker => {
            const F: [Fact; 1] = [Fact::share("First hit: more damage", STALK_POWER - 1.0)];
            &F
        }
        Kind::Cherub => {
            const F: [Fact; 2] = [
                Fact::new("Repair per second", CARE, ""),
                Fact::new("For commanders", CARE * CARE_COMMANDER, ""),
            ];
            &F
        }
        Kind::Hatchery => {
            const F: [Fact; 1] = [Fact::new("A new bot every", NEST_SECONDS as f32, "s")];
            &F
        }
        Kind::Smith => {
            const F: [Fact; 1] = [Fact::new("Stuns units for", 0.7, "s")];
            &F
        }
        Kind::Grapnel => {
            const F: [Fact; 4] = [
                Fact::new("Pulls an enemy every", GRAB_SECONDS as f32, "s"),
                Fact::new("From as far as", GRAB_REACH, "m"),
                Fact::new("Aims for", GRAB_WARNING as f32, "s"),
                Fact::new("Then the enemy is safe for", GRAB_PAUSE as f32, "s"),
            ];
            &F
        }
        Kind::Sower => {
            const F: [Fact; 2] = [
                Fact::new("A mine every", MINE_SECONDS as f32, "s"),
                Fact::new("Damage of a mine", MINE_DAMAGE, ""),
            ];
            &F
        }
        Kind::Zephyr => {
            const F: [Fact; 1] = [Fact::new("Stuns units for", 0.35, "s")];
            &F
        }
        Kind::Rampart => {
            const F: [Fact; 1] = [Fact::new("Radius of the dome", DOME, "m")];
            &F
        }
        Kind::Leech => {
            const F: [Fact; 1] = [Fact::new("Health per second from a victim", DRINK, "")];
            &F
        }
        _ => &[],
    }
}

impl World {
    /// What the saints' own units do besides shooting.
    pub(crate) fn run_saint_units(&mut self) {
        if !self.tick.is_multiple_of(TICK_RATE / ROUNDS) {
            return;
        }
        let round = self.tick * ROUNDS / TICK_RATE;
        for i in 0..self.bodies.len() {
            if self.is_stunned(i) {
                continue;
            }
            let turn = round + self.ids[i];
            match self.bodies[i].kind {
                Kind::Ghoul => self.feed(i),
                Kind::Gravedigger if turn.is_multiple_of(GRAVE_SECONDS * ROUNDS) => {
                    self.dig(i);
                    if self.is_skilled(i) {
                        self.dig(i);
                    }
                }
                Kind::Cherub => {
                    self.units[i].fellow = self.pick_fellow(i);
                    self.care(i);
                }
                Kind::Templar => {
                    let (p, team) = (self.position[i], self.bodies[i].team);
                    let is_skilled = self.is_skilled(i);
                    let reach = ORDER_REACH * if is_skilled { 2.0 } else { 1.0 };
                    self.bless(p, reach, team, Status::Guarded, 0.8);
                }
                Kind::Hatchery => {
                    let seconds = if self.is_skilled(i) { 4 } else { NEST_SECONDS };
                    if turn.is_multiple_of(seconds * ROUNDS) {
                        self.nest(i);
                    }
                }
                Kind::Sower if turn.is_multiple_of(MINE_SECONDS * ROUNDS) => self.sow(i),
                Kind::Leech => self.drink(i),
                Kind::Grapnel => self.grapple(i, turn % (GRAB_SECONDS * ROUNDS)),
                _ => {}
            }
        }
    }

    /// Eats from the wrecks around it. The metal goes to the whole team.
    fn feed(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let is_skilled = self.is_skilled(i);
        let near = |at: Vec2| at.distance(p) < MEAL_REACH;
        let Some(wreck) = self.wrecks.iter_mut().find(|wreck| near(wreck.position)) else {
            return;
        };
        let most = MEAL * if is_skilled { 2.0 } else { 1.0 };
        let meal = wreck.metal.min(most);
        wreck.metal -= meal;
        self.heal(i, meal * MEAL_REPAIR);
        self.share_metal(team, meal);
    }

    /// Raises the last of its team who fell close by.
    fn dig(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let grave = self.fallen.iter().rposition(|fallen| {
            fallen.team == team
                && fallen.position.distance(p) < GRAVE_REACH
                && !fallen.kind.is_giant()
                && fallen.kind != Kind::Gravedigger
        });
        if let Some(grave) = grave {
            let fallen = self.fallen.remove(grave);
            if let Some(id) = self.spawn(fallen.kind, fallen.owner, fallen.position) {
                let k = self.slot(id);
                self.enlist(k, fallen.patron);
                // Who rose once does not rise again.
                self.units[k].is_risen = true;
                self.wake(id);
            }
        }
    }

    /// Whom a Cherub follows: a heavy unit on the ground, better a damaged one. It does not
    /// change without a reason.
    fn pick_fellow(&self, i: usize) -> Option<UnitId> {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let all = (0..self.bodies.len()).filter(|&k| {
            let body = &self.bodies[k];
            body.team == team && body.kind.is_wave_unit() && !body.kind.flies()
        });
        let distance = |k: usize| self.position[k].distance(p);
        let worth = |k: usize| {
            let lost = 1.0 - self.units[k].health / self.full_health(k);
            let is_same = self.units[i].fellow == Some(self.ids[k]);
            let stays = if is_same { 6.0 } else { 0.0 };
            self.bodies[k].mass.min(20.0) + lost * 10.0 + stays - distance(k) * 0.2
        };
        let (near, far): (Vec<usize>, Vec<usize>) = all.partition(|&k| distance(k) < FOLLOW_REACH);
        let best = near
            .into_iter()
            .max_by(|&a, &b| worth(a).total_cmp(&worth(b)));
        let closest = || {
            far.into_iter()
                .min_by(|&a, &b| distance(a).total_cmp(&distance(b)))
        };
        best.or_else(closest).map(|k| self.ids[k])
    }

    /// Repairs the ally who needs it most.
    fn care(&mut self, i: usize) {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let mut hurt: Vec<(f32, usize)> = (0..self.bodies.len())
            .filter(|&k| {
                k != i
                    && self.bodies[k].team == team
                    && self.bodies[k].kind.is_mobile()
                    && self.position[k].distance(p) < CARE_REACH
            })
            .map(|k| (self.full_health(k) - self.units[k].health, k))
            .filter(|(lost, _)| *lost > 20.0)
            .collect();
        hurt.sort_by(|a, b| b.0.total_cmp(&a.0));
        let patients = if self.is_skilled(i) { 3 } else { 1 };
        for &(_, k) in hurt.iter().take(patients) {
            let is_commander = self.bodies[k].kind.is_commander();
            let share = if is_commander { CARE_COMMANDER } else { 1.0 };
            self.heal(k, CARE * share / ROUNDS as f32);
            self.tether(i, k, Look::Verse, 0.14);
        }
    }

    fn tether(&mut self, i: usize, k: usize, look: Look, width: f32) {
        let (p, q) = (self.position[i], self.position[k]);
        self.combat.beams.push(Beam {
            from: Vec3::new(p.x, self.level[i] + 0.8, p.y),
            to: Vec3::new(q.x, self.level[k] + 1.0, q.y),
            look,
            team: self.bodies[i].team,
            width,
            age: 0,
        });
    }

    /// A mine where it stands. It bursts under the first enemies.
    fn sow(&mut self, i: usize) {
        let team = self.bodies[i].team;
        let is_mine = |z: &&Zone| z.kind == ZoneKind::Mine && z.team == team;
        let p = self.position[i];
        if self.zones.iter().filter(is_mine).count() >= MINES
            || self
                .zones
                .iter()
                .filter(is_mine)
                .any(|z| z.position.distance(p) < 5.0)
        {
            return;
        }
        let by = (team, self.bodies[i].owner);
        let mut mine = Zone::new(ZoneKind::Mine, p, MINE_RADIUS, by, MINE_LASTS, MINE_DAMAGE);
        mine.slot = u8::from(self.is_skilled(i));
        self.zones.push(mine);
    }

    /// Returns whether the mine still waits.
    pub(crate) fn watch_mine(&mut self, zone: &Zone) -> bool {
        if zone.age < 1.0 {
            return true;
        }
        if self.enemies_in(zone.position, 1.4, zone.team).is_empty() {
            return zone.age < zone.duration;
        }
        let (at, radius) = (zone.position, zone.radius);
        self.blast(at, radius, zone.damage, zone.army_cause(), 4.0);
        if zone.slot == 1 {
            self.root_all(at, radius, zone.team, 1.2);
        } else {
            self.bless(at, radius, 1 - zone.team, Status::Slowed, 1.5);
        }
        self.effect(EffectKind::Explosion, at, 0.5, radius, zone.team);
        false
    }

    /// Part of what it has drunk goes to everyone around it.
    fn drink(&mut self, i: usize) {
        if !self.units[i].gun.in_range {
            return;
        }
        let (p, team) = (self.position[i], self.bodies[i].team);
        let feeds = DRINK * if self.is_skilled(i) { 2.0 } else { 1.0 } / ROUNDS as f32;
        self.heal(i, feeds);
        for k in 0..self.bodies.len() {
            let near = self.position[k].distance(p) < DRINK_REACH;
            if near && k != i && self.bodies[k].team == team && self.bodies[k].kind.is_mobile() {
                self.heal(k, feeds * 0.4);
            }
        }
    }

    /// Aim at an enemy, and then pull it out of its line.
    fn grapple(&mut self, i: usize, turn: u32) {
        if turn == 0 {
            self.units[i].fellow = self.pick_prey(i);
        }
        if turn > GRAB_WARNING * ROUNDS {
            return;
        }
        let prey = self.units[i].fellow.and_then(|id| self.find(id));
        let Some(k) = prey.filter(|&k| self.can_grab(i, k)) else {
            self.units[i].fellow = None;
            return;
        };
        if turn < GRAB_WARNING * ROUNDS {
            self.tether(i, k, Look::Hook, 0.07);
            let (at, body) = (self.position[k], self.bodies[k]);
            self.effect(EffectKind::Bind, at, 0.2, body.radius, body.team);
            return;
        }
        let (p, q) = (self.position[i], self.position[k]);
        let to = p + (q - p).normalize_or(Vec2::X) * 3.4;
        self.toss(k, to, 0.5, 1.6);
        if self.is_skilled(i) && !self.bodies[k].kind.is_commander() {
            self.stun(k, 1.6);
        }
        self.units[k].free_until = self.tick + GRAB_PAUSE * TICK_RATE;
        self.units[i].fellow = None;
        self.tether(i, k, Look::Hook, 0.22);
    }

    /// The heaviest one is worth most. Commanders only once the Grapnels have learned it.
    fn pick_prey(&self, i: usize) -> Option<UnitId> {
        let (p, team) = (self.position[i], self.bodies[i].team);
        let prey = self.enemies_in(p, GRAB_REACH, team).into_iter();
        let prey = prey.filter(|&k| self.can_grab(i, k));
        let best = prey.max_by(|&a, &b| self.bodies[a].mass.total_cmp(&self.bodies[b].mass));
        best.map(|k| self.ids[k])
    }

    fn can_grab(&self, i: usize, k: usize) -> bool {
        let kind = self.bodies[k].kind;
        let (p, q) = (self.position[i], self.position[k]);
        let can_hold =
            !kind.is_commander() || self.own_boon(self.bodies[i].master, Boon::Poach) > 0.0;
        can_hold
            && !kind.is_giant()
            && !kind.flies()
            && self.tick >= self.units[k].free_until
            && (6.0..GRAB_REACH).contains(&p.distance(q))
            && self.map.open_line(p, q)
    }

    pub(crate) fn dome_radius(&self, i: usize) -> f32 {
        DOME * if self.is_skilled(i) { 1.5 } else { 1.0 }
    }

    /// The Rampart whose dome a shot meets. It takes the damage itself.
    pub(crate) fn dome_between(&self, team: u8, a: Vec2, b: Vec2) -> Option<usize> {
        (0..self.bodies.len()).find(|&i| {
            let body = &self.bodies[i];
            body.kind == Kind::Rampart && body.team != team && {
                let (p, radius) = (self.position[i], self.dome_radius(i));
                a.distance(p) > radius && b.distance(p) <= radius
            }
        })
    }

    fn nest(&mut self, i: usize) {
        let (p, body) = (self.position[i], self.bodies[i]);
        let young = (0..self.bodies.len()).filter(|&k| {
            self.bodies[k].team == body.team
                && self.bodies[k].kind == Kind::Bot
                && self.position[k].distance(p) < 12.0
        });
        if young.count() >= NEST_MOST * 3 {
            return;
        }
        let at = p - Vec2::from_angle(self.heading[i]) * 2.6;
        if let Some(id) = self.spawn(Kind::Bot, body.owner, at) {
            let k = self.slot(id);
            self.enlist(k, self.units[i].patron);
            self.raised.push(id);
            self.effect(EffectKind::Hatch, at, 0.4, 2.0, body.team);
        }
    }

    /// Hidden as long as it does not attack.
    pub(crate) fn is_stalking(&self, i: usize) -> bool {
        self.bodies[i].kind == Kind::Stalker
            && self.units[i].gun.is_idle_for(if self.is_skilled(i) {
                STALK_SECONDS * 0.3
            } else {
                STALK_SECONDS
            })
    }

    /// Where the shell of a Crucible lands, the ground burns.
    pub(crate) fn pour(&mut self, at: Vec2, team: u8, cause: Cause) {
        let more = if self.is_trained(cause) { 1.4 } else { 1.0 };
        self.zones.push(Zone {
            slot: 1,
            ..Zone::new(
                ZoneKind::Lava,
                at,
                POOL_RADIUS * more,
                (team, cause.player),
                POOL_SECONDS * more,
                POOL_DAMAGE,
            )
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::map::Map;
    use crate::paragon::Fallen;
    use crate::tree::specializations;
    use glam::vec2;

    /// A Lanes match without lanes. Players 2 and 3 own the units of the waves.
    struct Scene {
        w: World,
        unit: UnitId,
    }

    impl Scene {
        /// The unit of a specialization at (40, 40), without or with its `Skill`.
        fn new(kind: Kind, is_skilled: bool) -> Self {
            let (saint, picked) = Kind::COMMANDERS
                .into_iter()
                .flat_map(|saint| (0..3).map(move |k| (saint, k)))
                .find(|&(saint, k)| specializations(saint)[k].unit == kind)
                .unwrap();
            let map = Map::new(160, 80, |_| false, |_| 0.0);
            let mut w = World::with_players(map, &[0, 1, 0, 1]);
            w.is_lanes = true;
            w.players[0].hero.kind = saint;
            w.players[0].progress.level = 12;
            w.specialize(0, picked as u8);
            if is_skilled {
                w.choose(0, 0, 0);
            }
            let unit = w.spawn(kind, 2, vec2(40.0, 40.0)).unwrap();
            let i = w.slot(unit);
            w.enlist(i, 0);
            assert_eq!(w.is_skilled(i), is_skilled);
            Self { w, unit }
        }

        fn add(&mut self, kind: Kind, player: u8, x: f32, y: f32) -> UnitId {
            self.w.spawn(kind, player, vec2(x, y)).unwrap()
        }

        /// An enemy that is not finished, so it does nothing.
        fn dummy(&mut self, kind: Kind, x: f32, y: f32) -> UnitId {
            let id = self.add(kind, 3, x, y);
            let k = self.w.slot(id);
            self.w.units[k].build_left = 1000.0;
            id
        }

        /// A friend that has lost half of its health.
        fn hurt(&mut self, kind: Kind, x: f32, y: f32) -> UnitId {
            let id = self.add(kind, 2, x, y);
            let k = self.w.slot(id);
            self.w.units[k].health *= 0.5;
            id
        }

        fn run(&mut self, seconds: f32) {
            for _ in 0..(seconds * TICK_RATE as f32) as u32 {
                self.w.step();
            }
        }

        /// For how many seconds of these a unit has a status.
        fn held(&mut self, seconds: f32, id: UnitId, status: Status) -> f32 {
            let mut ticks = 0;
            for _ in 0..(seconds * TICK_RATE as f32) as u32 {
                self.w.step();
                ticks += self.w.has_status(id, status) as u32;
            }
            ticks as f32 / TICK_RATE as f32
        }

        fn lost(&self, id: UnitId) -> f32 {
            (1.0 - self.w.health(id)) * self.w.kind(id).stats().health
        }

        fn count(&self, kind: Kind) -> usize {
            let ids = self.w.ids().iter();
            ids.filter(|&&id| self.w.kind(id) == kind).count()
        }
    }

    /// What only this unit does, as a number: without and with its `Skill`.
    fn compare(kind: Kind, measure: impl Fn(&mut Scene) -> f32) -> (f32, f32) {
        let [plain, skilled] = [false, true].map(|is_skilled| {
            let mut scene = Scene::new(kind, is_skilled);
            measure(&mut scene)
        });
        println!("{kind:?}: {plain} {skilled}");
        (plain, skilled)
    }

    /// The same for what the unit does in any case, and its `Skill` does more.
    fn improves(kind: Kind, measure: impl Fn(&mut Scene) -> f32) {
        let (plain, skilled) = compare(kind, measure);
        assert!(plain > 0.0, "{kind:?} does nothing");
        assert!(skilled > plain * 1.1, "{kind:?}: {plain}, {skilled}");
    }

    #[test]
    fn a_stoker_bursts_and_with_skill_leaves_fire() {
        improves(Kind::Stoker, |s| {
            let prey = s.dummy(Kind::Colossus, 44.0, 40.0);
            s.run(4.0);
            assert!(!s.w.is_alive(s.unit), "it bursts");
            s.lost(prey)
        });
    }

    #[test]
    fn a_crucible_sets_the_ground_on_fire() {
        improves(Kind::Crucible, |s| {
            s.dummy(Kind::Colossus, 60.0, 40.0);
            let mut burning = 0.0;
            for _ in 0..TICK_RATE * 8 {
                s.w.step();
                burning += s.w.zones().iter().map(|zone| zone.radius).sum::<f32>();
            }
            burning
        });
    }

    #[test]
    fn nobody_gets_a_kill_for_the_fire_of_a_crucible() {
        let mut s = Scene::new(Kind::Crucible, false);
        s.w.spawn_commander(0);
        let victim = s.w.spawn_commander(1).unwrap();
        let at = s.w.position(victim);
        let cause = Cause {
            player: 2,
            ..Cause::NOBODY
        };
        s.w.pour(at, 0, cause);
        s.w.step();
        let k = s.w.slot(victim);
        assert!(s.w.units[k].health < s.w.full_health(k));
        s.w.units[k].health = 1.0;
        s.run(1.0);
        assert_eq!(s.w.kills()[0].slayer, crate::kills::Slayer::Army);
    }

    #[test]
    fn a_ghoul_eats_wrecks_for_its_health_and_its_team() {
        improves(Kind::Ghoul, |s| {
            s.w.spawn_commander(0);
            s.w.players[0].income = 0.0;
            s.w.set_metal(0, 0.0);
            let i = s.w.slot(s.unit);
            s.w.units[i].health *= 0.1;
            s.w.add_wreck(vec2(42.0, 40.0), 500.0, 60.0);
            let before = s.lost(s.unit);
            s.run(1.1);
            assert!(s.lost(s.unit) < before - 2.0 * MEAL * MEAL_REPAIR);
            let eaten = 500.0 - s.w.wrecks()[0].metal;
            assert!((s.w.metal(0) - eaten).abs() < 0.1);
            eaten
        });
    }

    #[test]
    fn a_gravedigger_raises_the_fallen() {
        improves(Kind::Gravedigger, |s| {
            for x in 0..4 {
                s.w.fallen.push(Fallen {
                    kind: Kind::Bot,
                    owner: 2,
                    team: 0,
                    position: vec2(36.0 + x as f32 * 2.0, 44.0),
                    tick: 0,
                    patron: 0,
                });
            }
            s.run(GRAVE_SECONDS as f32);
            s.count(Kind::Bot) as f32
        });
    }

    #[test]
    fn a_stalker_hides_and_strikes_out_of_hiding() {
        improves(Kind::Stalker, |s| {
            let mut hidden = 0;
            for _ in 0..TICK_RATE * 5 {
                s.w.step();
                hidden += s.w.is_cloaked(s.unit) as u32;
            }
            hidden as f32
        });
        let first_hit = |wait: f32| {
            let mut s = Scene::new(Kind::Stalker, false);
            s.run(wait);
            assert_eq!(s.w.is_cloaked(s.unit), wait > STALK_SECONDS);
            let prey = s.dummy(Kind::Colossus, 52.0, 40.0);
            while s.lost(prey) == 0.0 {
                s.w.step();
            }
            assert!(!s.w.is_cloaked(s.unit));
            s.lost(prey)
        };
        let (open, hidden) = (first_hit(0.0), first_hit(4.0));
        assert!((hidden / open - STALK_POWER).abs() < 0.1, "{open} {hidden}");
    }

    #[test]
    fn a_falcon_hunts_giants_and_with_skill_marks_them() {
        let (plain, skilled) = compare(Kind::Falcon, |s| {
            let giant = s.dummy(Kind::Colossus, 60.0, 40.0);
            while s.lost(giant) == 0.0 {
                s.w.step();
            }
            let damage = Kind::Falcon.stats().weapon.as_ref().unwrap().damage;
            assert!((s.lost(giant) / damage - 1.5).abs() < 0.05);
            s.held(3.0, giant, Status::Branded)
        });
        assert!(plain == 0.0 && skilled > 2.0);
    }

    #[test]
    fn a_cherub_repairs_who_needs_it_most() {
        improves(Kind::Cherub, |s| {
            let friends = [36.0, 40.0, 44.0].map(|x| s.hurt(Kind::Tank, x, 46.0));
            let sum = |s: &Scene| friends.iter().map(|&id| s.lost(id)).sum::<f32>();
            let before = sum(s);
            s.run(3.0);
            before - sum(s)
        });
    }

    #[test]
    fn a_templar_guards_those_around_it() {
        improves(Kind::Templar, |s| {
            let friends = [45.0, 52.0, 60.0].map(|x| s.add(Kind::Tank, 2, x, 40.0));
            s.run(1.0);
            let guarded = friends
                .iter()
                .filter(|&&id| s.w.has_status(id, Status::Guarded));
            guarded.count() as f32
        });
    }

    #[test]
    fn a_coil_strikes_several_at_once() {
        improves(Kind::Coil, |s| {
            let crowd: Vec<UnitId> = (0..8)
                .map(|k| s.dummy(Kind::Tank, 54.0 + (k % 2) as f32 * 2.5, 36.0 + k as f32))
                .collect();
            let hurt = |s: &Scene| crowd.iter().filter(|&&id| s.lost(id) > 0.0).count();
            while hurt(s) == 0 {
                s.w.step();
            }
            s.run(0.2);
            (hurt(s) - 1) as f32
        });
    }

    #[test]
    fn a_thunderhead_slows_who_is_below_and_with_skill_stuns_them() {
        for (is_skilled, status) in [(false, Status::Slowed), (true, Status::Stunned)] {
            let mut s = Scene::new(Kind::Thunderhead, is_skilled);
            let prey = s.dummy(Kind::Rampart, 45.0, 40.0);
            assert!(s.held(3.0, prey, status) > 0.2, "{status:?}");
            assert_eq!(s.held(3.0, prey, Status::Stunned) > 0.0, is_skilled);
        }
    }

    #[test]
    fn a_bombard_reaches_very_far_and_with_skill_stuns() {
        let (plain, skilled) = compare(Kind::Bombard, |s| {
            s.add(Kind::RadarTower, 2, 90.0, 50.0);
            let prey = s.dummy(Kind::Rampart, 104.0, 40.0);
            let stunned = s.held(9.0, prey, Status::Stunned);
            assert!(s.lost(prey) > 0.0);
            stunned
        });
        assert!(plain == 0.0 && skilled > 0.3);
    }

    #[test]
    fn a_sapper_tears_buildings_down_and_withstands_bastions() {
        let damage = |kind: Kind| {
            let mut s = Scene::new(Kind::Sapper, false);
            let prey = s.dummy(kind, 45.0, 40.0);
            while s.lost(prey) == 0.0 {
                s.w.step();
            }
            s.lost(prey)
        };
        let (giant, building) = (damage(Kind::Colossus), damage(Kind::Factory));
        assert!(building > giant * 3.5, "{giant} {building}");
        improves(Kind::Sapper, |s| {
            let i = s.w.slot(s.unit);
            let cause = Cause {
                player: 3,
                is_bastion: true,
                ..Cause::NOBODY
            };
            s.w.combat.damage.push((i as u32, 1000.0, cause));
            s.w.step();
            1000.0 - s.lost(s.unit)
        });
    }

    #[test]
    fn a_hatchery_makes_bots() {
        improves(Kind::Hatchery, |s| {
            s.run(15.0);
            s.count(Kind::Bot) as f32
        });
    }

    #[test]
    fn some_hits_hold_their_victim() {
        for (kind, x, status) in [
            (Kind::Weaver, 54.0, Status::Rooted),
            (Kind::Smith, 44.5, Status::Stunned),
            (Kind::Zephyr, 50.0, Status::Stunned),
        ] {
            improves(kind, |s| {
                let prey = s.dummy(Kind::Rampart, x, 40.0);
                // Long enough for one hit.
                while !s.w.has_status(prey, status) {
                    s.w.step();
                }
                let k = s.w.slot(s.unit);
                s.w.units[k].build_left = 1000.0;
                s.held(3.0, prey, status)
            });
        }
    }

    #[test]
    fn a_grapnel_pulls_an_enemy_out_of_its_line() {
        improves(Kind::Grapnel, |s| {
            let prey = s.dummy(Kind::Tank, 55.0, 40.0);
            let stunned = s.held(GRAB_SECONDS as f32 + 2.0, prey, Status::Stunned);
            assert!(s.w.position(prey).x < 46.0, "{}", s.w.position(prey));
            stunned
        });
    }

    #[test]
    fn a_cherub_stays_behind_the_heaviest_friend() {
        let mut s = Scene::new(Kind::Cherub, false);
        let tank = s.add(Kind::Tank, 2, 50.0, 40.0);
        s.add(Kind::Bot, 2, 44.0, 40.0);
        s.w.order_move(&[s.unit, tank], vec2(120.0, 40.0), false);
        s.run(2.0);
        for _ in 0..8 {
            s.run(1.0);
            let (me, friend) = (s.w.position(s.unit), s.w.position(tank));
            assert!(me.x < friend.x - 1.0, "in front: {me} {friend}");
            assert!(me.distance(friend) < 9.0, "left behind: {me} {friend}");
        }
    }

    #[test]
    fn a_grapnel_warns_and_pulls_nobody_again_and_again() {
        let pulls = |has_learned: bool, kind: Kind, grapnels: usize, flees: bool| {
            let mut s = Scene::new(Kind::Grapnel, false);
            if has_learned {
                s.w.choose(0, 2, 1);
            }
            for k in 1..grapnels {
                let id = s.add(Kind::Grapnel, 2, 40.0, 40.0 + 3.0 * k as f32);
                let i = s.w.slot(id);
                s.w.enlist(i, 0);
            }
            let prey = if kind.is_commander() {
                let id = s.w.spawn_commander(1).unwrap();
                let k = s.w.slot(id);
                s.w.position[k] = vec2(55.0, 40.0);
                s.w.units[k].settle(vec2(55.0, 40.0), 0.0);
                id
            } else {
                s.dummy(kind, 55.0, 40.0)
            };
            let (mut pulls, mut free_until) = (0, 0);
            for _ in 0..TICK_RATE * 11 {
                // Nobody falls in this test.
                for unit in &mut s.w.units {
                    unit.health = unit.health.max(1e6);
                }
                let (k, grapnel) = (s.w.slot(prey), s.w.slot(s.unit));
                let before = s.w.position[k];
                if flees && s.w.units[grapnel].fellow == Some(prey) {
                    s.w.position[k].x += 6.5 / TICK_RATE as f32;
                    s.w.units[k].anchor = s.w.position[k];
                }
                s.w.step();
                let k = s.w.slot(prey);
                if s.w.units[k].free_until != free_until {
                    free_until = s.w.units[k].free_until;
                    pulls += 1;
                    s.w.position[k] = before;
                    s.w.tosses.clear();
                }
            }
            pulls
        };
        assert_eq!(pulls(false, Kind::Tank, 1, false), 1);
        assert_eq!(pulls(false, Kind::Tank, 4, false), 1, "one after the other");
        assert_eq!(pulls(false, Kind::Kiln, 4, false), 0, "not commanders");
        assert_eq!(pulls(true, Kind::Kiln, 4, false), 1, "only with the choice");
        assert_eq!(pulls(true, Kind::Kiln, 1, true), 0, "one can get away");
    }

    #[test]
    fn a_sower_leaves_mines_that_slow_and_with_skill_root() {
        for (is_skilled, status) in [(false, Status::Slowed), (true, Status::Rooted)] {
            let mut s = Scene::new(Kind::Sower, is_skilled);
            s.run(MINE_SECONDS as f32 + 1.5);
            assert_eq!(s.w.zones().len(), 1);
            let at = s.w.zones()[0].position;
            let prey = s.dummy(Kind::Tank, at.x + 1.0, at.y);
            assert!(s.held(1.0, prey, status) > 0.5, "{status:?}");
            assert!(s.lost(prey) >= MINE_DAMAGE * 0.9);
        }
    }

    #[test]
    fn a_seraph_bombs_a_crowd_and_with_skill_stuns_it() {
        let (plain, skilled) = compare(Kind::Seraph, |s| {
            let crowd = [42.0, 44.0].map(|x| s.dummy(Kind::Tank, x, 41.0));
            let stunned = s.held(2.0, crowd[0], Status::Stunned);
            assert!(crowd.iter().all(|&id| s.lost(id) > 0.0));
            stunned
        });
        assert!(plain == 0.0 && skilled > 0.3);
    }

    #[test]
    fn a_rampart_stops_shots_with_its_dome() {
        let health = |is_skilled: bool, x: f32| {
            let mut s = Scene::new(Kind::Rampart, is_skilled);
            let pad = s.add(Kind::RadarTower, 2, x, 40.0);
            let tank = s.add(Kind::Tank, 3, x + 16.0, 40.0);
            s.w.order_attack(&[tank], pad);
            // Its dome stays where it is.
            let i = s.w.slot(s.unit);
            s.w.root(i, 10.0);
            s.run(4.0);
            s.w.health(pad)
        };
        assert_eq!(health(false, 41.0), 1.0, "below the dome");
        assert!(health(false, 46.0) < 1.0, "outside of it");
        assert_eq!(health(true, 46.0), 1.0, "a larger dome");
    }

    #[test]
    fn a_leech_drinks_and_feeds_those_around_it() {
        improves(Kind::Leech, |s| {
            s.dummy(Kind::Colossus, 44.0, 40.0);
            let i = s.w.slot(s.unit);
            s.w.units[i].health *= 0.2;
            let friend = s.hurt(Kind::Tank, 40.0, 46.0);
            let (own, other) = (s.lost(s.unit), s.lost(friend));
            s.run(3.0);
            assert!(s.lost(s.unit) < own);
            other - s.lost(friend)
        });
    }

    #[test]
    fn own_haste_and_mending_count_for_the_own_unit_only() {
        // At the third fork, a Stoker gets faster and a Templar mends itself.
        let run = |kind: Kind, is_taken: bool| {
            let mut s = Scene::new(kind, false);
            if is_taken {
                s.w.choose(0, 2, 1);
            }
            let friend = s.hurt(Kind::Tank, 40.0, 50.0);
            let i = s.w.slot(s.unit);
            s.w.units[i].health *= 0.5;
            let ids = [s.unit, friend];
            s.w.order_move(&ids, vec2(120.0, 45.0), false);
            s.run(4.0);
            ids.map(|id| (s.w.position(id).x - 40.0, s.w.health(id)))
        };
        let [(slow, _), (tank, _)] = run(Kind::Stoker, false);
        let [(fast, _), (same, _)] = run(Kind::Stoker, true);
        assert!(
            fast > slow * 1.2 && (same - tank).abs() < 0.1,
            "{slow} {fast}"
        );
        let [_, (_, tank)] = run(Kind::Templar, false);
        let [(_, mended), (_, same)] = run(Kind::Templar, true);
        assert!(mended > 0.55 && same == tank, "{mended} {same} {tank}");
    }
}
