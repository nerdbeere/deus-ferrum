//! Numbers behind attacks, passives and abilities, for the website. Every commander lists
//! its own next to the constants it fights with, so what players read is what happens.

use crate::hero::Ability;
use crate::kinds::Kind;
use crate::{barrow, bastion, brood, giants, hero, paragon, saint_units, shrike, tempest, toll};

/// One number that a player may want to know.
pub struct Fact {
    pub name: &'static str,
    pub value: f32,
    /// "s", "m", "%" and so on, or nothing.
    pub unit: &'static str,
    /// Whether every rank of the ability makes it larger, see `Progress::power`.
    pub grows: bool,
}

/// For the attack, the passive, and Q, W, E and R.
pub type Facts = [&'static [Fact]; 6];

impl Fact {
    pub(crate) const fn new(name: &'static str, value: f32, unit: &'static str) -> Self {
        Self {
            name,
            value,
            unit,
            grows: false,
        }
    }

    /// A part of one, shown in percent.
    pub(crate) const fn share(name: &'static str, value: f32) -> Self {
        Self::new(name, value * 100.0, "%")
    }

    pub(crate) const fn grows(mut self) -> Self {
        self.grows = true;
        self
    }
}

/// `None` for everything but commanders.
pub fn commander_facts(kind: Kind) -> Option<&'static Facts> {
    Some(match kind {
        Kind::Kiln => &hero::FACTS,
        Kind::Barrow => &barrow::FACTS,
        Kind::Shrike => &shrike::FACTS,
        Kind::Paragon => &paragon::FACTS,
        Kind::Tempest => &tempest::FACTS,
        Kind::Toll => &toll::FACTS,
        Kind::Brood => &brood::FACTS,
        _ => return None,
    })
}

/// What `Stats` do not tell about other units.
pub fn unit_facts(kind: Kind) -> &'static [Fact] {
    match kind {
        Kind::Bastion => &bastion::FACTS,
        Kind::Breaker => &giants::BREAKER_FACTS,
        Kind::Warden => &giants::WARDEN_FACTS,
        Kind::RepairPad => &hero::REPAIR_FACTS,
        _ => saint_units::facts(kind),
    }
}

/// How far around its target an ability works, or half the width of its line. `None` if the
/// circle that the game draws has no effect of its own.
pub fn effect_radius(ability: Ability) -> Option<f32> {
    match ability {
        Ability::Hive => None,
        _ => Some(ability.radius()),
    }
}
