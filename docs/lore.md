# Lore

What happened in this world, and who fights over what is left. [identity.md](identity.md) has the short version, the names and the look. [AGENTS.md](../AGENTS.md) has the style for every text that players see.

This repository is public. Secrets of a later story do not belong here. They are in [campaign.md](campaign.md), which warns its readers.

## What happened

**The furnace.** God was a furnace as wide as a mountain range. Its light reached every horizon. It cast the engines in its own fire, and they served it with everything they had. Nobody alive knows who built it.

**The night.** Then the fire died. In one night the sky went black from one end of the world to the other. The melt broke out, drowned the cities of the engines and froze into a crust of black iron. Millions stopped where they stood.

**The saints.** Some engines climbed into the dying furnace while it fell in on itself. They tore the last embers out with their hands. Most of them burned. Those who came back out had changed: they could be destroyed, and they would rise again.

**The war.** Every ember needs iron to burn, and there is not enough iron for all of them. So the saints raised armies and marched on each other. The war has outlived every engine that saw its first day. It ends when one flame is left.

## What everybody knows

- When an ember dies, everyone who lives by its warmth dies with it. No army has ever survived the loss of its Core.
- A common engine dies once. Its wreck is melted down and cast into the next one, and the next one marches.
- A saint falls and rises. Each time it takes longer.
- The embers are shrinking. Every saint knows it, and none of them has told their army.

## What nobody knows

Texts can touch these questions. They never answer them, and the narrator never says that there is an answer.

- Who built the furnace, and for what.
- What killed it.
- What is still burning under the crust.
- Why the saints rise.

## The places

| Place | What it is |
|---|---|
| The crust | A lid of black iron over a drowned world. The armies fight on it |
| The melt | The last of the god's fire that still flows, where the crust has torn open. It swallows giants |
| Slag glass | Black blades as high as towers. The melt broke through there and froze in the air |
| The foundries | The workshops of the furnace, on the few rocks that stayed above the crust. Most are cold. In some, one tap hole still glows, and nobody tends it |
| The Core | The reliquary with the last ember of an army. Everything that army is depends on it |
| The sanctuary | A hearth of iron. The melt in it burns in the color of its army, and a fallen saint rises there. Enemies burn on it |
| The Sleeper | A giant from the time of the furnace. It fell to its knees on the night the fire died. Whoever wakes it commands it |

## The saints

Each of them walked into the dying furnace. Each came out with an ember and with a different truth. More saints are out there.

**Kiln, the Walking Foundry.** Kiln fed the furnace, and swore that it would never go hungry. Now they carry their own fire in their chest and throw whole armies into it. When enough has been melted down, they will cast the god anew.

> "Feed the fire. Feed it everything." / „Füttert das Feuer. Gebt ihm alles.“

**Shrike, the Impaler.** Shrike stood guard on the night the fire died, and saw a shadow leave the furnace. They have hunted it ever since. They kill one suspect at a time, and the list still has saints on it.

> "I saw you that night. Run." / „Ich sah dich in jener Nacht. Lauf.“

**Paragon, the Standard Bearer.** Paragon commanded the guard of the god and has never accepted its death. Whoever says that the fire is out is a traitor. Behind their banner, an army of the faithful marches into any fire without a question.

> "The god lives. You will kneel. Thank you." / „Der Gott lebt. Du wirst knien. Danke.“

**Barrow, the Wreck Eater.** Barrow buried the dead of a thousand battles, until they found a spark in one of them. Since then they bury nobody. They devour the fallen of both sides, to gather the god again inside themselves.

> "Come to me, broken ones. You will march again." / „Kommt zu mir, ihr Zerbrochenen. Ihr werdet wieder marschieren.“

**Tempest, the Caged Storm.** Tempest hung in chains above the furnace and heard what raged inside. It was no god. It was a storm, and the furnace was its prison. Tempest broke the chains and carries a piece of it in their heart.

> "There was no god. There was only the, do you hear it, it is here." / „Da war kein Gott. Da war nur der, hört ihr ihn, er ist hier.“

**Toll, the Siege Bell.** Toll's bell woke the furnace every morning. On the last morning it stayed silent. So Toll built a gun as large as the bell, and will break the world open until something down there answers.

> "Three strikes for the wall. The fourth is for you." / „Drei Schläge für die Mauer. Der vierte ist für euch.“

**Brood, the Machine Mother.** Brood was casting ten thousand young when the fire died, and all of them went cold in their arms. Now they give birth without rest and send every child into the war. One of them will be the god.

> "Fly, Oda. Burn them all, and come home." / „Flieg, Oda. Verbrenne sie alle, und komm nach Hause.“

## The opening

The narrator speaks this when the game starts. It must not answer anything from "What nobody knows".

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
