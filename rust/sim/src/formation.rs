//! Where each unit of a group ends up around the point the player clicked.
//!
//! A group lines up in rows facing its direction of travel, one block of rows per
//! kind: sturdy units in front, long range units behind.

use crate::kinds::Kind;
use crate::map::{Map, size_class};
use glam::Vec2;
use std::collections::HashMap;

const GAP: f32 = 0.2;
/// Extra space between the blocks of different kinds.
const BLOCK_GAP: f32 = 0.6;
/// Formations are this much wider than deep.
const ASPECT: f32 = 2.0;
const MAX_WIDTH: f32 = 70.0;
const BUCKET: f32 = 4.0;

pub struct Member {
    pub kind: Kind,
    pub start: Vec2,
    /// The closest this unit can get to the clicked point.
    pub center: Vec2,
}

/// Front to back.
fn rank(kind: Kind) -> u8 {
    match kind {
        Kind::Colossus | Kind::Breaker => 0,
        Kind::Tank => 1,
        Kind::Kiln | Kind::Barrow | Kind::Paragon | Kind::Tempest | Kind::Brood => 2,
        Kind::Shrike | Kind::Bot | Kind::Drone => 3,
        Kind::AntiArmor => 4,
        Kind::Artillery | Kind::Toll => 5,
        _ => 6,
    }
}

/// One place per member, in the same order. `fits(member, place)` tells whether the
/// ground there is free and reachable.
pub fn plan(
    center: Vec2,
    facing: Vec2,
    members: &[Member],
    fits: impl Fn(usize, Vec2) -> bool,
) -> Vec<Vec2> {
    let right = Vec2::new(-facing.y, facing.x);
    let mut blocks: Vec<(Kind, Vec<usize>)> = Vec::new();
    for (i, member) in members.iter().enumerate() {
        match blocks.iter_mut().find(|(kind, _)| *kind == member.kind) {
            Some((_, block)) => block.push(i),
            None => blocks.push((member.kind, vec![i])),
        }
    }
    blocks.sort_by_key(|&(kind, _)| rank(kind));

    let spacing = |kind: Kind| kind.stats().radius * 2.0 + GAP;
    let area: f32 = members.iter().map(|m| spacing(m.kind).powi(2)).sum();
    let width = (area * ASPECT).sqrt().min(MAX_WIDTH);
    let per_row =
        |kind: Kind, count: usize| ((width / spacing(kind)).round() as usize).clamp(1, count);
    let depth: f32 = blocks
        .iter()
        .map(|(kind, block)| {
            block.len().div_ceil(per_row(*kind, block.len())) as f32 * spacing(*kind)
        })
        .sum::<f32>()
        + BLOCK_GAP * (blocks.len() - 1) as f32;

    // The regular rows, without the places that are blocked.
    let mut taken = Taken::default();
    let mut places: Vec<Vec<Vec2>> = Vec::new();
    let mut forward = depth * 0.5;
    for (kind, block) in &blocks {
        let step = spacing(*kind);
        let row_length = per_row(*kind, block.len());
        let mut found = Vec::with_capacity(block.len());
        for row in block.chunks(row_length) {
            forward -= step * 0.5;
            for i in 0..row.len() {
                let side = (i as f32 - (row.len() - 1) as f32 * 0.5) * step;
                let place = center + facing * forward + right * side;
                if fits(block[0], place) {
                    taken.add(place, kind.stats().radius);
                    found.push(place);
                }
            }
            forward -= step * 0.5;
        }
        forward -= BLOCK_GAP;
        places.push(found);
    }

    // Units without a place take the closest free ones. Large units choose first.
    let mut order: Vec<usize> = (0..blocks.len()).collect();
    order.sort_by(|&a, &b| {
        let radius = |i: usize| blocks[i].0.stats().radius;
        radius(b).total_cmp(&radius(a))
    });
    let mut result = vec![center; members.len()];
    for b in order {
        let (kind, block) = &blocks[b];
        let radius = kind.stats().radius;
        let found = &mut places[b];
        let around = members[block[0]].center;
        let max_ring = 20 + ((members.len() as f32).sqrt() * 3.0) as i32;
        for ring in 0..max_ring {
            if found.len() == block.len() {
                break;
            }
            for place in hex_ring(around, spacing(*kind), ring) {
                if found.len() < block.len()
                    && !taken.overlaps(place, radius)
                    && fits(block[0], place)
                {
                    taken.add(place, radius);
                    found.push(place);
                }
            }
        }
        // No room at all: head for the center and stop wherever the crowd ends.
        found.resize(block.len(), around);

        // Units in front take the front places and units on the left the left ones,
        // so that paths do not cross.
        let row_length = per_row(*kind, block.len());
        let starts: Vec<Vec2> = block.iter().map(|&i| members[i].start).collect();
        let units = in_rows(&starts, facing, right, row_length);
        let sorted = in_rows(found, facing, right, row_length);
        for (unit, place) in units.into_iter().zip(sorted) {
            result[block[unit]] = found[place];
        }
    }
    result
}

/// Where a unit goes when the player draws a line.
#[derive(Clone, Copy)]
pub struct Spot {
    pub place: Vec2,
    pub facing: Vec2,
}

/// Arrange units along a drawn line. They spread over its whole length, each with room
/// for its size; if the line is too short, further rows follow behind. Rows bend with the
/// line, and nobody is sent into an obstacle. `units` are kind and current position.
pub fn along_line(map: &Map, points: &[Vec2], units: &[(Kind, Vec2)]) -> Vec<Spot> {
    let length: f32 = points.windows(2).map(|w| w[0].distance(w[1])).sum();
    let at = |way: f32| {
        let mut rest = way.max(0.0);
        for w in points.windows(2) {
            let step = w[0].distance(w[1]);
            if rest <= step && step > 0.0 {
                return w[0].lerp(w[1], rest / step);
            }
            rest -= step;
        }
        points[points.len() - 1]
    };
    let chord = (points[points.len() - 1] - points[0]).normalize_or(Vec2::X);
    let average = units.iter().map(|u| u.1).sum::<Vec2>() / units.len().max(1) as f32;
    // Face away from where the units come from.
    let side = if chord.perp().dot(at(length * 0.5) - average) < 0.0 {
        -1.0
    } else {
        1.0
    };
    // Averaged over a few meters, because hands are not steady.
    let facing_at = |way: f32| {
        let (a, b) = (at((way - 3.0).max(0.0)), at((way + 3.0).min(length)));
        (b - a).normalize_or(chord).perp() * side
    };

    let width = |i: usize| units[i].0.stats().radius * 2.0 + GAP;
    let mut order: Vec<usize> = (0..units.len()).collect();
    order.sort_by_key(|&i| rank(units[i].0));
    let mut spots = vec![
        Spot {
            place: at(length * 0.5),
            facing: facing_at(length * 0.5),
        };
        units.len()
    ];
    let mut depth = 0.0;
    let mut stretch = f32::INFINITY;
    let mut rest = order.as_slice();
    while !rest.is_empty() {
        let mut total = 0.0;
        let mut count = 0;
        while count < rest.len() && (count == 0 || total + width(rest[count]) <= length) {
            total += width(rest[count]);
            count += 1;
        }
        let (row, after) = rest.split_at(count);
        let mut row = row.to_vec();
        // Whoever is further left goes further left, so that nobody crosses.
        row.sort_by(|&a, &b| units[a].1.dot(chord).total_cmp(&units[b].1.dot(chord)));
        // The outermost units stand right at the ends of the line.
        let inner = total - (width(row[0]) + width(row[count - 1])) * 0.5;
        let gaps = (count - 1).max(1) as f32;
        // Later rows are spaced like the first one and centered behind it.
        stretch = stretch.min(((length - inner) / gaps).max(0.0));
        let mut way = (length - inner - stretch * (count - 1) as f32) * 0.5;
        for (k, &i) in row.iter().enumerate() {
            if k > 0 {
                way += (width(row[k - 1]) + width(i)) * 0.5 + stretch;
            }
            let facing = facing_at(way);
            spots[i] = Spot {
                place: at(way) - facing * depth,
                facing,
            };
        }
        depth += row.iter().map(|&i| width(i)).fold(0.0, f32::max);
        rest = after;
    }
    move_to_free_ground(map, units, &mut spots);
    spots
}

/// Spots inside obstacles, or where the unit cannot get to, move to the closest free one.
fn move_to_free_ground(map: &Map, units: &[(Kind, Vec2)], spots: &mut [Spot]) {
    let area = |i: usize| {
        let class = size_class(units[i].0.stats().radius);
        let cell = map.nearest_passable(class, units[i].1, None)?;
        Some((class, map.component(class, cell)))
    };
    let areas: Vec<_> = (0..units.len()).map(area).collect();
    let is_free = |i: usize, p: Vec2| {
        areas[i].is_some_and(|(class, component)| {
            p.cmpge(Vec2::ZERO).all()
                && p.cmplt(map.size()).all()
                && map.clearance_at(p).0 >= units[i].0.stats().radius
                && map.component(class, map.cell_at(p)) == component
        })
    };
    let mut taken = Taken::default();
    let mut homeless = Vec::new();
    for (i, spot) in spots.iter().enumerate() {
        if is_free(i, spot.place) {
            taken.add(spot.place, units[i].0.stats().radius);
        } else {
            homeless.push(i);
        }
    }
    for i in homeless {
        let radius = units[i].0.stats().radius;
        let wanted = spots[i].place;
        let free = (1..40)
            .flat_map(|ring| hex_ring(wanted, radius * 2.0 + GAP, ring))
            .find(|&p| is_free(i, p) && !taken.overlaps(p, radius));
        if let Some(place) = free {
            taken.add(place, radius);
            spots[i].place = place;
        }
    }
}

fn in_rows(points: &[Vec2], facing: Vec2, right: Vec2, row_length: usize) -> Vec<usize> {
    let mut order: Vec<usize> = (0..points.len()).collect();
    order.sort_by(|&a, &b| points[b].dot(facing).total_cmp(&points[a].dot(facing)));
    for row in order.chunks_mut(row_length) {
        row.sort_by(|&a, &b| points[a].dot(right).total_cmp(&points[b].dot(right)));
    }
    order
}

fn hex_ring(center: Vec2, spacing: f32, ring: i32) -> impl Iterator<Item = Vec2> {
    let corner = move |k: i32| {
        Vec2::from_angle(k as f32 * std::f32::consts::FRAC_PI_3) * spacing * ring as f32
    };
    let count = if ring == 0 { 1 } else { ring * 6 };
    (0..count).map(move |k| {
        if ring == 0 {
            return center;
        }
        let (side, step) = (k / ring, k % ring);
        center + corner(side).lerp(corner(side + 1), step as f32 / ring as f32)
    })
}

#[derive(Default)]
struct Taken {
    buckets: HashMap<(i32, i32), Vec<(Vec2, f32)>>,
    largest: f32,
}

impl Taken {
    fn key(p: Vec2) -> (i32, i32) {
        ((p.x / BUCKET).floor() as i32, (p.y / BUCKET).floor() as i32)
    }

    fn add(&mut self, p: Vec2, radius: f32) {
        self.buckets
            .entry(Self::key(p))
            .or_default()
            .push((p, radius));
        self.largest = self.largest.max(radius);
    }

    fn overlaps(&self, p: Vec2, radius: f32) -> bool {
        let reach = Vec2::splat(radius + self.largest);
        let (low, high) = (Self::key(p - reach), Self::key(p + reach));
        (low.1..=high.1)
            .flat_map(|y| (low.0..=high.0).map(move |x| (x, y)))
            .filter_map(|key| self.buckets.get(&key))
            .flatten()
            .any(|&(q, r)| p.distance_squared(q) < (radius + r).powi(2))
    }
}
