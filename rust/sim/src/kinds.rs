//! Unit types and their numbers.

use serde::{Deserialize, Serialize};

#[derive(Clone, Copy, PartialEq, Eq, Debug, Serialize, Deserialize)]
#[repr(u8)]
pub enum Kind {
    /// Commander: a furnace on legs that fights itself hot.
    Kiln,
    Bot,
    AntiArmor,
    Tank,
    Artillery,
    Colossus,
    RadarTower,
    Turret,
    RepairPad,
    Factory,
    /// Fortification on a lane. It cannot be rebuilt.
    Bastion,
    /// A team that loses its Core loses the match.
    Core,
    /// Commander: a scrapper that grows stronger with the wrecks it eats.
    Barrow,
    /// Commander: a hunter that cloaks and kills single large targets.
    Shrike,
    /// Commander: a knight that is as strong as the army around it.
    Paragon,
    /// Commander: a hovering engine that throws lightning into crowds.
    Tempest,
    /// Commander: a walking gun that stands still to outrange everything.
    Toll,
    /// Commander: a mother of drones.
    Brood,
    /// Belongs to Brood.
    Drone,
    /// Aircraft that comes with the waves.
    Wasp,
    /// Works add units to every wave, see `works.rs`.
    BotWorks,
    TankWorks,
    AirWorks,
    /// Experimental: a fast ram on wheels that breaks buildings.
    Breaker,
    /// Experimental: a walking shrine that protects and repairs the wave around it.
    Warden,
    /// Kiln's: runs into the enemy and bursts.
    Stoker,
    /// Kiln's: its shells leave burning ground.
    Crucible,
    /// Barrow's: eats wrecks.
    Ghoul,
    /// Barrow's: raises the fallen.
    Gravedigger,
    /// Shrike's: hidden until it strikes.
    Stalker,
    /// Shrike's: an aircraft that hunts commanders and giants.
    Falcon,
    /// Paragon's: an aircraft that repairs.
    Cherub,
    /// Paragon's: a shield for those around it.
    Templar,
    /// Tempest's: its lightning jumps.
    Coil,
    /// Tempest's: a slow aircraft above the crowd.
    Thunderhead,
    /// Toll's: reaches very far.
    Bombard,
    /// Toll's: tears buildings down.
    Sapper,
    /// Brood's: builds bots on the march.
    Hatchery,
    /// Brood's: its shots hold the victim.
    Weaver,
    /// A piece of Barrow's wall, for a few seconds.
    Scrap,
    /// Kiln's: a walker whose hammer stuns.
    Smith,
    /// Barrow's: pulls enemies out of their line.
    Grapnel,
    /// Shrike's: leaves mines behind.
    Sower,
    /// Paragon's: an aircraft that drops bombs.
    Seraph,
    /// Tempest's: a fast skiff that stuns with its bolts.
    Zephyr,
    /// Toll's: carries a dome that stops shots.
    Rampart,
    /// Brood's: drinks from its victims and feeds those around it.
    Leech,
}

/// How a shot gets to its target.
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Flight {
    /// Hits at once.
    Beam,
    /// Flies straight at this speed.
    Bullet(f32),
    Rocket(f32),
    /// Follows its target and cannot miss, like attacks in a MOBA.
    Homing(f32),
    /// Flies over obstacles; the speed is horizontal.
    Arc(f32),
}

pub struct Weapon {
    pub range: f32,
    pub min_range: f32,
    /// Seconds between shots.
    pub reload: f32,
    pub damage: f32,
    /// Damage factor against bots and other light units.
    pub against_light: f32,
    /// Radius of the explosion, 0 for none.
    pub splash: f32,
    pub flight: Flight,
    /// Height of the barrel above the ground.
    pub muzzle: f32,
    /// Random error in radians.
    pub spread: f32,
}

pub struct Stats {
    pub radius: f32,
    pub height: f32,
    pub health: f32,
    pub speed: f32,
    pub acceleration: f32,
    /// Radians per second.
    pub turn_rate: f32,
    /// Vehicles have to face where they drive; legs do not.
    pub vehicle: bool,
    pub mass: f32,
    pub sight: f32,
    pub radar: f32,
    pub weapon: Option<Weapon>,
}

/// Units above this radius are few. Grids leave them out and check them one by one,
/// which keeps the cells small.
pub(crate) const LARGE: f32 = 1.5;

const UNIT_SIGHT: f32 = 35.0;

/// They do not withstand much: one more reason to build them behind the bastions.
const WORKS: Stats = Stats {
    radius: 2.2,
    height: 4.6,
    health: 1600.0,
    speed: 0.0,
    acceleration: 1.0,
    turn_rate: 0.0,
    vehicle: false,
    mass: 1000.0,
    sight: 25.0,
    radar: 0.0,
    weapon: None,
};

static STATS: [Stats; 47] = [
    Stats {
        radius: 1.4,
        height: 4.2,
        health: 14700.0,
        speed: 7.8,
        acceleration: 160.0,
        turn_rate: 22.0,
        vehicle: false,
        mass: 20.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 21.0,
            min_range: 0.0,
            reload: 0.63,
            damage: 292.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(80.0),
            muzzle: 2.5,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.45,
        height: 0.85,
        health: 370.0,
        speed: 8.0,
        acceleration: 40.0,
        turn_rate: 14.0,
        vehicle: false,
        mass: 1.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 19.0,
            min_range: 0.0,
            reload: 0.4,
            damage: 24.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Bullet(55.0),
            muzzle: 0.82,
            spread: 0.03,
        }),
    },
    Stats {
        radius: 0.6,
        height: 1.25,
        health: 550.0,
        speed: 5.5,
        acceleration: 30.0,
        turn_rate: 10.0,
        vehicle: false,
        mass: 1.8,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 27.0,
            min_range: 0.0,
            reload: 2.8,
            damage: 240.0,
            against_light: 0.4,
            splash: 1.5,
            flight: Flight::Rocket(26.0),
            muzzle: 1.28,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 1.0,
        height: 1.25,
        health: 1800.0,
        speed: 5.5,
        acceleration: 14.0,
        turn_rate: 4.5,
        vehicle: true,
        mass: 6.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 22.0,
            min_range: 0.0,
            reload: 1.2,
            damage: 100.0,
            against_light: 1.0,
            splash: 2.2,
            flight: Flight::Bullet(42.0),
            muzzle: 1.15,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 1.1,
        height: 1.5,
        health: 600.0,
        speed: 4.0,
        acceleration: 10.0,
        turn_rate: 3.0,
        vehicle: true,
        mass: 6.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 52.0,
            min_range: 14.0,
            reload: 5.0,
            damage: 120.0,
            against_light: 1.0,
            splash: 3.6,
            flight: Flight::Arc(22.0),
            muzzle: 1.6,
            spread: 0.03,
        }),
    },
    Stats {
        radius: 2.5,
        height: 5.3,
        health: 30000.0,
        speed: 3.0,
        acceleration: 8.0,
        turn_rate: 1.8,
        vehicle: false,
        mass: 120.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 28.0,
            min_range: 0.0,
            reload: 0.9,
            damage: 450.0,
            against_light: 1.0,
            splash: 2.6,
            flight: Flight::Beam,
            muzzle: 3.7,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.5,
        height: 6.0,
        health: 900.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: 40.0,
        radar: 130.0,
        weapon: None,
    },
    Stats {
        radius: 1.3,
        height: 2.6,
        health: 3500.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 30.0,
            min_range: 0.0,
            reload: 0.8,
            damage: 130.0,
            against_light: 1.0,
            splash: 1.8,
            flight: Flight::Bullet(60.0),
            muzzle: 2.2,
            spread: 0.01,
        }),
    },
    Stats {
        radius: 1.5,
        height: 1.2,
        health: 1800.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: 25.0,
        radar: 0.0,
        weapon: None,
    },
    Stats {
        radius: 2.5,
        height: 3.2,
        health: 5000.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: None,
    },
    Stats {
        radius: 2.0,
        height: 10.0,
        health: 24000.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: 40.0,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 30.0,
            min_range: 0.0,
            reload: 1.1,
            damage: 480.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(36.0),
            muzzle: 6.8,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 7.0,
        height: 8.0,
        health: 40000.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 100000.0,
        sight: 45.0,
        radar: 0.0,
        weapon: None,
    },
    Stats {
        radius: 1.5,
        height: 3.6,
        health: 10500.0,
        speed: 7.2,
        acceleration: 160.0,
        turn_rate: 22.0,
        vehicle: false,
        mass: 26.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 17.0,
            min_range: 0.0,
            reload: 0.98,
            damage: 228.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(64.0),
            muzzle: 3.4,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.3,
        height: 4.0,
        health: 11600.0,
        speed: 8.6,
        acceleration: 200.0,
        turn_rate: 26.0,
        vehicle: false,
        mass: 14.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 25.0,
            min_range: 0.0,
            reload: 1.33,
            damage: 464.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(130.0),
            muzzle: 2.6,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.4,
        height: 4.3,
        health: 7600.0,
        speed: 7.6,
        acceleration: 160.0,
        turn_rate: 22.0,
        vehicle: false,
        mass: 22.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 0.88,
            damage: 200.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(88.0),
            muzzle: 2.8,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.3,
        height: 4.2,
        health: 14600.0,
        speed: 8.2,
        acceleration: 180.0,
        turn_rate: 24.0,
        vehicle: false,
        mass: 16.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 0.83,
            damage: 470.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(150.0),
            muzzle: 2.8,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.7,
        height: 4.6,
        health: 14000.0,
        speed: 6.2,
        acceleration: 140.0,
        turn_rate: 18.0,
        vehicle: false,
        mass: 34.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 1.78,
            damage: 358.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(72.0),
            muzzle: 4.0,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.5,
        height: 3.4,
        health: 10600.0,
        speed: 7.4,
        acceleration: 160.0,
        turn_rate: 22.0,
        vehicle: false,
        mass: 20.0,
        sight: 45.0,
        radar: 70.0,
        weapon: Some(Weapon {
            range: 18.0,
            min_range: 0.0,
            reload: 0.88,
            damage: 200.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Homing(82.0),
            muzzle: 2.4,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.4,
        height: 0.7,
        health: 400.0,
        speed: 11.0,
        acceleration: 60.0,
        turn_rate: 18.0,
        vehicle: false,
        mass: 0.7,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 12.0,
            min_range: 0.0,
            reload: 0.35,
            damage: 24.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Bullet(55.0),
            muzzle: 0.6,
            spread: 0.03,
        }),
    },
    Stats {
        radius: 0.9,
        height: 1.2,
        health: 650.0,
        speed: 8.5,
        acceleration: 12.0,
        turn_rate: 5.0,
        vehicle: false,
        mass: 2.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 19.0,
            min_range: 0.0,
            reload: 1.5,
            damage: 130.0,
            against_light: 0.7,
            splash: 1.8,
            flight: Flight::Rocket(34.0),
            muzzle: 0.3,
            spread: 0.03,
        }),
    },
    WORKS,
    WORKS,
    WORKS,
    Stats {
        radius: 1.7,
        height: 3.0,
        health: 5200.0,
        speed: 7.0,
        acceleration: 14.0,
        turn_rate: 3.0,
        vehicle: true,
        mass: 50.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 9.0,
            min_range: 0.0,
            reload: 1.5,
            damage: 300.0,
            against_light: 1.0,
            splash: 2.4,
            flight: Flight::Bullet(60.0),
            muzzle: 1.4,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.9,
        height: 5.0,
        health: 9500.0,
        speed: 5.6,
        acceleration: 12.0,
        turn_rate: 2.4,
        vehicle: false,
        mass: 70.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 22.0,
            min_range: 0.0,
            reload: 1.1,
            damage: 120.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 4.0,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.5,
        height: 1.0,
        health: 420.0,
        speed: 10.5,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 1.2,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 2.4,
            min_range: 0.0,
            reload: 1.0,
            damage: 430.0,
            against_light: 1.0,
            splash: 4.2,
            flight: Flight::Beam,
            muzzle: 0.6,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.1,
        height: 1.7,
        health: 1300.0,
        speed: 4.6,
        acceleration: 14.0,
        turn_rate: 5.0,
        vehicle: true,
        mass: 7.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 34.0,
            min_range: 8.0,
            reload: 3.4,
            damage: 165.0,
            against_light: 1.0,
            splash: 3.2,
            flight: Flight::Arc(20.0),
            muzzle: 1.5,
            spread: 0.03,
        }),
    },
    Stats {
        radius: 0.6,
        height: 1.0,
        health: 480.0,
        speed: 8.6,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 1.6,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 3.0,
            min_range: 0.0,
            reload: 0.6,
            damage: 50.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 0.7,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.1,
        height: 2.2,
        health: 2300.0,
        speed: 5.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 8.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 16.0,
            min_range: 0.0,
            reload: 1.4,
            damage: 90.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Bullet(50.0),
            muzzle: 1.6,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 0.6,
        height: 1.3,
        health: 740.0,
        speed: 8.8,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 1.6,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 15.0,
            min_range: 0.0,
            reload: 1.8,
            damage: 195.0,
            against_light: 0.7,
            splash: 0.0,
            flight: Flight::Bullet(75.0),
            muzzle: 1.0,
            spread: 0.01,
        }),
    },
    Stats {
        radius: 1.0,
        height: 1.0,
        health: 530.0,
        speed: 9.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 2.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 30.0,
            min_range: 0.0,
            reload: 3.2,
            damage: 100.0,
            against_light: 0.5,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 0.2,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.6,
        height: 1.0,
        health: 540.0,
        speed: 8.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 1.4,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: None,
    },
    Stats {
        radius: 1.0,
        height: 2.4,
        health: 3000.0,
        speed: 6.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 12.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 14.0,
            min_range: 0.0,
            reload: 1.2,
            damage: 95.0,
            against_light: 1.0,
            splash: 1.4,
            flight: Flight::Bullet(50.0),
            muzzle: 1.6,
            spread: 0.01,
        }),
    },
    Stats {
        radius: 1.0,
        height: 2.4,
        health: 1500.0,
        speed: 5.4,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 6.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 1.6,
            damage: 190.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 2.2,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.5,
        height: 1.6,
        health: 3300.0,
        speed: 4.6,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 6.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 10.0,
            min_range: 0.0,
            reload: 2.2,
            damage: 320.0,
            against_light: 1.0,
            splash: 3.6,
            flight: Flight::Beam,
            muzzle: 0.2,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.3,
        height: 2.2,
        health: 1000.0,
        speed: 3.4,
        acceleration: 14.0,
        turn_rate: 5.0,
        vehicle: true,
        mass: 10.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 68.0,
            min_range: 18.0,
            reload: 6.0,
            damage: 330.0,
            against_light: 0.8,
            splash: 4.4,
            flight: Flight::Arc(26.0),
            muzzle: 2.0,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 0.8,
        height: 1.4,
        health: 2100.0,
        speed: 7.4,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 4.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 3.4,
            min_range: 0.0,
            reload: 1.1,
            damage: 170.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 0.8,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.3,
        height: 2.0,
        health: 2300.0,
        speed: 4.6,
        acceleration: 14.0,
        turn_rate: 5.0,
        vehicle: true,
        mass: 10.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 16.0,
            min_range: 0.0,
            reload: 0.9,
            damage: 40.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Bullet(50.0),
            muzzle: 1.4,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 0.8,
        height: 1.4,
        health: 1050.0,
        speed: 7.4,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 2.4,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 2.4,
            damage: 150.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Rocket(40.0),
            muzzle: 0.9,
            spread: 0.01,
        }),
    },
    Stats {
        radius: 1.5,
        height: 2.6,
        health: 1500.0,
        speed: 0.0,
        acceleration: 1.0,
        turn_rate: 0.0,
        vehicle: false,
        mass: 1000.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: None,
    },
    Stats {
        radius: 1.2,
        height: 2.6,
        health: 4600.0,
        speed: 5.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 14.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 3.4,
            min_range: 0.0,
            reload: 1.9,
            damage: 370.0,
            against_light: 1.0,
            splash: 2.6,
            flight: Flight::Beam,
            muzzle: 1.0,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.1,
        height: 1.8,
        health: 3400.0,
        speed: 5.0,
        acceleration: 14.0,
        turn_rate: 5.0,
        vehicle: true,
        mass: 9.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 20.0,
            min_range: 0.0,
            reload: 2.6,
            damage: 190.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 1.4,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.8,
        height: 1.4,
        health: 1050.0,
        speed: 8.4,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 2.4,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 16.0,
            min_range: 0.0,
            reload: 0.7,
            damage: 60.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Bullet(55.0),
            muzzle: 1.0,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 1.3,
        height: 1.3,
        health: 1700.0,
        speed: 7.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 4.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 6.0,
            min_range: 0.0,
            reload: 2.4,
            damage: 620.0,
            against_light: 1.0,
            splash: 4.2,
            flight: Flight::Beam,
            muzzle: 0.1,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 0.8,
        height: 1.3,
        health: 1100.0,
        speed: 11.5,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 2.2,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 15.0,
            min_range: 0.0,
            reload: 1.5,
            damage: 175.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 0.9,
            spread: 0.0,
        }),
    },
    Stats {
        radius: 1.4,
        height: 2.4,
        health: 2000.0,
        speed: 4.4,
        acceleration: 14.0,
        turn_rate: 5.0,
        vehicle: true,
        mass: 16.0,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 18.0,
            min_range: 0.0,
            reload: 1.4,
            damage: 60.0,
            against_light: 1.0,
            splash: 1.6,
            flight: Flight::Bullet(45.0),
            muzzle: 1.6,
            spread: 0.02,
        }),
    },
    Stats {
        radius: 0.7,
        height: 1.0,
        health: 760.0,
        speed: 8.0,
        acceleration: 30.0,
        turn_rate: 12.0,
        vehicle: false,
        mass: 1.8,
        sight: UNIT_SIGHT,
        radar: 0.0,
        weapon: Some(Weapon {
            range: 4.0,
            min_range: 0.0,
            reload: 0.5,
            damage: 65.0,
            against_light: 1.0,
            splash: 0.0,
            flight: Flight::Beam,
            muzzle: 0.5,
            spread: 0.0,
        }),
    },
];

/// What a building costs.
#[derive(Clone, Copy)]
pub struct Structure {
    pub metal: f32,
    pub seconds: f32,
}

impl Kind {
    pub const ALL: [Kind; 47] = [
        Kind::Kiln,
        Kind::Bot,
        Kind::AntiArmor,
        Kind::Tank,
        Kind::Artillery,
        Kind::Colossus,
        Kind::RadarTower,
        Kind::Turret,
        Kind::RepairPad,
        Kind::Factory,
        Kind::Bastion,
        Kind::Core,
        Kind::Barrow,
        Kind::Shrike,
        Kind::Paragon,
        Kind::Tempest,
        Kind::Toll,
        Kind::Brood,
        Kind::Drone,
        Kind::Wasp,
        Kind::BotWorks,
        Kind::TankWorks,
        Kind::AirWorks,
        Kind::Breaker,
        Kind::Warden,
        Kind::Stoker,
        Kind::Crucible,
        Kind::Ghoul,
        Kind::Gravedigger,
        Kind::Stalker,
        Kind::Falcon,
        Kind::Cherub,
        Kind::Templar,
        Kind::Coil,
        Kind::Thunderhead,
        Kind::Bombard,
        Kind::Sapper,
        Kind::Hatchery,
        Kind::Weaver,
        Kind::Scrap,
        Kind::Smith,
        Kind::Grapnel,
        Kind::Sower,
        Kind::Seraph,
        Kind::Zephyr,
        Kind::Rampart,
        Kind::Leech,
    ];

    /// What a player can send with the next wave, for the early, the middle and the late part of
    /// a match.
    pub const EXPERIMENTALS: [Kind; 3] = [Kind::Breaker, Kind::Warden, Kind::Colossus];

    /// Seconds from the start of a commander's attack until the shot leaves. This is a part of
    /// the time between two attacks. An attack that has started is never canceled by a move, so it
    /// has to be short: a player must not notice that the commander still stands.
    pub fn attack_windup(self) -> f32 {
        match self {
            Kind::Shrike => 0.17,
            Kind::Barrow => 0.13,
            Kind::Paragon | Kind::Brood => 0.12,
            Kind::Toll => 0.2,
            _ => 0.1,
        }
    }

    pub const COMMANDERS: [Kind; 7] = [
        Kind::Kiln,
        Kind::Barrow,
        Kind::Shrike,
        Kind::Paragon,
        Kind::Tempest,
        Kind::Toll,
        Kind::Brood,
    ];

    /// What a factory makes.
    pub const PRODUCTS: [Kind; 5] = [
        Kind::Bot,
        Kind::AntiArmor,
        Kind::Tank,
        Kind::Artillery,
        Kind::Colossus,
    ];

    pub fn stats(self) -> &'static Stats {
        &STATS[self as usize]
    }

    pub fn is_commander(self) -> bool {
        Self::COMMANDERS.contains(&self)
    }

    pub fn is_light(self) -> bool {
        matches!(
            self,
            Kind::Bot
                | Kind::AntiArmor
                | Kind::Drone
                | Kind::Stoker
                | Kind::Ghoul
                | Kind::Stalker
                | Kind::Cherub
                | Kind::Weaver
                | Kind::Leech
        )
    }

    pub fn is_works(self) -> bool {
        matches!(self, Kind::BotWorks | Kind::TankWorks | Kind::AirWorks)
    }

    /// Goes over cliffs and everyone else.
    pub fn flies(self) -> bool {
        matches!(
            self,
            Kind::Wasp | Kind::Falcon | Kind::Cherub | Kind::Thunderhead | Kind::Seraph
        )
    }

    /// There are only a few of them, and whoever hunts large prey hunts them.
    pub fn is_giant(self) -> bool {
        Self::EXPERIMENTALS.contains(&self)
    }

    /// The commander whose specialization brings this unit, if it is such a unit.
    pub fn saint(self) -> Option<Kind> {
        Some(match self {
            Kind::Stoker | Kind::Crucible | Kind::Smith => Kind::Kiln,
            Kind::Ghoul | Kind::Gravedigger | Kind::Grapnel => Kind::Barrow,
            Kind::Stalker | Kind::Falcon | Kind::Sower => Kind::Shrike,
            Kind::Cherub | Kind::Templar | Kind::Seraph => Kind::Paragon,
            Kind::Coil | Kind::Thunderhead | Kind::Zephyr => Kind::Tempest,
            Kind::Bombard | Kind::Sapper | Kind::Rampart => Kind::Toll,
            Kind::Hatchery | Kind::Weaver | Kind::Leech => Kind::Brood,
            _ => return None,
        })
    }

    /// Marches in waves, instead of following someone.
    pub fn is_wave_unit(self) -> bool {
        self.is_mobile() && !self.is_commander() && self != Kind::Drone
    }

    /// Whether its weapon can be raised to aircraft.
    pub fn hits_air(self) -> bool {
        !matches!(
            self,
            Kind::Tank
                | Kind::Artillery
                | Kind::Colossus
                | Kind::Breaker
                | Kind::Stoker
                | Kind::Crucible
                | Kind::Ghoul
                | Kind::Thunderhead
                | Kind::Bombard
                | Kind::Sapper
                | Kind::Smith
                | Kind::Seraph
                | Kind::Rampart
        )
    }

    /// `None` for everything that the player cannot build.
    pub fn structure(self) -> Option<Structure> {
        let (metal, seconds) = match self {
            Kind::RadarTower => (60.0, 6.0),
            Kind::Turret => (100.0, 8.0),
            Kind::RepairPad => (120.0, 8.0),
            Kind::Factory => (200.0, 15.0),
            Kind::BotWorks => (150.0, 10.0),
            Kind::TankWorks => (185.0, 12.0),
            Kind::AirWorks => (185.0, 12.0),
            _ => return None,
        };
        Some(Structure { metal, seconds })
    }

    /// Metal and seconds that a factory needs. `None` for everything else.
    pub fn production(self) -> Option<Structure> {
        let (metal, seconds) = match self {
            Kind::Bot => (5.0, 1.0),
            Kind::AntiArmor => (25.0, 3.0),
            Kind::Tank => (40.0, 4.0),
            Kind::Artillery => (75.0, 7.0),
            Kind::Colossus => (2500.0, 120.0),
            Kind::Wasp => (30.0, 4.0),
            Kind::Breaker => (300.0, 20.0),
            Kind::Warden => (600.0, 40.0),
            Kind::Stoker => (12.0, 2.0),
            Kind::Ghoul => (20.0, 3.0),
            Kind::Stalker => (22.0, 3.0),
            Kind::Cherub | Kind::Weaver => (35.0, 4.0),
            Kind::Leech => (32.0, 4.0),
            Kind::Sower => (25.0, 3.0),
            Kind::Zephyr => (38.0, 4.0),
            Kind::Grapnel => (80.0, 7.0),
            Kind::Smith => (100.0, 8.0),
            Kind::Seraph => (55.0, 5.0),
            Kind::Rampart => (110.0, 9.0),
            Kind::Templar | Kind::Sapper => (40.0, 5.0),
            Kind::Falcon => (45.0, 5.0),
            Kind::Crucible | Kind::Coil => (80.0, 7.0),
            Kind::Gravedigger => (90.0, 8.0),
            Kind::Thunderhead | Kind::Bombard | Kind::Hatchery => (110.0, 9.0),
            _ => return None,
        };
        Some(Structure { metal, seconds })
    }

    /// Metal left on the field when it is destroyed.
    pub fn wreck_metal(self) -> f32 {
        if self.is_commander() {
            return 150.0;
        }
        let cost = self.structure().or(self.production());
        cost.map_or(0.0, |cost| cost.metal * 0.4)
    }

    /// Everybody knows where these are, whatever the fog.
    pub fn is_landmark(self) -> bool {
        matches!(self, Kind::Bastion | Kind::Core)
    }

    pub fn is_mobile(self) -> bool {
        self.stats().speed > 0.0
    }
}
