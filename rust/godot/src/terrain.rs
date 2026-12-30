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

fn smooth(from: f32, to: f32, x: f32) -> f64 {
    let t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    (t * t * (3.0 - 2.0 * t)) as f64
}

fn color_at(layout: &Layout, at: Vector3, normal: Vector3) -> Color {
    let p = Vec2::new(at.x, at.z);
    let land = layout.landscape(p);
    let grain = noise(p);

    let lush = Color::from_rgb(0.33, 0.50, 0.24);
    let meadow = Color::from_rgb(0.52, 0.58, 0.28);
    let patches = (p.x * 0.045).sin() * (p.y * 0.06).cos() + (p.x * 0.021 - p.y * 0.033).sin();
    let mut color = lush.lerp(meadow, smooth(-0.9, 1.1, patches));

    // Trodden earth, with frayed edges.
    let dirt = Color::from_rgb(0.60, 0.49, 0.34);
    color = color.lerp(dirt, 1.0 - smooth(2.6, 4.6, land.road + grain * 1.6));

    // Paved ground around the main building.
    let from_core = -land.core;
    if from_core < 9.0 {
        let ring = (from_core / 3.0).floor() as i32 % 2 == 0;
        let stone = if ring { 0.47 } else { 0.55 };
        let paving = Color::from_rgb(stone, stone * 0.99, stone * 0.97);
        color = color.lerp(paving, 1.0 - smooth(7.0, 9.0, from_core));
    }

    let sand = Color::from_rgb(0.80, 0.72, 0.50);
    let beach = smooth(1.5, 5.0, land.shore + grain * 1.5).max(smooth(-1.6, 0.4, land.water));
    color = color.lerp(sand, beach);
    if at.y < WATER_LEVEL {
        let depth = smooth(0.0, 3.0, WATER_LEVEL - at.y);
        color = color.lerp(Color::from_rgb(0.16, 0.34, 0.38), depth);
    }

    if land.forest > 0.0 {
        color = color.lerp(
            Color::from_rgb(0.24, 0.35, 0.18),
            smooth(0.0, 2.0, land.forest),
        );
    }
    if land.cliff > 0.0 && (normal.y < 0.80 || at.y < 3.0) {
        // Layers of rock that run around the whole cliff.
        let layers = [
            Color::from_rgb(0.50, 0.41, 0.36),
            Color::from_rgb(0.63, 0.52, 0.42),
            Color::from_rgb(0.56, 0.45, 0.38),
            Color::from_rgb(0.70, 0.60, 0.49),
        ];
        let layer = (at.y / 1.5 + (p.x * 0.05).sin() * 0.5).floor().max(0.0) as usize;
        color = layers[layer % layers.len()];
    } else if land.cliff > 0.0 {
        color = color.lerp(Color::from_rgb(0.42, 0.55, 0.28), 0.6);
    }
    color * (0.96 + grain * 0.08)
}
