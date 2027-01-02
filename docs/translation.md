# Translation

The game and the website exist in English and German. [AGENTS.md](../AGENTS.md) has the style for technical text. [lore.md](lore.md#writing-lore) has the style for lore.

## How it works

English is in the code, and it is the key. A PO file contains the other language. If the English text changes, its key changes, and the German text needs an update.

| Texts | English | German |
|---|---|---|
| Game | In `game/*.gd` | `game/locale/de.po` |
| Messages of the server and the connection | In `rust/net` and `rust/godot` | `game/locale/de.po` |
| Home page, lore, technology and performance data | Between `{{` and `}}` in `site/*.html` | `site/de.po` |
| Menu, unit database, pages of commanders and units | In `tools/pages.py`, `site/texts.json` and `FACTS` in `rust/sim` | `site/de.po` |
| Names and tooltips on these pages | From the game | From `game/locale/de.po` |
| Changelog | `CHANGELOG.md` | `CHANGELOG.de.md` |

## Which language a player gets

- **Game:** the language of the system. If there is no translation, English. The player can change it in the settings under "General", also during a match. `game/language.gd` decides this.
- **Website:** English is at `/`, and German is at `/de/`. On the first visit, `site/language.js` opens the language of the browser. The language menu at the top overrides this for later visits. It opens the same page at the same place, with the same filters in the unit database. A link to a German page always opens the German page.

## Add a text to the game

1. Write the English text in the code. Labels, buttons and tooltips translate it without more work.
2. If the text has a `%s` or `%d`, translate it before you fill it in: `tr("Back in %d") % seconds`.
3. If the text has a number and a plural, use `tr_n("%d player", "%d players", number) % number`.
4. If you draw the text with `draw_string` or put several texts together, use `tr`. Make sure that the text changes with the language, see `_notification` in `game/hud/hud.gd`.
5. If the text is the name of a player, use `Style.name`. Names have no translation.
6. Add the German text to `game/locale/de.po`.
7. Run `python3 tools/translations.py`. It shows missing and unused texts, and texts without `tr`.

The server sends its messages in English, because an old game must understand a new server. If a message contains something variable, add it to `FILLED_IN` in `game/language.gd`.

## Add a text to the website

1. Write the English text between `{{` and `}}`, or in `t("...")` in `tools/pages.py`.
2. Add the German text to `site/de.po`.
3. Run `python3 tools/website.py build/site`. It stops if a text is missing or unused.

## Add a language

1. Add the language to `NAMES` in `game/language.gd` and to `LANGUAGES` in `tools/po.py`.
2. Create `game/locale/<language>.po`, and add it to `locale/translations` in `project.godot`.
3. Create `site/<language>.po` and `CHANGELOG.<language>.md`.
4. Add the names of the months to `tools/changelog.py`.
5. Set the number format in `game/language.gd` and in `number` in `tools/pages.py`.
6. Make sure that the fonts in `game/ui` contain all letters.

## Glossary

Use only these words. They are the same in the game, on the website and in the changelog.

| English | German |
|---|---|
| ability, passive, ultimate | Fähigkeit, passiv, ultimativ |
| ally, enemy | Verbündeter, Feind |
| army | Armee |
| attack, attack move | Angriff, Angriffsbewegung |
| bank | Bank |
| bastion | Bastion |
| Bot works, Tank works, Air works | Bot-Werk, Panzerwerk, Flugwerk |
| Colossus | Koloss |
| commander | Kommandant |
| cooldown | Abklingzeit |
| Core | Kern |
| crust | Kruste |
| damage, to take damage | Schaden, Schaden erleiden |
| drone | Drohne |
| factory | Fabrik |
| fog of war | Nebel des Krieges |
| foundry, hearth | Gießerei, Herd |
| giant | Gigant |
| health | Leben |
| hopper | Mulde |
| lane | Lane |
| level, rank | Stufe, Rang |
| map | Karte |
| match | Match |
| melt | Schmelze |
| meltdown | Kernschmelze |
| metal | Metall |
| range | Reichweite |
| to reclaim | sammeln |
| to root | festhalten |
| sanctuary, fountain | Heiligtum |
| shield | Schild |
| slag, slag glass | Schlacke, Schlackenglas |
| Sleeper | Schläfer |
| specialization | Spezialisierung |
| speed | Tempo |
| squad | Trupp |
| to stun | betäuben |
| tank, anti-armor, artillery, wasp | Panzer, Panzerabwehr, Artillerie, Wespe |
| team chat, global chat | Team-Chat, globaler Chat |
| tree (of a specialization) | Baum |
| upgrade, to upgrade | Ausbau, ausbauen |
| to improve an ability | eine Fähigkeit verbessern |
| wave | Welle |
| wreck | Wrack |

Names of commanders and maps stay as they are. Their titles and the names of abilities are translated.

### The world

| English | German |
|---|---|
| sun of iron | Sonne aus Eisen |
| the makers | die Erbauer |
| the fall, in the night of the fall | der Sturz, in der Nacht des Sturzes |
| ember | Glut |
| saint | Heiliger, Heilige |
| cult | Kult |
| The Deep Fire, Deepgrate | Das Tiefe Feuer, Tiefenrost |
| The Golden Choir, Highwatch | Der Goldene Chor, Hochwacht |
| The Thornborn, the Thornwood | Die Dorngeborenen, der Dornwald |
| The Unchained, the Masts | Die Entfesselten, die Masten |

### Units of the saints and giants

| Saint | English | German |
|---|---|---|
| Kiln | Stoker, Crucible, Smith | Heizer, Tiegel, Schmied |
| Barrow | Ghoul, Gravedigger, Grapnel | Ghul, Totengräber, Greifer |
| Shrike | Stalker, Falcon, Sower | Pirscher, Falke, Säer |
| Paragon | Cherub, Templar, Seraph | Cherub, Templer, Seraph |
| Tempest | Coil, Thunderhead, Zephyr | Spule, Donnerwolke, Zephyr |
| Toll | Bombard, Sapper, Rampart | Bombarde, Pionier, Bollwerk |
| Brood | Hatchery, Weaver, Leech | Brüter, Weber, Egel |
| All | Breaker, Warden, Colossus | Brecher, Hüter, Koloss |
