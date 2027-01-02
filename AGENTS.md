# Agent instructions

## Writing technical text

Use ASD-STE100 Simplified Technical English for all text that explains something: the changelog, docs, README, tooltips, error messages, commit messages and code comments. It does not apply to lore: for briefings, voice lines, announcements and story, obey [docs/lore.md](docs/lore.md#writing-lore-and-story). German technical text follows the same idea, see [German technical text](#german-technical-text).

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
