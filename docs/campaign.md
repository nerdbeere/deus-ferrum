# Campaign: The Last Ember

The story for one player. **This document contains the whole story and its end.** [lore.md](lore.md) has the world, and [AGENTS.md](../AGENTS.md) has the style of all texts.

The first act can be played as an experiment: switch on "Campaign" in the settings under "Experiments". Acts two and three are a plan.

## The idea

Kiln carries the ember of ten thousand engines, and it is failing. Kiln has told no one. Only the fire of another saint can feed it. But when an ember dies, everyone who lives by its warmth dies with it.

So each victory saves one people and ends another. The game never says that this is right.

**The saints inside.** A saint whose ember Kiln takes does not end. The saint burns on inside Kiln, speaks, and argues with the others. From act two on, the player can also play these saints. The more fires Kiln carries, the less it is clear who decides.

**The question of the campaign:** what do you do with the last fires of the world, when you hold all that you could find?

## Rules for the story

- The narrator does not answer anything from "What nobody knows" in [lore.md](lore.md). Barrow hears something knock under the iron. Nobody learns what it is.
- No saint is a villain. Each one defends a people.
- Never call the known saints all there are. The story also works if there are more.
- Kiln does not explain feelings. Kiln gives orders.

## How a mission is told

1. **Briefing:** the narrator over pictures, at most 40 words, with an order at the end. Then one line of the enemy.
2. **Mission:** the saints speak when something happens. One line at a time, next to the crest. The goal is always at the top of the screen.
3. **End:** what the victory did, and the first words of the saint who now burns in Kiln.
4. **Gift:** the player takes one of two gifts of the ember. It works in every mission.

## The missions

Each kind of play comes back in every act, with a new twist.

| | Mission | Enemy | Kind | What is new |
|---|---|---|---|---|
| **0** | The Furnace | Nobody | Walk | The night the fire died. No army and no fight, only an ember that burns down |
| **1** | The Ford | Paragon | Lane battle | Waves, bastions, abilities, the duel with a saint |
| **2** | The Long Night | Brood | Defense | Turrets, repair pads, eight waves on two lanes, a saint as the last enemy |
| **3** | The Cold Foundry | Barrow | War of armies | Factories, armies, wrecks as the only large source of metal |
| **4** | The Siege | Toll | Defense, reversed | The guns of Toll reach further than every turret. The player has to leave the walls. First mission with a choice of saint |
| **5** | The List | Shrike | Hunt | No army: one saint, a few units, the dark. Shrike hunts the player, and the player hunts Shrike |
| **6** | The Caged Storm | Tempest | Lane battle | Two lanes. The saints inside Kiln lead the second one |
| **7** | The Sleepers | All who are left | War of armies | Giants that both sides can wake |
| **8** | The Voices | The saints inside | Lane battle | Each gift that the player took fights on the other side |
| **9** | The Choice | The cold | All three | Hold the Core, raise the army, march to the furnace |

### Act one: The Gathering

**The Furnace.** The last day of the god. Kiln walks to the furnace, past those who will be saints tomorrow: Toll at the silent bell, Brood with the cold young, Paragon with the guard, Shrike at the door, Tempest in chains. In front of Kiln, the fire dies. Kiln takes the last ember and carries it out, through a world without light.

The way out asks the question of the campaign without a word about it. Engines wake where the light falls, and they follow. The more there are, the faster the ember burns down. Wrecks feed it. If it is almost out, one of the followers steps into it, and nobody gave the order. On the plain, the ember wakes the ten thousand.

Oda, the young one with wings, is the Oda that Brood calls in the second mission. The game counts who came out, and whether Oda did.

**1. The Ford.** Kiln fell here in the morning, and Paragon has crossed the river. Kiln breaks the two bastions on the road and takes the ember. The faithful do not flee. They stand in their ranks until the cold takes them. Paragon burns on in Kiln: "You doubt, Kiln. We will correct that."

**2. The Long Night.** Two embers give a light that can be seen from far away. Brood comes, because ten thousand children are freezing. Brood carries the ember in their own body, so there is no Core to take, and no place where Brood could rise. When it is over, Brood wants to hold the engines that Kiln let go cold.

**3. The Cold Foundry.** Barrow has found a foundry from the time of the god, and feeds it with the dead. Kiln lit it once. Barrow asks why every wreck is still warm. At the end, Barrow hears something knock under the iron. Far away, a bell begins to toll.

### Act two: The Bell

**4. The Siege.** Toll wants to break the crust open, exactly where Kiln's people live. Toll hears the knocking too, and believes that it is the god.

**5. The List.** Shrike saw a shadow leave the furnace on the night the fire died. Kiln walked out of the furnace that night, with an ember. Kiln is the last name on the list. Kiln does not deny it.

**6. The Caged Storm.** Tempest says that there was no god, only a storm in a prison. With each ember, Kiln builds that prison again. For the first time, the saints inside do not want the same as Kiln.

### Act three: The Last Fire

**7. The Sleepers.** The giants of the old time stand up when Kiln comes near. They kneel before what Kiln carries, not before Kiln.

**8. The Voices.** The saints inside want to decide what happens to the fire. Kiln has to win against them, or to convince them. Who was given a kind word before now stands aside.

**9. The Choice.** Kiln stands in the dead furnace, with all the fire that could be found. The people outside have one night left.

### The two ends

- **Cast the god anew.** Kiln throws every ember into the furnace. The light comes back. In the last picture, something opens its eyes, and nobody knows what was cast.
- **Give the fires back.** Kiln carries each ember home, to those who still stand. Everyone will burn a little longer, and then no more. In the last picture, ten thousand small lights walk over the crust.

The narrator tells both in the same tone. The game does not say which one was right.

## Gifts

| Ember | One of these two |
|---|---|
| Paragon | **The undying:** Kiln returns in half the time. **Obedience:** units and buildings do 15% more damage |
| Brood | **Care:** units and buildings near Kiln repair themselves. **Haste:** units and buildings are finished 30% sooner |
| Barrow | **The maw:** Kiln reclaims from 60% further away. **Nothing wasted:** wrecks give 30% more metal |

## How it is made

| Part | Where |
|---|---|
| Rules of the missions, waves, gifts | `rust/sim/src/mission.rs` |
| Story, lines, pictures, saved progress | `game/campaign/campaign.gd` |
| Who speaks when, and the goals | `game/campaign/director.gd` |
| Pictures with voice | `game/campaign/story.gd` |
| The walk: rules, lines, camera | `game/campaign/walk.gd` |
| The road, the furnace and the plain | `game/campaign/walk_stage.gd` |
| Screen of the campaign | `game/campaign/campaign_page.gd` |

- **Voices:** English in every language, with subtitles. The narrator is the one of the opening, and the saints have the same machine voices as in a match. `tools/make_voices.py walk ford night foundry prologue fallen lost` makes the recordings, see [soundtrack.md](soundtrack.md).
- **Pictures:** `tools/make_campaign_pictures.gd` makes them from the models of the game.
- **Length and difficulty:** `cargo run --release -p hb-sim --example campaign -- 1` plays a mission without a person. With version 0.10.0, a simple player needs about 4, 5 and 3 minutes for the three missions. Without an army that stays together, the third one takes much longer.
