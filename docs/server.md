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

## Install and update

With a Linux server (Ubuntu) that you reach with SSH:

```
tools/deploy_server.sh ubuntu@203.0.113.7
```

It builds with Docker on your computer. Without Docker, the server builds it itself: 3 minutes the first time on a small one, half a minute later, and 1 GB of its disk in `~/.deus-ferrum-build`, which can be deleted at any time.

The same command installs updates. It ends running matches. **Do this with every release:** only equal versions play together.

Many hosters have a firewall of their own in their web console. Open TCP port 47810 there.

To use it, tick "Another server" in the game under "Play online" and enter the address. The one that the game uses on its own is `SERVER` in `game/menu/online_page.gd`: a name, so that the server can move without a new version. At Cloudflare, the entry for that name has to be "DNS only", because its proxy only lets web traffic through.

### Oracle Cloud step by step

1. Sign up at oracle.com/cloud/free. The home region cannot be changed later: Frankfurt for players in Germany.
2. Compute, Instances, Create: image Ubuntu 24.04, shape `VM.Standard.A1.Flex` with 2 OCPUs and 12 GB. Add your public SSH key.
3. Networking, your virtual network, its security list: add an ingress rule for TCP from `0.0.0.0/0` to port 47810.
4. Run the command from "Install and update" with the public address of the instance.

## Look after it

```
tools/admin.sh ubuntu@203.0.113.7
```

This opens a page in your browser with all rooms, the players with their pings, and the load. There you can:

- **Stop new rooms** before an update. Running matches continue; update when they are over.
- **Close a room**, which ends its match for everyone.
- **Kick** a player. A bot takes over, and the player cannot return to that match.

The page needs no password because it is only reachable from the server itself; the script goes there through SSH. Never open port 47811 to the internet.

The log: `ssh ubuntu@203.0.113.7 journalctl -fu deus-ferrum`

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
