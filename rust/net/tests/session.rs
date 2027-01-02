use hb_net::{Channel, ChatLine, MAX_CHAT, Pause, Playout, Room, Start, connect};
use hb_net::{ClientMessage, Lobby, LobbyChange, Receiver, Search, Sender, Server, ServerMessage};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{Command, Company, DT, Gifts, Kind, Mission, MissionId, Mode, Skill};
use std::sync::Arc;
use std::time::{Duration, Instant};

struct Player {
    sender: Arc<Sender>,
    receiver: Receiver,
    known: Known,
    me: PlayerView,
}

impl Player {
    fn join(server: &Server, name: &str) -> Self {
        let (sender, receiver) = connect(server.address(), name, Room::Any).unwrap();
        Self {
            sender,
            receiver,
            known: Known::default(),
            me: PlayerView::default(),
        }
    }

    fn change(&self, change: LobbyChange) {
        self.sender.send(&ClientMessage::Lobby(change));
    }

    fn lobby(&mut self, until: impl Fn(&Lobby) -> bool) -> Lobby {
        loop {
            if let ServerMessage::Lobby(lobby) = self.receiver.receive().unwrap()
                && until(&lobby)
            {
                return lobby;
            }
        }
    }

    fn start(&mut self) -> Start {
        loop {
            if let ServerMessage::Start(start) = self.receiver.receive().unwrap() {
                return start;
            }
        }
    }

    fn write(&self, channel: Channel, text: &str) {
        let text = text.into();
        self.sender.send(&ClientMessage::Chat { channel, text });
    }

    fn chat(&mut self) -> ChatLine {
        loop {
            if let ServerMessage::Chat(line) = self.receiver.receive().unwrap() {
                return line;
            }
        }
    }

    fn pause(&mut self) -> Option<Pause> {
        loop {
            match self.receiver.receive().unwrap() {
                ServerMessage::Paused(pause) => return pause,
                ServerMessage::Team(update) => self.known.apply(*update),
                _ => {}
            }
        }
    }

    /// Follow the match until something is true.
    fn watch(&mut self, until: impl Fn(&Known, &PlayerView) -> bool) {
        let start = Instant::now();
        loop {
            match self.receiver.receive().unwrap() {
                ServerMessage::Player(me) => self.me = me,
                ServerMessage::Team(update) => {
                    self.known.apply(*update);
                    if until(&self.known, &self.me) {
                        return;
                    }
                }
                _ => {}
            }
            assert!(
                start.elapsed() < Duration::from_secs(20),
                "it never happened"
            );
        }
    }
}

#[test]
fn two_players_meet_and_play() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let mut guest = Player::join(&server, "  Guest\n");
    let lobby = guest.lobby(|lobby| lobby.slots.len() == 2);
    assert_eq!(lobby.slots[1].name, "Guest");
    assert_eq!((lobby.slots[0].team, lobby.slots[1].team), (0, 1));

    // Only the host decides.
    guest.change(LobbyChange::Mode(Mode::Rts));
    guest.change(LobbyChange::StartNow);
    guest.change(LobbyChange::AddBot {
        team: 0,
        skill: Skill::Hard,
    });
    host.change(LobbyChange::AddBot {
        team: 0,
        skill: Skill::Hard,
    });
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    let lobby = host.lobby(|lobby| lobby.slots.len() == 4);
    assert_eq!(lobby.mode, Mode::Lanes);
    // Everybody picks their own commander, and only that.
    let pick = |slot, commander| LobbyChange::Commander { slot, commander };
    guest.change(pick(0, Kind::Barrow));
    guest.change(pick(1, Kind::Tank));
    guest.change(pick(1, Kind::Barrow));
    let lobby = host.lobby(|lobby| lobby.slots[1].commander == Kind::Barrow);
    assert_eq!(lobby.slots[0].commander, Kind::Kiln);
    host.change(LobbyChange::StartNow);
    assert_eq!((host.start().you, guest.start().you), (0, 1));

    host.watch(|_, me| me.commander.is_some());
    guest.watch(|_, me| me.commander.is_some());
    // Nobody sees the other commander from the start.
    let theirs = host.me.commander.unwrap();
    assert!(guest.known.unit(theirs).is_none());
    let mine = guest.me.commander.unwrap();
    let from = guest.known.unit(mine).unwrap().position.get();
    let order = Command::Move {
        ids: vec![mine, theirs],
        target: from + hb_sim::glam::vec2(-10.0, 0.0),
        queue: false,
        attack: false,
    };
    guest.sender.send(&ClientMessage::Command(order));
    guest.watch(|known, _| {
        let unit = known.unit(mine).unwrap();
        unit.position.get().distance(from) > 8.0
    });
    // When the guest leaves, the match goes on.
    guest.sender.close();
    host.lobby(|lobby| lobby.slots.len() == 3);
    let tick = host.known.now.tick;
    host.watch(|known, _| known.now.tick > tick + 30);
    host.change(LobbyChange::BackToLobby);
    host.lobby(|lobby| !lobby.is_playing);
}

#[test]
fn the_first_wave_arrives_everywhere() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let mut guest = Player::join(&server, "Guest");
    host.lobby(|lobby| lobby.slots.len() == 2);
    // It takes half a minute, but not if the match does not wait for the clock.
    host.change(LobbyChange::StartStepped);
    host.change(LobbyChange::Step(950));
    let has_wave =
        |known: &Known, _: &PlayerView| known.units.iter().any(|unit| unit.kind == Kind::Bot);
    std::thread::scope(|scope| {
        scope.spawn(|| guest.watch(has_wave));
        host.watch(has_wave);
    });
}

#[test]
fn a_mission_starts_with_its_own_rules() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    let mission = Mission {
        id: MissionId::Night,
        gifts: Gifts(1),
        company: Company {
            saved: 9,
            friends: 0b101,
        },
    };
    host.change(LobbyChange::Commander {
        slot: 0,
        commander: Kind::Toll,
    });
    host.change(LobbyChange::Mission(mission));
    host.lobby(|lobby| lobby.mission == Some(mission));
    host.change(LobbyChange::Start);
    // The campaign says who fights, so nobody chooses.
    let start = host.start();
    assert_eq!(start.setup, mission.setup());
    assert_eq!(start.names, ["Host", "Brood"]);
    host.watch(|known, me| known.now.mission.is_some() && me.commander.is_some());
}

#[test]
fn latecomers_are_refused_with_a_reason() {
    let server = Server::start(false, Mode::Rts).unwrap();
    let mut host = Player::join(&server, "Host");
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    host.lobby(|lobby| lobby.slots.len() == 2);
    host.change(LobbyChange::StartNow);
    host.start();
    let mut late = Player::join(&server, "Late");
    let answer = late.receiver.receive().unwrap();
    assert!(matches!(answer, ServerMessage::Refused(reason) if reason.contains("started")));
    assert!(late.receiver.receive().is_err(), "the server hangs up");
}

#[test]
fn matches_can_be_found_in_the_network() {
    let server = Server::start(true, Mode::Rts).unwrap();
    let mut host = Player::join(&server, "Finder");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let mut search = Search::new().unwrap();
    let start = Instant::now();
    loop {
        let found = search.poll().iter().find(|found| found.host == "Finder");
        if let Some(found) = found {
            assert_eq!((found.players, found.fits), (1, true));
            assert_eq!(found.address.port(), server.port());
            return;
        }
        assert!(start.elapsed() < Duration::from_secs(5), "nobody answered");
        std::thread::sleep(Duration::from_millis(20));
    }
}

#[test]
fn playout_is_even_although_arrivals_are_not() {
    let mut playout = Playout::new();
    let start = Instant::now();
    let mut last = start;
    for tick in 0..300u32 {
        let jitter = tick.wrapping_mul(2_654_435_761) % 25;
        let arrival =
            Duration::from_secs_f32(tick as f32 * DT) + Duration::from_millis(40 + jitter as u64);
        let (due, delay, stall) = playout.arrived(tick, start + arrival);
        assert_eq!(stall, None, "tick {tick}");
        let shown = due + Duration::from_secs_f32(delay);
        assert!(shown + Duration::from_micros(100) >= start + arrival);
        if tick > 100 {
            let step = (shown - last).as_secs_f32();
            assert!((step - DT).abs() < 0.004, "{step} s between two updates");
        }
        last = shown;
    }
}

#[test]
fn a_late_update_is_one_stall_as_long_as_the_picture_stood_still() {
    // Too short to notice, smoothed afterwards, and too long for that.
    for (pause, is_stall) in [(0.04, false), (0.12, true), (0.5, true)] {
        let mut playout = Playout::new();
        let start = Instant::now();
        let mut stalls = Vec::new();
        for tick in 2..200u32 {
            // What was held up comes all at once.
            let time = tick as f32 * DT;
            let held_up = 100.0 * DT..100.0 * DT + pause;
            let arrival = if held_up.contains(&time) {
                held_up.end
            } else {
                time
            };
            let (_, _, stall) = playout.arrived(tick, start + Duration::from_secs_f32(arrival));
            stalls.extend(stall);
        }
        assert_eq!(stalls.len(), is_stall as usize, "{pause} s: {stalls:?}");
        for stall in stalls {
            assert!((stall.as_secs_f32() - pause).abs() < 0.01, "{stall:?}");
        }
    }
}

#[test]
fn a_long_hitch_does_not_make_the_next_late_update_a_stall() {
    let mut playout = Playout::new();
    let start = Instant::now();
    let mut free = 0.0f32;
    for tick in 0..600u32 {
        let time = tick as f32 * DT;
        // Every two seconds an update is late, and once the connection stands still.
        let mut arrival = time + if tick % 60 == 30 { 0.06 } else { 0.0 };
        if (300..310).contains(&tick) {
            arrival = arrival.max(300.0 * DT + 0.33);
        }
        free = free.max(arrival);
        let (_, delay, stall) = playout.arrived(tick, start + Duration::from_secs_f32(free));
        assert_eq!(stall.is_some(), tick == 30 || tick == 300, "tick {tick}");
        assert!(delay < 0.07, "tick {tick}: the hitch itself adds no delay");
    }
}

#[test]
fn the_rhythm_moves_when_the_connection_stays_slower() {
    let mut playout = Playout::new();
    let start = Instant::now();
    let mut stalls = 0;
    for tick in 0..300u32 {
        let slower = if tick >= 100 { 0.3 } else { 0.0 };
        let arrival = start + Duration::from_secs_f32(tick as f32 * DT + slower);
        let (due, _, stall) = playout.arrived(tick, arrival);
        stalls += stall.is_some() as u32;
        if tick > 120 {
            assert!(arrival - due < Duration::from_millis(1), "tick {tick}");
        }
    }
    assert_eq!(stalls, 1);
}

#[test]
fn everybody_chooses_after_the_start_and_then_the_match_counts_down() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let mut guest = Player::join(&server, "Guest");
    host.lobby(|lobby| lobby.slots.len() == 2);
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    host.change(LobbyChange::Start);
    let lobby = guest.lobby(|lobby| lobby.is_choosing);
    assert!(lobby.seconds_left.unwrap() > 30.0 && !lobby.is_playing);
    assert!(lobby.slots.iter().all(|slot| !slot.is_locked));

    // The match is about to start, so nobody new comes in, and nobody changes the teams.
    let mut late = Player::join(&server, "Late");
    let answer = late.receiver.receive().unwrap();
    assert!(matches!(answer, ServerMessage::Refused(_)));
    guest.change(LobbyChange::Team { slot: 1, team: 0 });

    let pick = |slot, commander| LobbyChange::Commander { slot, commander };
    guest.change(pick(1, Kind::Toll));
    guest.change(LobbyChange::Lock);
    guest.change(pick(1, Kind::Brood));
    host.change(pick(1, Kind::Brood));
    host.change(pick(2, Kind::Paragon));
    let lobby =
        host.lobby(|lobby| lobby.slots[1].is_locked && lobby.slots[2].commander == Kind::Paragon);
    let theirs = &lobby.slots[1];
    assert_eq!((theirs.commander, theirs.team), (Kind::Toll, 1));
    assert!(!lobby.is_playing);
    host.change(LobbyChange::Lock);
    let start = host.start();
    assert_eq!(start.setup.seats[1].commander, Kind::Toll);
    assert!(start.countdown > 2.0);

    // Everybody sees the map at once, but time stands still until the countdown is over.
    host.watch(|_, me| me.commander.is_some());
    let first = host.known.now.tick;
    let since = Instant::now();
    // What a player chooses in the meantime shows at once.
    let choice = Command::Specialize(1);
    host.sender.send(&ClientMessage::Command(choice));
    let ServerMessage::Player(me) = host.receiver.receive().unwrap() else {
        panic!("no answer");
    };
    assert_eq!((me.specialization, host.known.now.tick), (2, first));
    host.watch(|known, _| known.now.tick > first);
    assert!(since.elapsed().as_secs_f32() > start.countdown - 1.0);
}

#[test]
fn a_choice_ends_when_the_host_cancels_it_or_a_team_is_gone() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let guest = Player::join(&server, "Guest");
    host.lobby(|lobby| lobby.slots.len() == 2);
    host.change(LobbyChange::Start);
    host.lobby(|lobby| lobby.is_choosing);
    guest.change(LobbyChange::BackToLobby);
    host.change(LobbyChange::BackToLobby);
    host.lobby(|lobby| !lobby.is_choosing);
    host.change(LobbyChange::Start);
    host.lobby(|lobby| lobby.is_choosing);
    guest.sender.close();
    let lobby = host.lobby(|lobby| !lobby.is_choosing);
    assert_eq!((lobby.slots.len(), lobby.is_playing), (1, false));

    // Against bots alone, there is no limit.
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    host.change(LobbyChange::Start);
    let lobby = host.lobby(|lobby| lobby.is_choosing);
    assert_eq!(lobby.seconds_left, None);
    host.change(LobbyChange::Lock);
    host.start();
}

#[test]
fn the_host_is_the_host_again_after_a_lost_connection() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let (sender, receiver) = connect(server.address(), "Host", Room::Any).unwrap();
    let player = |sender, receiver| Player {
        sender,
        receiver,
        known: Known::default(),
        me: PlayerView::default(),
    };
    let mut host = player(sender, receiver);
    let (code, key) = loop {
        if let ServerMessage::Welcome { code, key, .. } = host.receiver.receive().unwrap() {
            break (code, key);
        }
    };
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Easy,
    });
    let mut guest = Player::join(&server, "Guest");
    host.lobby(|lobby| lobby.slots.len() == 3);
    host.change(LobbyChange::StartNow);
    guest.start();
    host.sender.close();
    guest.lobby(|lobby| lobby.slots.len() == 2);
    let back = Room::Back { code, key };
    let (sender, receiver) = connect(server.address(), "Host", back).unwrap();
    let mut host = player(sender, receiver);
    host.start();

    host.change(LobbyChange::BackToLobby);
    host.lobby(|lobby| !lobby.is_playing);
    host.change(LobbyChange::Start);
    guest.lobby(|lobby| lobby.is_choosing);
}

#[test]
fn a_match_for_a_film_goes_on_only_when_it_is_told_to() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Film");
    host.change(LobbyChange::AddBot {
        team: 1,
        skill: Skill::Hard,
    });
    host.change(LobbyChange::StartStepped);
    assert!(host.start().is_stepped);
    host.watch(|known, _| known.now.tick == 1);
    std::thread::sleep(Duration::from_millis(300));
    host.change(LobbyChange::Step(2));
    let mut seen = Vec::new();
    for _ in 0..2 {
        host.watch(|_, _| true);
        seen.push(host.known.now.tick);
    }
    assert_eq!(seen, [2, 3], "time did not stand still");
}

#[test]
fn only_the_own_team_reads_what_is_written_to_it() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut ada = Player::join(&server, "Ada");
    ada.lobby(|lobby| lobby.slots.len() == 1);
    let mut bo = Player::join(&server, "Bo");
    ada.lobby(|lobby| lobby.slots.len() == 2);
    let mut cem = Player::join(&server, "Cem");
    let lobby = ada.lobby(|lobby| lobby.slots.len() == 3);
    let teams: Vec<u8> = lobby.slots.iter().map(|slot| slot.team).collect();
    assert_eq!(teams, [0, 1, 0]);
    ada.change(LobbyChange::StartNow);
    for player in [&mut ada, &mut bo, &mut cem] {
        player.start();
    }

    let line = |by, channel, text: &str| ChatLine {
        by,
        channel,
        text: text.into(),
    };
    ada.write(Channel::Team, "  attack\n the left lane ");
    // Nobody gets a line without content.
    ada.write(Channel::All, " \n\t ");
    ada.write(Channel::All, "good luck");
    for player in [&mut ada, &mut cem] {
        let secret = line(0, Channel::Team, "attack the left lane");
        assert_eq!(player.chat(), secret);
        assert_eq!(player.chat(), line(0, Channel::All, "good luck"));
    }
    assert_eq!(bo.chat(), line(0, Channel::All, "good luck"));

    // It also works while the match stands still, and long lines are cut off.
    ada.watch(|known, _| known.now.tick > 5);
    bo.sender.send(&ClientMessage::Pause(true));
    assert!(ada.pause().is_some());
    bo.write(Channel::All, &"ä".repeat(MAX_CHAT + 50));
    assert_eq!(ada.chat().text, "ä".repeat(MAX_CHAT));
}

#[test]
fn nobody_can_flood_the_chat() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut ada = Player::join(&server, "Ada");
    ada.lobby(|lobby| lobby.slots.len() == 1);
    let mut bo = Player::join(&server, "Bo");
    ada.lobby(|lobby| lobby.slots.len() == 2);
    ada.change(LobbyChange::StartNow);
    ada.start();
    bo.start();
    for i in 0..50 {
        ada.write(Channel::All, &i.to_string());
    }
    let first: Vec<String> = (0..5).map(|_| bo.chat().text).collect();
    assert_eq!(first, ["0", "1", "2", "3", "4"]);
    // The rest is gone, and it does not keep others from writing.
    bo.write(Channel::All, "stop");
    assert_eq!(bo.chat().text, "stop");
    std::thread::sleep(Duration::from_millis(1200));
    ada.write(Channel::All, "sorry");
    assert_eq!(bo.chat().text, "sorry");
}

#[test]
fn everyone_can_stop_a_match_and_everyone_else_can_let_it_go_on() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Ada");
    host.lobby(|lobby| lobby.slots.len() == 1);
    let mut guest = Player::join(&server, "Bo");
    host.lobby(|lobby| lobby.slots.len() == 2);
    host.change(LobbyChange::StartNow);
    host.start();
    guest.start();
    host.watch(|known, _| known.now.tick > 5);
    guest.sender.send(&ClientMessage::Pause(true));
    let pause = host.pause().expect("it stands still");
    assert!(pause.by == 1 && pause.seconds.is_some_and(|left| left > 10.0));
    let tick = host.known.now.tick;
    std::thread::sleep(Duration::from_millis(400));
    host.sender.send(&ClientMessage::Pause(false));
    assert!(host.pause().is_none());
    host.watch(|_, _| true);
    assert!(host.known.now.tick <= tick + 1, "time went on");

    // Each player can do that twice.
    for _ in 0..2 {
        host.sender.send(&ClientMessage::Pause(true));
        assert!(host.pause().is_some());
        guest.sender.send(&ClientMessage::Pause(false));
        assert!(host.pause().is_none());
    }
    host.sender.send(&ClientMessage::Pause(true));
    let now = host.known.now.tick;
    host.watch(|known, _| known.now.tick > now + 15);
}
