//! Things that commanders do to ordinary units, each for a limited time.

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
#[repr(u8)]
pub enum Status {
    /// Fights and moves faster.
    Stoked,
    /// Under Paragon's banner: takes a little less damage.
    Guarded,
    /// Behind Paragon's wall: takes much less damage.
    Walled,
    /// Takes more damage.
    Branded,
    /// Moves much faster.
    Hastened,
    /// Moves slower.
    Slowed,
    /// Armored with scrap, or steadied by a bell: takes less damage.
    Plated,
    /// Repaired bit by bit.
    Nursed,
}

/// Factors for all damage that a unit takes.
pub(crate) const WALLED: f32 = 0.45;
pub(crate) const PLATED: f32 = 0.7;
pub(crate) const GUARDED: f32 = 0.85;
pub(crate) const BRANDED: f32 = 1.35;
/// Factors for its speed.
pub(crate) const STOKED_SPEED: f32 = 1.25;
pub(crate) const HASTENED_SPEED: f32 = 1.6;
pub(crate) const SLOWED_SPEED: f32 = 0.5;

const COUNT: usize = 8;

/// Until which tick each of them lasts.
#[derive(Clone, Copy, Default)]
pub(crate) struct Statuses([u32; COUNT]);

impl Statuses {
    pub fn give(&mut self, status: Status, until: u32) {
        let entry = &mut self.0[status as usize];
        *entry = until.max(*entry);
    }

    pub fn has(&self, status: Status, now: u32) -> bool {
        self.0[status as usize] > now
    }

    /// Factor for all damage it takes.
    pub fn damage_taken(&self, now: u32) -> f32 {
        let mut factor = 1.0;
        if self.has(Status::Walled, now) {
            factor *= WALLED;
        } else if self.has(Status::Plated, now) {
            factor *= PLATED;
        } else if self.has(Status::Guarded, now) {
            factor *= GUARDED;
        }
        if self.has(Status::Branded, now) {
            factor *= BRANDED;
        }
        factor
    }

    /// Factor for its speed.
    pub fn speed(&self, now: u32) -> f32 {
        let mut factor: f32 = 1.0;
        if self.has(Status::Stoked, now) {
            factor = STOKED_SPEED;
        }
        if self.has(Status::Hastened, now) {
            factor = HASTENED_SPEED;
        }
        if self.has(Status::Slowed, now) {
            factor *= SLOWED_SPEED;
        }
        factor
    }
}
