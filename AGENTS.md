# Agent instructions

## Writing technical text

Use ASD-STE100 Simplified Technical English for all text that explains something: the changelog, docs, README, tooltips, error messages, commit messages and code comments. It does not apply to lore. German technical text follows the same idea, see [German technical text](#german-technical-text).

- Write one instruction in each sentence. Use the imperative: "Start the server."
- Use a maximum of 20 words in an instruction and 25 words in a description.
- Use a maximum of 6 sentences in a paragraph, and one topic.
- Use the active voice. Say who or what does the action.
- Use simple tenses: present, past and future. Do not use "has become" or "is running".
- Do not use the "-ing" form of a verb, unless it is part of a technical name.
- Use one word for one meaning, and the same word each time. Do not use synonyms for variety.
- Use approved STE words and the technical names of the game: Core, bastion, wave, lane, commander, wreck.
- Do not use idioms, metaphors, contractions or phrasal verbs.
- Keep articles: "the server", not "server". Use a maximum of 3 nouns in a row.
- Put a condition before the instruction: "If the build fails, read the log."
- Put a warning before the step that it applies to.
- Use a vertical list for three or more items or steps.

Changelog example:

- Before: "**Updates do not interrupt online matches any more:** when a new version comes out, the server has it within minutes, and running matches are played to the end."
- After: "**Updates do not stop online matches:** the server installs a new version in a few minutes. Players can complete their current match. A new match needs the new version."

Apply these rules to new text and to text that you change. Do not rewrite released changelog entries.

### German technical text

STE is a standard for English. These rules carry its idea into German. They apply to the German changelog, tooltips, messages and website.

- Obey the limits above: one instruction in each sentence, a maximum of 20 words in an instruction and 25 in a description.
- Address the player as "du", and use the imperative: "Starte das Spiel neu."
- Use the active voice. Do not use "man", or "werden" with a participle, if you can name who does the action.
- Use the present tense. For the past, use the perfect tense.
- Use verbs, not nouns made from verbs: "um das Spiel zu aktualisieren", not "zur Durchführung der Aktualisierung".
- Put a condition first, with "wenn": "Wenn Windows warnt, klicke auf ..."
- Divide a sentence that has more than one subordinate clause.
- Use the word from the glossary in [docs/translation.md](docs/translation.md), and the same word each time.
- Use a hyphen if a compound has more than two parts or an English part: "Bot-Werk", "LAN-Match".
- Write German quotation marks: „Einstellungen“.

Example:

- Before: "Nach erfolgter Aktualisierung wird ein Neustart des Spiels erforderlich."
- After: "Starte das Spiel nach dem Update neu."

## Texts that players see

The game and the website exist in English and German. If you add or change a text, write both in the same change. [docs/translation.md](docs/translation.md) tells you where. Then run `python3 tools/translations.py` for the game and the changelog, and `python3 tools/website.py build/site` for the website.

## Writing lore and story

For briefings, voice lines, announcements and every other text set in the world. World, saints and look: [docs/identity.md](docs/identity.md).

The measure is the opening of the game. If a text sounds smaller than this, write it again:

> You were built to serve a burning god. The god is dead, and the fire is almost gone. Across the ash, they are coming for what is left. Rise. And take theirs first.

### Who speaks

- **Briefings:** a narrator outside the world, always reliable, who speaks to the player. They say what has happened, who is coming and what is lost if the player fails. At most 40 words, ending in an order.
- **Voice lines:** the saints, in the first person. They can be wrong and contradict each other. One breath long, about 12 words at most.
- **Announcements:** the narrator, at most 8 words.
- The story is seen through the saints. Common engines appear in it, but do not tell it.

### How it sounds

- Epic, dark and direct. Everything is at stake, now: a fire, an army, a world.
- Short, hard sentences with strong verbs: burn, break, march, rise. Read them aloud. They need a beat, like a drum.
- Large pictures that everybody sees at once: a black sky, a drowned city, ten thousand machines. No small, clever details.
- Plain words. Epic comes from scale and rhythm, not from old or rare words, and not from many adjectives.
- What happens is always clear. What it means stays open; never explain it.
- Deadly serious. No irony, no wordplay, no jokes. The machines mean every word.

Reference briefing:

> The ford is burning. Kiln fell there this morning, and the line fell with them. Now Kiln has risen, and the enemy is already across the river. Take back the ford. If it is lost, the fire is lost.

> Die Furt brennt. Kiln fiel dort heute Morgen, und mit ihm die Linie. Jetzt ist er auferstanden, und der Feind steht schon diesseits des Flusses. Holt die Furt zurück. Fällt sie, erlischt das Feuer.

### Never

- Prophecies and chosen ones.
- New capitalized terms, unless the world cannot do without them.
- Named feelings. Show what the machine does instead.
- Quaint or cute details: a lost arm, a shovel, a list of names read aloud.
- Sayings that sound deep and mean nothing.

### Saints

It must be clear who speaks without a name. All stay within the same solemn world.

| Saint | German | Speaks | Example |
|---|---|---|---|
| Kiln | er | Commands the work of the fire; everything is fuel | "Feed the fire. Feed it everything." |
| Shrike | sie | Few words, always to the prey | "I saw you that night. Run." |
| Paragon | er | Courteous; gives orders as if already obeyed | "The god lives. You will kneel. Thank you." |
| Barrow | er | Gentle and terrible; talks to the wrecks | "Come to me, broken ones. You will march again." |
| Tempest | sie | Quick; breaks off sentences | "There was no god. There was only the, do you hear it, it is here." |
| Toll | sie | Slow; counts down to the blow | "Three strikes for the wall. The fourth is for you." |
| Brood | sie | A mother at war; every drone has a name | "Fly, Oda. Burn them all, and come home." |

- More saints will be added. Never give their total number or call the known ones all there are, and never build a plot that only works with exactly these.
- A new saint needs a row here before its first line is written: a German pronoun, a way of speaking that no other saint has, and an example.

### English and German

- Write both together. German is rewritten until it sounds native, never translated word for word. Facts, names and orders are the same in both.
- English: every saint is "they". Repeat the name where "they" could also mean a group.
- German: the pronoun from the table.
