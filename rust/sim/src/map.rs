//! Terrain, obstacles and clearance.
//!
//! The ground is a grid of 1 m cells. `clearance` holds the signed distance from
//! each cell center to the nearest obstacle edge (negative inside obstacles), so
//! wall collision, line of sight and "does this unit fit" are all one lookup.

use glam::{IVec2, Vec2};
use std::sync::Arc;

/// Largest unit radius of each size class. Paths are computed per class.
pub const CLASS_RADIUS: [f32; 4] = [0.5, 1.0, 1.5, 2.5];

/// Terrain heights are stored on a coarser grid than the cells.
pub const HEIGHT_STEP: usize = 2;

const NO_COMPONENT: u16 = 0;

/// Walking this close to a wall (beyond the unit's own size) costs extra.
const WALL_COMFORT: f32 = 2.0;
const WALL_COST: f32 = 0.6;
/// Highest cost of crossing one passable cell.
pub const MAX_COST: f32 = 1.0 + WALL_COST;

pub fn size_class(radius: f32) -> usize {
    CLASS_RADIUS
        .iter()
        .position(|&r| radius <= r)
        .expect("unit radius exceeds the largest size class")
}

/// The visible ground continues this far beyond the playable area.
pub const MARGIN: usize = 64;

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Terrain {
    Open,
    /// Nobody can walk here, but it does not block the view.
    Water,
    Solid,
}

pub struct Map {
    pub width: usize,
    pub height: usize,
    terrain: Vec<Terrain>,
    buildings: Vec<bool>,
    clearance: Vec<f32>,
    /// The same, only counting what blocks sight and shots.
    sight_clearance: Vec<f32>,
    /// Per size class: id of the connected area a cell belongs to, 0 if impassable.
    components: [Vec<u16>; CLASS_RADIUS.len()],
    /// Per size class: cost of crossing a cell, infinite if impassable. These grids have
    /// an impassable border of one cell, so path solving needs no bounds checks.
    costs: [Vec<f32>; CLASS_RADIUS.len()],
    ground: Arc<Ground>,
    /// Per team: the main building, and where units enter the game.
    cores: [Vec2; 2],
    bases: [Vec2; 2],
}

/// Terrain surface. It never changes, so it can be shared with the renderer.
pub struct Ground {
    columns: usize,
    rows: usize,
    heights: Vec<f32>,
}

impl Map {
    pub fn new(
        width: usize,
        height: usize,
        blocked: impl Fn(Vec2) -> bool,
        ground: impl Fn(Vec2) -> f32,
    ) -> Self {
        let terrain = |p| {
            if blocked(p) {
                Terrain::Solid
            } else {
                Terrain::Open
            }
        };
        Self::with_terrain(width, height, terrain, ground)
    }

    /// `ground` is also asked for places up to `MARGIN` outside of the map.
    pub fn with_terrain(
        width: usize,
        height: usize,
        kind: impl Fn(Vec2) -> Terrain,
        ground: impl Fn(Vec2) -> f32,
    ) -> Self {
        let mut terrain = Vec::with_capacity(width * height);
        for y in 0..height {
            for x in 0..width {
                terrain.push(kind(Vec2::new(x as f32 + 0.5, y as f32 + 0.5)));
            }
        }
        let (hw, hh) = (
            (width + 2 * MARGIN) / HEIGHT_STEP + 1,
            (height + 2 * MARGIN) / HEIGHT_STEP + 1,
        );
        let mut heights = Vec::with_capacity(hw * hh);
        for y in 0..hh {
            for x in 0..hw {
                let corner = Vec2::new(x as f32, y as f32) * HEIGHT_STEP as f32;
                heights.push(ground(corner - MARGIN as f32));
            }
        }
        let middle = height as f32 * 0.5;
        let both = |x: f32| [Vec2::new(x, middle), Vec2::new(width as f32 - x, middle)];
        let mut map = Self {
            cores: both(width as f32 * 0.0625),
            bases: both(width as f32 * 0.12),
            width,
            height,
            buildings: vec![false; terrain.len()],
            terrain,
            clearance: Vec::new(),
            sight_clearance: Vec::new(),
            components: Default::default(),
            costs: Default::default(),
            ground: Arc::new(Ground {
                columns: hw,
                rows: hh,
                heights,
            }),
        };
        map.rebuild();
        map
    }

    pub fn index(&self, cell: IVec2) -> Option<usize> {
        (cell.x >= 0
            && cell.y >= 0
            && (cell.x as usize) < self.width
            && (cell.y as usize) < self.height)
            .then(|| cell.y as usize * self.width + cell.x as usize)
    }

    /// Cell containing `p`, clamped to the map.
    pub fn cell_at(&self, p: Vec2) -> usize {
        let x = (p.x.max(0.0) as usize).min(self.width - 1);
        let y = (p.y.max(0.0) as usize).min(self.height - 1);
        y * self.width + x
    }

    pub fn cell_center(&self, cell: usize) -> Vec2 {
        Vec2::new(
            (cell % self.width) as f32 + 0.5,
            (cell / self.width) as f32 + 0.5,
        )
    }

    pub fn is_blocked(&self, cell: usize) -> bool {
        self.terrain[cell] != Terrain::Open || self.buildings[cell]
    }

    pub fn passable(&self, class: usize, cell: usize) -> bool {
        self.components[class][cell] != NO_COMPONENT
    }

    pub fn component(&self, class: usize, cell: usize) -> u16 {
        self.components[class][cell]
    }

    /// Clearance at `p` and its gradient, which points away from the obstacle.
    pub fn clearance_at(&self, p: Vec2) -> (f32, Vec2) {
        self.sample(&self.clearance, p)
    }

    fn sample(&self, clearance: &[f32], p: Vec2) -> (f32, Vec2) {
        let gx = (p.x - 0.5).clamp(0.0, self.width as f32 - 1.001);
        let gy = (p.y - 0.5).clamp(0.0, self.height as f32 - 1.001);
        let (x, y) = (gx as usize, gy as usize);
        let (fx, fy) = (gx - x as f32, gy - y as f32);
        let i = y * self.width + x;
        let (a, b) = (clearance[i], clearance[i + 1]);
        let (c, d) = (clearance[i + self.width], clearance[i + self.width + 1]);
        let top = a + (b - a) * fx;
        let bottom = c + (d - c) * fx;
        let gradient = Vec2::new(
            (b - a) * (1.0 - fy) + (d - c) * fy,
            (c - a) * (1.0 - fx) + (d - b) * fx,
        );
        (top + (bottom - top) * fy, gradient)
    }

    /// Can a unit of this radius go straight from `a` to `b`?
    pub fn clear_line(&self, a: Vec2, b: Vec2, radius: f32) -> bool {
        self.line_through(&self.clearance, a, b, radius)
    }

    fn line_through(&self, clearance: &[f32], a: Vec2, b: Vec2, radius: f32) -> bool {
        let length = a.distance(b);
        if length < 1e-3 {
            return true;
        }
        let dir = (b - a) / length;
        let mut t = 0.0;
        loop {
            let room = self.sample(clearance, a + dir * t).0 - radius + 0.05;
            if room < 0.0 {
                return false;
            }
            if t >= length {
                return true;
            }
            // Nothing is closer than `room`, so that stretch can be skipped.
            t = (t + room.max(0.25)).min(length);
        }
    }

    /// Is there no obstacle between two points? Unlike `clear_line`, for sight and shots.
    pub fn open_line(&self, a: Vec2, b: Vec2) -> bool {
        self.line_through(&self.sight_clearance, a, b, 0.05)
    }

    pub fn is_building(&self, cell: usize) -> bool {
        self.buildings[cell]
    }

    pub fn size(&self) -> Vec2 {
        Vec2::new(self.width as f32, self.height as f32)
    }

    /// Where a team's main building stands.
    pub fn core(&self, team: usize) -> Vec2 {
        self.cores[team]
    }

    /// Where a team's units enter the game.
    pub fn base(&self, team: usize) -> Vec2 {
        self.bases[team]
    }

    /// `core` and `base` are those of the first team; the other one mirrors them.
    pub(crate) fn set_bases(&mut self, core: Vec2, base: Vec2) {
        self.cores = [core, self.size() - core];
        self.bases = [base, self.size() - base];
    }

    /// Closest passable cell to `p`, optionally limited to one connected area.
    pub fn nearest_passable(&self, class: usize, p: Vec2, component: Option<u16>) -> Option<usize> {
        let fits = |cell: usize| {
            let c = self.components[class][cell];
            c != NO_COMPONENT && component.is_none_or(|wanted| wanted == c)
        };
        let origin = self.cell_at(p);
        if fits(origin) {
            return Some(origin);
        }
        let start = IVec2::new((origin % self.width) as i32, (origin / self.width) as i32);
        let mut best: Option<(f32, usize)> = None;
        for ring in 1..self.width.max(self.height) as i32 {
            // Cells in this ring and beyond are at least `ring - 1` meters away.
            if best.is_some_and(|(d, _)| d <= (ring - 1) as f32) {
                break;
            }
            let mut visit = |x: i32, y: i32| {
                if let Some(cell) = self.index(start + IVec2::new(x, y)).filter(|&c| fits(c)) {
                    let d = self.cell_center(cell).distance(p);
                    if best.is_none_or(|(b, _)| d < b) {
                        best = Some((d, cell));
                    }
                }
            };
            for k in -ring..=ring {
                visit(k, -ring);
                visit(k, ring);
            }
            for k in 1 - ring..ring {
                visit(-ring, k);
                visit(ring, k);
            }
        }
        best.map(|(_, cell)| cell)
    }

    /// Mark or clear a building footprint, given as min (inclusive) and max (exclusive) cell.
    pub fn set_building(&mut self, min: IVec2, max: IVec2, present: bool) {
        for y in min.y..max.y {
            for x in min.x..max.x {
                if let Some(i) = self.index(IVec2::new(x, y)) {
                    self.buildings[i] = present;
                }
            }
        }
        self.rebuild();
    }

    pub fn ground(&self) -> &Arc<Ground> {
        &self.ground
    }

    /// Row length of the bordered grids.
    pub fn stride(&self) -> usize {
        self.width + 2
    }

    /// Index of a cell in the bordered grids.
    pub fn bordered(&self, cell: usize) -> usize {
        (cell / self.width + 1) * self.stride() + cell % self.width + 1
    }

    pub fn costs(&self, class: usize) -> &[f32] {
        &self.costs[class]
    }

    fn rebuild(&mut self) {
        let solid = |i: usize| self.terrain[i] == Terrain::Solid || self.buildings[i];
        self.sight_clearance = self.distances((0..self.terrain.len()).map(solid).collect());
        let blocked = |i: usize| self.is_blocked(i);
        self.clearance = self.distances((0..self.terrain.len()).map(blocked).collect());
        for (class, radius) in CLASS_RADIUS.into_iter().enumerate() {
            self.components[class] = self.label_components(radius);
            let mut costs = vec![f32::INFINITY; self.stride() * (self.height + 2)];
            for (cell, clearance) in self.clearance.iter().enumerate() {
                if *clearance >= radius {
                    let crowding = 1.0 - (clearance - radius) / WALL_COMFORT;
                    costs[self.bordered(cell)] = 1.0 + WALL_COST * crowding.max(0.0);
                }
            }
            self.costs[class] = costs;
        }
    }

    /// Signed distance from every cell to the closest edge between blocked and free.
    fn distances(&self, blocked: Vec<bool>) -> Vec<f32> {
        let to_blocked = distance_transform(&blocked, self.width, self.height, true);
        let to_free = distance_transform(&blocked, self.width, self.height, false);
        (0..blocked.len())
            .map(|i| {
                if blocked[i] {
                    return 0.5 - to_free[i];
                }
                // The map border is a wall as well.
                let (x, y) = (i % self.width, i / self.width);
                let border = x.min(y).min(self.width - 1 - x).min(self.height - 1 - y);
                (to_blocked[i] - 0.5).min(border as f32 + 0.5)
            })
            .collect()
    }

    fn label_components(&self, radius: f32) -> Vec<u16> {
        let mut labels = vec![NO_COMPONENT; self.clearance.len()];
        let mut next = NO_COMPONENT;
        let mut stack = Vec::new();
        for start in 0..labels.len() {
            if labels[start] != NO_COMPONENT || self.clearance[start] < radius {
                continue;
            }
            next += 1;
            labels[start] = next;
            stack.push(start);
            while let Some(cell) = stack.pop() {
                for n in self.neighbors(cell).into_iter().flatten() {
                    if labels[n] == NO_COMPONENT && self.clearance[n] >= radius {
                        labels[n] = next;
                        stack.push(n);
                    }
                }
            }
        }
        labels
    }

    /// Left, right, up, down.
    pub fn neighbors(&self, cell: usize) -> [Option<usize>; 4] {
        let x = cell % self.width;
        [
            (x > 0).then(|| cell - 1),
            (x + 1 < self.width).then(|| cell + 1),
            (cell >= self.width).then(|| cell - self.width),
            (cell + self.width < self.clearance.len()).then(|| cell + self.width),
        ]
    }
}

impl Ground {
    pub fn size(&self) -> (usize, usize) {
        (self.columns, self.rows)
    }

    /// Row by row, `HEIGHT_STEP` meters apart, starting `MARGIN` outside of the map.
    pub fn heights(&self) -> &[f32] {
        &self.heights
    }

    pub fn height(&self, p: Vec2) -> f32 {
        let step = HEIGHT_STEP as f32;
        let p = p + MARGIN as f32;
        let gx = (p.x / step).clamp(0.0, (self.columns - 1) as f32 - 0.001);
        let gy = (p.y / step).clamp(0.0, (self.rows - 1) as f32 - 0.001);
        let (x, y) = (gx as usize, gy as usize);
        let (fx, fy) = (gx - x as f32, gy - y as f32);
        let at = |x, y| self.heights[y * self.columns + x];
        let (a, b, c, d) = (at(x, y), at(x + 1, y), at(x, y + 1), at(x + 1, y + 1));
        // Same triangle split as the rendered mesh: diagonal from b to c.
        if fx + fy <= 1.0 {
            a + (b - a) * fx + (c - a) * fy
        } else {
            d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fy)
        }
    }
}

/// Exact euclidean distance from every cell to the nearest cell equal to `target`
/// (Felzenszwalb & Huttenlocher).
fn distance_transform(cells: &[bool], width: usize, height: usize, target: bool) -> Vec<f32> {
    const FAR: f32 = 1e9;
    let mut d: Vec<f32> = cells
        .iter()
        .map(|&c| if c == target { 0.0 } else { FAR })
        .collect();
    let n = width.max(height);
    let (mut line, mut hull, mut bounds) = (vec![0.0; n], vec![0usize; n], vec![0.0; n + 1]);
    let mut pass = |d: &mut [f32], start: usize, stride: usize, len: usize| {
        for i in 0..len {
            line[i] = d[start + i * stride];
        }
        let mut k = 0;
        hull[0] = 0;
        bounds[0] = f32::NEG_INFINITY;
        bounds[1] = f32::INFINITY;
        for q in 1..len {
            loop {
                let v = hull[k];
                let s = ((line[q] - line[v]) + (q * q - v * v) as f32) / (2 * (q - v)) as f32;
                if s > bounds[k] {
                    k += 1;
                    hull[k] = q;
                    bounds[k] = s;
                    bounds[k + 1] = f32::INFINITY;
                    break;
                }
                k -= 1;
            }
        }
        k = 0;
        for q in 0..len {
            while bounds[k + 1] < q as f32 {
                k += 1;
            }
            let offset = q as f32 - hull[k] as f32;
            d[start + q * stride] = offset * offset + line[hull[k]];
        }
    };
    for x in 0..width {
        pass(&mut d, x, width, height);
    }
    for y in 0..height {
        pass(&mut d, y * width, 1, width);
    }
    d.iter().map(|v| v.sqrt()).collect()
}
