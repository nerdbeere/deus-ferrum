//! What each team sees, on a coarse grid. Cliffs and buildings block sight and radar.
//!
//! Which cells are visible from where only changes with buildings, so it is computed
//! once. An update then just walks ready-made lists.

use crate::map::Map;
use glam::{IVec2, Vec2};
use std::collections::HashMap;

pub const VISION_CELL: usize = 4;
pub const TEAMS: usize = 2;
const MAX_SIGHT: f32 = 45.0;

/// Cells visible from one cell, closest first.
#[derive(Default, Clone)]
struct View {
    cells: Vec<u16>,
    distances: Vec<f32>,
}

impl View {
    fn within(&self, radius: f32) -> &[u16] {
        &self.cells[..self.distances.partition_point(|&d| d <= radius)]
    }
}

#[derive(Default)]
struct TeamVision {
    sight: Vec<bool>,
    radar: Vec<bool>,
}

pub struct Vision {
    pub columns: usize,
    pub rows: usize,
    views: Vec<View>,
    /// Radar reaches far but has few sources, so these are made on demand.
    radar_views: HashMap<usize, View>,
    teams: [TeamVision; TEAMS],
    marked: Vec<f32>,
}

impl Vision {
    pub fn new(map: &Map) -> Self {
        let columns = map.width.div_ceil(VISION_CELL);
        let rows = map.height.div_ceil(VISION_CELL);
        let cells = columns * rows;
        assert!(cells <= u16::MAX as usize + 1);
        let mut vision = Self {
            columns,
            rows,
            views: vec![View::default(); cells],
            radar_views: HashMap::new(),
            teams: Default::default(),
            marked: vec![0.0; cells],
        };
        for team in &mut vision.teams {
            team.sight = vec![false; cells];
            team.radar = vec![false; cells];
        }
        vision.refresh_views(map, |_| true);
        vision
    }

    pub fn cell_at(&self, p: Vec2) -> usize {
        let x = ((p.x.max(0.0) as usize) / VISION_CELL).min(self.columns - 1);
        let y = ((p.y.max(0.0) as usize) / VISION_CELL).min(self.rows - 1);
        y * self.columns + x
    }

    pub fn sees(&self, team: usize, cell: usize) -> bool {
        self.teams[team].sight[cell]
    }

    pub fn has_radar(&self, team: usize, cell: usize) -> bool {
        self.teams[team].radar[cell]
    }

    /// An obstacle appeared or vanished.
    pub fn obstacle_changed(&mut self, map: &Map, min: IVec2, max: IVec2) {
        let (min, max) = (min.as_vec2(), max.as_vec2());
        let columns = self.columns;
        self.radar_views.clear();
        self.refresh_views(map, |cell| {
            let p = center(cell, columns);
            p.distance(p.clamp(min, max)) < MAX_SIGHT + VISION_CELL as f32
        });
    }

    /// Recompute everything one team sees. `sources` are position, sight and radar range.
    pub fn update(
        &mut self,
        map: &Map,
        team: usize,
        sources: impl Iterator<Item = (Vec2, f32, f32)>,
    ) {
        // Units crowd together, and one source per cell is enough.
        self.marked.fill(0.0);
        let mut radars = Vec::new();
        for (p, sight, radar) in sources {
            let cell = self.cell_at(p);
            self.marked[cell] = self.marked[cell].max(sight);
            if radar > 0.0 {
                radars.push((cell, radar));
            }
        }
        let vision = &mut self.teams[team];
        vision.sight.fill(false);
        vision.radar.fill(false);
        for (cell, &radius) in self.marked.iter().enumerate() {
            if radius > 0.0 {
                for &seen in self.views[cell].within(radius) {
                    vision.sight[seen as usize] = true;
                }
            }
        }
        for (cell, radius) in radars {
            let view = self
                .radar_views
                .entry(cell)
                .or_insert_with(|| compute_view(map, cell, self.columns, self.rows, MAX_RADAR));
            for &seen in view.within(radius) {
                vision.radar[seen as usize] = true;
            }
        }
    }

    fn refresh_views(&mut self, map: &Map, affected: impl Fn(usize) -> bool + Sync) {
        let (columns, rows) = (self.columns, self.rows);
        let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
        let chunk = self.views.len().div_ceil(threads * 4);
        // More chunks than threads, because cells near the map border are cheaper.
        let work = std::sync::Mutex::new(self.views.chunks_mut(chunk).enumerate());
        std::thread::scope(|scope| {
            for _ in 0..threads {
                scope.spawn(|| {
                    loop {
                        let next = work.lock().expect("no panics while locked").next();
                        let Some((c, views)) = next else { break };
                        for (i, view) in views.iter_mut().enumerate() {
                            let cell = c * chunk + i;
                            if affected(cell) {
                                *view = compute_view(map, cell, columns, rows, MAX_SIGHT);
                            }
                        }
                    }
                });
            }
        });
    }
}

const MAX_RADAR: f32 = 130.0;

fn center(cell: usize, columns: usize) -> Vec2 {
    let corner = Vec2::new((cell % columns) as f32, (cell / columns) as f32);
    (corner + 0.5) * VISION_CELL as f32
}

fn compute_view(map: &Map, cell: usize, columns: usize, rows: usize, radius: f32) -> View {
    // Look from the most open spot of the cell; its center may be inside a rock.
    let corner = center(cell, columns) - VISION_CELL as f32 * 0.5;
    let eye = (0..VISION_CELL * VISION_CELL)
        .map(|i| corner + Vec2::new((i % VISION_CELL) as f32, (i / VISION_CELL) as f32) + 0.5)
        .max_by(|a, b| map.clearance_at(*a).0.total_cmp(&map.clearance_at(*b).0))
        .expect("a cell has spots");
    let reach = (radius / VISION_CELL as f32).ceil() as i32;
    let at = IVec2::new((cell % columns) as i32, (cell / columns) as i32);
    let mut found = Vec::new();
    for y in (at.y - reach).max(0)..=(at.y + reach).min(rows as i32 - 1) {
        for x in (at.x - reach).max(0)..=(at.x + reach).min(columns as i32 - 1) {
            let target = y as usize * columns + x as usize;
            let p = center(target, columns);
            let distance = eye.distance(p);
            if distance > radius {
                continue;
            }
            // Stop a little short, so that the face of a cliff is seen, but not its back.
            let short = (distance - VISION_CELL as f32 * 0.9).max(0.0);
            let end = eye + (p - eye).normalize_or_zero() * short;
            if map.open_line(eye, end) {
                found.push((distance, target as u16));
            }
        }
    }
    found.sort_by(|a, b| a.0.total_cmp(&b.0));
    View {
        cells: found.iter().map(|f| f.1).collect(),
        distances: found.iter().map(|f| f.0).collect(),
    }
}
