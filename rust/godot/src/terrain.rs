//! The ground: its mesh, what the shader needs to know about it, and its picture.

use godot::classes::mesh::ArrayType;
use godot::prelude::*;
use hb_sim::glam::Vec2;
use hb_sim::maps::{Landscape, Layout, SANCTUARY_RADIUS, WATER_LEVEL};
use hb_sim::{Ground, HEIGHT_STEP, MARGIN};

/// How far a point is inside the melt, in meters. It begins where units have to stop, or a
/// little behind that: the coast is uneven, except around the sanctuaries.
pub fn melt(land: &Landscape, p: Vec2) -> f32 {
    let bays = 2.2
        + 1.3 * (p.x * 0.093 + p.y * 0.071).sin()
        + 0.8 * (p.x * 0.231 - p.y * 0.187 + 1.7).sin()
        + 0.35 * (p.x * 0.61 + p.y * 0.53).sin();
    let is_coast = smooth(
        SANCTUARY_RADIUS,
        SANCTUARY_RADIUS + 14.0,
        land.sanctuary.length(),
    );
    (land.water - 0.4).max(land.shore - 1.6 - bays * is_coast as f32)
}

/// Arrays for `ArrayMesh.add_surface_from_arrays`. The shader does the rest: colors and
/// edges are finer than this grid.
pub fn mesh_arrays(layout: &Layout, ground: &Ground) -> VarArray {
    let (columns, rows) = ground.size();
    let mut vertices = Vec::with_capacity(columns * rows);
    for y in 0..rows {
        for x in 0..columns {
            let p = Vec2::new(x as f32, y as f32) * HEIGHT_STEP as f32 - MARGIN as f32;
            let land = layout.landscape(p);
            let mut height = ground.heights()[y * columns + x];
            if land.cliff > 0.0 {
                // The rocks are models of their own.
                height = height.min(0.5);
            }
            // Steep shores must not dive below the melt beyond the map.
            height = if melt(&land, p) > 0.0 {
                WATER_LEVEL
            } else {
                height.max(WATER_LEVEL + 0.3)
            };
            vertices.push(Vector3::new(p.x, height, p.y));
        }
    }
    let mut indices = Vec::with_capacity((columns - 1) * (rows - 1) * 6);
    for y in 0..rows - 1 {
        for x in 0..columns - 1 {
            let a = (y * columns + x) as i32;
            let (b, c) = (a + 1, a + columns as i32);
            // Godot's front faces wind clockwise.
            indices.extend([a, b, c, b, c + 1, c]);
        }
    }
    let mut arrays = VarArray::new();
    arrays.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
    let mut set = |slot: ArrayType, value: Variant| arrays.set(slot.ord() as usize, &value);
    set(
        ArrayType::VERTEX,
        PackedVector3Array::from(vertices).to_variant(),
    );
    set(
        ArrayType::INDEX,
        PackedInt32Array::from(indices).to_variant(),
    );
    arrays
}

/// What the land is made of, four floats for each corner of the height grid: distance to
/// the road, depth inside of rocks and of the melt, and how much light the melt gives.
pub fn land_data(layout: &Layout, ground: &Ground) -> Vec<u8> {
    let (columns, rows) = ground.size();
    let mut out = Vec::with_capacity(columns * rows * 16);
    for y in 0..rows {
        for x in 0..columns {
            let p = Vec2::new(x as f32, y as f32) * HEIGHT_STEP as f32 - MARGIN as f32;
            let land = layout.landscape(p);
            let melt = melt(&land, p);
            let away = (-melt).max(0.0);
            let light = (1.0 - away / 24.0).max(0.0) / (1.0 + (away / 5.0).powi(2));
            for value in [land.road, land.cliff, melt, light] {
                out.extend(value.to_le_bytes());
            }
        }
    }
    out
}

/// Meters per pixel of `picture`.
pub const PICTURE_STEP: usize = 2;

/// The map from above, without its margin: rows of RGB pixels.
pub fn picture(layout: &Layout, ground: &Ground) -> Vec<u8> {
    let step = PICTURE_STEP as f32;
    let (columns, rows) = picture_size(layout.size);
    let mut out = Vec::with_capacity(columns * rows * 3);
    for y in 0..rows {
        for x in 0..columns {
            let p = (Vec2::new(x as f32, y as f32) + 0.5) * step;
            let height = |d: Vec2| ground.height(p + d);
            let slope = Vector3::new(
                height(-Vec2::X) - height(Vec2::X),
                2.0,
                height(-Vec2::Y) - height(Vec2::Y),
            );
            let normal = slope.normalized();
            let color = color_at(layout, p);
            // Light from the upper left. Small pictures need more contrast than the world.
            let light = 1.5 + normal.dot(Vector3::new(-0.9, 0.0, -0.9));
            let shade = |c: f32| (c.powf(0.95) * light.max(0.4) * 255.0).clamp(0.0, 255.0) as u8;
            out.extend([shade(color.r), shade(color.g), shade(color.b)]);
        }
    }
    out
}

pub fn picture_size(map: Vec2) -> (usize, usize) {
    (map.x as usize / PICTURE_STEP, map.y as usize / PICTURE_STEP)
}

fn smooth(from: f32, to: f32, x: f32) -> f64 {
    let t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    (t * t * (3.0 - 2.0 * t)) as f64
}

/// Colors of the picture. The ground itself gets its colors from `terrain.gdshader`.
fn color_at(layout: &Layout, p: Vec2) -> Color {
    let land = layout.landscape(p);
    let crust = Color::from_rgb(0.215, 0.198, 0.206);
    let light = Color::from_rgb(0.275, 0.252, 0.254);
    let patches = (p.x * 0.045).sin() * (p.y * 0.06).cos() + (p.x * 0.021 - p.y * 0.033).sin();
    let mut color = crust.lerp(light, smooth(-0.9, 1.1, patches));
    let dust = Color::from_rgb(0.42, 0.37, 0.33);
    color = color.lerp(dust, 1.0 - smooth(3.0, 5.0, land.road));
    let paved = (-land.core - 8.0).min(land.sanctuary.length() - SANCTUARY_RADIUS);
    color = color.lerp(
        Color::from_rgb(0.31, 0.29, 0.30),
        1.0 - smooth(-1.0, 1.0, paved),
    );
    color = color.lerp(
        Color::from_rgb(0.16, 0.14, 0.15),
        smooth(0.0, 2.0, land.forest),
    );
    if land.cliff > 0.0 {
        color = Color::from_rgb(0.36, 0.33, 0.37);
    }
    // Brightest at its edge, like the melt itself.
    let melt = melt(&land, p);
    let hot = Color::from_rgb(0.62, 0.20, 0.06)
        .lerp(Color::from_rgb(0.27, 0.07, 0.035), smooth(0.0, 7.0, melt));
    color.lerp(hot, smooth(-0.6, 0.6, melt))
}
