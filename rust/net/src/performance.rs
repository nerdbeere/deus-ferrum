//! Keeps what players share about the performance of their game: one line of JSON for each
//! player and match, in one file per day. There is no name, no address and no time of day in
//! it. `tools/performance.py` reads it.

use crate::protocol::Performance;
use hb_sim::{MapId, Mode};
use serde::Serialize;
use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::path::PathBuf;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

/// The game and the website promise this to the players.
const KEPT_DAYS: u64 = 90;
/// Of one day. What comes after that is lost, so nobody can fill the disk.
const LARGEST_FILE: u64 = 20 << 20;
const LONGEST_NAME: usize = 64;
const TIDY_INTERVAL: Duration = Duration::from_secs(3600);
const PAUSE: Duration = Duration::from_millis(50);

/// How a match was for one player.
#[derive(Serialize)]
pub(crate) struct Entry<'a> {
    pub version: &'a str,
    pub mode: Mode,
    pub map: MapId,
    pub players: usize,
    pub minutes: f32,
    /// The most units at a time, of both teams.
    pub units: usize,
    /// Milliseconds for a tick of the server.
    pub server_usual: f32,
    pub server_worst: f32,
    /// Milliseconds there and back.
    pub ping_usual: Option<u32>,
    pub ping_highest: u32,
    pub stalls: u32,
    pub longest_stall: u32,
    #[serde(flatten)]
    pub game: Performance,
}

pub(crate) struct Archive {
    folder: PathBuf,
}

impl Archive {
    pub fn open(folder: PathBuf) -> io::Result<Self> {
        fs::create_dir_all(&folder)?;
        Ok(Self { folder })
    }

    pub fn add(&self, mut entry: Entry) -> io::Result<()> {
        // Clients can send anything.
        let game = &mut entry.game;
        for name in [&mut game.processor, &mut game.graphics, &mut game.system] {
            let plain = name.chars().filter(|c| !c.is_control());
            *name = plain.take(LONGEST_NAME).collect();
        }
        let mut line = serde_json::to_vec(&entry).map_err(io::Error::other)?;
        line.push(b'\n');
        let path = self.folder.join(file_name(today()));
        let mut file = OpenOptions::new().create(true).append(true).open(path)?;
        if file.metadata()?.len() + line.len() as u64 > LARGEST_FILE {
            return Err(io::Error::other("the file of this day is full"));
        }
        // In one piece, because another version may write to the same file.
        file.write_all(&line)
    }

    /// Deletes old files now and then, until `is_over`.
    pub fn keep_tidy(&self, is_over: impl Fn() -> bool) {
        let mut next = Instant::now();
        while !is_over() {
            if Instant::now() >= next {
                next = Instant::now() + TIDY_INTERVAL;
                if let Err(error) = self.tidy(today()) {
                    println!("cannot delete old performance data: {error}");
                }
            }
            std::thread::sleep(PAUSE);
        }
    }

    fn tidy(&self, today: u64) -> io::Result<()> {
        let oldest = file_name(today.saturating_sub(KEPT_DAYS - 1));
        for file in fs::read_dir(&self.folder)? {
            let file = file?;
            let name = file.file_name();
            let name = name.to_string_lossy();
            // Names of equal length sort by date.
            if name.len() == oldest.len() && name.ends_with(".jsonl") && *name < *oldest {
                fs::remove_file(file.path())?;
            }
        }
        Ok(())
    }
}

/// Days since 1970, in UTC.
fn today() -> u64 {
    let time = SystemTime::now().duration_since(UNIX_EPOCH);
    time.map_or(0, |time| time.as_secs() / 86_400)
}

/// Like `2027-01-31.jsonl`.
fn file_name(mut day: u64) -> String {
    let is_leap =
        |year: u64| year.is_multiple_of(4) && !year.is_multiple_of(100) || year.is_multiple_of(400);
    let mut year = 1970;
    while day >= 365 + is_leap(year) as u64 {
        day -= 365 + is_leap(year) as u64;
        year += 1;
    }
    let february = 28 + is_leap(year) as u64;
    let mut month = 1;
    for length in [31, february, 31, 30, 31, 30, 31, 31, 30, 31, 30] {
        if day < length {
            break;
        }
        day -= length;
        month += 1;
    }
    format!("{year:04}-{month:02}-{:02}.jsonl", day + 1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn days_have_the_right_names() {
        let days = [
            (0, "1970-01-01"),
            (11_016, "2000-02-29"),
            (11_017, "2000-03-01"),
            (20_453, "2025-12-31"),
            (20_454, "2026-01-01"),
            (21_243, "2028-02-29"),
        ];
        for (day, name) in days {
            assert_eq!(file_name(day), format!("{name}.jsonl"));
        }
    }

    #[test]
    fn files_are_gone_after_90_days_and_others_stay() {
        let folder = std::env::temp_dir().join(format!("hb-tidy-{}", std::process::id()));
        let archive = Archive::open(folder.clone()).unwrap();
        let today = 20_454;
        for day in [today - 400, today - 90, today - 89, today] {
            fs::write(folder.join(file_name(day)), "").unwrap();
        }
        fs::write(folder.join("0-my-notes.txt"), "").unwrap();
        archive.tidy(today).unwrap();
        let files = fs::read_dir(&folder).unwrap();
        let mut names: Vec<String> = files
            .map(|file| file.unwrap().file_name().into_string().unwrap())
            .collect();
        names.sort();
        let kept = [file_name(today - 89), file_name(today)];
        assert_eq!(names, ["0-my-notes.txt", &kept[0], &kept[1]]);
        fs::remove_dir_all(folder).unwrap();
    }
}
