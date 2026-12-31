//! How much a match sends to each client: `cargo run --release -p hb-net --example traffic`

use hb_sim::view::{Observer, PlayerView};
use hb_sim::{Kind, MapId, Match, Mode, Seat, Setup, Skill, TICK_RATE};

fn main() {
    let cases = [
        (Mode::Lanes, MapId::OneLane, 1),
        (Mode::Rts, MapId::TwoLanes, 5),
        (Mode::Battle, MapId::Duel, 1),
    ];
    for (mode, map, per_team) in cases {
        let seats = (0..per_team * 2).map(|i| Seat {
            team: i % 2,
            commander: Kind::COMMANDERS[i as usize / 2 % 2],
            bot: Some(Skill::Hard),
        });
        let mut game = Match::new(Setup {
            mode,
            map,
            fog: true,
            rules: Default::default(),
            mission: None,
            seats: seats.collect(),
        });
        let mut observer = Observer::new(0);
        let mut bytes = Vec::new();
        for second in 0..180 {
            let mut sum = 0;
            for _ in 0..TICK_RATE {
                game.step();
                let update = observer.observe(&game, 0.0);
                sum += postcard::to_stdvec(&update).unwrap().len();
                sum += postcard::to_stdvec(&PlayerView::new(&game.world, 0))
                    .unwrap()
                    .len();
            }
            if second >= 30 {
                bytes.push(sum);
            }
        }
        bytes.sort_unstable();
        println!(
            "{mode:?} {per_team}v{per_team}: {} units, median {} KB/s, highest {} KB/s per client",
            game.world.len(),
            bytes[bytes.len() / 2] / 1000,
            bytes[bytes.len() - 1] / 1000
        );
    }
}
