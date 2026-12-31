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
            factor *= 0.45;
        } else if self.has(Status::Plated, now) {
            factor *= 0.7;
        } else if self.has(Status::Guarded, now) {
            factor *= 0.85;
        }
        if self.has(Status::Branded, now) {
            factor *= 1.35;
        }
        factor
    }

    /// Factor for its speed.
    pub fn speed(&self, now: u32) -> f32 {
        let mut factor: f32 = 1.0;
        if self.has(Status::Stoked, now) {
            factor = 1.25;
        }
        if self.has(Status::Hastened, now) {
            factor = 1.6;
        }
        if self.has(Status::Slowed, now) {
            factor *= 0.5;
        }
        factor
    }
}
