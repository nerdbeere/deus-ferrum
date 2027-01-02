# Balance: Starting Values

First guesses for playtesting, none of them tested. Rules are explained in [game-design.md](game-design.md).

## Start of a match

| Value | Amount |
|---|---:|
| Metal per player | 500 |
| Energy per player | 1,000 |
| Units | 0 |
| First contact at a choke | 45–60 s |

After the first factory, a player has 300 metal left for units.

## Core income

Per player and minute.

| Level | Metal | Energy |
|---|---:|---:|
| 1 | 480 | 1,200 |
| 2 | 660 | 1,650 |
| 3 | 840 | 2,100 |
| 4 | 1,080 | 2,700 |

## Core upgrades

Paid in metal from the team bank. **Costs are multiplied by the number of players on the team.**

| Upgrade to level | Metal track | Energy track |
|---|---:|---:|
| 2 | 250 | 200 |
| 3 | 500 | 400 |
| 4 | 900 | 700 |

Core trickle into the team bank: 60 metal per minute, multiplied by the number of players.

Cancel window after an upgrade is started: 5 s.

Pace check per player:

- With the trickle alone, metal level 2 is affordable at 4:10 and level 3 at 12:30.
- At metal level 2 with the target reclaim share, the bank gains about 154 per minute. All upgrades together cost 2,950, about 19 minutes at that rate. In a normal match a team therefore has to choose.

## Reclaim

| Value | Amount |
|---|---:|
| Wreck value | 40% of the unit's metal cost |
| Share to the team bank | 25% |
| Share to the commander | 75% |
| Wreck decay | 45 s |
| Commander wreck | 150 metal |
| Target reclaim share of a player's metal | about 30% |

Example: both sides lose units worth 1,000 metal, leaving 800 in wrecks. If the winner collects everything, 600 goes to the player and 200 to the team bank.

## Respawn

`respawn seconds = min(6 + 1.5 × match minutes, 40)`

| Minute | 0 | 5 | 10 | 15 | 20 | 23+ |
|---|---:|---:|---:|---:|---:|---:|
| Seconds | 6 | 13.5 | 21 | 28.5 | 36 | 40 |

## Buildings

| Building | Metal | Energy | Build time |
|---|---:|---:|---:|
| Factory | 200 | 400 | 15 s |
| Factory upgrade to T2 | 800 | 2,500 | 45 s |
| Large turret | 100 | 200 | 10 s |

Capturing a choke takes 10 s.

## Units

| Tier | Unit | Metal | Energy | Build time |
|---|---|---:|---:|---:|
| T1 | Bot | 5 | 10 | 1 s |
| T1 | Anti-armor | 25 | 60 | 3 s |
| T1 | Tank | 40 | 100 | 4 s |
| T1 | Artillery | 75 | 250 | 7 s |
| T2 | Flak tank | 175 | 800 | 12 s |
| T2 | Shield carrier | 350 | 1,750 | 20 s |
| T2 | Assault walker | 400 | 2,000 | 22 s |
| T2.5 | Colossus | 2,500 | 8,000 | 120 s |
| T2.5 | Hunter | 2,500 | 8,000 | 120 s |

Health, damage, range and speed are in `rust/sim/src/kinds.rs`. They are first guesses in roughly BAR's proportions.

## Vision

The duel map is 384 × 256 m, without the headlands.

| Source | Sight | Radar |
|---|---:|---:|
| Units | 35 m | – |
| Commanders | 45 m | 70 m |
| Radar tower | 40 m | 130 m |

Radar blips are off by up to 3 m. Enemies within 12 m see a hidden Shrike, and within 9 m a Stalker.

## Crowd control

| Effect | Value |
|---|---|
| Slow | half speed |
| Stun and root of giants | half the time |
| Root by a Weaver, stun by a unit of a wave, against commanders | 40% of the time |

Buildings are immune. Nobody can throw giants. Code: `rust/sim/src/control.rs`.

## Commander: Kiln

| | Cooldown | Range | Effect |
|---|---:|---:|---|
| Attack | 0.63 s, windup 0.1 s | 21 m | 292 damage |
| Q Slag Shot | 4 s | 30 m | 300 damage, burst radius 4.5 m |
| W Furnace Breath | 11 s | 11 m ahead | 420 damage per second for 3 s, half speed; 1,500 shield |
| E Hammer | 9 s | 8.5 m | 420 damage within 5 m, 0.8 s stun. With full heat: 0.6 s longer and 2.5 m larger |
| R Eruption | 45 s | 38 m | 1,580 damage within 8 m after 0.9 s, 1 s in the air, then lava for 4 s; 50% of the damage to the units of a wave |

Health 14,700, speed 7.8 m/s. Full heat (100) starts a meltdown of 6 s: attacks are twice as fast and explode.

## Commander: Barrow

| Value | Amount |
|---|---:|
| Health | 10,500 |
| Speed | 7.2 m/s |
| Attack | 228 damage, every 0.98 s, windup 0.13 s, 17 m; half of it to enemies within 2.8 m of the target |
| Full hopper | about 140 reclaimed metal |
| With a full hopper | 20% less damage taken, attacks 60% stronger |
| Each eaten metal | repairs 17 health |

| Ability | Cooldown | Values |
|---|---:|---|
| Hook | 13 s | 24 m, 340 damage |
| Scrap Wall | 14 s | 20 m, 14 m wide, only for enemies, 4 s; up to 4 s longer for up to 40% of the hopper |
| Maw | 10 s | 6 m, 420 damage; throws 13 m and stuns for 1 s after the landing |
| Avalanche | 45 s | 34 m, radius 9 m; 750 damage empty to 2,500 full, after 0.9 s; throws 7 m |

## Commander: Shrike

| Value | Amount |
|---|---:|
| Health | 11,600 |
| Speed | 8.6 m/s |
| Attack | 464 damage, every 1.33 s, windup 0.17 s, 25 m |
| Patience | full after 5 s without an attack, or 2.5 s cloaked; then three times the damage and 175 health per second |
| Cloak | after 4 calm seconds; 15% faster; enemies within 12 m see it |

| Ability | Cooldown | Values |
|---|---:|---|
| Lance | 5 s | after 0.5 s in which Shrike stands; 32 m, 3.6 m wide, 520 damage, 40% more against giants and commanders; times patience |
| Thorn Trap | 12 s | 20 m; visible to everyone in sight; ready after 0.8 s, waits for 60 s, 3 at most; 380 damage and 1.7 s root within 3 m |
| Pounce | 13 s, or none after a kill | 20 m, 485 damage within 6 m, half of the patience back |
| Verdict | 42 s | 32 m, on the closest commander or giant within 4 m of the cursor; after 1.6 s 1,200 damage plus 30% of the health already lost. Cover or 38 m distance save the victim |

## Commander: Paragon

| Value | Amount |
|---|---:|
| Health | 7,600 |
| Speed | 7.6 m/s |
| Attack | 200 damage, every 0.88 s, windup 0.12 s, 20 m |
| Full devotion | 18 allies within 16 m; a tank or artillery counts for 2, a Colossus for 6 |
| With full devotion | 35% more damage dealt, 12% less taken |
| Allies within 16 m | 10% less damage taken |

| Ability | Cooldown | Values |
|---|---:|---|
| Decree | 8 s | 32 m, 300 damage; 35% more damage taken for 5 s; units within 32 m obey |
| Wall of Light | 15 s | 12 m, 18 m wide, 4.5 s |
| Banner | 18 s | 10 m around it for 10 s: 25% faster, 50% faster fire. Return: 260 damage and 0.8 s stun within 6 m |
| Miracle | 75 s | 26 m, radius 12 m, after 1 s; units worth up to 110 metal of wrecks from the last 25 s, with 60% health |

## Commander: Tempest

| Value | Amount |
|---|---:|
| Health | 14,600 |
| Speed | 8.2 m/s |
| Attack | 470 damage, every 0.83 s, windup 0.1 s, 20 m |
| Full charge | 30 m of movement; then jumps to 7 more enemies within 9 m, 13% weaker each time. Every jump that finds nobody adds 18% to the first hit |

| Ability | Cooldown | Values |
|---|---:|---|
| Ball Lightning | 8 s | 30 m at 30 m/s; stays for 3 s; 58 damage every 0.3 s to all enemies within 6.5 m; 300 damage when it bursts. Used again: 0.6 s stun |
| Chain | 12 s | 20 m, breaks beyond 25 m; 780 damage and half speed for 1.6 s, then 1.1 s root |
| Flicker | 9 s | 16 m; 380 damage within 5 m of where it was, half a charge |
| Storm | 48 s | 34 m, radius 12 m, 6 s; 410 damage 6 times per second, but at most once per second to the same enemy (2,460 in total) |

## Commander: Toll

| Value | Amount |
|---|---:|
| Health | 14,000 |
| Speed | 6.2 m/s |
| Attack | 358 damage, every 1.78 s, windup 0.2 s, 20 m; 60% of it within 3.6 m of the target; two and a half times as much against buildings |

| Ability | Cooldown | Values |
|---|---:|---|
| Knell | 6 s | 44 m, radius 6 m, 695 damage after 1 s; 45% more in siege mode, and more with each rank of Siege |
| Peal | 14 s | 280 damage from each ring. The first throws 5 m within 11 m. The second comes 0.9 s later and stuns for 1 s within 14 m |
| Siege | 2.5 s | Starts or ends the siege mode. After 0.7 s: 38 m, 45% more damage (more with each rank), 20% less damage taken, attacks on its own, cannot move. After the end, it takes 0.4 s until Toll can walk. The start does 250 damage within 6 m |
| Last Hour | 55 s | 75 m, radius 13 m, 5 s; a shell every 0.4 s, 920 damage within 5.5 m |

## Commander: Brood

| Value | Amount |
|---|---:|
| Health | 10,600 |
| Speed | 7.4 m/s |
| Attack | 200 damage, every 0.88 s, windup 0.12 s, 18 m |
| Drones | one every 3.5 s up to 8, at most 14; beyond that they lose 12% health per second. With 14, they repair Brood by 95 health per second |
| A drone | 400 health, 11 m/s, 24 damage every 0.35 s, 12 m |

| Ability | Cooldown | Values |
|---|---:|---|
| Swarm | 6 s | 40 m; 175 damage within 6 m after 0.8 s; drones 60% faster for 3 s, back after 7 s |
| Web | 13 s | 30 m, radius 7 m, 3.5 s; half speed. Closes after 1.3 s: 260 damage, 1.4 s root |
| Infest | 10 s | 28 m, radius 6 m, 6 enemies at most; 7% of the health per second for 8 s, commanders 1.2%. Who falls meanwhile bursts with 150 damage |
| Hive | 50 s | 28 m, 9 s, a drone every 0.6 s |

## Team matches

A commander that is fair in 1v1 can be too strong or too weak in a team. So in Lanes matches with more than two players, commanders do and take more or less damage (`TeamRule` in `rust/sim/src/team_rule.rs`). 1v1, the campaign and the other modes do not have this rule. The choice of commanders shows it in team matches.

| Commander | Damage | Damage taken |
|---|---:|---:|
| Kiln | +20% | −28% |
| Barrow | −5% | −2% |
| Shrike | +18% | −13% |
| Paragon | −35% | +48% |
| Tempest | +15% | −10% |
| Toll | 0% | −14% |
| Brood | +25% | −25% |

Damage is what attacks, abilities and drones do. The waves of the player do not change.

## Bots against each other

`cargo run --release -p hb-sim --example balance -- <experiment> <matches> [seed]` lets bots play against each other. Each match has its own seed, so no match is there two times. Without that, many matches were copies, and results looked more exact than they were. Use another seed at the end to see if a result was only luck. With `RAYON_NUM_THREADS=4`, it leaves the other cores to other programs.

| Experiment | Matches | Question |
|---|---:|---|
| `duels` | 588 | Who is too strong, and against whom? Which specializations and choices? This needs about 6,000 matches |
| `levers` | 1,470 | What does 10% more health, attack, metal or power of one ability change? |
| `team-levers` | 600 | The same three against three |
| `rules` | 600 | How has the rule for team matches to change? |
| `plans` | 1,176 | Is a commander weak, or does its bot play it badly? |
| `tuned` | 700 | Are the plans of the bots in `Plan::of` better than the usual one? |
| `teams`, `pairs` | 420 | Who helps a team of three or two, and who fits together? |
| `levels` | 588 | Is a commander strong only with good players? |
| `skills` | 294 | Does the better bot win? |

`levers` and `plans` change many things at the same time and by chance. A model then tells the effects apart, so each match answers all questions.

### Results after version 0.21.0

From 2 January 2027, on Ironway. The matches of this table have seeds that no change was made with (801 to 804, rounds 903). The bots pick specializations and upgrades at random. The percentage is the chance to win against an average opponent, and version 0.21.0 is in brackets.

| Commander | 1v1 | 3v3 | Rounds, 1v1 |
|---|---:|---:|---:|
| Paragon | 56% (61%) | 55% (66%) | 45% (29%) |
| Tempest | 52% (52%) | 49% (50%) | 48% (66%) |
| Shrike | 51% (45%) | 51% (48%) | 49% (72%) |
| Kiln | 49% (55%) | 50% (53%) | 51% (46%) |
| Barrow | 48% (45%) | 48% (40%) | 56% (15%) |
| Brood | 48% (45%) | 50% (48%) | 48% (57%) |
| Toll | 46% (47%) | 47% (45%) | 52% (71%) |

| | 1v1 | 3v3 | Rounds, 1v1 |
|---|---:|---:|---:|
| Matches | 5,880 | 4,200 | 1,470 |
| Standard error, in points | 1.3 | 0.8 | 2.6 |
| Median length | 14.7 min | 14.2 min | 14.9 min |
| Length of the middle 80% | 10.5 to 19.7 min | 10.0 to 19.1 min | 11.4 to 18.6 min |

Specializations, each against the other two of the same commander (error 2):

| Commander | Unit | 1v1 | 3v3 |
|---|---|---:|---:|
| Paragon | Cherub | 68% (88%) | 48% (81%) |
|  | Templar | 40% (34%) | 53% (41%) |
|  | Seraph | 41% (21%) | 48% (25%) |
| Tempest | Coil | 50% (50%) | 49% (48%) |
|  | Thunderhead | 48% (49%) | 49% (50%) |
|  | Zephyr | 52% (51%) | 51% (52%) |
| Shrike | Stalker | 53% (43%) | 43% (41%) |
|  | Falcon | 55% (65%) | 59% (59%) |
|  | Sower | 42% (41%) | 48% (50%) |
| Kiln | Stoker | 48% (47%) | 47% (48%) |
|  | Crucible | 47% (46%) | 46% (43%) |
|  | Smith | 54% (57%) | 57% (59%) |
| Barrow | Ghoul | 60% (69%) | 51% (65%) |
|  | Gravedigger | 45% (49%) | 52% (52%) |
|  | Grapnel | 45% (32%) | 47% (33%) |
| Brood | Hatchery | 54% (50%) | 48% (50%) |
|  | Weaver | 52% (52%) | 56% (55%) |
|  | Leech | 44% (48%) | 46% (45%) |
| Toll | Bombard | 54% (49%) | 46% (48%) |
|  | Sapper | 51% (51%) | 51% (46%) |
|  | Rampart | 44% (50%) | 53% (57%) |

What stays open:

- **Some pairs are one-sided in 1v1.** Toll wins 79% against Paragon, Tempest 76% against Toll, and Paragon 73% against Kiln. On average, a pair is 13 points away from even. Before, it was 11.
- **The Cherub is still the best choice in 1v1** (68%), but not in teams (48%).
- **Easy bots cannot play Shrike:** they win 15% with this commander.
- **Rounds with more than two players** have the rule for teams. Nobody has measured them.

What 10% more of something changed in 1v1 in version 0.21.0, in wins out of 100 matches:

| Health | Attack | Q | W | E | R | Reach for wrecks | Metal |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 3.2 | 3.3 | 2.3 | 0.5 | 0.4 | 1.2 | 2.7 | 3.6 |

### Results from before version 0.17.0

These are from before the new abilities, the specializations and the army. Nobody has measured them again.

What 10% more of something changed, in wins out of 100 matches (error 1):

| | Health | Attack | Q | W | E | R | Reach for wrecks | Metal |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1v1 | 4.3 | 3.4 | 2.9 | 1.4 | 1.8 | 0.9 | 6.2 | 6.8 |
| 3v3 | 3.3 | 2.6 | 2.9 | 0.7 | 0.4 | 0.7 | 3.4 | 4.3 |

- **Income balanced 1v1:** nothing changed the result as much as metal, and the reach for wrecks changed metal.
- **Teams needed a rule of their own.** Toll won 71% in 3v3, and no single number could correct that without a loss in 1v1.
- **Both sides of the maps were fair:** the west won 48% of all duels.

### Levels of bots

All bots have the same strength and the same metal. They differ in `Habits` in `rust/sim/src/bot.rs`: reaction, overlooked dangers, error of aim, pauses, and how they spend metal. With the same commander on both sides (`skills`), Normal beats Easy in 77% of the matches, Hard beats Normal in 65%, and Hard beats Easy in 84%.

## Supporting structures

| Structure | Metal | Build time | Reach |
|---|---:|---:|---:|
| Radar tower | 60 | 6 s | 130 m |
| Turret | 100 | 8 s | 30 m |
| Repair pad | 120 | 8 s | 14 m |

## Playtest rules

Energy does not exist yet, so only metal counts.

| | Factories | Lanes |
|---|---:|---:|
| Metal at the start | 500 | 150 |
| Metal per second | 8, 11, 14 or 18 by Core level | 2 |
| Reclaimed metal for the bank of the team | 25% | none: everyone in the team gets the same part |
| Worth of a wreck | all of it | 60% of it |

Reclaiming takes 12 metal per second from each of the 5 closest wrecks. How far it reaches depends on the commander, and that is what balances them:

| Commander | Reach |
|---|---:|
| Brood | 20 m |
| Kiln | 19 m |
| Tempest | 18 m |
| Paragon | 15 m |
| Shrike | 14 m |
| Barrow | 14 m |
| Toll | 12 m, and 40% of the metal of victims further away, at once |

**Waves:** one per lane every 20 s, the first after 30 s (10 s in the campaign). They consist of bots, tanks and artillery: for 12 bots, one tank and one artillery. In a 1v1, wave number n is worth 70 + 2n + 0.08n² metal; more players per team and fewer lanes make it larger. Every 8 waves, one more tank comes with each of them. Every 15th wave brings a Colossus, and every one on a lane where the enemy has lost all bastions.

**Rounds:** the host can choose this slower pace for a match. The numbers are in `rust/sim/src/game.rs`.

- The next wave comes 12 s after the end of a fight.
- A fight ends when each team has lost three quarters of its wave.
- A fight takes at least 25 s and at most 100 s.
- The basic wave is 60% larger than the same wave without rounds.
- The Cores burn out from minute 30 on, not from minute 20 on.

In matches between bots, a wave comes every 37 to 65 s. A match takes about 13 minutes, as long as one without rounds. Without a correction, Barrow and Paragon win much less in this mode (19% and 8%), and Toll and Shrike win more (76%). So duels with rounds have a rule of their own, `TeamRule::in_rounds`. Measure it with `--example balance -- rounds`.

| Commander | Damage | Damage taken |
|---|---:|---:|
| Kiln | −4% | +4% |
| Barrow | +17% | −14% |
| Shrike | −12% | +14% |
| Paragon | +48% | −32% |
| Tempest | −12% | +14% |
| Toll | −12% | +14% |
| Brood | −15% | +17% |

### Metal in the waves

Nobody orders units. With each wave, the metal of a player turns into squads by itself:

- The own unit of the specialization comes first, then the most expensive squads.
- One squad of each kind comes before the second one of any. Metal brings at most 3 squads of a kind.
- A giant comes only if it needs at most 60% of the metal that is left.
- Metal that is not enough for a squad stays for the next wave.
- The squads go to the lane on which the team has the fewest bastions.
- Easy bots use 40% of their metal for each wave, Normal bots 65%, and Hard bots all of it, like people.

| Squad | Units | Metal per wave | From level |
|---|---:|---:|---:|
| Bots | 6 | 30 | 1 |
| Tanks | 2 | 70 | 1 |
| Artillery | 1 | 65 | 1 |
| Breaker | 1 | 160 | 3 |
| Warden | 1 | 300 | 5 |
| Colossus | 1 | 850 | 8 |

Anti-armor and Wasps come only in the campaign. Factories also build anti-armor.

The units of the saints cost 50 to 110 metal per squad, with 1 to 4 units in it, see `SQUADS` in `rust/sim/src/army.rs`.

| Giant | Made for | Values |
|---|---|---|
| Breaker | early | 5,200 health, 7 m/s, 300 damage every 1.5 s within 9 m, three times as much to buildings; half the damage from bastions |
| Warden | middle | 9,500 health, 5.6 m/s; units within 14 m take 30% less damage and repair 3% of their health per second |
| Colossus | late | 30,000 health, 3 m/s, 450 damage every 0.9 s, 28 m |

### Specializations

- One squad of the own unit comes with every wave for nothing.
- Forks are at levels 2, 4, 7 and 10. At level 2, the own unit gets better at what only it can do, or 50% more of them come for nothing.
- Choices for the whole team add up. The sum is divided by the square root of the number of players in the team.
- A change costs all choices and 60 s without own units.
- A Cherub flies behind the heaviest unit near it. It does not fly ahead of the wave. It repairs whoever lost the most health, 70 per second. A commander gets only 30% of that, because otherwise nearly all of it goes to Paragon.
- A Grapnel aims for 1 s and pulls every 7 s. Who was pulled is safe from all Grapnels for 12 s. It pulls commanders only with the choice "Big Game" from level 7.
- All numbers of the trees are in `specializations` in `rust/sim/src/tree.rs`, and those of the units in `saint_units.rs` and `kinds.rs`. The website shows them on the page of each saint.

### Strength of the waves

Every level of the team makes all units of its waves 3.5% stronger: they do more damage, and other units and bastions do less damage to them. Commanders, abilities and drones are not affected. Every level also reduces the damage that a commander takes from units by 4%, down to 56% at level 12. Bastions are not affected.

### Pause

Everyone in a match can stop it for 15 s, twice per match. Everyone else can end the pause at once. Alone against bots, the pause has no limit.

### The Sleeper

- Can be woken from minute 3 on, and again 2.5 minutes after each time, in the next passage.
- One commander needs 8 s within 7 m; each further one makes it 35% faster. An enemy commander there stops it.
- Wakes a Colossus with 35% health that joins the closest lane. Everyone in the team gets 60 metal, and the team gets 200 experience.

### Bounties and catching up

- A commander pays 100 + 20 per level of the victim, 20% more or less for each level of difference. Helpers of the last 10 s get 60% of that.
- Reclaimed metal is worth up to 60% more to the team that reclaimed less so far.
- Experience is worth 15% more per level behind the average of the enemies, up to 60%.
- Abilities do only 60% damage to everyone but commanders, so that clearing waves alone does not win.

**Wasp:** 650 health, 8.5 m/s, range 19 m, 130 damage every 1.5 s, 70% of that against light units. It flies over cliffs. Tanks, artillery and Colossi cannot hit it.

### Levels

- A team gains experience from every enemy that dies within 42 m of one of its commanders: its metal price, at most 300, or 140 + 35 per level for a commander. A fallen bastion gives 140, wherever the commanders are. Everyone in the team gets the same. With n players, each gets the experience divided by 1 + 0.7 × (n − 1).
- From level n to the next it takes 150 + 100n. The highest level is 12.
- Each level gives 7% health, 6% attack damage and one point for an ability.
- A commander starts with one point and no abilities. The first point for an ability teaches it. Each further one makes it 22% stronger and its cooldown 8% shorter.
- Q, W and E have four ranks, from levels 1, 3, 5 and 7. R has three ranks, from levels 6, 9 and 12. A player gets 12 points, and all ranks together cost 15. So each player has to choose.

### The fountain

- It lies in the middle of the sanctuary, a paved headland behind the Core: 32 m from the Core, with a radius of 18 m, in both modes with a Core. Nothing can be built there.
- Commanders start there and return there after their death. As long as they recover there and for 4 s after, they move 60% faster, so that the way to the lane is short.
- A team always sees its own fountain.
- Units of its own team recover 20% of their health per second, once nobody has hit them for 2 s. Enemies lose 15% per second.
- The way home takes 6 s without moving, casting, shooting or being hit.
- The Core itself no longer heals commanders.

### Buildings and abilities

Abilities do nothing to bastions, turrets and Cores. Attacks do, including everything that makes attacks stronger, and so do drones and the army. Factories, radar towers and repair pads can be hit by abilities.

### Levels of buildings

Outside of Lanes, every building of a player has three levels. It upgrades itself, takes as long as building it, and is out of service meanwhile.

| Building | Every level adds | Price of level 2 and 3 |
|---|---|---|
| Turret | 40% damage | 150, 200 |
| Repair pad | 50% repair | 180, 240 |
| Radar tower | 30% radar range | 90, 120 |
| Factory | 35% production speed | 300, 400 |

All of them also gain 40% health per level.

### Numbers for balancing

Every finished match is added to `matches.csv` in the folder of the game's settings: one line per player with casts and damage by ability. The example `lanes` prints the same for a match between bots.

### The end

**A broken line:** once a team has lost both bastions on one lane,

- a Colossus marches with every enemy wave on that lane, instead of every 15th wave,
- its own waves are half as big, on all lanes; the armies of the players stay,
- its bastions and its Core take twice the damage,
- the guards of its Core stay down when they fall.

80 matches 2v2 between bots (`--example siege -- 80 2`), from before version 0.17.0:

| | Before | Now |
|---|---:|---:|
| From the broken lane to the end, half of the matches | 7.9 min | 4.1 min |
| The same, 9 of 10 matches | 15.6 min | 6.4 min |
| Core stormed instead of burnt out | 18 | 49 |
| Won after losing a lane first | 7 | 4 |

With the sanctuary, measured later: 3.9 and 8.0 min, 42 stormed, 3 comebacks.

- From minute 10 on, bastions and Cores take 30% more damage per minute.
- From minute 20 on, the Cores burn out: they lose 0.18% of their health per second, as much again for each lost bastion on a lane, and half as much for the team that reclaimed less.

| Building | Health | Range | Damage per second |
|---|---:|---:|---:|
| Core | 40,000 | – | – |
| Bastion | 24,000 | 30 m | 435 against units |
| Factory | 5,000 | – | – |

**Bastions follow the rules of towers in League of Legends:**

- Their shots never miss, and go over walls.
- They choose the closest of the most important targets: first giants, tanks and artillery, then other units, then commanders, then buildings. They stay with it until it is dead or out of reach.
- A commander that hurts an enemy commander within 56 m of a bastion becomes its target at once, unless it already shoots at a commander.
- A shot does 480 damage to units, 720 to giants and 1,150 to commanders, every 1.1 s. For commanders, this grows with their level like their health. 75% of 480 also hits every unit within 4.2 m of the target.
- Every further shot at commanders and giants does 40% of the first one more, up to three times as much. This ends 5 s after the last one.
- Alone, a commander at full health falls after five or six shots.

**Units of a wave follow the rules of minions:**

- They stay with the unit they attack until it is dead or out of range.
- They choose the closest enemy unit; those that attack a commander seem 40% closer. Then buildings, then drones, and commanders last, and only up to 2.5 m beyond their range.
- A commander that attacks an enemy commander, even once, becomes the target of all enemy units within 24 m of the victim that are at most 6 m out of range. This ends 3 s after its last attack. Aimed abilities do not count for units, but do for bastions.
- Commanders stay with their target, too, until the player chooses another one.

The two at the Core return 2 minutes after their fall, each on its own, but not while enemies are within 26 m. Once their team has lost a lane, they do not return any more.

## Limits

| Limit | 1v1 | 5v5 |
|---|---:|---:|
| Units per player | 1,000 | 500 |
| Units on the map | 2,000 | 5,000 |
| Giants alive per team | 1 | 2 |

The unit limits are ceilings. Typical matches will have fewer units, because mixed armies cost far more per unit than bots.

## Pace targets

| Event | Target |
|---|---|
| First contact | before 1:00 |
| First T2 factory | 4–5 min |
| First giant | 10–12 min |
| End of match | 15–20 min |
