//! Flow fields: one shortest-path solution shared by every unit with the same goal.
//!
//! Distances come from the fast marching method, which (unlike plain Dijkstra on a
//! grid) gives true any-angle distances, so units do not walk in 45 degree zigzags.

use crate::map::{MAX_COST, Map};
use glam::Vec2;

/// Cells are processed in distance bands of this width instead of in exact order.
/// The error is far below what a unit's path shows, and no sorting is needed.
const BAND: f32 = 0.1;
const BANDS: usize = 64;
/// If less than this part of the directions around a unit is left when they are added, they
/// contradict each other.
const AGREEMENT: f32 = 0.35;
const _: () = assert!(BAND * (BANDS - 1) as f32 > MAX_COST + MAX_JAM_COST);

/// Extra cost per meter through a completely jammed area.
const MAX_JAM_COST: f32 = 4.0;
const JAM_CELL: usize = 4;

/// Where units are stuck in traffic. Paths avoid these places, so a large army spreads
/// over several routes once the shortest one is full.
pub struct Traffic {
    columns: usize,
    count: Vec<f32>,
    level: Vec<f32>,
    /// Extra path cost on the map's bordered grid.
    cost: Vec<f32>,
}

impl Traffic {
    pub fn new(map: &Map) -> Self {
        let columns = map.width.div_ceil(JAM_CELL);
        let cells = columns * map.height.div_ceil(JAM_CELL);
        Self {
            columns,
            count: vec![0.0; cells],
            level: vec![0.0; cells],
            cost: vec![0.0; map.stride() * (map.height + 2)],
        }
    }

    /// Count a unit that wants to move but cannot.
    pub fn add_stuck(&mut self, p: Vec2, radius: f32) {
        let cell = p.y as usize / JAM_CELL * self.columns + p.x as usize / JAM_CELL;
        self.count[cell] += radius * radius * 4.0;
    }

    /// Work the counts since the last call into the costs.
    pub fn update(&mut self, map: &Map, ticks: f32) {
        let full = (JAM_CELL * JAM_CELL) as f32 * 0.6 * ticks;
        for (level, count) in self.level.iter_mut().zip(&mut self.count) {
            *level += ((*count / full).min(1.0) - *level) * 0.3;
            *count = 0.0;
        }
        for y in 0..map.height {
            let row = (y + 1) * map.stride() + 1;
            for x in 0..map.width {
                let level = self.level[y / JAM_CELL * self.columns + x / JAM_CELL];
                self.cost[row + x] = level * MAX_JAM_COST;
            }
        }
    }
}

pub struct Field {
    pub goal: usize,
    pub class: usize,
    /// False if the solution stops before the far end of the map.
    pub complete: bool,
    /// On the map's bordered grid; infinite where there is no solution.
    distance: Vec<f32>,
}

impl Field {
    /// Solve outward from `goal`. With `needed`, stop once those cells are solved
    /// plus `margin` meters, which makes short moves on a large map cheap.
    pub fn solve(
        map: &Map,
        goal: usize,
        class: usize,
        needed: Option<(&[usize], f32)>,
        traffic: &Traffic,
    ) -> Self {
        let costs = map.costs(class);
        let stride = map.stride();
        let mut distance = vec![f32::INFINITY; costs.len()];
        // The final distances. Those of cells in the queue are only estimates.
        let mut solved = vec![f32::INFINITY; costs.len()];
        let mut limit = f32::INFINITY;
        let mut missing = vec![];
        let mut missing_count = usize::MAX;
        if let Some((cells, _)) = needed {
            missing = vec![false; costs.len()];
            missing_count = 0;
            for &cell in cells {
                let cell = map.bordered(cell);
                missing_count += !missing[cell] as usize;
                missing[cell] = true;
            }
        }

        let mut bands = [const { Vec::<u32>::new() }; BANDS];
        let start = map.bordered(goal);
        distance[start] = 0.0;
        bands[0].push(start as u32);
        let mut queued = 1usize;
        let mut band = 0usize;
        while queued > 0 && band as f32 * BAND <= limit {
            let Some(cell) = bands[band % BANDS].pop() else {
                band += 1;
                continue;
            };
            queued -= 1;
            let cell = cell as usize;
            if solved[cell] < f32::INFINITY {
                continue;
            }
            let here = distance[cell];
            solved[cell] = here;
            if let Some((_, margin)) = needed
                && missing[cell]
            {
                missing_count -= 1;
                if missing_count == 0 {
                    limit = here + margin;
                }
            }
            for n in [cell - 1, cell + 1, cell - stride, cell + stride] {
                if solved[n] < f32::INFINITY {
                    continue;
                }
                let cost = costs[n] + traffic.cost[n];
                if cost.is_infinite() {
                    continue;
                }
                let a = solved[n - 1].min(solved[n + 1]);
                let b = solved[n - stride].min(solved[n + stride]);
                let d = if (a - b).abs() < cost {
                    (a + b + (2.0 * cost * cost - (a - b) * (a - b)).sqrt()) * 0.5
                } else {
                    a.min(b) + cost
                };
                if d < distance[n] {
                    distance[n] = d;
                    // Never behind the band in progress, or the cell would be lost.
                    let target = ((d / BAND) as usize).max(band);
                    bands[target % BANDS].push(n as u32);
                    queued += 1;
                }
            }
        }
        Self {
            goal,
            class,
            complete: limit.is_infinite(),
            distance: solved,
        }
    }

    /// For a unit that can walk straight to its goal. `World::decide` solves it as soon as a
    /// unit needs a way around something.
    pub fn unsolved(goal: usize, class: usize) -> Self {
        Self {
            goal,
            class,
            complete: false,
            distance: Vec::new(),
        }
    }

    pub fn is_solved(&self) -> bool {
        !self.distance.is_empty()
    }

    pub fn distance(&self, map: &Map, cell: usize) -> f32 {
        match self.distance.get(map.bordered(cell)) {
            Some(&distance) => distance,
            None if cell == self.goal => 0.0,
            None => f32::INFINITY,
        }
    }

    /// Direction of the shortest path at `p`, or `None` where the field has no solution.
    pub fn direction(&self, map: &Map, p: Vec2) -> Option<Vec2> {
        // Cell centers are at .5, and the border shifts everything by one cell.
        let g = (p + 0.5).clamp(
            Vec2::ZERO,
            Vec2::new(map.width as f32 + 0.999, map.height as f32 + 0.999),
        );
        let (x, y) = (g.x as usize, g.y as usize);
        let f = g - Vec2::new(x as f32, y as f32);
        let stride = map.stride();
        let i = y * stride + x;
        let corners = [
            (i, (1.0 - f.x) * (1.0 - f.y)),
            (i + 1, f.x * (1.0 - f.y)),
            (i + stride, (1.0 - f.x) * f.y),
            (i + stride + 1, f.x * f.y),
        ];
        let (mut blend, mut full) = (Vec2::ZERO, 0.0);
        for (cell, share) in corners {
            let descent = self.descent(cell, stride) * share;
            blend += descent;
            full += descent.length();
        }
        if blend.length() < full * AGREEMENT {
            // Between two ways around something, the directions cancel each other. Whoever
            // stands exactly there has to choose one, or it never leaves.
            let distance = |cell: usize| self.distance[cell];
            let nearest = corners
                .iter()
                .map(|&(cell, _)| cell)
                .min_by(|&a, &b| distance(a).total_cmp(&distance(b)))?;
            return self.descent(nearest, stride).try_normalize();
        }
        blend.try_normalize()
    }

    fn descent(&self, cell: usize, stride: usize) -> Vec2 {
        let here = self.distance[cell];
        // The border itself is always infinite, so neighbors exist below this line.
        if here.is_infinite() {
            return Vec2::ZERO;
        }
        let axis = |low: f32, high: f32| {
            if low.min(high) >= here {
                0.0
            } else if low < high {
                low - here
            } else {
                here - high
            }
        };
        Vec2::new(
            axis(self.distance[cell - 1], self.distance[cell + 1]),
            axis(self.distance[cell - stride], self.distance[cell + stride]),
        )
        .normalize_or_zero()
    }
}
