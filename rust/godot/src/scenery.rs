//! Where scrap, stones and dead foundries stand. Purely decorative: scrap only lies where units
//! cannot walk anyway, everything on open ground is small enough to step over.

use hb_sim::glam::Vec2;
use hb_sim::maps::{Layout, SANCTUARY_RADIUS, WATER_LEVEL, noise};
use hb_sim::{Ground, MARGIN};

use crate::terrain::melt;

pub const PIPE: usize = 0;
pub const GIRDER: usize = 1;
pub const CABLE: usize = 2;
pub const CHIPS: usize = 3;
pub const CRYSTAL: usize = 4;
pub const WORKS: usize = 5;
pub const KINDS: usize = 6;

const STEP: f32 = 2.1;

/// MultiMesh buffers (transform and color) per kind.
pub fn place(layout: &Layout, ground: &Ground) -> [Vec<f32>; KINDS] {
    let mut out: [Vec<f32>; KINDS] = Default::default();
    let reach = MARGIN as f32 * 0.5;
    let columns = ((layout.size.x + 2.0 * reach) / STEP) as usize;
    let rows = ((layout.size.y + 2.0 * reach) / STEP) as usize;
    // Nothing hides a healing fire.
    let fires: Vec<Vec2> = (0..2).flat_map(|team| layout.healing_fires(team)).collect();
    for y in 0..rows {
        for x in 0..columns {
            let cell = Vec2::new(x as f32, y as f32) * STEP - reach;
            // Different numbers for different questions about the same place.
            let dice = |k: f32| noise(cell + Vec2::new(k * 17.3, k * 5.9));
            let p = cell + Vec2::new(dice(1.0), dice(2.0)) * STEP * 0.9;
            let height = ground.height(p);
            let land = layout.landscape(p);
            if height < WATER_LEVEL + 0.35
                || melt(&land, p) > -0.8
                || fires.iter().any(|at| p.distance(*at) < 6.0)
            {
                continue;
            }
            let chance = dice(3.0);
            let slope = |d: Vec2| (ground.height(p + d) - height).abs();
            let is_flat = slope(Vec2::X).max(slope(Vec2::Y)) < 0.7;
            let near_choke = layout.chokes().any(|choke| p.distance(choke) < 30.0);

            // The camera looks north, so a tower hides whoever walks behind it.
            let hides_nobody = (1..=4).all(|i| {
                let behind = layout.landscape(p - Vec2::new(0.0, i as f32 * 2.5));
                behind.cliff.max(behind.forest).max(behind.shore) > 0.0
            });

            let is_paved = land.sanctuary.length() < SANCTUARY_RADIUS + 2.0;
            let kind = if land.core > -9.0 || is_paved {
                continue;
            } else if land.forest > 0.4 {
                if chance < 0.05 && hides_nobody {
                    WORKS
                } else if chance < 0.62 {
                    PIPE
                } else if chance < 0.8 {
                    GIRDER
                } else {
                    CABLE
                }
            } else if land.cliff > 0.0 {
                match chance {
                    c if near_choke && height < 3.0 && c < 0.3 => CRYSTAL,
                    c if height > 5.0 && is_flat && hides_nobody && c < 0.032 => WORKS,
                    _ => continue,
                }
            } else if land.shore > 0.5 {
                match chance {
                    c if land.shore < 6.0 && hides_nobody && c < 0.02 => WORKS,
                    c if land.shore < 6.0 && c < 0.16 => GIRDER,
                    c if land.shore < 6.0 && c < 0.24 => PIPE,
                    c if c < 0.29 => CHIPS,
                    _ => continue,
                }
            } else if land.road < 4.0 {
                continue;
            } else {
                // Only where something broke: at the foot of rocks and at the shore.
                let is_edge = land.cliff > -3.2 || melt(&land, p) > -3.0;
                if !is_edge || chance > 0.13 {
                    continue;
                }
                CHIPS
            };
            let size = match kind {
                WORKS => 1.25 + dice(4.0) * 0.3,
                _ => 0.75 + dice(4.0) * 0.6,
            };
            // The glowing side of a foundry faces the camera, more or less.
            let turn = match kind {
                WORKS => (dice(5.0) - 0.5) * 1.2,
                _ => dice(5.0) * std::f32::consts::TAU,
            };
            let (sin, cos) = turn.sin_cos();
            let tint = 0.82 + dice(6.0) * 0.36;
            let warm = dice(7.0) * 0.14;
            out[kind].extend_from_slice(&[
                cos * size,
                0.0,
                sin * size,
                p.x,
                0.0,
                size * (0.9 + dice(8.0) * 0.35),
                0.0,
                height - 0.05,
                -sin * size,
                0.0,
                cos * size,
                p.y,
                tint + warm,
                tint,
                tint - warm,
                1.0,
            ]);
        }
    }
    out
}
