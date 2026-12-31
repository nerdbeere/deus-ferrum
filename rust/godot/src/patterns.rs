//! Patterns that repeat without a seam, computed once at the start. Shaders read them
//! instead of computing the same thing again for every pixel of every frame.

use hb_sim::glam::Vec2;
use hb_sim::maps::noise;

/// Pixels along each side of `plates`.
pub const PLATES_SIZE: usize = 1024;
/// Plates along each side, before the pattern repeats.
const PLATES: i32 = 12;
/// Meters that `PLATES` cover.
pub const PLATES_METERS: f32 = 100.0;
/// Distance to the border of a plate that is stored as 255, in meters.
pub const PLATE_REACH: f32 = 2.5;

pub const CLOUDS_SIZE: usize = 256;

fn wrapped(cell: (i32, i32), count: i32, salt: f32) -> f32 {
    let (x, y) = (cell.0.rem_euclid(count), cell.1.rem_euclid(count));
    noise(Vec2::new(x as f32 + salt, y as f32 - salt * 0.7))
}

/// The crust, broken into plates: distance to the closest border, a number for each plate,
/// and where in its plate a point lies.
pub fn plates() -> Vec<u8> {
    let scale = PLATES as f32 / PLATES_SIZE as f32;
    let meters = PLATES_METERS / PLATES as f32;
    let middle = |cell: (i32, i32)| {
        let shift = Vec2::new(wrapped(cell, PLATES, 1.0), wrapped(cell, PLATES, 5.0));
        Vec2::new(cell.0 as f32, cell.1 as f32) + 0.1 + shift * 0.8
    };
    let mut out = Vec::with_capacity(PLATES_SIZE * PLATES_SIZE * 4);
    for y in 0..PLATES_SIZE {
        for x in 0..PLATES_SIZE {
            let p = (Vec2::new(x as f32, y as f32) + 0.5) * scale;
            let home = (p.x as i32, p.y as i32);
            // The own plate is at most one cell away, and its neighbors one more.
            let around = |reach: i32| {
                (-reach..=reach)
                    .flat_map(move |dy| (-reach..=reach).map(move |dx| (home.0 + dx, home.1 + dy)))
            };
            let own = around(1)
                .min_by(|&a, &b| {
                    let far = |cell| middle(cell).distance_squared(p);
                    far(a).total_cmp(&far(b))
                })
                .expect("there are cells");
            let to = middle(own) - p;
            let border = around(2)
                .filter(|&cell| cell != own)
                .map(|cell| {
                    let other = middle(cell) - p;
                    ((to + other) * 0.5).dot((other - to).normalize())
                })
                .fold(f32::INFINITY, f32::min);
            let byte = |value: f32| (value.clamp(0.0, 1.0) * 255.0) as u8;
            out.extend([
                byte(border * meters / PLATE_REACH),
                byte(wrapped(own, PLATES, 9.0)),
                byte(to.x * 0.5 + 0.5),
                byte(to.y * 0.5 + 0.5),
            ]);
        }
    }
    out
}

/// Soft noise in three sizes and a fourth, independent one.
pub fn clouds() -> Vec<u8> {
    let layer = |p: Vec2, cells: i32, salt: f32| {
        let q = p * cells as f32;
        let cell = (q.x.floor() as i32, q.y.floor() as i32);
        let f = q - q.floor();
        let f = f * f * (Vec2::splat(3.0) - 2.0 * f);
        let at = |dx, dy| wrapped((cell.0 + dx, cell.1 + dy), cells, salt);
        let upper = at(0, 0) + (at(1, 0) - at(0, 0)) * f.x;
        let lower = at(0, 1) + (at(1, 1) - at(0, 1)) * f.x;
        upper + (lower - upper) * f.y
    };
    let sum = |p: Vec2, cells: i32, salt: f32| {
        layer(p, cells, salt) * 0.56
            + layer(p, cells * 2, salt + 3.0) * 0.28
            + layer(p, cells * 4, salt + 7.0) * 0.16
    };
    let mut out = Vec::with_capacity(CLOUDS_SIZE * CLOUDS_SIZE * 4);
    for y in 0..CLOUDS_SIZE {
        for x in 0..CLOUDS_SIZE {
            let p = (Vec2::new(x as f32, y as f32) + 0.5) / CLOUDS_SIZE as f32;
            for (cells, salt) in [(4, 11.0), (4, 23.0), (8, 31.0), (8, 47.0)] {
                out.push((sum(p, cells, salt) * 255.0) as u8);
            }
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A seam would show up as a straight line across the whole map.
    #[test]
    fn patterns_repeat_without_a_seam() {
        for (bytes, size) in [(plates(), PLATES_SIZE), (clouds(), CLOUDS_SIZE)] {
            assert_eq!(bytes.len(), size * size * 4);
            let at = |x: usize, y: usize| bytes[(y * size + x) * 4] as i32;
            let step = |a: i32, b: i32| (a - b).abs();
            for i in 0..size {
                assert!(step(at(0, i), at(size - 1, i)) < 16, "row {i}");
                assert!(step(at(i, 0), at(i, size - 1)) < 16, "column {i}");
            }
        }
    }
}
