# Deus Ferrum: Core Game Design

All tunable numbers live in [balance.md](balance.md); technical decisions in [technical.md](technical.md); name, world and look in [identity.md](identity.md).

Rules marked **(proposed)** are defaults that have not been explicitly agreed yet. See [Open questions](#open-questions).

## Pitch

A fast, low poly RTS in which you personally fight as a commander at the head of a huge robot army. You build and command every unit, but your commander is where fights are won and where your extra metal comes from.

Reference points: the scale and economy of Beyond All Reason and Supreme Commander, the controls and hero focus of League of Legends, the accessibility of Heroes of the Storm.

## Pillars

1. **The commander comes first.** Anything that pulls attention away from the commander for long is automated or cut.
2. **Huge armies of small units.** Units are bought individually, and thousands can be on the map.
3. **Fight early, fight at the chokes.** The first clash happens within about a minute.
4. **Easy to understand.** Few systems, few units with clear roles, readable feedback. Depth comes from decisions, not from knowledge or click speed.

## Match

- **Players:** PvP, 1v1 to 5v5. Bots fill empty places and take over for players who leave.
- **Mode:** Lanes. Factories, the other one, is out of the menu for now, but still in the code.
- **Goal:** destroy the enemy Core. There is no other win condition.
- **Target length:** 15 to 20 minutes.

### Modes

Playtests decided for Lanes. Factories can no longer be chosen, and may return.

| | Factories | Lanes |
|---|---|---|
| Units | Players build factories, queue units and command every one | Waves arrive every 20 s and march down the lanes on their own |
| Defenses | Turrets that players build | Two bastions per lane, which stay down once destroyed, and two at the Core, which return after a while until a lane is lost |
| Core | Can always be attacked | Cannot be hurt while one of its two bastions stands |
| Reclaimed metal | 75% to the player, 25% to the bank for Core upgrades | All of it to the team, in equal parts |
| The player | Commands an army and a commander | Commands only the commander, and picks a specialization for the waves. Nothing gets built by hand |

The rest of this document describes the Factories mode, unless it says otherwise.

### What Lanes adds

- **Map:** only Ironway can be chosen for now. The campaign keeps the others.
- **Levels:** the whole team shares its experience and always has the same level. Each level makes commanders and waves stronger. Each level also gives each player one point to learn or improve an ability. R comes at level 6. Versions 0.16.0 to 0.19.0 did this without the player, and a playtest asked for the choice.
- **Waves:** a basic wave comes for nothing. The metal of each player turns into more units by itself, so wrecks and kills make the next wave stronger. Players ordered and paid for each squad in versions 0.17.0 and 0.17.1. That was too complicated: the specialization is the only decision about the waves.
- **Two paces:** in the normal one, a wave comes every 20 s. With rounds, a wave comes only after the fight of the last one. So two waves of a team are less often on a lane at the same time. This mode is an experiment after a playtest.
- **A quiet start:** the first wave comes after 30 s. Players use this time to look around, to walk to the lane and to pick a specialization.
- **What holds a commander:** a text above it, a sign on the ground and a color say if it is slow, rooted, stunned or weakened. Players can turn off the text.
- **Damage taken:** a red arrow around the commander points at each attacker, and a number counts the damage.
- **Specializations:** see [below](#specializations). They replace the upgrades of the works.
- **Works:** scenery in the base that grows with the level of the team. Players can do nothing with them, and nobody can hurt them.
- **Metal:** the metal of wrecks goes to everyone in the team in equal parts, whoever collects it. There is no team bank.
- **Shades:** each player has an own shade of the color of the team. The units of the army of a player have the same shade, so everyone sees whose they are. Units of the basic wave have the color of the team.
- **Pause:** everyone can stop a match for a moment, and everyone else can end that.
- **Chat:** people write to their team or to all players of the match. Each player can turn off both chats, one by one.
- **Whom units attack:** like minions in League of Legends. A wave fights the other wave and leaves commanders alone, until one of them attacks a commander next to it.
- **The Sleeper:** a giant in a side passage, where no wave goes. A commander who stands next to it for 8 s, without an enemy commander there, wakes it for the own team. It is the way to contribute for those who fight commanders instead of waves.
- **Bounties:** a fallen commander pays its killer and helpers. The stronger the victim, the more.
- **Kills:** everyone sees each kill in the feed and as an announcement. The last player who hurt the victim in the previous 10 s gets the kill, also if a bastion finished it. The others are helpers. A kill within 12 s after the previous one continues a combo. A streak lasts until the own death. Code: `rust/sim/src/kills.rs`.
- **Catching up:** metal and experience are worth more to whoever is behind. For metal, this bonus is small, because a lead must count.
- **A broken line:** whoever loses both bastions on a lane is in danger. A Colossus joins every enemy wave there, the own waves shrink, and bastions and Core break faster and do not return. So an attack that gets through can finish the match.
- **An end:** the longer it takes, the weaker bastions and Cores get, and from minute 20 on the Cores burn out. In a match with rounds, this starts at minute 30.

### Flow of a match

| Phase | What happens |
|---|---|
| Opening | Place the first factory, choose the first units, send the commander to a choke |
| First clash | Commanders meet at the chokes while the first units arrive |
| Mid game | Fight over chokes and wrecks, upgrade the Core, bring in T2 |
| Late game | Giants (T2.5) break defensive lines and threaten the Core |

## Commander

One commander per player, chosen from several types before the match. It is faster than the main army and slower than scouting units.

It plays like a champion in League of Legends:

- **Movement:** full speed and any new direction at once. It walks exactly where the player clicks; allies make room.
- **Auto-attacks:** single shots that follow their target and cannot miss. They need an order, a right-click on an enemy or an attack move; a setting lets a standing commander attack on its own. Attacking needs a stand, and walking away cancels it, so good players attack between steps.
- **Abilities:** Q, W, E and the ultimate R, with cooldowns and no other cost. Holding the key shows a preview on the ground, releasing it casts. Right-click or Escape cancels.
- **Abilities are for units:** they do nothing to bastions, turrets and Cores. Those fall to attacks and armies.
- **Sanctuary:** a large paved headland behind the Core, with smokestacks around it and a crucible in the middle. Commanders start and rise there. Up to its ring of brass it heals quickly and burns enemies, and whoever leaves it is faster for a moment. A commander that stands still for 6 s returns to it from anywhere. Nobody has to go home for the army or the tree.
- **Passive:** something that gives each commander its own rhythm.
- **Building:** a small menu of supporting structures (see [Buildings](#buildings)).
- **Upgrades:** outside of Lanes, a click on an own building opens its menu, where it can be upgraded to level 3.
- **Reclaim:** automatically collects wrecks within a radius, even while fighting. The radius is different for each commander and balances them. A circle on the ground shows it when a wreck is close, and the choice of commanders compares it.

### Kiln, the Walking Foundry

The first commander: a furnace on legs that carries an open crucible of molten metal. The hotter it is, the brighter it glows. It fights in the front line and gets stronger the longer it stays there.

| Key | Ability | Effect |
|---|---|---|
| Passive | Heat | Attacks and abilities build up heat; it fades when Kiln stops fighting. At full heat it melts down: attacks are twice as fast and explode for a few seconds |
| Q | Slag Shot | Skillshot along a line. Goes through light units, bursts on heavy ones and leaves burning ground |
| W | Furnace Breath | Breathes fire ahead for 3 s while it walks. Slows enemies and shields Kiln |
| E | Hammer | Slams the ground ahead and stuns. The hotter Kiln is, the larger the slam and the longer the stun |
| R | Eruption | After a short warning the ground erupts, throws everyone into the air and leaves lava |

### Barrow, the Wreck Eater

A six-legged scrapper with a claw, a crane and an open hopper on its back. It lives off the fallen: empty it is weak, full it is hard to stop, and everyone can see how full it is. It decides when to spend its load, and has to win the wrecks first.

| Key | Ability | Effect |
|---|---|---|
| Passive | Hopper | Everything Barrow reclaims also fills its hopper. The fuller, the less damage it takes and the harder its attacks hit. It spills its load when it dies |
| Q | Hook | Skillshot along a line. Pulls the first enemy it meets to Barrow, except giants and buildings |
| W | Scrap Wall | Heaps up a wall that no enemy passes, and every shot hits it. The own team walks through it. Costs eaten scrap: the more, the longer it stands |
| E | Maw | Grabs an enemy close by and throws it far over its back, stunned. Not giants |
| R | Avalanche | Hurls the whole load at an area and throws everyone out of it. The damage depends on how full the hopper was |

### Shrike, the Impaler

A lean raptor with a rail lance and cloaking vanes on its back. It hunts single large targets: giants and other commanders. In the front line it loses; it picks its moment, strikes and is gone.

| Key | Ability | Effect |
|---|---|---|
| Passive | Patience | The longer Shrike holds back, the harder its next attack or lance hits, and the faster it recovers. After 4 calm seconds it is hidden from sight and radar until it strikes, uses an ability or gets hurt |
| Q | Lance | Shrike stands and aims for half a second, and everyone sees the line. Then a wide lance goes through a whole wave, and hurts giants and commanders most |
| W | Thorn Trap | A trap that everyone can see. It roots the first commander or giant who steps on it. Three can wait at the same time |
| E | Pounce | Leaps to a place, also over cliffs, and hurts everyone where it lands. Ready again at once after it kills a commander or a giant |
| R | Verdict | Marks the commander or giant that the player points at, and executes it after 1.6 s. The more health it has lost, the more this hurts. Cover or distance saves it, and everyone sees the line |

### Paragon, the Standard Bearer

An upright knight with a tower shield and a banner. It leads the army instead of replacing it: among many allies it is strong, alone it is weak.

| Key | Ability | Effect |
|---|---|---|
| Passive | Devotion | The more allied units follow it, the harder it hits and the less damage it takes. All allies around it take a little less damage |
| Q | Decree | Names one enemy or a bastion. All units of the waves near it attack it, and it takes more damage |
| W | Wall of Light | A wall that stops every enemy shot, also those of commanders and bastions. Everybody can walk through it |
| E | Banner | Plants a banner: allies around it fight and move faster. Used again, Paragon is back at the banner at once and stuns everyone there |
| R | Miracle | Units of its team that fell in an area shortly before come back, and their wrecks are used up |

### Tempest, the Caged Storm

A hovering engine built around a crystal. It is made against crowds and has to keep moving to stay charged.

| Key | Ability | Effect |
|---|---|---|
| Passive | Current | Moving charges it. The fuller the charge, the more enemies its next attack jumps to. A lone enemy gets all of it |
| Q | Ball Lightning | A ball that stays where it lands for 3 s and shocks everyone around it. Used again, it bursts and stuns |
| W | Chain | Ties lightning to an enemy. It hurts and slows. If the enemy does not get away in time, it is rooted |
| E | Flicker | Is somewhere else at once, also across cliffs, and leaves a discharge behind |
| R | Storm | Lightning strikes again and again within an area and slows everyone in it |

### Toll, the Siege Bell

A bell tower on four legs with a long gun. In siege mode, it reaches further than a bastion, but cannot move. On the move it is slow and weak. It has to choose its place, and the enemy has to get there.

| Key | Ability | Effect |
|---|---|---|
| Passive | Siege Gun | Its attacks burst, and are strongest against buildings |
| Q | Knell | A heavy shell on an area, with a long way to fall |
| W | Peal | Rings its bell twice. The first ring throws everyone back, the second one reaches further and stuns |
| E | Siege | Starts or ends the siege mode: it cannot move, but reaches almost twice as far, hits harder and attacks on its own. The spades throw back who is close |
| R | Last Hour | Shells rain on an area from very far away |

### Brood, the Machine Mother

A low crawler with brood chambers on its back. It never fights alone: it builds drones all the time, and without them it is almost harmless.

| Key | Ability | Effect |
|---|---|---|
| Passive | Drones | Builds a drone every few seconds, up to a limit. They follow it, repair it and die with it |
| Q | Swarm | Sends all drones to a place, where they first dive on everyone. They come back after a while |
| W | Web | A web that slows. After a moment it closes and roots everyone who is still in it |
| E | Infest | Puts drones into up to six enemies. They eat them from inside. Whoever falls meanwhile bursts, and a drone comes out |
| R | Hive | A hive that makes one drone after the other, beyond the usual limit; those too many soon fall apart |

Every commander needs:

- one theme that shows in its silhouette, its colors, its passive and all of its abilities,
- an ability that takes control away from enemies,
- an ability that changes what the wave does, or that clears a wave.

### Crowd control

| Effect | What the victim can still do |
|---|---|
| Slow | Everything, but at half speed |
| Root | Shoot and use abilities, but not walk |
| Stun | Nothing |
| Toss | Nothing until it lands. The throw also moves it |

- Buildings are immune.
- Giants are stunned and rooted for half the time, and nobody can throw them.
- Sparks turn over the head of a stunned unit, and a bond lies around a rooted one.

### Specializations

Each saint has three. A player picks one of them in the match. It changes the waves, never the commander.

- It brings a unit that no other saint has. One squad of it comes with every wave for nothing, and more of them for metal.
- It has a tree with four forks, at levels 2, 4, 7 and 10. At each fork the player takes one of two choices. Some change only the own unit, others all waves of the team.
- The first pick is free. A change costs all choices. For 60 s, no own units come and the player cannot choose. Then the player chooses again, up to the level of the team.

| Saint | Specialization | Unit | What it does |
|---|---|---|---|
| Kiln | The Pyre | Stoker | Runs into the enemy and bursts |
| | The Foundry | Crucible | Its shells leave burning ground |
| | The Anvil | Smith | Its hammer stuns |
| Barrow | The Feast | Ghoul | Eats wrecks for the team |
| | The Graveyard | Gravedigger | Raises the fallen |
| | The Crane | Grapnel | Aims, then pulls the heaviest enemy out of its line. Commanders only after an upgrade |
| Shrike | The Ambush | Stalker | Hidden until it strikes |
| | The Talons | Falcon | Aircraft that hunts commanders and giants |
| | The Thornfield | Sower | Leaves mines behind |
| Paragon | The Choir | Cherub | Aircraft that stays behind tanks and repairs |
| | The Order | Templar | Protects allies close to it |
| | The Heavens | Seraph | Aircraft that drops bombs |
| Tempest | The Conductor | Coil | Its bolts jump to more enemies |
| | The Thundercloud | Thunderhead | Slow aircraft that hurts and slows many |
| | The Squall | Zephyr | Fast, and its bolts stun |
| Toll | The Cannonade | Bombard | Reaches further than a bastion |
| | The Breach | Sapper | Tears buildings down |
| | The Vault | Rampart | Carries a dome that stops shots |
| Brood | The Nest | Hatchery | Builds bots on the march |
| | The Web | Weaver | Its shots root |
| | The Thirst | Leech | Drinks from victims and repairs those around it |

### Death and respawn

- The commander respawns in the sanctuary behind the Core. The respawn time grows with match time, up to a cap.
- While dead, the player can still command units, queue production and place buildings, but collects no reclaim.
- A dead commander leaves a wreck worth a fixed amount of metal. **(proposed)**

## Controls

All keys can be changed in the settings. These are the defaults, by their place on the keyboard.

The commander is the default selection, and it moves like any other unit.

| Input | Action |
|---|---|
| Right-click | Move or attack with the current selection |
| Left-click, drag | Select units |
| Right-click on an enemy | Follow and attack it |
| A + left-click | Attack-move. The commander attacks the enemy closest to the cursor that it can reach, and then goes on. On an enemy: attack it, wherever it is |
| A + left-drag | Attack area: attack everything inside the circle and nothing else. Artillery shells it even without seeing anyone |
| Right-drag with several units | Draw a line, straight or curved. The preview shows where each unit will stand and look. With Alt they fight on the way |
| Z, X or C | Lanes: take this card, if there is a choice |
| Ball Lightning or Banner again | Use its second part |
| H | Show all keybindings |
| Esc | Cancel; otherwise the menu |
| Minimap | Left-click looks there, right-click sends the selection |
| B | Build menu; the bottom row of the keyboard chooses the building |
| Bottom row (Z X C V) and G | Queue a unit; with Shift 5, with Ctrl or Cmd 20. Right-click on its button takes one back |
| T | Repeat: finished units go back into the queue |
| U | Lanes: show the tree of the specialization. Otherwise: upgrade the selected building, or the Core; again to cancel the upgrade of the Core |
| P | Pause, and go on |
| Enter | Write to the team. With Shift, write to all players |
| Right-click with a factory selected | Set its rally point; with A its units fight on the way |
| S | Stop |
| Q, W, E, R | Commander abilities, whatever is selected: hold to aim, release to cast |
| 1 | Select the commander, always. Twice: jump to him |
| Ctrl + 2–9, then 2–9 | Assign, then select a control group. Twice: jump to it |
| Double-click | Select all own units of this type on the screen |
| Shift + order | Queue the order |
| Space | Select the commander and center the camera on it |
| Screen edge, middle mouse, wheel | Move and zoom the camera |

The selection only changes when the player changes it. A box drawn around an army leaves the commander out; he joins when clicked, or when nothing else is in the box. Holding the right mouse button steers the commander continuously, and F makes the camera follow him.

An idle commander is never pushed aside by his own army, and a moving one gets through it: everyone makes room for him.

Every unit always travels at its own top speed; keeping a mixed army together is up to the player. Large armies spread over several routes when one is jammed.

Units aim, hold formation and keep their preferred range on their own. Good control is an advantage, but basic control must be enough to use every unit.

## Economy

There are two resources. **Metal** limits how much a player can build. **Energy** limits how advanced it can be. Every player has a personal stock of both.

Costs drain gradually during construction. If a resource runs out, construction slows down to match the income; it does not stop or cancel.

```mermaid
flowchart LR
    Core[Core] -->|metal + energy, same for everyone| Player[Player stock]
    Core -->|small trickle| Bank[Team bank]
    Wrecks[Wrecks] --> Commander[Commander reclaims]
    Commander -->|most of it| Player
    Commander -->|team share| Bank
    Bank -->|pays for upgrades| Core
    Player --> Build[Units, factories, turrets]
```

### Base income

The Core pays the same metal and energy to every player on the team. There are no extractors or generators.

### Reclaim

- Destroyed units leave wrecks worth part of their metal cost. Wrecks decay after a while.
- All metal on the field comes from destroyed units. The map itself has none.
- Metal goes to the commander that collects it. Allied commanders in range split it equally.
- A fixed share of all reclaimed metal goes to the team bank. The rest is personal.

Reclaim is the individual edge, in place of last hitting. It rewards being present and winning the ground.

### Team bank and Core upgrades

The team bank holds metal and pays only for Core upgrades. It is filled by the reclaim share and by a small trickle from the Core, so a team that is losing fights can still upgrade, only later.

There are two separate upgrade tracks:

- **Metal:** more metal income for every player
- **Energy:** more energy income for every player

Any player can start an upgrade the bank can afford. The whole team is notified, and any teammate can cancel it at no cost during a short window. After that it is final.

### Snowball limits

- Base income is equal within a team and does not depend on winning fights.
- The Core trickle guarantees some upgrades.
- Wrecks decay, so a winner cannot store them on the field.
- Attacks on a base leave their wrecks near the defenders.

## Buildings

There are no builder units. The player picks a building from the build bar and places it; it then constructs itself.

| Building | Where | Purpose |
|---|---|---|
| Factory | Near the Core, or in a captured choke slot | Produces units |
| Turret | Near the Core, or in a captured choke slot | Defends an area |

Commanders build small supporting structures themselves, anywhere near them. If the place is too far away, the commander walks there first. The structure then finishes on its own.

| Structure | Purpose |
|---|---|
| Radar tower | Shows enemies as blips over a large area |
| Turret | Defends the area around it |
| Repair pad | Repairs allies around it |

- A choke is captured by keeping units or a commander there without enemies present.
- Each captured choke gives the team a building slot. A forward factory shortens the reinforcement route; a turret helps to hold the ground. **(proposed)**

### Factories

- **Queue:** click adds 1 unit, Shift + click 5, Ctrl + click 20. Without a selected factory, units go to the one with the least to do.
- **Repeat:** a toggle per factory that loops the whole queue. It is off by default.
- **Rally point:** set per factory, as move or attack-move.
- **Slow, not stopped:** units are paid for bit by bit. Without enough metal they just take longer.
- **Shortcut bar:** all of a player's factories are always on screen, so units can be queued during a fight.

## Units

Players start without units. Every unit is a deliberate choice and is built and controlled individually.

### T1

Available from every factory.

| Unit | Role | Strong against | Weak against |
|---|---|---|---|
| Bot | Fast and cheap, comes in masses | Artillery, anti-armor | Tanks, commander, flak |
| Tank | Front line | Bots, turrets | Anti-armor |
| Anti-armor | Ranged damage against big targets | Tanks, walkers, giants, commanders | Bots |
| Artillery | Long range area damage | Turrets, slow groups | Bots, anything close |

### T2

Each factory is upgraded to T2 separately. In a team, one player can tech while others hold the line. T1 units remain useful for the whole match.

| Unit | Role | Strong against | Weak against |
|---|---|---|---|
| Assault walker | Breaks through chokes | Tanks, turrets | Anti-armor |
| Flak tank | Area damage at short range | Bots | Tanks, artillery |
| Shield carrier | Protects nearby units from shots | Artillery | Bots inside the shield |

### T2.5: giants

Built in a T2 factory. The number alive at once is limited per team. Enemies are told when construction starts, and a destroyed giant leaves a very valuable wreck.

| Unit | Role | Weak against |
|---|---|---|
| Colossus | Slow siege machine, threatens the Core | Massed anti-armor, commander abilities, flanking |
| Hunter | Fast, hunts commanders and flanks | Massed anti-armor, tanks in numbers |

## Weapons

Projectiles are simulated: a shot travels, can be dodged and hits what it actually meets. That rewards moving the commander well and makes flanking and terrain matter.

- **Shells and rockets** fly for a visible time in a low arc, so the ranks behind can fire over those in front. Artillery fires in an arc and hits where it aimed, so moving units can escape.
- **Lasers** hit at once.
- **Terrain blocks shots.** Cliffs and rocks are cover; only artillery fires over them.
- **Allies:** as in Beyond All Reason, units hold their fire while an ally is in the way, but a shot in flight hits an ally who walks into it. Explosions hurt everyone nearby. Units that cannot fire move up to find a gap.
- **Height counts:** tanks fire over bots, but not the other way round.
- **Commander abilities** never hurt allies.

## Vision

A team shares everything its units, buildings and commanders see.

| State | What the player sees |
|---|---|
| In sight | Everything |
| On radar only | An anonymous blip at a slightly wrong position: something is there, but not what |
| Neither | The terrain, always clearly readable, but no enemies |

- **Sight** is blocked by cliffs and rocks, so ambushes behind a choke are possible.
- **Radar** reaches much further than sight but is blocked by cliffs and rocks as well. It comes from commanders and from a new building, the **radar tower**.
- **Firing at blips** is possible but inaccurate. Artillery needs a spotter to be precise.
- **Cloak** hides a unit from both sight and radar. It ends when the unit attacks, uses an ability or takes damage. Enemies that are very close see it anyway. Only Shrike and its Stalkers can cloak, after a few calm seconds.
- Radar jammers are left out at first, to keep the rules easy to learn.

## Strategic zoom

Zoomed out beyond a certain distance, units are shown only as icons of constant screen size, in the team color. The change is a short fade. Selecting and giving orders works exactly as when zoomed in.

The icons follow the same rules as in Beyond All Reason, so its players can read them at once:

| Element | Meaning |
|---|---|
| Circle | Unit on legs |
| Diamond | Vehicle |
| Symbol inside | Weapon or role |
| Two small boxes at the bottom | T2 |
| Silhouette instead of a shape | Commander or giant |
| Size | Strength of the unit |
| Plain dot | Radar blip |

Commanders and giants are always drawn on top. Selected units get a bright outline.

## Map

| Map | For | Layout |
|---|---|---|
| Ironway | 1v1 | One lane through one wide gap in the ridge, and a narrow flank at each edge |
| Twin Rivers | 3v3, 5v5 | Two lanes around a lake, a small pass between them, and a narrow flank at each edge |
| Twin Chokes | 1v1 | One winding lane, with two chokes |

Every map works in both modes. Principles:

- Both commanders reach a choke at the same time.
- The chokes are far enough apart that one army cannot cover both.
- At least one flanking route leads around each choke.
- The area around the Core is open enough for a large final fight.
- Water stops units but not sight or shots; cliffs and forests stop all of them.

## Not built yet

Energy, T2 and giants other than the Colossus, building slots at the chokes, and voices.

## Deliberately left out

Last hitting, item shop, individual experience, abilities that are learned by hand, builder units, extractors, generators, metal/energy conversion, free starting units, large tech trees.

## Later

T2 and giants after the T1 prototype, 5v5, more commander classes, more maps. Aircraft only come with the waves in the Lanes mode; naval units are not planned.

## Open questions

1. Does the Core need its own weapon or other defenses?
2. Is one building slot per choke enough in 5v5?
3. What forces an end if a match runs well past 20 minutes?
