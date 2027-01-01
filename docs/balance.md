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

Radar blips are off by up to 3 m. A cloaked unit is revealed within 8 m of an enemy.

## Commander: Kiln

| | Cooldown | Range | Effect |
|---|---:|---:|---|
| Attack | 0.63 s, windup 0.1 s | 21 m | 235 damage |
| Q Slag Shot | 4 s | 30 m | 300 damage, burst radius 4.5 m |
| W Stoke | 12 s | 15 m around | 3,000 shield; allies move 25% and fire 50% faster for 5 s |
| E Piston Dash | 7 s | 14 m | 320 damage |
| R Eruption | 45 s | 38 m | 1,580 damage within 8 m after 0.9 s, then lava for 4 s; 50% of the damage to the units of a wave |

Full heat (100) starts a meltdown of 6 s: attacks are twice as fast and explode.

## Commander: Barrow

| Value | Amount |
|---|---:|
| Health | 9,200 |
| Speed | 7.2 m/s |
| Attack | 240 damage, every 0.98 s, windup 0.13 s, 17 m; half of it to enemies within 2.8 m of the target |
| Full hopper | about 140 reclaimed metal |
| With a full hopper | 20% less damage taken, attacks 60% stronger |

| Ability | Cooldown | Values |
|---|---:|---|
| Hook | 9 s | 24 m, 345 damage |
| Devour | 14 s | 12 m, up to 50 metal; repairs 545 + 11 per metal; allies take 30% less damage for 5 s |
| Stampede | 11 s | 3 s at 175% speed; 210 damage every 0.3 s within 4.6 m |
| Avalanche | 45 s | 34 m, radius 9 m; 760 damage empty to 3,250 full, after 0.9 s |

## Commander: Shrike

| Value | Amount |
|---|---:|
| Health | 11,300 |
| Speed | 8.6 m/s |
| Attack | 450 damage, every 1.33 s, windup 0.17 s, 25 m |
| Patience | full after 5 s without an attack, or 2.5 s cloaked; then three times the damage and 175 health per second |

| Ability | Cooldown | Values |
|---|---:|---|
| Lance | 5 s | after 0.5 s in which Shrike stands; 32 m, 3.6 m wide, 520 damage, 40% more against giants and commanders; times patience |
| Call of the Hunt | 14 s | hidden for 6 s and 30% faster; allies within 14 m move 25% and fire 50% faster for 4 s, and run for the first 2 s |
| Pounce | 11 s | 20 m, 485 damage within 6 m, half of the patience back |
| Verdict | 42 s | 32 m, on the closest commander or giant within 4 m of the cursor; after 1.6 s 1,200 damage plus 30% of the health already lost. Cover or 38 m distance save the victim |

## Commander: Paragon

| Value | Amount |
|---|---:|
| Health | 8,700 |
| Speed | 7.6 m/s |
| Attack | 225 damage, every 0.88 s, windup 0.12 s, 20 m |
| Full devotion | 18 allies within 16 m; a tank or artillery counts for 2, a Colossus for 6 |
| With full devotion | 50% more damage dealt, 22% less taken |
| Allies within 16 m | 15% less damage taken |

| Ability | Cooldown | Values |
|---|---:|---|
| Decree | 7 s | 32 m, 260 damage; 35% more damage taken for 5 s |
| Shield Wall | 15 s | 15 m, 55% less damage taken for 4 s |
| Advance | 10 s | 13 m, 175 damage; allies within 16 m 60% faster for 3.5 s |
| Miracle | 75 s | 26 m, radius 12 m, after 1 s; units worth up to 130 metal of wrecks from the last 25 s, with 60% health |

## Commander: Tempest

| Value | Amount |
|---|---:|
| Health | 13,600 |
| Speed | 8.2 m/s |
| Attack | 385 damage, every 0.83 s, windup 0.1 s, 20 m |
| Full charge | 30 m of movement; then jumps to 7 more enemies within 9 m, 13% weaker each time. Every jump that finds nobody adds 18% to the first hit |

| Ability | Cooldown | Values |
|---|---:|---|
| Ball Lightning | 7 s | 30 m at 30 m/s; stays for 3 s; 50 damage every 0.3 s to all enemies within 6.5 m |
| Static Field | 13 s | 11 m, 295 damage, half speed for 3 s; a shield of 2,850 for 4 s; allies move 25% and fire 50% faster for 4 s |
| Flicker | 9 s | 16 m; 295 damage within 5 m of where it was, half a charge |
| Storm | 48 s | 34 m, radius 12 m, 6 s; 405 damage 6 times per second, but at most once per second to the same enemy (2,430 in total) |

## Commander: Toll

| Value | Amount |
|---|---:|
| Health | 11,300 |
| Speed | 6.2 m/s |
| Attack | 380 damage, every 1.78 s, windup 0.2 s, 20 m; 60% of it within 3.6 m of the target; two and a half times as much against buildings |

| Ability | Cooldown | Values |
|---|---:|---|
| Knell | 6 s | 44 m, radius 6 m, 720 damage after 1 s; 45% more in siege mode, and more with each rank of Siege |
| Peal | 12 s | 13 m, 270 damage, half speed for 2 s; allies take 30% less damage for 5 s |
| Siege | 2.5 s | Starts or ends the siege mode. After 0.7 s: 38 m, 45% more damage (more with each rank), 20% less damage taken, attacks on its own, cannot move. After the end, it takes 0.4 s until Toll can walk. The start does 250 damage within 6 m |
| Last Hour | 55 s | 75 m, radius 13 m, 5 s; a shell every 0.4 s, 890 damage within 5.5 m |

## Commander: Brood

| Value | Amount |
|---|---:|
| Health | 7,200 |
| Speed | 7.4 m/s |
| Attack | 175 damage, every 0.88 s, windup 0.12 s, 18 m |
| Drones | one every 3.5 s up to 8, at most 14; beyond that they lose 12% health per second. With 14, they repair Brood by 95 health per second |
| A drone | 400 health, 11 m/s, 24 damage every 0.35 s, 12 m |

| Ability | Cooldown | Values |
|---|---:|---|
| Swarm | 6 s | 40 m; 145 damage within 6 m after 0.8 s; drones 60% faster for 3 s, back after 7 s |
| Clutch | 14 s | 5 drones; allies within 14 m regain 3% of their health per second for 5 s, commanders 1% |
| Skitter | 10 s | 15 m, 205 damage within 3.5 m |
| Hive | 50 s | 28 m, 9 s, a drone every 0.6 s |

## Team matches

A commander that is fair in 1v1 can be too strong or too weak in a team. So in Lanes matches with more than two players, commanders do and take more or less damage (`TeamRule` in `rust/sim/src/team_rule.rs`). 1v1, the campaign and the other modes do not have this rule. The choice of commanders shows it in team matches.

| Commander | Damage | Damage taken |
|---|---:|---:|
| Toll | −20% | |
| Shrike | +15% | −10% |
| Tempest | +8% | −5% |
| Brood | +25% | −25% |

Damage is what attacks, abilities and drones do. The waves of the player do not change.

## Bots against each other

`cargo run --release -p hb-sim --example balance -- <experiment> <matches> [seed]` lets bots play against each other. Each match has its own seed, so no match is there two times. Without that, many matches were copies, and results looked more exact than they were. Use another seed at the end to see if a result was only luck. With `RAYON_NUM_THREADS=4`, it leaves the other cores to other programs.

| Experiment | Matches | Question |
|---|---:|---|
| `duels` | 588 | Who is too strong, against whom, and on which map? |
| `levers` | 1,470 | What does 10% more health, attack, metal or power of one ability change? |
| `team-levers` | 600 | The same three against three |
| `rules` | 600 | How has the rule for team matches to change? |
| `plans` | 1,176 | Is a commander weak, or does its bot play it badly? |
| `tuned` | 700 | Are the plans of the bots in `Plan::of` better than the usual one? |
| `teams`, `pairs` | 420 | Who helps a team of three or two, and who fits together? |
| `levels` | 588 | Is a commander strong only with good players? |
| `skills` | 294 | Does the better bot win? |

`levers` and `plans` change many things at the same time and by chance. A model then tells the effects apart, so each match answers all questions.

Chance against the average of the other commanders, with the lane upgrades, the experimentals and the faster attacks. "1v1" is 1,176 duels, half of them before the last small change to Toll and Brood. The maps are from 588 of them. "3v3" is 420 matches in which Toll still did 25% less damage. In 19 of 20 cases, the real value is not more than 6 points away in 1v1 and in 3v3, and up to 14 for one map.

| Commander | 1v1 | Ironway | Twin Rivers | Twin Chokes | 3v3 |
|---|---:|---:|---:|---:|---:|
| Tempest | 53% | 50% | 58% | 46% | 48% |
| Paragon | 53% | 65% | 42% | 46% | 52% |
| Kiln | 52% | 54% | 46% | 52% | 58% |
| Barrow | 51% | 46% | 62% | 60% | 46% |
| Shrike | 49% | 27% | 56% | 48% | 50% |
| Brood | 48% | 40% | 60% | 62% | 56% |
| Toll | 43% | 69% | 25% | 35% | 41% |

The following tables and findings are from before the lane upgrades. They still show what matters, but the numbers have to be measured again.

What 10% more of something changes, in wins out of 100 matches (error 1):

| | Health | Attack | Q | W | E | R | Reach for wrecks | Metal |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 1v1 | 4.3 | 3.4 | 2.9 | 1.4 | 1.8 | 0.9 | 6.2 | 6.8 |
| 3v3 | 3.3 | 2.6 | 2.9 | 0.7 | 0.4 | 0.7 | 3.4 | 4.3 |

- **Income balances 1v1:** nothing changes the result as much as metal, and the reach for wrecks changes metal.
- **Teams need a rule of their own.** Toll won 71% in 3v3, and no single number could correct that without a loss in 1v1, where it is weak. These changes did not help: 20% less damage to buildings, 21% less attack with 20% more health, and a third less damage of Knell to waves. A siege range of 32 m, not 38 m, gave 65% in 3v3, but only 35% in 1v1, not 48%.
- **All of its damage is what makes Toll strong in teams:** 10% less costs it 9 of 100 matches in 3v3, other commanders 1 to 6. 10% less damage taken wins 3 on average.
- **Brood, Toll and Kiln depend on the map.** Reach cannot change that.
- **Both sides of the maps are fair:** the west wins 48% of all duels.
- **Bots play Barrow, Paragon and Kiln with a plan of their own.** Against the usual plan, it wins 71%, 61% and 56%.
- **Only air works is a bad plan:** it costs 21 points. Only bot works costs 12, only tank works nothing.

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
| Reclaimed metal for the team | 25% | 50% |

Reclaiming takes 12 metal per second from each of the 5 closest wrecks. How far it reaches depends on the commander, and that is what balances them:

| Commander | Reach |
|---|---:|
| Brood | 20 m |
| Paragon | 19 m |
| Kiln | 15 m |
| Shrike, Tempest | 14 m |
| Barrow | 13 m |
| Toll | 12 m, and 40% of the metal of victims further away, at once |

**Waves:** one per lane every 20 s, the first after 10 s. They consist of bots and anti-armor. In a 1v1, wave number n is worth 70 + 2n + 0.08n² metal; more players per team and fewer lanes make it larger. The next wave takes half of the metal in the bank of the team. For each metal, units worth 2 metal come. Every 15th wave brings a Colossus, and every one on a lane where the enemy has lost all bastions.

### Works

Everyone starts with one of each, cold. Each works has four steps. Each step adds a crew to every wave, right where the works stand. The second and the fourth step also bring something of the saint, see below. The crews take turns between the lanes. A player can take a step only while the commander is in the base (48 m around the Core) or dead.

| Works | Metal for the first step | Seconds | Each step adds to every wave |
|---|---:|---:|---|
| Bot works | 150 | 10 | 8 bots, 1 anti-armor |
| Tank works | 185 | 12 | 3 tanks, and artillery every third time |
| Air works | 185 | 12 | 4 wasps |

- Every step of any works makes the next one 50% of the first price more expensive.
- Only one of the three works of a player can take the fourth step.
- Every step of any works makes the units of all waves of the team 6% stronger: they do more damage, and other units and bastions do less damage to them. In a team, the average of all players counts. Commanders, abilities and drones are not affected: units do not hit commanders harder because of the works. More units also leave more wrecks for the enemy, but stronger units do not.
- Every level of a commander reduces the damage that it takes from units by 4%, down to 56% at level 12. Bastions are not affected.
- They cannot be destroyed, and send nothing while they are being upgraded.

### Lane upgrades of the saints

They change the units of the waves, never a commander. All numbers are in `rust/sim/src/tech.rs`. They count for all waves of the team. With more players, the sum is divided by the square root of their number. Giants count as tanks.

| Saint | Bot works | Tank works | Air works |
|---|---|---|---|
| Kiln | burst with 90 damage; then 35% less from bastions, 50% more to buildings | 20% more damage; then 25% less taken, 2 more tanks | burst with 120 damage; then 40% more damage, 50% more to buildings |
| Barrow | 25% rise again; then 55%, and 2% health per second | 15% less taken; then 30%, and 40% of each victim's price for the bank | 40% of each victim's price for the bank; then 35% rise again, 3 more wasps |
| Shrike | first shot twice as hard; then three times, 20% faster | 40% more to commanders and giants; then 80%, 20% more range | first shot twice as hard; then 30% more damage, 60% more to commanders and giants |
| Paragon | 25% less from commanders; then 20% less from all, 3% health per second | 25% less from bastions; then a Colossus with every 5th wave | 20% less taken; then 4% health per second, 25% more damage |
| Tempest | 15% of hits jump to two more; then 30%, 15% faster | slow victims for 0.6 s; then 35% of hits jump, 20% less from commanders | 25% faster; then 35% of hits jump, 15% more damage |
| Toll | 50% more to buildings; then 100%, 30% less from bastions | 1 more artillery; then 2, 20% more range | 70% more to buildings; then slow victims for 0.8 s, burst with 140 damage |
| Brood | 4 more bots; then 10, 10% faster | a wasp comes out of 35% of the fallen; then of all, 3% health per second | 2 more wasps; then 5, 20% less taken |

### Experimentals

A player sends one with the next wave instead of a permanent step. The same place is needed as for the works, and only one can wait at a time. It goes to the lane on which the team has the fewest bastions.

| Giant | Metal | Made for | Values |
|---|---:|---|---|
| Breaker | 220 | early | 5,200 health, 7 m/s, 300 damage every 1.5 s within 9 m, three times as much to buildings; half the damage from bastions |
| Warden | 500 | middle | 9,500 health, 5.6 m/s; units within 14 m take 30% less damage and repair 3% of their health per second |
| Colossus | 1,400 | late | 30,000 health, 3 m/s, 450 damage every 0.9 s, 28 m |

### Pause

Everyone in a match can stop it for 15 s, twice per match. Everyone else can end the pause at once. Alone against bots, the pause has no limit.

### The Sleeper

- Can be woken from minute 3 on, and again 2.5 minutes after each time, in the next passage.
- One commander needs 8 s within 7 m; each further one makes it 35% faster. An enemy commander there stops it.
- Wakes a Colossus with 35% health that joins the closest lane. Everyone in the team gets 60 metal, everyone who took part 200 experience.

### Bounties and catching up

- A commander pays 100 + 20 per level of the victim, 20% more or less for each level of difference, and as much to the next waves. Helpers of the last 10 s get 60% of that.
- Reclaimed metal is worth up to 25% more to the team that reclaimed less so far.
- Experience is worth 15% more per level behind the average of the enemies, up to 60%.
- Abilities do only 60% damage to everyone but commanders, so that clearing waves alone does not win.

**Wasp:** 650 health, 8.5 m/s, range 19 m, 130 damage every 1.5 s, 70% of that against light units. It flies over cliffs. Tanks, artillery and Colossi cannot hit it.

### Levels

- A commander gains experience from every enemy that dies within 42 m: its metal price, or 140 + 35 per level for a commander. With company, everyone gets less, but together 30% more for each one. A fallen bastion gives 140 to the whole team.
- From level n to the next it takes 150 + 100n. The highest level is 12.
- Each level gives 7% health, 6% attack damage and one point.
- A commander starts with one point and no abilities. The first point for an ability teaches it, each further one makes it 22% stronger and its cooldown 8% shorter. Q, W and E have four ranks. R has three, from level 6, 9 and 12.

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
- its own waves are half as big, on all lanes; what comes from works and reclaimed metal stays,
- its bastions and its Core take twice the damage,
- the guards of its Core stay down when they fall.

80 matches 2v2 between bots (`--example siege -- 80 2`):

| | Before | Now |
|---|---:|---:|
| From the broken lane to the end, half of the matches | 7.9 min | 4.1 min |
| The same, 9 of 10 matches | 15.6 min | 6.4 min |
| Core stormed instead of burnt out | 18 | 49 |
| Won after losing a lane first | 7 | 4 |

With the sanctuary, measured later: 3.9 and 8.0 min, 42 stormed, 3 comebacks.

- From minute 10 on, bastions and Cores take 30% more damage per minute.
- From minute 20 on, the Cores burn out: they lose 0.18% of their health per second, as much again for each lost bastion on a lane, and half as much for the team that reclaimed less. 1v1 matches between bots end after 18 minutes on average.

| Building | Health | Range | Damage per second |
|---|---:|---:|---:|
| Core | 40,000 | – | – |
| Bastion | 16,000 | 30 m | 435 against units |
| Factory | 5,000 | – | – |

**Bastions follow the rules of towers in League of Legends:**

- Their shots never miss, and go over walls.
- They choose the closest of the most important targets: first giants, tanks and artillery, then other units, then commanders, then buildings. They stay with it until it is dead or out of reach.
- A commander that hurts an enemy commander within 56 m of a bastion becomes its target at once, unless it already shoots at a commander.
- A shot does 480 damage to units and 648 to commanders, every 1.1 s. Every further shot at commanders does 50% more, up to 2.5 times. This ends 5 s after the last one.
- Alone, a commander at full health survives about 7 shots.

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
