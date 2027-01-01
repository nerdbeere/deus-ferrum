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

The story is clear first and epic second. A player who hears a text once must be able to answer: who speaks, what happened, what do they want, and what is lost if they fail? If not, write it again.

[docs/campaign.md](docs/campaign.md) has the truth about the world. Every text must fit to it. Only the campaign gives its secrets away.

### Who speaks

- **Briefings:** a narrator outside the world, always reliable, who speaks to the player. They say where we are, who is there, what these people want, and what is lost if the player fails. One briefing is at most 60 words, and ends with an order. Then the people who are there talk.
- **Conversations:** two to four lines of at most 18 words. Somebody asks, somebody answers. An answer can be a lie, but it must be an answer.
- **Voice lines in a match:** the saints, in the first person. One breath long, about 12 words at most.
- **Announcements:** the narrator, at most 8 words.

### How it sounds

- Say what happens: "Kiln shut the door, and God died." Not: "The fire fell silent."
- Use names, numbers and places: ten thousand children, nine nights, Slagford. Not: many, soon, somewhere.
- Short, hard sentences with strong verbs: burn, break, march, freeze. Read them aloud.
- Everybody wants something that a player understands at once: a child back, a warm city, revenge.
- People talk like people. They ask, answer, interrupt and lie.
- A large picture needs a small one next to it: ten thousand stand in the cold, and one of them is called Nils.
- Deadly serious. No irony, no wordplay, no jokes.

Reference briefing:

> This is Slagford, the only way across the melt. Paragon holds it. He has an ember and an army that lives by it. This morning he threw Kiln back into the river. Break his two bastions, take his Core, and bring the ember home.

> Das ist Schlackenfurt, der einzige Weg durch die Schmelze. Paragon hält ihn. Er hat eine Glut und eine Armee, die von ihr lebt. Heute Morgen warf er Kiln zurück in den Fluss. Brich seine zwei Bastionen, nimm seinen Kern und bring die Glut nach Hause.

### Never

- Prophecies and chosen ones.
- A question that the story does not answer. The only one is who built the furnace.
- Sayings that sound deep and mean nothing. If nobody can say what a line means, delete it.
- Abstract words in the place of things: "the truth", "the darkness", "what remains".
- Cute details. A child is brave or afraid, never sweet.

### Saints and children

It must be clear who speaks without a name.

|Saint|German|English|Speaks|Example|
|---|---|---|---|---|
|Kiln|er|he|Short orders. Avoids every question about that night|"Nine nights. Get ready to march."|
|Shrike|sie|she|Few words, always to the prey|"I saw you that night. Run."|
|Paragon|er|he|Courteous; gives orders as if already obeyed|"They are fuel. So are you. So am I."|
|Barrow|er|he|Gentle and terrible; counts the dead|"Four million, Kiln. I carried out every one of them."|
|Tempest|sie|she|Quick; breaks off sentences|"There was no god. There was only the, do you hear it, it is here."|
|Toll|sie|she|Slow; counts down to the blow|"Three strikes for the wall. The fourth is for you."|
|Brood|sie|she|A mother at war; every child has a name|"Fly, Oda. Burn them all, and come home."|
|Oda|sie|she|Fast and bright; says what she sees|"One tower is down! One more!"|
|Bram|er|he|Few words, stubborn, loyal|"I am holding the wall. But I want an answer after this."|
|Ilse|sie|she|Asks what nobody wants to hear|"Did we do that?"|

- More saints will be added. Never give their total number or call the known ones all there are, and never build a plot that only works with exactly these.
- A new saint needs a row here before its first line is written: a pronoun, a way of speaking that no other saint has, and an example. It also needs a row in "Who wants what" in [docs/campaign.md](docs/campaign.md).

### English and German

- Write both together. German is rewritten until it sounds native, never translated word for word. Facts, names and orders are the same in both.
- Use the pronoun from the table in both languages. A commander that the player has chosen, in tooltips and announcements, stays "they".
