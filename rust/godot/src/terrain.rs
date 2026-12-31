//! Flat shaded terrain mesh.

use godot::classes::mesh::ArrayType;
use godot::prelude::*;
use hb_sim::glam::Vec2;
use hb_sim::maps::{Layout, WATER_LEVEL, noise};
use hb_sim::{Ground, HEIGHT_STEP, MARGIN};

/// Arrays for `ArrayMesh.add_surface_from_arrays`.
pub fn mesh_arrays(layout: &Layout, ground: &Ground) -> VarArray {
    let (columns, rows) = ground.size();
    let count = (columns - 1) * (rows - 1) * 6;
    let mut vertices = Vec::with_capacity(count);
    let mut normals = Vec::with_capacity(count);
    let mut colors = Vec::with_capacity(count);
    let point = |x: usize, y: usize| {
        let p = Vec2::new(x as f32, y as f32) * HEIGHT_STEP as f32 - MARGIN as f32;
        Vector3::new(p.x, ground.heights()[y * columns + x], p.y)
    };
    for y in 0..rows - 1 {
        for x in 0..columns - 1 {
            let (a, b) = (point(x, y), point(x + 1, y));
            let (c, d) = (point(x, y + 1), point(x + 1, y + 1));
            for triangle in [[a, b, c], [b, d, c]] {
                // Godot's front faces wind clockwise.
                let normal = (triangle[2] - triangle[0])
                    .cross(triangle[1] - triangle[0])
                    .normalized();
                let middle = (triangle[0] + triangle[1] + triangle[2]) / 3.0;
                let color = color_at(layout, middle, normal);
                for vertex in triangle {
                    vertices.push(vertex);
                    normals.push(normal);
                    colors.push(color);
                }
            }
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
        ArrayType::NORMAL,
        PackedVector3Array::from(normals).to_variant(),
    );
    set(
        ArrayType::COLOR,
        PackedColorArray::from(colors).to_variant(),
    );
    arrays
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
            let color = color_at(layout, Vector3::new(p.x, height(Vec2::ZERO), p.y), normal);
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

fn color_at(layout: &Layout, at: Vector3, normal: Vector3) -> Color {
    let p = Vec2::new(at.x, at.z);
    let land = layout.landscape(p);
    let grain = noise(p);

    let soot = Color::from_rgb(0.215, 0.198, 0.200);
    let ash = Color::from_rgb(0.280, 0.255, 0.248);
    let patches = (p.x * 0.045).sin() * (p.y * 0.06).cos() + (p.x * 0.021 - p.y * 0.033).sin();
    let mut color = soot.lerp(ash, smooth(-0.9, 1.1, patches));

    // Roads of trodden bone dust, with frayed edges.
    let dust = Color::from_rgb(0.40, 0.350, 0.305);
    color = color.lerp(dust, 1.0 - smooth(2.6, 4.6, land.road + grain * 1.6));

    // Paved ground around the main building.
    let from_core = -land.core;
    if from_core < 9.0 {
        let ring = (from_core / 3.0).floor() as i32 % 2 == 0;
        let stone = if ring { 0.30 } else { 0.37 };
        let paving = Color::from_rgb(stone, stone * 0.96, stone * 0.98);
        color = color.lerp(paving, 1.0 - smooth(7.0, 9.0, from_core));
    }

    // The sanctuary; the shader lays its pavement.
    let from_sanctuary = land.sanctuary.length();
    let terrace = 1.0 - smooth(24.0, 28.0, from_sanctuary + grain * 1.5);
    color = color.lerp(Color::from_rgb(0.26, 0.245, 0.25), terrace);

    let cinder = Color::from_rgb(0.225, 0.18, 0.175);
    let beach = smooth(1.5, 5.0, land.shore + grain * 1.5).max(smooth(-1.6, 0.4, land.water));
    color = color.lerp(cinder, beach);
    if at.y < WATER_LEVEL {
        let depth = smooth(0.0, 3.0, WATER_LEVEL - at.y);
        color = color.lerp(Color::from_rgb(0.08, 0.06, 0.06), depth);
    }

    if land.forest > 0.0 {
        color = color.lerp(
            Color::from_rgb(0.19, 0.165, 0.17),
            smooth(0.0, 2.0, land.forest),
        );
    }
    let is_edge = from_sanctuary < 40.0 && land.shore > 0.0 && normal.y < 0.85;
    if is_edge || land.cliff > 0.0 && (normal.y < 0.80 || at.y < 3.0) {
        // Layers of rock that run around the whole cliff.
        let layers = [
            Color::from_rgb(0.30, 0.265, 0.285),
            Color::from_rgb(0.39, 0.35, 0.36),
            Color::from_rgb(0.34, 0.30, 0.315),
            Color::from_rgb(0.44, 0.395, 0.395),
        ];
        let layer = (at.y / 1.5 + (p.x * 0.05).sin() * 0.5).floor().max(0.0) as usize;
        color = layers[layer % layers.len()];
    } else if land.cliff > 0.0 {
        color = color.lerp(Color::from_rgb(0.20, 0.18, 0.19), 0.6);
    }
    // Alpha is how far the ground may crack open: not on roads, near a Core or by the tar.
    let open = smooth(5.0, 11.0, land.road)
        * smooth(9.0, 16.0, from_core)
        * smooth(26.0, 34.0, from_sanctuary)
        * (1.0 - beach)
        * smooth(0.5, -3.0, land.cliff.max(land.forest));
    let mut color = color * (0.93 + grain * 0.14);
    color.a = open as f32;
    color
}
