# Internet server

A server that runs many matches at once, so that players in different places can meet. It needs no Godot and no graphics card. Everybody connects to it, and whoever creates a room gets a code for friends.

## What it needs

| | |
|---|---|
| Computing | A late 5v5 takes about 2 ms of the 33 ms per step on a fast core. Count on 4 matches per core of a small server |
| Memory | About 80 MB per match |
| Traffic | Up to 136 KB/s per player in a late 5v5, 10 to 35 KB/s in a 1v1. A full 5v5 is about 1.2 GB |
| Network | TCP port 47810 |

## Where to run it

Checked at the end of December 2026. Choose a location close to the players: distance is what they notice most.

| Hoster | Price | Notes |
|---|---|---|
| Oracle Cloud, Always Free | free | 2 ARM cores, 12 GB of memory, 10 TB of traffic per month: enough for about 8 matches at once. Needs a credit card to sign up, is sometimes sold out, and Oracle may take back servers that are idle for a week |
| Hetzner Cloud | from about 6 € a month plus VAT | 20 TB of traffic, reliable, in Germany and Finland. The cheap ones were sold out when this was checked |
| Fly.io | - | Not suitable as it is: its free plan has no address of its own for TCP, and small machines are slowed down under constant load |

## Install

With a Linux server (Ubuntu) that you reach with SSH:

```
tools/deploy_server.sh ubuntu@203.0.113.7
```

Once is enough. From then on, the server installs every release by itself, see below. Run it again only to change the number of rooms, or after changes to `tools/deploy_server.sh` or `tools/server_update.py`; the new settings then count from the next version on.

Many hosters have a firewall of their own in their web console. Open TCP port 47810 there.

To use it, tick "Another server" in the game under "Multiplayer, Online" and enter the address. The one that the game uses on its own is `SERVER` in `game/menu/online_page.gd`: a name, so that the server can move without a new version. At Cloudflare, the entry for that name has to be "DNS only", because its proxy only lets web traffic through.

### Oracle Cloud step by step

1. Sign up at oracle.com/cloud/free. The home region cannot be changed later: Frankfurt for players in Germany.
2. Compute, Instances, Create: image Ubuntu 24.04, shape `VM.Standard.A1.Flex` with 2 OCPUs and 12 GB. Add your public SSH key.
3. Networking, your virtual network, its security list: add an ingress rule for TCP from `0.0.0.0/0` to port 47810.
4. Run the command from "Install" with the public address of the instance.

## Updates

Every release updates the server, without ending a match:

1. GitHub builds the server together with the game (x86 and ARM) and lists it in `latest.json`.
2. A timer on the server reads that file every minute (`deus-ferrum-update.timer`). It downloads a higher version and checks its hash.
3. The new version starts next to the old one, as `deus-ferrum@<version>`. Once it is ready, it takes over the open port, so nobody is turned away in between.
4. The old version closes its lobbies, asks those players to restart the game, and starts no more matches. Running ones continue. Who loses the connection gets back in: the new version passes the connection on to the old one.
5. After its last match, or 5 minutes after the last victory, the old version ends and is deleted.

- If a new version does not start, the old one keeps the port, and the server tries again every minute.
- Old and new matches share the limit of rooms. If the server is full of old matches, new ones have to wait for them.
- The versions meet in `/run/deus-ferrum`, where each has a socket. `rust/net/src/handover.rs` describes what they say to each other. That must not change, because old versions have to understand it.
- **Trust:** the server runs what the releases of this repository contain, like every installed game. The hash only finds broken downloads. Whoever can publish a release there can run a program on the server, as a user without rights.

To update at once: `ssh ubuntu@203.0.113.7 sudo systemctl start deus-ferrum-update`. To stop updates: `sudo systemctl disable --now deus-ferrum-update.timer`.

## Look after it

```
tools/admin.sh ubuntu@203.0.113.7
```

This opens a page in your browser with all rooms, the players with their pings and stalls, and the load. There you can:

- **Stop new rooms**, for example before the computer restarts. Running matches continue. A new version allows them again.
- **Close a room**, which ends its match for everyone.
- **Kick** a player. A bot takes over, and the player cannot return to that match.

The page needs no password because it is only reachable from the server itself; the script goes there through SSH. Never open port 47811 to the internet.

After an update, the page also shows the matches that the old version still finishes.

The log: `ssh ubuntu@203.0.113.7 journalctl -f -u 'deus-ferrum*'`

### Find the cause of a slow game

If a player leaves a match or the match ends, the server writes one line about the connection of each player to the log:

```
room ABCDE, player 1: ping 45 ms, highest 130 ms; 3 stalls, longest 240 ms
```

- **Ping:** the average and the highest value of the match. The server measures it every 3 seconds.
- **Stalls:** how often the picture of the player stood still for 50 ms or more, because an update was late.
- **A high ping and few stalls:** the player is far away from the server.
- **Many stalls:** the connection loses data, or the server or the computer of the player is too slow. Compare the load of the server, and the values of other players in the room.
- After a lost connection, the values start again at 0. The log has one line for each connection.
- **Player:** the number is the place in the list of players. The log has no names.

### Performance data that players share

If a player agrees, the server saves one line of JSON for each of their matches. The files are in `/var/lib/deus-ferrum`, one for each day.

```
python3 tools/performance.py ubuntu@203.0.113.7 30
```

This shows the last 30 days in tables: by version, map, graphics card, system, picture settings and frame limit.

| Column | Meaning |
|---|---|
| FPS | Pictures per second in a usual moment of a usual match |
| slow ms | 99 of 100 pictures are faster than this |
| hitches/min | Pictures per minute that took longer than 50 ms |
| ping ms, stalls/min | The connection, as in the log |
| server ms, worst ms | The usual and the slowest tick of the server. A tick has 33 ms |

- **Setup:** run `tools/deploy_server.sh` once after this version is out. It gives the server a folder to save the data. Without it, the server saves nothing.
- **Another way to run the server:** add `--reports <folder>`.
- **Limits:** the server deletes files after 90 days, and saves at most 20 MB per day.
- **Promise to the players:** `game/menu/share_prompt.gd` and `site/privacy.html` say what the server saves. If you change the data or the time, change both texts. If you save more than before, ask the players again.

## Test it

```
cargo run --release -p hb-net --example crowd -- <address>:47810 <rooms> <players per team> <minutes>
```

It fills the server with matches and prints how evenly updates arrive.

## Safety

- The server decides everything; clients only send what their player wants.
- At most 16 connections per address, a limit on all connections and rooms, 5 seconds to say hello, and small limits on messages from strangers.
- A crash ends only its own room, and the service starts again on its own.
- The connection is not encrypted. Names and orders are all that travels.
