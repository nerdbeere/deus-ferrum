# Technical Decisions

Supports the rules in [game-design.md](game-design.md).

**Current focus:** playtests. Two modes and three maps can be played over LAN, with bots for empty places.

## Constraints

- Engine: Godot
- 5,000 units on the map, individually controllable
- LAN play first, internet play later without a rewrite

## Architecture

| Part | Responsibility |
|---|---|
| Simulation library (Rust, loaded through GDExtension) | All game rules, movement, combat, economy |
| Godot client | Rendering, camera, input, UI, sound |

- The simulation does not depend on Godot, so it can also run headless as a dedicated server.
- Units are entries in data arrays. There is no Godot node, physics body or script per unit.
- The simulation runs at a fixed 30 ticks per second on its own thread, so neither side waits for the other. Decisions, targeting and neighbor search use all CPU cores; their results are applied in a fixed order, so a run stays reproducible.
- **Cost of a tick:** a battle with 5,000 units usually needs about 6 ms of the 33 ms on an M4 Pro, and up to 43 ms in the worst tick. Measured with the scenario `battle` on 31 December 2026. The website shows the usual value.
- **Rendering:** GPU instancing per unit type. Units are uploaded once per tick; the shader interpolates and animates them in between, so the processor needs hardly more time per frame for more units.
- **Culling:** units without joints are only uploaded if they are in the picture or close to it. If the camera moves further than that before the next tick, `WorldView.upload` uploads them again at once. Units with joints are few, and are always uploaded.
- **Renderer:** Godot's Mobile renderer. On an M4 Pro at 3840 × 1600 it needs less than half the GPU time of Forward+ for the same picture, and 4× MSAA is nearly free.
- **Frame rate:** VSync is off. The game starts in fullscreen; F11 switches. macOS limits windowed games to the monitor's refresh rate, and sometimes does so in fullscreen as well.

### Code

| Path | Content |
|---|---|
| `rust/sim` | Simulation library. `game.rs` holds the match rules, `economy.rs` metal and factories, `maps.rs` the maps, `bot.rs` the computer player, `view.rs` what a team may know |
| `rust/net` | Server, client, LAN search and messages |
| `rust/godot` | Binding for Godot: `Session` (menu, lobby, connection) and `GameSim` (a running match) |
| `game` | `main` switches between `menu` and `match`; `hud`, `units`, `world` and `shaders` belong to the match; `ui` holds fonts and colors |

After changing Rust code, run `cargo build` in `rust`. Tests: `cargo test`. While you work on one thing, run only its tests, for example `cargo test -p hb-sim --test all barrow::`. Network traffic: `cargo run --release -p hb-net --example traffic`.

### Benchmarks

- **Server:** `cargo run --release -p hb-net --example bench` measures each tick of five scenarios, and what the time was for. Add a name (`battle`, `march`, `lanes`, `rts` or `steer`) to run only one. In `steer`, ten people hold the mouse button and send 30 orders per second each. Bots do not show that cost.
- **Checksum:** the benchmark also prints the exact state of all units as one number, and a second one for all updates that the server sends. If you only make the simulation faster, these numbers must not change. If they change, find out why.
- **Busy computer:** if other programs run, compare cycles instead of time: `RAYON_NUM_THREADS=1 /usr/bin/time -l <benchmark>` on macOS.
- **Client:** `tools/bench.gd` measures frames in a battle with 5,000 units. The start of the file has the command. With `parts`, it shows what each part of the picture costs.
- Compare two versions on the same computer, one directly after the other. Other programs change the result.

### Interface

- `game/ui/style.gd` has the colors, fonts and boxes. `game/ui/motion.gd` has the movements. Use both, so that all screens look and move alike.
- `game/ui/iron_box.gd` draws each plate, card and button as cracked iron. `Style.box`, `Style.panel` and `Style.chosen` make one. Do not use `StyleBoxFlat`. `heat` sets how much the embers in its cracks glow. `Style.draw_channel` and `Style.draw_flow` draw a bar.
- `tools/make_iron.gd` makes the texture of the iron and of its embers, for the game and for the website. In `site/style.css`, one rule gives this iron to all plates.
- `Motion` moves `offset_transform_*` of a control, never its position. So it also works inside of containers.
- A movement never blocks the input. If something interrupts a movement, the control must still end at its place.
- `tools/ui_tour.gd` opens each screen of the real game and saves a picture, or a strip of pictures of its first second. Use it after each change of the interface, in English and German.

### Playing on several computers

All need the same version, so the easiest way is the published one: see the README. The host refuses players with another version.

### Releases and updates

- `tools/release.sh 0.3.0` runs all tests, sets the version in `project.godot`, `rust/Cargo.toml` and both changelogs, and pushes a tag. GitHub Actions (`.github/workflows/release.yml`) only builds for macOS and Windows and publishes both with the changelog. No tests run on GitHub, to save its minutes: run `cargo test`, `cargo fmt --check` and `cargo clippy` before pushing.
- After the release is public, the job `discord` posts the version and its English changelog to our Discord server, see `tools/discord.py`. It needs the secret `DISCORD_WEBHOOK` in the GitHub repository. If the job fails, the release stays public. Correct the cause, then run only this job again.
- `game/updater.gd` reads `latest.json` of the newest release at the start, downloads the new version in the background and checks its hash. It is installed on "Restart to update" or when the game is closed. If the swap fails, the old version stays.
- `tools/update_test.py` installs a build, offers it an update and checks that it replaces itself. Run it on macOS and Windows after changing `game/updater.gd` or the export.
- `site/` is the website. `tools/website.sh` puts it together and publishes it to the branch `gh-pages`; a release does this too. The page asks GitHub for the newest version. Parts with `data-since` are marked until that version is out.
  - **Written pages:** `site/index.html`, `site/lore.html`, `site/technology.html` and `site/privacy.html`. The first two lines are the title and the description. `<!-- name -->` is a part that `tools/website.py` fills in. `tools/pages.py` adds the menu and the footer.
  - **Moving pictures:** each scene has transparent layers. `site/site.js` measures the scroll position, and `site/style.css` moves the layers. `tools/make_website_pictures.gd` makes the layers and the portraits from the models of the game. If the models change, run it again.
  - **Unit database:** the address contains the filter, the order and the units to compare. So a player can share a comparison.
  - **Demo:** `site/swarm.js` shows a flow field on the page about the technology. It is not the code of the game.
  - **Commanders and units:** `tools/pages.py` makes their pages. Numbers come from the simulation (`cargo run -p hb-sim --example catalog`), names and texts from `commanders.gd` and `hud.gd`. What only the website says is in `site/texts.json`. A new unit or commander needs an entry there, or the release stops before anything is published.
  - **Numbers of an ability** are listed in `FACTS`, next to the constants in the file of its commander.
  - Between two releases, the website keeps the numbers of the published version and their German texts. It reads them from its own `data/catalog.json`.
  - **Films and pictures:** `tools/media.py` makes them, cuts them and puts them in `build/media`. `tools/cinema.gd` films staged scenes picture by picture: the opening, the army and each saint. `tools/film.gd` films places and battles in the real game. For a film, the server waits for each picture (`LobbyChange::StartStepped`), so a slow picture does not make the match jump. In a film that repeats, all that moves is back at its start at the end. This happens on its own when models, shaders or scenery changed. It takes about 7 minutes, and needs Godot, ffmpeg and cwebp. They are only kept on `gh-pages`.
  - To look at it: `python3 tools/media.py && python3 tools/website.py build/site && python3 -m http.server --directory build/site`.
- `tools/build_mac.sh` builds the macOS app on this computer.
- The apps are not registered with Apple or Microsoft, so both systems warn at the first start. Avoiding that needs a paid developer account.

### Movement

- **Paths:** one flow field per destination and unit size, shared by the whole group. Short moves only solve the part of the map they need. A Lanes match solves the paths of its waves before the first wave, one in each tick, and keeps them.
- **Clear way:** a unit that can see its destination walks straight to it. The path of a single unit is only solved when it needs a way around something, because a player who steers sends 30 orders per second.
- **Formation:** a group lines up in rows facing its direction of travel, with tanks in front and artillery behind. Every unit gets its own place.
- **Arrival:** in a crowd, a unit that no longer makes progress settles where it is.
- **Passing:** units sidestep oncoming traffic to their right, so opposing groups form lanes.
- **Contact:** idle allies make way and walk back afterwards. Idle enemies hold their ground unless the unit pushing them is much heavier, and so does an idle commander.
- **Obstacles:** placing or removing a building updates the map and all active paths at once.

- **Fighting:** a unit whose shots are blocked by allies several times in a row walks around them.
- **Congestion:** places where units are stuck cost extra, and the paths of large groups are solved again regularly, as far as their units need them. Armies therefore spread over both chokes once one is jammed.

### Commanders and map

- `rust/sim/src/hero.rs` holds what commanders share, Kiln's abilities and structures; every other commander has a file with its name. `status.rs` holds what they do to ordinary units for a while. Each commander is a unit kind of its own. Their models are in `game/units/saints`, see below; names, texts and symbols in `game/units/commanders.gd`.
- Previews of abilities, areas and building sites are drawn by the terrain shader, so they follow the ground exactly.
- **Effects of abilities:** `game/shaders/spells` has two files for each saint. `<name>_ground.gdshaderinc` draws on the ground, for `zone.gdshader`. `<name>_pieces.gdshaderinc` moves the pieces, for `spell.gdshader`.
  - `colors.gdshaderinc` has the colors, `ground.gdshaderinc` and `pieces.gdshaderinc` have what all of them use. `ground.gdshaderinc` reads the patterns of the terrain, so it knows where the real cracks are.
  - `Motion` in `rust/godot/src/snapshot.rs` says what the pieces do. `spell` and `zones` in the same file give each effect and each area its motion. The numbers in `colors.gdshaderinc` must be the same.
  - One effect has 36 blocks, 6 clouds of dust and a flash. They are one mesh, `EffectMeshes.spell`.
- `rust/sim/src/maps.rs` describes each map as a landscape of cliffs, water, forests and roads. The simulation, the terrain colors and the placement of plants all use it.
- `game/world/salvage.gd` builds ruins, relics and scrap from the metals of the saints, with torn rims, clamps, wounds and chains. `scenery.gdshader` wears them. Use it for everything new on the map.
- **Husks:** `game/units/husk_mesh.gd` breaks the model of each kind into pieces and lays them flat, so a new unit needs no extra model. `SnapshotMaker::husks` remembers which unit died where. The server does not know about husks, only about the metal of wrecks. `husk.gdshader` lets the pieces fall and the embers go out.
- The values of `noise.res` are spread evenly from 0 to 1. So `smoothstep(0.1, 0.0, noise)` covers less than 10% of a surface.
- When testing, use a small window or run headless, never fullscreen.

### Interface and sound

- `game/settings.gd` holds all settings with their defaults, and the keys. Code asks for actions such as `attack`, never for keys.
- The interface and the website are in English and German. [translation.md](translation.md) tells how to add texts and languages.
- `game/ui/splash.gd` is the opening. It starts with exactly what the engine shows while loading (`boot.png`, made by `tools/make_boot_picture.gd`), so nothing jumps. A narrator then speaks over pictures, with subtitles. `STORY` has the times.
- `game/ui/forged.gd` shows the logo with embers that flicker. `tools/make_logo.py` makes the pictures of the logo.
- `game/units/commanders.gd` holds name, crest, abilities and texts of each commander for the interface.
- **Experiments:** parts that are not finished have a setting in `experiments/` in `game/settings.gd`, which is off at first, and a switch in the settings under "Experiments".
- `game/campaign` is the campaign, one of these experiments. A mission is a match on the own server with a `Mission` in its `Setup`. [campaign.md](campaign.md) lists the parts.
- `rust/godot/src/snapshot.rs` makes the smoke, the recoil and the rockets of a salvo from what the server sends. They change nothing in the match. One shot of an artillery is shown as five rockets. The simulation knows only one.
- `rust/godot/src/attacks.rs` shows the attacks of commanders: the flash at the barrel, the shot and the hit. A shot that follows its target hits one tick after it has arrived. Thus everybody sees it arrive.
- The time between two attacks starts with the windup, see `Kind::attack_windup`. A windup that is cancelled costs no time.
- After the start by the host, `Lobby::is_choosing` is true until all people have locked in a commander, or until the time is over. Then the server makes one step, so that everybody sees the map, and waits for the countdown.
- The menu shows `game/menu/war_scene.gd`. Its units never get new places: `alpha` of their shader moves them along one period of the pattern.
- Common units have two meshes, and `UnitMeshes.build` makes both with the same code. They have no joints. They have no faces that look down, because the camera never sees them.
  - **Close:** up to `DETAIL_UNTIL` in `game/match.gd`, a unit shows all its detail. The limits are 200 triangles (drone), 800 (bot, anti-armor, Wasp) and 1,800 (tank, artillery).
  - **Far:** thousands of units are on the screen, so the limits are 250 triangles (bot, drone), 300 (anti-armor, Wasp) and 700 (tank, artillery). Keep the shape and the colors the same as in the close mesh. Otherwise players see the change.
- Giants and buildings are few, so they have one mesh, with at most 5,500 triangles.
- Saints have one mesh with at most 15,000 triangles. `tools/saints/<name>.gd` builds it from boxes and prisms with `game/low_poly.gd`. That takes more than a second for all of them, so the game loads finished files from `game/units/saints`.
  - If you change a file in `tools/saints`, run `godot --path . --windowed --script tools/make_saints.gd -- kiln`. Without a name, it makes all saints. It does not work headless.
  - `<name>_shadow.res` is the same shape with fewer corners and without colors. Only it casts the shadow.
  - `game/shaders/saints/<name>.gdshader` has the colors of a saint, and `<name>.gdshaderinc` has its surface.
- All surfaces take random numbers from `game/shaders/noise.res`, a small 3D texture. To calculate them for each pixel is about three times as slow.
- `unit.gdshader` draws thousands of units. Each pixel reads the texture at most twice. Add no value that goes from the corners to the pixels, and no table that each corner reads.
- `UnitMeshes.OF_SAINT` says which units have the second color and the ember of a saint. `SECOND` and `EMBER` in `paint.gdshaderinc` have these colors. They need no material of their own, so they cost no draw call.
- `UnitMeshes.build_shadow` makes a simple shape for each common unit, and only this shape casts a shadow. If you change a model, change its shadow too. Before this, the shadows were a fifth of the time of the graphics card.
- Do not use `discard` in `unit.gdshader`. It makes each frame of a large battle about 5% slower.
- `tools/make_sounds.py` computes all sounds. The sounds of a commander have its name, `kiln_shot` and `kiln_1` to `kiln_4`; a new commander needs all five. A sound can have more versions with the endings `_2` and `_3`. The music and all voices come from ElevenLabs, and `tools/make_voices.py` adds the effects for the saints. [soundtrack.md](soundtrack.md) has the rights and the rules for new pieces and lines. `game/audio/saint_voice.gd` has the lines of the saints and shows them. `game/audio/sounds.gd` plays them: of the same sound, only the one closest to the middle of the screen in each tick.
- The interface is laid out for 1600 × 900 and grows with the screen.
- The finished game starts in fullscreen (`window/size/mode.template`). For tests, start Godot with `--windowed --audio-driver Dummy ... -- --windowed`: the part after `--` keeps the saved setting from switching to fullscreen.

### Projectiles

- Projectiles are entries in data arrays, like units. Each tick checks the whole stretch flown, with height, so fast shots cannot skip a target.
- Dense armies block most of their own fire. In the 5,000-unit battle, 100 to 250 shots are in the air at once.
- A flight is fully determined when the shot is fired, so the network will only have to send the shot.

### Vision

- Per team, a grid of 4 m cells stores what is in sight and on radar. It is updated 10 times per second.
- Which cells see each other is computed once per map and again near a new building. An update only merges these lists.
- `rust/sim/src/view.rs` is the only place that decides what a team may know. It runs on the server, so hidden units are never sent.
- Units only target what their team sees. Artillery may also fire at radar contacts.

### Strategic zoom

- Icons are one textured square per unit, sized in pixels by the shader. The pictures are our own, in `game/icons.svg`.
- Models fade to icons between 95 and 115 m of camera distance. Beyond that, models and shadows are not drawn at all.

### Order of work

1. ~~Movement: use of both chokes~~ done
2. ~~Strategic zoom icons~~ done
3. ~~Combat with simulated projectiles~~ done, numbers not balanced
4. ~~Fog of war and radar~~ done
5. ~~Metal, reclaim, factories, Core upgrades~~ done; energy is missing
6. ~~LAN play, lobby, bots, two modes~~ done

## Networking

The host is authoritative: clients send commands and receive state.

- **One path for all:** the server is a thread that every player connects to over TCP, including the host and those who play alone. The network code is therefore always in use.
- **LAN:** one player hosts from the normal game client (port 47810, TCP and UDP). Other players find the match in their menu or enter the address.
- **Internet:** a dedicated server without Godot runs many rooms, each a hall with its own thread. It installs every release by itself and lets the old version finish its matches. See [server.md](server.md).
- **Fog of war:** units a player cannot see are not sent to that player. In LAN play the host's machine still knows everything.
- **No prediction in the first version:** click-to-move tolerates some delay. This is reviewed when internet play is added.
- **Updates:** 30 per second. Units are only sent when something about them changed.
- **Packing:** `net/src/pack.rs` sends how units differ from moving on as before, and compresses that with one zstd stream per team and match. A late 5v5 with 2,000 units takes 136 KB/s per client instead of 755.
- **Uneven connections:** the client measures how late updates arrive and shows them that much later, at an even pace.
- **Leaving:** a bot takes over. A client that lost the connection returns on its own within a minute and gets its commander back.
- **Chat:** the server sends a line only to the people who may read it. Thus the other team never gets a line of the team chat. A player can write five lines at once, and then one line each second. The server drops the rest and saves nothing. The settings for both chats are only in the client, see `game/hud/chat.gd`.
- **Pings:** every 3 seconds, so that both sides notice a dead connection. Each ping tells the client how long the previous one took.
- **Stalls:** `Playout` in `rust/net/src/client.rs` notices if an update is so late that the picture stands still for 50 ms or more. The client counts these stalls and reports them to the server. [server.md](server.md) tells how to read the values.
- **Performance data:** `game/performance_recorder.gd` measures the pictures of a match. If the player agrees, it sends a summary to our server every 30 seconds. The server keeps the last one in memory, and `rust/net/src/performance.rs` saves it when the player leaves or the match ends. Matches on other servers share nothing.
- **Testing:** networked builds are tested with about 80 ms of artificial delay and packet loss from the start.

## Using Beyond All Reason as a reference

The release model is undecided, so nothing is copied from BAR.

- **Code and unit definitions** are GPL-2.0-or-later. We study the ideas and write our own.
- **Art and audio** are licensed per file, and much of it may not be used outside BAR. That includes all recorded unit icons checked so far. We make our own, and only follow the same icon rules (shape, symbol, tier mark).
- **Maps** have separate licenses that have not been checked. We use layout principles only.

## First prototype

1v1 on one machine against a basic AI:

1. One map with two Cores and two chokes
2. Commander with right-click movement, main gun, Shockwave (Q) and respawn
3. Core income, reclaim, team bank and both upgrade tracks
4. Factories and turrets that construct themselves; queue, repeat and rally points
5. The four T1 units
6. Stress test with 5,000 fighting units

It has to answer two questions:

- Is fighting over the chokes with the commander fun?
- Do 5,000 units run smoothly with this architecture?

It is built in the [order of work](#order-of-work) above. T2, giants and 5v5 follow after LAN play.
