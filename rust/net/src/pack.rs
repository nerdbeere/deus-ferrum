//! Makes team updates small. Units mostly keep moving the way they did, so only the
//! difference to that is sent. The numbers are grouped by meaning instead of by unit, and
//! one compressor runs through the whole match and remembers what it has seen.
//!
//! In a late 5v5 this leaves about a fifth of the bytes, for 0.1 ms per tick.

use hb_sim::UnitId;
use hb_sim::view::{TeamUpdate, UNIT_WORDS, UnitView};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::hash::{BuildHasherDefault, Hasher};
use std::io::{self, Write};
use zstd::stream::write::{Decoder, Encoder};

/// So many of the first words change evenly while a unit moves.
const MOVING: usize = 4;
const LEVEL: i32 = 1;
/// An update cannot be larger than this when unpacked.
const MOST: usize = 16 << 20;

#[derive(Clone, Copy, Default)]
struct Memory {
    words: [u16; UNIT_WORDS],
    /// How the moving words changed last time.
    step: [u16; MOVING],
}

#[derive(Serialize, Deserialize)]
struct Head {
    /// Each as the difference to the one before.
    ids: Vec<i64>,
    /// The update without its units.
    rest: TeamUpdate,
}

/// For unit ids only. They count up, so one multiplication spreads them well enough, and the
/// usual hash takes longer than everything else that is done with a unit here.
#[derive(Default)]
struct IdHasher(u64);

impl Hasher for IdHasher {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write(&mut self, bytes: &[u8]) {
        for &byte in bytes {
            self.write_u32(byte as u32);
        }
    }

    fn write_u32(&mut self, id: u32) {
        // The table uses the highest and the lowest bits.
        let mixed = (self.0 ^ id as u64).wrapping_mul(0x9E37_79B9_7F4A_7C15);
        self.0 = mixed ^ mixed >> 32;
    }
}

/// Remembers the same things on both sides.
#[derive(Default)]
struct Memories(HashMap<UnitId, Memory, BuildHasherDefault<IdHasher>>);

impl Memories {
    fn forget(&mut self, gone: &[UnitId]) {
        for id in gone {
            self.0.remove(id);
        }
    }

    /// The change of each word against what was to be expected.
    fn pack(&mut self, unit: &UnitView) -> [u16; UNIT_WORDS] {
        let words = unit.to_words();
        let memory = self.0.entry(unit.id).or_default();
        let mut out = [0; UNIT_WORDS];
        for (i, out) in out.iter_mut().enumerate() {
            let mut change = words[i].wrapping_sub(memory.words[i]);
            if i < MOVING {
                let step = std::mem::replace(&mut memory.step[i], change);
                change = change.wrapping_sub(step);
            }
            // Small numbers in both directions become small positive ones.
            *out = (change << 1) ^ ((change as i16 >> 15) as u16);
        }
        memory.words = words;
        out
    }

    fn unpack(&mut self, id: UnitId, packed: [u16; UNIT_WORDS]) -> Option<UnitView> {
        let memory = self.0.entry(id).or_default();
        for (i, packed) in packed.into_iter().enumerate() {
            let mut change = (packed >> 1) ^ (packed & 1).wrapping_neg();
            if i < MOVING {
                change = change.wrapping_add(memory.step[i]);
                memory.step[i] = change;
            }
            memory.words[i] = memory.words[i].wrapping_add(change);
        }
        UnitView::from_words(id, memory.words)
    }
}

/// The server's side; everyone in a team gets the same bytes.
pub struct Packer {
    memories: Memories,
    encoder: Encoder<'static, Vec<u8>>,
    is_fresh: bool,
}

impl Packer {
    pub fn new() -> io::Result<Self> {
        Ok(Self {
            memories: Memories::default(),
            encoder: Encoder::new(Vec::new(), LEVEL)?,
            is_fresh: true,
        })
    }

    pub fn pack(&mut self, mut update: TeamUpdate) -> io::Result<Vec<u8>> {
        let units = std::mem::take(&mut update.units);
        self.memories.forget(&update.gone);
        let mut last = 0;
        let ids = units.iter().map(|unit| {
            let id = unit.id as i64;
            id - std::mem::replace(&mut last, id)
        });
        let head = Head {
            ids: ids.collect(),
            rest: update,
        };
        let mut plain = postcard::to_stdvec(&head).map_err(io::Error::other)?;
        let start = plain.len();
        let count = units.len();
        plain.resize(start + count * UNIT_WORDS * 2, 0);
        let columns = &mut plain[start..];
        for (row, unit) in units.iter().enumerate() {
            for (i, word) in self.memories.pack(unit).into_iter().enumerate() {
                let [low, high] = word.to_le_bytes();
                columns[i * 2 * count + row] = low;
                columns[(i * 2 + 1) * count + row] = high;
            }
        }
        self.encoder.get_mut().push(self.is_fresh as u8);
        self.is_fresh = false;
        self.encoder.write_all(&plain)?;
        self.encoder.flush()?;
        Ok(std::mem::take(self.encoder.get_mut()))
    }
}

/// Collects what comes out of the decompressor, up to a limit.
#[derive(Default)]
struct Plain(Vec<u8>);

impl Write for Plain {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        if self.0.len() + bytes.len() > MOST {
            return Err(io::Error::other("update too large"));
        }
        self.0.extend_from_slice(bytes);
        Ok(bytes.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

/// The client's side.
#[derive(Default)]
pub(crate) struct Unpacker {
    memories: Memories,
    decoder: Option<Decoder<'static, Plain>>,
}

impl Unpacker {
    pub fn unpack(&mut self, bytes: &[u8]) -> io::Result<TeamUpdate> {
        let broken = || io::Error::other("broken update");
        let (&is_fresh, bytes) = bytes.split_first().ok_or_else(broken)?;
        let mut before = Memories::default();
        if is_fresh != 0 {
            // The server starts over and tells everything again.
            before = std::mem::take(&mut self.memories);
            self.decoder = Some(Decoder::new(Plain::default())?);
        }
        let decoder = self.decoder.as_mut().ok_or_else(broken)?;
        decoder.write_all(bytes)?;
        decoder.flush()?;
        let plain = std::mem::take(&mut decoder.get_mut().0);
        let (head, columns) =
            postcard::take_from_bytes::<Head>(&plain).map_err(io::Error::other)?;
        let count = head.ids.len();
        if columns.len() != count * UNIT_WORDS * 2 {
            return Err(broken());
        }
        let mut update = head.rest;
        self.memories.forget(&update.gone);
        let mut id = 0;
        for (row, change) in head.ids.into_iter().enumerate() {
            id += change;
            let unit = UnitId::try_from(id).map_err(io::Error::other)?;
            let word = |i: usize| {
                let (low, high) = (i * 2 * count + row, (i * 2 + 1) * count + row);
                u16::from_le_bytes([columns[low], columns[high]])
            };
            let packed = std::array::from_fn(word);
            let unit = self.memories.unpack(unit, packed).ok_or_else(broken)?;
            update.units.push(unit);
        }
        // Whoever is not mentioned in a new beginning is not there any more.
        let lost = before.0.into_keys();
        update
            .gone
            .extend(lost.filter(|id| !self.memories.0.contains_key(id)));
        Ok(update)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use hb_sim::view::{Known, Observer};
    use hb_sim::{Kind, MapId, Match, Mode, Rules, Seat, Setup, Skill};

    fn a_match() -> Match {
        let seats = (0..4).map(|i| Seat {
            team: i % 2,
            commander: Kind::COMMANDERS[i as usize],
            bot: Some(Skill::Hard),
        });
        Match::new(Setup {
            mode: Mode::Lanes,
            map: MapId::OneLane,
            fog: true,
            seats: seats.collect(),
            rules: Rules::default(),
            mission: None,
        })
    }

    fn sorted(known: &Known) -> Vec<UnitView> {
        let mut units = known.units.clone();
        units.sort_by_key(|unit| unit.id);
        units
    }

    #[test]
    fn everything_arrives_as_it_was_sent_and_much_smaller() {
        let mut game = a_match();
        let mut observer = Observer::new(0);
        let (mut packer, mut unpacker) = (Packer::new().unwrap(), Unpacker::default());
        let (mut plain, mut packed) = (0, 0);
        for _ in 0..30 * 120 {
            game.step();
            let update = observer.observe(&game, 0.5);
            plain += postcard::to_stdvec(&update).unwrap().len();
            let bytes = packer.pack(update.clone()).unwrap();
            packed += bytes.len();
            assert_eq!(unpacker.unpack(&bytes).unwrap(), update);
        }
        assert!(packed * 3 < plain, "{packed} of {plain} bytes");
    }

    #[test]
    fn a_new_beginning_leaves_no_ghosts() {
        let mut game = a_match();
        let mut unpacker = Unpacker::default();
        let mut known = Known::default();
        for round in 0..6 {
            // Someone came back, so the server starts over for the whole team.
            let (mut observer, mut packer) = (Observer::new(0), Packer::new().unwrap());
            for _ in 0..30 * 25 {
                game.step();
                let bytes = packer.pack(observer.observe(&game, 0.0)).unwrap();
                known.apply(unpacker.unpack(&bytes).unwrap());
            }
            // Meanwhile, others came and went unseen.
            for _ in 0..30 * 5 {
                game.step();
            }
            let mut fresh = Known::default();
            let (mut observer, mut packer) = (Observer::new(0), Packer::new().unwrap());
            let update = observer.observe(&game, 0.0);
            fresh.apply(update.clone());
            known.apply(unpacker.unpack(&packer.pack(update).unwrap()).unwrap());
            assert_eq!(sorted(&known), sorted(&fresh), "round {round}");
            assert_eq!(known.kills, fresh.kills, "round {round}");
        }
    }

    #[test]
    fn broken_updates_are_errors_and_not_crashes() {
        let mut game = a_match();
        game.step();
        let update = Observer::new(0).observe(&game, 0.0);
        let bytes = Packer::new().unwrap().pack(update).unwrap();
        for i in 0..bytes.len() {
            for bad in [
                &bytes[..i],
                &[&bytes[..i], &[!bytes[i]], &bytes[i + 1..]].concat(),
            ] {
                let _ = Unpacker::default().unpack(bad);
            }
        }
        assert!(Unpacker::default().unpack(&bytes[..4]).is_err());
    }
}
