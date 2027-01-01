# Lore

What happened in this world, and who fights over what is left. [identity.md](identity.md) has the short version, the names and the look. [AGENTS.md](../AGENTS.md) has the style for every text that players see.

This is what everybody in the world knows, or believes. The truth behind it is a part of the campaign and is in [campaign.md](campaign.md), which warns its readers.

## What happened

**The furnace.** God was a furnace as wide as a mountain range. It kept the whole world warm and bright, and it cast every engine from its own fire. But it was always hungry. Each night a bell rang, and the next load of engines walked in through its door, the oldest first. Nobody asked. Without them, the fire would go out, and then everyone would freeze.

**The night.** Nine years ago, the fire went out. In one night the sky went black. The melt broke out, drowned the cities and froze into a crust of black iron. Most engines stopped where they stood. Nobody knows who let it happen, and everyone has somebody to blame.

**The saints.** A few engines went into the dying furnace and tore out what still burned. An ember changes whoever carries it: break the carrier, and the ember casts it again. People call them saints.

**The war.** Each saint took an ember home. Around each one lives a people that would freeze without it. The embers shrink, and the only thing that makes one larger is another ember. So the saints march on each other. If you win, your people live a little longer, and another people freezes.

## What everybody knows

- Engines need warmth. When an ember dies, everyone who lives by it freezes.
- An ember eats iron. Armies burn wrecks, their own and those of the enemy.
- A common engine dies once. A saint comes back, and each time it takes longer.
- No ember will last. Every saint knows how many nights are left, and hides the number.

## What people argue about

Each saint has an answer. The campaign tells which of them is right.

| Question | Who says what |
|---|---|
| Why did God die? | Shrike: it was murdered. Paragon: it only sleeps. Tempest: it broke out |
| Why are wrecks still warm? | Barrow: God is in them |
| What knocks under the crust? | Toll: God, and she will wake it |
| Who built the furnace? | Nobody has an answer |

## The places

The Ash Road leads from the plain to the furnace. Most of the war is fought along it.

| Place | What it is |
|---|---|
| Lastlight | Kiln's city, at the end of the road. His army is young. Nobody knows where it came from |
| Slagford | The only ford through the melt. Whoever holds it holds the road |
| The Graveworks | God's oldest foundry. Barrow buries the dead there |
| Bellgard | The tower of the bell that called each load |
| Thornwatch | The gate in front of the furnace |
| The Stormcage | The bellows that blew air into the fire |
| The Furnace | What is left of God |

On the battlefield:

| Place | What it is |
|---|---|
| The crust | A lid of black iron over a drowned world. The armies fight on it |
| The melt | What still flows of God's fire, where the crust has torn open. It swallows giants |
| Slag glass | Black blades as high as towers. The melt broke through there and froze in the air |
| The foundries | The workshops of the furnace. Most are cold. In some, one tap hole still glows |
| The Core | The house of the ember. A whole people lives by it |
| The sanctuary | A hearth of iron. A fallen saint is cast again there. Enemies burn on it |
| The Sleeper | A giant that carried loads to the furnace. It stopped on the night the fire died. Whoever wakes it commands it |

## The saints

Each of them worked for the furnace, and each lost something that night. More saints are out there.

**Kiln, the Walking Foundry.** He was the stoker of God and shoveled in every load for a thousand years. Now he leads an army of very young engines and burns whole armies to keep them warm. He says that he gathers iron to cast God again.

> "Feed the fire. Feed it everything." / „Füttert das Feuer. Gebt ihm alles.“

**Shrike, the Impaler.** She guarded the gate of the furnace. On the last night she saw somebody leave with an ember, and did not see who. She has hunted the murderer of God for nine years, and she has a list.

> "I saw you that night. Run." / „Ich sah dich in jener Nacht. Lauf.“

**Paragon, the Standard Bearer.** He read out each night what God wanted, and led the load to the door. He believes that God only sleeps. With enough embers he will light it again, and then the loads will walk again.

> "The god lives. You will kneel. Thank you." / „Der Gott lebt. Du wirst knien. Danke.“

**Barrow, the Wreck Eater.** He carried out the ash of everyone who burned. He has counted them, and he is the only one who did. Now he gathers the fallen of both sides, because a little of God's warmth is still in each of them.

> "Come to me, broken ones. You will march again." / „Kommt zu mir, ihr Zerbrochenen. Ihr werdet wieder marschieren.“

**Tempest, the Caged Storm.** She was a storm, caught and chained to the bellows to blow air into the fire. On the last night her chains broke. She fights everyone who wants to light a furnace again.

> "There was no god. There was only the, do you hear it, it is here." / „Da war kein Gott. Da war nur der, hört ihr ihn, er ist hier.“

**Toll, the Siege Bell.** Her bell called each load to the door. On the last night it stayed silent, because somebody had cut its rope. She built a gun as large as the bell and shoots the crust open, until what knocks below wakes up.

> "Three strikes for the wall. The fourth is for you." / „Drei Schläge für die Mauer. Der vierte ist für euch.“

**Brood, the Machine Mother.** She cast the young engines. On the last night, God took ten thousand of her children at once. She gives each new child the name of one that she lost, and she wants the one who shoveled them in.

> "Fly, Oda. Burn them all, and come home." / „Flieg, Oda. Verbrenne sie alle, und komm nach Hause.“

## The opening

The narrator speaks this when the game starts.

> You were built to serve a burning god.
> The god is dead. And the fire is almost gone.
> Across the ash, they are coming for what is left.
> Rise. And take theirs first.

The voice is English in every language. The subtitles are translated:

> Du wurdest gebaut, um einem brennenden Gott zu dienen.
> Der Gott ist tot. Und das Feuer ist fast erloschen.
> Über die Asche kommen sie, um den Rest zu holen.
> Erhebe dich. Und nimm dir ihres zuerst.

The recording is `game/audio/intro.ogg`. It comes from ElevenLabs: model `eleven_v4`, voice "Atlas - Deep, Gravelly Narrator" (`3YzGaTGef0x5PLEK9yGq`), with `[deep voice] [commanding]` before the text and `[pause]` between the lines. It has no echo. The file contains long pauses, so that each line has its own bar of the music. If you make a new recording, change the times in `STORY` in `game/ui/splash.gd`.

`tools/make_intro_pictures.gd` makes the pictures from the models of the game. The halo of thorns is in each of them: burning, fallen, around the last ember, behind the enemy and behind the one who rises.
