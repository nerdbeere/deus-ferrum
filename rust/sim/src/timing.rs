//! Where the time of a tick goes, for benchmarks. One entry costs a few nanoseconds, so this
//! is always on.

use std::time::Instant;

/// The parts of a tick, in their order.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
#[repr(u8)]
pub enum Phase {
    /// Pursuits, traffic jams, and paths that nobody needs any more.
    Paths,
    Vision,
    /// Commanders, and the choice of each unit where to go.
    Decide,
    /// Which units are close to each other.
    Pairs,
    Avoid,
    /// Units and walls push each other apart.
    Collide,
    Target,
    /// Guns turn and shoot.
    Guns,
    /// Shots, abilities, damage and buildings.
    Effects,
    Economy,
}

impl Phase {
    pub const ALL: [Phase; 10] = [
        Phase::Paths,
        Phase::Vision,
        Phase::Decide,
        Phase::Pairs,
        Phase::Avoid,
        Phase::Collide,
        Phase::Target,
        Phase::Guns,
        Phase::Effects,
        Phase::Economy,
    ];
}

/// Milliseconds of each phase in the latest tick.
pub(crate) struct Timing {
    since: Instant,
    pub spent: [f32; Phase::ALL.len()],
}

impl Timing {
    pub fn new() -> Self {
        Self {
            since: Instant::now(),
            spent: [0.0; Phase::ALL.len()],
        }
    }

    pub fn start(&mut self) {
        self.spent.fill(0.0);
        self.since = Instant::now();
    }

    /// Everything since the last call belongs to this phase.
    pub fn end(&mut self, phase: Phase) {
        let now = Instant::now();
        self.spent[phase as usize] += (now - self.since).as_secs_f32() * 1e3;
        self.since = now;
    }
}
