use hb_net::{ClientMessage, Lobby, LobbyChange, Receiver, Search, Sender, Server, ServerMessage};
use hb_net::{Playout, Room, Start, connect};
use hb_sim::view::{Known, PlayerView};
use hb_sim::{Command, DT, Gifts, Kind, Mission, MissionId, Mode, Skill};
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
    guest.change(LobbyChange::Start);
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
    host.change(LobbyChange::Start);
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
    // The first wave arrives everywhere.
    host.watch(|known, _| known.units.iter().any(|unit| unit.kind == Kind::Bot));

    // When the guest leaves, the match goes on.
    guest.sender.close();
    host.lobby(|lobby| lobby.slots.len() == 3);
    let tick = host.known.now.tick;
    host.watch(|known, _| known.now.tick > tick + 30);
    host.change(LobbyChange::BackToLobby);
    host.lobby(|lobby| !lobby.is_playing);
}

#[test]
fn a_mission_starts_with_its_own_rules() {
    let server = Server::start(false, Mode::Lanes).unwrap();
    let mut host = Player::join(&server, "Host");
    let mission = Mission {
        id: MissionId::Night,
        gifts: Gifts(1),
    };
    host.change(LobbyChange::Commander {
        slot: 0,
        commander: Kind::Toll,
    });
    host.change(LobbyChange::Mission(mission));
    host.lobby(|lobby| lobby.mission == Some(mission));
    host.change(LobbyChange::Start);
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
    host.change(LobbyChange::Start);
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
        let (due, delay) = playout.arrived(tick, start + arrival);
        let shown = due + Duration::from_secs_f32(delay);
        assert!(shown + Duration::from_micros(100) >= start + arrival);
        if tick > 100 {
            let step = (shown - last).as_secs_f32();
            assert!((step - DT).abs() < 0.004, "{step} s between two updates");
        }
        last = shown;
    }
}
