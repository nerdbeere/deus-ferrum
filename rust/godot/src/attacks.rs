//! How the attacks of commanders look: a flash at the barrel, a shot that nobody overlooks, and
//! a hit with sparks that fly on in the direction of the shot. Each saint has its own.

use crate::snapshot::{
    BUFFERS, FIRE, FLASHES, Motion, SHOTS, SPELLS, STEEL, TRACERS, along, bolt, jitter, push,
    saint_glow, saint_index, seed, spell_code, streak, tracer, uniform,
};
use hb_sim::glam::{Vec2, Vec3};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{DT, EffectKind, Ground, Kind, Look};

/// `flash.gdshader`: from here on, one number for each saint.
const FLASH_SAINT: f32 = 3.0;
const FLASH_SECONDS: f32 = 0.2;
const STRIKE_SECONDS: f32 = 0.45;
/// How long the sparks of a hit and of a barrel fly.
const SPARK_TICKS: u32 = 6;
/// The own attacks are a little larger, because they are what the player looks for.
const OWN: f32 = 1.25;

/// What one attack leaves behind where it starts, or where it hits.
struct Blow {
    saint: Kind,
    place: Vec3,
    /// Direction of the shot.
    ahead: Vec3,
    size: f32,
    born: u32,
    is_hit: bool,
    is_enemy: bool,
}

#[derive(Default)]
pub struct Attacks {
    blows: Vec<Blow>,
    /// Where the shots of the last tick were, and their direction.
    shots: Vec<(Vec3, Vec3)>,
    tick: u32,
}

/// The saint whose attack makes this effect.
pub fn striker(kind: EffectKind) -> Option<Kind> {
    Some(match kind {
        EffectKind::KilnHit => Kind::Kiln,
        EffectKind::BarrowHit => Kind::Barrow,
        EffectKind::ShrikeHit => Kind::Shrike,
        EffectKind::ParagonHit => Kind::Paragon,
        EffectKind::TempestHit => Kind::Tempest,
        EffectKind::TollHit => Kind::Toll,
        EffectKind::BroodHit => Kind::Brood,
        _ => return None,
    })
}

/// Whether the own commander hit something here in this tick.
pub fn is_mine(me: &PlayerView, place: Vec3) -> bool {
    let hits = me.hits.iter().filter(|hit| hit.is_attack);
    let mut places = hits.map(|hit| hit.place.get());
    places.any(|at| Vec2::new(at.x - place.x, at.z - place.z).length() < 1.5)
}

impl Attacks {
    pub fn update(&mut self, known: &Known, ground: &Ground, team: u8, me: &PlayerView) {
        let now = known.now.tick;
        if now == self.tick {
            return;
        }
        self.tick = now;
        for effect in &known.now.effects {
            let Some(saint) = striker(effect.kind).filter(|_| effect.age() < DT * 1.5) else {
                continue;
            };
            let place = effect.position.get();
            // The shot that was about to arrive here tells the direction.
            let near = self.shots.iter().map(|&(p, way)| (p.distance(place), way));
            let near = near.min_by(|a, b| a.0.total_cmp(&b.0));
            let way = near.filter(|(gap, _)| *gap < 5.0);
            self.blows.push(Blow {
                saint,
                place,
                ahead: way.map_or(Vec3::X, |(_, way)| way),
                size: effect.size() * if is_mine(me, place) { OWN } else { 1.0 },
                born: now,
                is_hit: true,
                is_enemy: effect.team != team,
            });
        }
        for hero in &known.now.heroes {
            let Some(unit) = known
                .unit(hero.unit)
                .filter(|_| hero.since_attack < DT * 1.5)
            else {
                continue;
            };
            let stats = unit.kind.stats();
            let muzzle = stats.weapon.as_ref().map_or(2.5, |weapon| weapon.muzzle);
            let way = Vec2::from_angle(unit.aim());
            let p = unit.position.get();
            let tip = p + way * stats.radius;
            let own = if Some(hero.unit) == me.commander {
                OWN
            } else {
                1.0
            };
            self.blows.push(Blow {
                saint: unit.kind,
                place: Vec3::new(tip.x, ground.height(p) + muzzle, tip.y),
                ahead: Vec3::new(way.x, 0.0, way.y),
                size: own,
                born: now,
                is_hit: false,
                is_enemy: unit.team != team,
            });
        }
        self.shots.clear();
        let shots = known.now.shots.iter();
        self.shots.extend(shots.map(|shot| {
            let way = shot.velocity.get().normalize_or(Vec3::X);
            (shot.position.get(), way)
        }));
        let lasts = (STRIKE_SECONDS / DT).ceil() as u32;
        self.blows.retain(|blow| now - blow.born <= lasts);
    }

    /// Where commanders were hit just now, to let the victims flash.
    pub fn is_struck(&self, place: Vec2) -> bool {
        self.blows.iter().any(|blow| {
            let at = Vec2::new(blow.place.x, blow.place.z);
            blow.is_hit && self.tick - blow.born < 3 && at.distance(place) < 1.2
        })
    }

    pub fn draw(&self, buffers: &mut [Vec<f32>; BUFFERS]) {
        for blow in &self.blows {
            let ticks = self.tick - blow.born;
            // Effects are one tick old when they are seen for the first time.
            let age = (ticks + 1) as f32 * DT;
            let enemy = blow.is_enemy as u8 as f32;
            let seed = seed(blow.place);
            if age < FLASH_SECONDS {
                let size = blow.size * if blow.is_hit { 2.6 } else { 1.7 };
                let flash = [
                    FLASH_SAINT + saint_index(blow.saint) + if blow.is_hit { 0.0 } else { 16.0 },
                    seed,
                    enemy,
                    FLASH_SECONDS,
                ];
                let place = blow.place;
                push(
                    &mut buffers[FLASHES],
                    uniform(size),
                    place,
                    flash,
                    Vec3::ZERO,
                    age,
                );
            }
            if blow.is_hit {
                let code = spell_code(blow.saint, Motion::Strike);
                let color = [code, seed, enemy, STRIKE_SECONDS];
                // The first axis points where the shot went.
                let ahead = Vec3::new(blow.ahead.x, 0.0, blow.ahead.z).normalize_or(Vec3::X);
                let axes = [ahead, Vec3::Y, ahead.cross(Vec3::Y)].map(|axis| axis * blow.size);
                let out = &mut buffers[SPELLS];
                push(out, axes, blow.place, color, Vec3::ZERO, age);
            }
            if ticks < SPARK_TICKS {
                sparks(blow, ticks, seed, &mut buffers[TRACERS]);
            }
        }
    }
}

/// Lines of light that fly on after a hit, or out of the barrel. They are what one sees of an
/// attack in the corner of the eye.
fn sparks(blow: &Blow, ticks: u32, seed: f32, out: &mut Vec<f32>) {
    let count = if blow.is_hit { 9 } else { 5 };
    let t = ticks as f32 / SPARK_TICKS as f32;
    let glow = saint_glow(blow.saint) * (1.0 - t) * 1.5;
    let side = blow.ahead.cross(Vec3::Y).normalize_or(Vec3::Z);
    for k in 0..count {
        let number = seed.to_bits().wrapping_add(k * 7);
        let (a, b, c) = (jitter(number), jitter(number + 1), jitter(number + 2));
        let spread = if blow.is_hit { 0.95 } else { 0.4 };
        let way = blow.ahead + side * a * spread + Vec3::Y * (b * 0.5 + 0.35) * spread;
        let way = way.normalize_or(Vec3::Y);
        let speed = blow.size * (22.0 + 12.0 * c) * if blow.is_hit { 1.0 } else { 0.8 };
        // They slow down quickly.
        let reach = |t: f32| speed * SPARK_TICKS as f32 * DT * (1.0 - (1.0 - t) * (1.0 - t)) * 0.6;
        let (from, to) = (reach(t), reach((t + 1.0 / SPARK_TICKS as f32).min(1.0)));
        let length = (to - from).max(0.25) * 1.6;
        let axes = along(way, length * 0.5, 0.13 * blow.size * (1.0 - 0.6 * t));
        let color = [glow.x, glow.y, glow.z, 0.0];
        let place = blow.place + way * (to + length * 0.3);
        push(out, axes, place, color, -way * (to - from), 0.0);
    }
}

/// The attack of a commander in flight. False for all other shots.
pub fn draw_shot(
    look: Look,
    place: Vec3,
    velocity: Vec3,
    glow: Vec3,
    tick: u32,
    buffers: &mut [Vec<f32>; BUFFERS],
) -> bool {
    let back = -velocity * DT;
    let ahead = velocity.normalize_or(Vec3::X);
    let side = ahead.cross(Vec3::Y).normalize_or(Vec3::Z);
    let up = side.cross(ahead);
    let mut pieces = Vec::new();
    let mut piece = |from: Vec3, to: Vec3, width: f32, color: Vec3| {
        streak(&mut pieces, place + from, place + to, width, color, back);
    };
    let white = Vec3::new(3.0, 2.7, 2.2);
    // Length, width and color of the light behind it.
    let (length, width, light) = match look {
        Look::Ingot | Look::HotIngot => {
            // A slab from the furnace, and what drips from it.
            let hot = if look == Look::HotIngot { 1.5 } else { 1.0 };
            piece(
                ahead * -0.9 * hot,
                ahead * 0.9 * hot,
                0.46 * hot,
                FIRE * 2.0,
            );
            piece(ahead * -0.5 * hot, ahead * 1.0 * hot, 0.26 * hot, white);
            for k in 1..4 {
                let k = k as f32;
                let drift = side * (0.35 * (tick as f32 * 1.3 + k * 2.1).sin());
                let tail = ahead * -(0.9 + 1.1 * k) * hot + drift - up * 0.1 * k;
                let size = (0.42 - 0.09 * k) * hot;
                piece(
                    tail - ahead * size,
                    tail + ahead * size,
                    size * 0.6,
                    FIRE * (1.7 - 0.35 * k),
                );
            }
            (7.5 * hot, 0.8 * hot, FIRE * 0.9)
        }
        Look::Scrap => {
            // Three pieces that tumble around each other.
            for k in 0..3 {
                let turn = tick as f32 * 1.1 + k as f32 * 2.1;
                let at = (side * turn.cos() + up * turn.sin()) * 0.38 - ahead * 0.45 * k as f32;
                let spin = tick as f32 * 0.9 + k as f32 * 1.7;
                let axis = (ahead * spin.cos() + side * spin.sin() + up * 0.4).normalize();
                let color = if k == 0 { STEEL * 1.9 } else { STEEL * 1.2 };
                piece(at - axis * 0.65, at + axis * 0.65, 0.34, color);
            }
            (5.5, 0.75, Vec3::new(1.2, 0.62, 0.22))
        }
        Look::Thorn => {
            let red = saint_glow(Kind::Shrike);
            piece(
                ahead * -1.9,
                ahead * 1.9,
                0.15,
                red * 1.3 + Vec3::splat(0.5),
            );
            piece(ahead * 0.4, ahead * 2.1, 0.1, white);
            for way in [side, -side] {
                piece(ahead * 1.0, ahead * -0.5 + way * 0.6, 0.09, red * 1.4);
            }
            (11.0, 0.42, red * 0.9)
        }
        Look::Verse => {
            // A spear with a crossguard.
            let gold = saint_glow(Kind::Paragon);
            piece(ahead * -1.5, ahead * 1.6, 0.2, gold * 1.4);
            piece(ahead * 0.2, ahead * 1.7, 0.13, white);
            piece(side * -0.75, side * 0.75, 0.13, gold * 1.2);
            piece(up * -0.75, up * 0.75, 0.13, gold * 1.2);
            (8.0, 0.6, gold * 0.75)
        }
        Look::Spark => {
            let blue = saint_glow(Kind::Tempest);
            piece(
                ahead * -0.5,
                ahead * 0.6,
                0.42,
                blue * 1.2 + Vec3::splat(0.9),
            );
            let out = &mut buffers[SHOTS];
            for k in 0..2 {
                let end = place - ahead * 5.5 + side * jitter(tick * 13 + k) * 0.9;
                bolt(
                    out,
                    place,
                    end,
                    0.13,
                    blue + Vec3::splat(0.4),
                    tick * 31 + k * 5,
                );
            }
            (9.0, 0.6, blue * 0.8)
        }
        Look::Bell => {
            // A shell as long as a bot is tall. A ring of light is around it.
            piece(ahead * -1.3, ahead * 1.4, 0.62, STEEL * 0.8);
            piece(ahead * 0.5, ahead * 1.7, 0.36, white);
            piece(ahead * -2.2, ahead * -0.9, 0.5, FIRE * 2.2);
            let pale = saint_glow(Kind::Toll);
            for k in 0..6 {
                let angle = |k: i32| std::f32::consts::TAU * k as f32 / 6.0;
                let at = |angle: f32| (side * angle.cos() + up * angle.sin()) * 0.95;
                piece(at(angle(k)), at(angle(k + 1)), 0.1, pale * 1.5);
            }
            (10.0, 1.15, FIRE * 0.8)
        }
        Look::Sting => {
            let amber = saint_glow(Kind::Brood);
            for k in 0..3 {
                let turn = tick as f32 * 1.4 + k as f32 * std::f32::consts::TAU / 3.0;
                let at = (side * turn.cos() + up * turn.sin()) * 0.5 - ahead * 0.5 * k as f32;
                piece(
                    at - ahead * 0.65,
                    at + ahead * 0.7,
                    0.13,
                    amber * 1.8 + Vec3::splat(0.3),
                );
                let size = (3.6, 0.28);
                tracer(
                    &mut buffers[TRACERS],
                    place + at,
                    velocity,
                    size,
                    amber * 0.7,
                );
            }
            (5.0, 0.5, amber * 0.4)
        }
        _ => return false,
    };
    let lights = &mut buffers[TRACERS];
    tracer(lights, place, velocity, (length, width), light);
    // The team is around it.
    tracer(
        lights,
        place,
        velocity,
        (length * 0.7, width * 1.7),
        glow * 0.22,
    );
    buffers[SHOTS].append(&mut pieces);
    true
}
