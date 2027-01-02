//! The maps. Each is a point symmetric island, so that neither side has an advantage:
//! a ridge in the middle with a few gaps, and lanes that lead from Core to Core.

use crate::map::{Map, Terrain};
use glam::{Vec2, vec2};
use serde::{Deserialize, Serialize};

/// Height of the sea and of the ponds.
pub const WATER_LEVEL: f32 = -1.5;
pub const CORE_RADIUS: f32 = 6.5;

/// A headland behind each Core carries the sanctuary: from the Core to its middle, and how
/// far the pavement, the colonnade around it and the land reach.
pub const SANCTUARY_DISTANCE: f32 = 32.0;
pub const SANCTUARY_FLOOR: f32 = 22.5;
pub const SANCTUARY_RADIUS: f32 = 26.0;
/// The side towards the Core is open, up to this far from its middle.
const SANCTUARY_FRONT: f32 = 11.0;
/// It lies this high.
const TERRACE: f32 = 1.3;

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum MapId {
    OneLane,
    TwoLanes,
    /// The original map of the tech demo.
    Duel,
}

impl MapId {
    pub const ALL: [MapId; 3] = [MapId::OneLane, MapId::TwoLanes, MapId::Duel];

    pub fn layout(self) -> &'static Layout {
        &LAYOUTS[self as usize]
    }
}

/// All places are relative to the middle of the map.
pub struct Layout {
    pub name: &'static str,
    pub size: Vec2,
    /// Size of the island without the headlands.
    coast: Vec2,
    /// Distance of the Cores from the middle, and of the places in front of them.
    core: f32,
    base: f32,
    /// Openings in the ridge: where along it, and half their width.
    gaps: &'static [(f32, f32)],
    /// Center and radius. Each has a twin on the other side.
    rocks: &'static [(f32, f32, f32)],
    ponds: &'static [(f32, f32, f32)],
    forests: &'static [(f32, f32, f32)],
    /// From the western Core to the ridge; the eastern half is the mirror image.
    lanes: &'static [&'static [(f32, f32)]],
}

static LAYOUTS: [Layout; 3] = [
    Layout {
        name: "Ironway (one lane)",
        size: vec2(392.0, 176.0),
        coast: vec2(320.0, 176.0),
        core: 138.0,
        base: 116.0,
        gaps: &[(0.0, 13.0), (-72.0, 5.0), (72.0, 5.0)],
        rocks: &[
            (46.0, -34.0, 9.0),
            (84.0, 44.0, 8.0),
            (106.0, -50.0, 8.0),
            (32.0, 38.0, 6.0),
        ],
        ponds: &[(76.0, -20.0, 9.0)],
        forests: &[(58.0, 66.0, 9.0), (112.0, 36.0, 7.0), (30.0, -58.0, 6.0)],
        lanes: &[&[(-116.0, 0.0), (-80.0, -12.0), (-40.0, -10.0), (0.0, 0.0)]],
    },
    Layout {
        name: "Twin Rivers (two lanes)",
        size: vec2(544.0, 320.0),
        coast: vec2(480.0, 320.0),
        core: 212.0,
        base: 190.0,
        gaps: &[
            (0.0, 6.5),
            (-84.0, 13.0),
            (84.0, 13.0),
            (-150.0, 5.0),
            (150.0, 5.0),
        ],
        rocks: &[
            (42.0, -32.0, 10.0),
            (50.0, 36.0, 9.0),
            (150.0, 2.0, 8.0),
            (122.0, 34.0, 8.0),
            (150.0, -104.0, 11.0),
            (70.0, -128.0, 9.0),
            (96.0, 122.0, 10.0),
        ],
        ponds: &[(92.0, -4.0, 22.0), (190.0, 126.0, 12.0)],
        forests: &[
            (34.0, 124.0, 9.0),
            (128.0, -134.0, 12.0),
            (186.0, 82.0, 10.0),
            (200.0, -66.0, 9.0),
            (24.0, -46.0, 6.0),
        ],
        lanes: &[
            &[
                (-190.0, 0.0),
                (-150.0, -44.0),
                (-100.0, -78.0),
                (-45.0, -88.0),
                (0.0, -84.0),
            ],
            &[
                (-190.0, 0.0),
                (-150.0, 46.0),
                (-100.0, 80.0),
                (-45.0, 82.0),
                (0.0, 84.0),
            ],
        ],
    },
    Layout {
        name: "Twin Chokes (one lane)",
        size: vec2(456.0, 256.0),
        coast: vec2(384.0, 256.0),
        core: 168.0,
        base: 145.92,
        gaps: &[(-58.0, 9.0), (58.0, 9.0), (-119.0, 4.5), (119.0, 4.5)],
        rocks: &[
            (62.0, -20.0, 9.0),
            (94.0, 64.0, 10.0),
            (118.0, 8.0, 6.0),
            (40.0, -92.0, 7.0),
        ],
        ponds: &[(66.0, 30.0, 10.5), (92.0, -76.0, 12.0)],
        forests: &[
            (44.0, 92.0, 8.0),
            (112.0, -30.0, 7.0),
            (134.0, 58.0, 10.0),
            (150.0, -84.0, 13.0),
        ],
        lanes: &[
            &[
                (-146.0, 0.0),
                (-104.0, -30.0),
                (-58.0, -52.0),
                (-26.0, -58.0),
                (0.0, -58.0),
            ],
            &[
                (-146.0, 0.0),
                (-112.0, 11.0),
                (-90.0, 34.0),
                (-66.0, 62.0),
                (-26.0, 60.0),
                (0.0, 58.0),
            ],
        ],
    },
];

/// How far a point is inside each kind of landscape, in meters; negative when outside.
#[derive(Clone, Copy)]
pub struct Landscape {
    pub cliff: f32,
    pub water: f32,
    pub forest: f32,
    /// Inside the footprint of a team's main building.
    pub core: f32,
    /// Distance to the middle of the closest road.
    pub road: f32,
    /// Beyond the coast; negative on land.
    pub shore: f32,
    /// From the middle of the closest sanctuary, where x points to its Core.
    pub sanctuary: Vec2,
}

impl Landscape {
    /// How far inside of anything that units cannot cross; negative in the open.
    fn obstacle(&self) -> f32 {
        self.cliff.max(self.water).max(self.forest).max(self.core)
    }

    /// Under the colonnade, or in the sea. One can look across.
    fn is_out_of_bounds(&self) -> bool {
        let ring = SANCTUARY_FLOOR..SANCTUARY_RADIUS;
        self.shore > 0.0
            || ring.contains(&self.sanctuary.length()) && self.sanctuary.x < SANCTUARY_FRONT
    }
}

fn blobs(q: Vec2, list: &[(f32, f32, f32)]) -> f32 {
    list.iter().fold(f32::NEG_INFINITY, |deepest, &(x, y, r)| {
        let c = Vec2::new(x, y);
        // Uneven outlines, the same for both twins.
        let wobble = |p: Vec2, side: f32| {
            let angle = ((p - c * side) * side).to_angle();
            (angle * 3.0 + x).sin() * r * 0.12 + (angle * 5.0 + y).sin() * r * 0.07
        };
        let near = r + wobble(q, 1.0) - q.distance(c);
        let far = r + wobble(q, -1.0) - q.distance(-c);
        deepest.max(near).max(far)
    })
}

/// The same number from 0 to 1 for the same place.
pub fn noise(p: Vec2) -> f32 {
    ((p.x * 12.9898 + p.y * 78.233).sin() * 43758.547)
        .fract()
        .abs()
}

/// A point on a polyline this far from its end, and the direction there.
fn before_end(line: &[Vec2], mut way: f32) -> (Vec2, Vec2) {
    for pair in line.windows(2).rev() {
        let step = pair[0].distance(pair[1]);
        let direction = (pair[1] - pair[0]) / step;
        if way <= step {
            return (pair[1] - direction * way, direction);
        }
        way -= step;
    }
    (line[0], (line[1] - line[0]).normalize())
}

impl Layout {
    /// Distance to the island without the headlands; negative on it.
    fn beyond_island(&self, q: Vec2) -> f32 {
        let beyond = q.abs() - self.coast * 0.5;
        beyond.max(Vec2::ZERO).length() + beyond.max_element().min(0.0)
    }

    pub fn landscape(&self, p: Vec2) -> Landscape {
        let q = p - self.size * 0.5;
        // Odd in q, so that the wobble keeps the point symmetry.
        let bend = (q.y * 0.11).sin() * 3.0 + (q.y * 0.043).sin() * 9.0;
        let mut ridge = 13.0 - (q.x - bend).abs();
        for (y, half_width) in self.gaps {
            ridge = ridge.min((q.y - y).abs() - half_width);
        }
        let core = Vec2::new(-self.core, 0.0);
        let core = CORE_RADIUS - q.distance(core).min(q.distance(-core));

        let mut road = f32::INFINITY;
        for line in self.lanes {
            for pair in line.windows(2) {
                let (a, b) = (Vec2::from(pair[0]), Vec2::from(pair[1]));
                for q in [q, -q] {
                    let t = ((q - a).dot(b - a) / (b - a).length_squared()).clamp(0.0, 1.0);
                    road = road.min(q.distance(a.lerp(b, t)));
                }
            }
        }
        let side = if q.x < 0.0 { 1.0 } else { -1.0 };
        let sanctuary = q * side + Vec2::new(self.core + SANCTUARY_DISTANCE, 0.0);
        let island = self.beyond_island(q);
        let headland = sanctuary.length() - SANCTUARY_RADIUS;
        // The two flow into each other.
        let blend = (6.0 - (island - headland).abs()).max(0.0);
        let outside = island.min(headland) - blend * blend / 24.0;
        let bay =
            (p.x * 0.07).sin() * 4.0 + (p.y * 0.09).cos() * 4.0 + (p.x * 0.19 + p.y * 0.17).sin();
        Landscape {
            cliff: ridge.max(blobs(q, self.rocks)),
            water: blobs(q, self.ponds),
            forest: blobs(q, self.forests),
            core,
            road,
            shore: if outside > 0.0 {
                outside + bay * (outside / 12.0).min(1.0)
            } else {
                outside
            },
            sanctuary,
        }
    }

    /// Where the lanes go through the ridge, in map coordinates.
    pub fn chokes(&self) -> impl Iterator<Item = Vec2> {
        let ends = self.lanes.iter().filter_map(|lane| lane.last());
        ends.map(|&end| self.size * 0.5 + Vec2::from(end))
    }

    /// Lanes from a team's base to the enemy Core, in map coordinates.
    pub fn lanes(&self, team: usize) -> Vec<Vec<Vec2>> {
        let half = self.size * 0.5;
        let lanes = self.lanes.iter().map(|west| {
            let end = Vec2::from(west[west.len() - 1]);
            // The other half mirrors the lane that ends at the opposite place.
            let twin = self
                .lanes
                .iter()
                .find(|other| Vec2::from(other[other.len() - 1]).distance(-end) < 1.0)
                .expect("lanes meet in the middle");
            let mut line: Vec<Vec2> = west.iter().map(|&p| half + Vec2::from(p)).collect();
            line.extend(twin.iter().rev().skip(1).map(|&p| half - Vec2::from(p)));
            line.push(half + Vec2::new(self.core, 0.0));
            if team == 1 {
                line.pop();
                line.reverse();
                line.push(half - Vec2::new(self.core, 0.0));
            }
            line
        });
        lanes.collect()
    }

    /// The two bastions that guard a team's Core.
    pub fn guards(&self, team: usize) -> [Vec2; 2] {
        let side = if team == 0 { 1.0 } else { -1.0 };
        [-12.0, 12.0].map(|y| self.size * 0.5 + Vec2::new(-self.core + 11.0, y) * side)
    }

    /// The bastions of a team that stand next to its lanes, two for each.
    pub fn bastions(&self, team: usize) -> Vec<Vec2> {
        let half = self.size * 0.5;
        let mut places = Vec::new();
        for lane in self.lanes {
            let line: Vec<Vec2> = lane.iter().map(|&p| Vec2::from(p)).collect();
            let length: f32 = line.windows(2).map(|w| w[0].distance(w[1])).sum();
            for share in [0.36, 0.72] {
                let (at, direction) = before_end(&line, length * share);
                // On the side of the road that has more room.
                let side = direction.perp() * 7.0;
                let sides = [at + side, at - side];
                let [a, b] = sides.map(|p| self.landscape(half + p).obstacle());
                places.push(sides[(b < a) as usize]);
            }
        }
        let side = if team == 0 { 1.0 } else { -1.0 };
        places.iter().map(|p| half + *p * side).collect()
    }

    /// Where the healing fire of each lane burns: behind the first bastion of the team, on the
    /// side of the road that has more room.
    pub fn healing_fires(&self, team: usize) -> Vec<Vec2> {
        let half = self.size * 0.5;
        let side = if team == 0 { 1.0 } else { -1.0 };
        let places = self.lanes.iter().map(|lane| {
            let line: Vec<Vec2> = lane.iter().map(|&p| Vec2::from(p)).collect();
            let length: f32 = line.windows(2).map(|w| w[0].distance(w[1])).sum();
            let (at, direction) = before_end(&line, length * 0.36 + 11.0);
            let aside = direction.perp() * 6.0;
            let [a, b] = [at + aside, at - aside];
            let room = |p: Vec2| -self.landscape(half + p).obstacle();
            half + if room(a) >= room(b) { a } else { b } * side
        });
        places.collect()
    }

    fn height(&self, p: Vec2) -> f32 {
        let land = self.landscape(p);
        let hills = (p.x * 0.05).sin() * (p.y * 0.06).cos() * 0.7;
        let from_sanctuary = land.sanctuary.length();
        let terrace = ((28.0 - from_sanctuary) / 5.0).clamp(0.0, 1.0);
        let mut height = hills + (TERRACE - hills) * terrace;
        // Slopes start inside the obstacle, so that the coarser height grid does not cover
        // walkable ground.
        let cliff = land.cliff - 1.0;
        if cliff > 0.0 {
            let jag = noise(p);
            height += (cliff * 3.2).min(7.0) + jag * 0.9;
            // A second step on top of the wide parts.
            if cliff > 5.5 {
                height += ((cliff - 5.5) * 3.0).min(4.5) + jag * 0.6;
            }
        }
        if land.water > 0.0 {
            height -= (land.water * 1.3).min(3.6) + 0.4;
        }
        if land.forest > 0.0 {
            height += (land.forest * 0.3).min(1.0);
        }
        if land.shore > 0.0 {
            // The island has a flat beach, but the headlands drop into the sea at once.
            let headland = from_sanctuary - SANCTUARY_RADIUS;
            let island = self.beyond_island(p - self.size * 0.5);
            let slope = 0.13 + 1.2 * ((island - headland) / 6.0).clamp(0.0, 1.0);
            height -= (land.shore * slope).min(7.0) + noise(p) * 0.25;
        }
        height
    }

    pub fn build(&self) -> Map {
        let terrain = |p| {
            let land = self.landscape(p);
            if land.cliff > 0.0 || land.forest > 0.0 || land.core > 0.0 {
                Terrain::Solid
            } else if land.water > 0.0 || land.is_out_of_bounds() {
                Terrain::Water
            } else {
                Terrain::Open
            }
        };
        let (width, height) = (self.size.x as usize, self.size.y as usize);
        let mut map = Map::with_terrain(width, height, terrain, |p| self.height(p));
        let half = self.size * 0.5;
        map.set_bases(
            half - Vec2::new(self.core, 0.0),
            half - Vec2::new(self.base, 0.0),
        );
        map
    }
}

impl Map {
    pub fn duel() -> Self {
        MapId::Duel.layout().build()
    }
}
