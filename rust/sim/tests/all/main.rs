//! All tests of the simulation from outside, in one program: cargo runs the programs one after
//! another, but the tests in a program at the same time. For one file only:
//! cargo test -p hb-sim --test all barrow::

mod barrow;
mod bastions;
mod brood;
mod campaign;
mod combat;
mod commander;
mod home;
mod lanes;
mod matches;
mod movement;
mod paragon;
mod shrike;
mod support;
mod tempest;
mod toll;
mod tree;
