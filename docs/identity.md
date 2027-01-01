# Identity

The game is called **Deus Ferrum**. Its working title was Higher Bar.

Files are in [`brand/`](../brand). Rules of the game itself are in [game-design.md](game-design.md).

## Name

Latin for "God, Iron": two nouns side by side, like a creed. The god burned out, and what is left of it is iron. "The iron god" would be *deus ferreus*; the name is meant to be the harder, broken version.

- Pronounced DAY-us FERR-um. Always both words, in this order. In the logo in capitals.

## World

> God was a furnace that ate machines to keep the world warm. Nine years ago it went out. Now everyone fights over the last embers.

The god was a furnace, and the machines were its servants and its fuel. Since it died, each of its saints has an ember, and a people that would freeze without it. An ember only grows by another ember, so they march on each other. What happened, the places and the saints: [lore.md](lore.md).

What the rules mean in this world:

| In the game | In the world |
|---|---|
| Commander | Saint: an engine that cannot stay dead |
| Core | Reliquary: the last ember of the god, kept burning |
| Death and respawn | Martyrdom and resurrection |
| Wrecks and reclaim | Relics, and their harvest |
| Team bank | Tithe |
| Factory | Chapel: engines are cast and blessed there |
| Fog of war | The Dark |
| Giants | Cathedrals that walk |

Menus and tooltips keep the plain word where it explains a rule: "Metal", not "Holy iron". The world's words belong in names, lore, voice lines and announcements.

### Saints

These are the saints known so far. More can appear at any time, so the lore never gives their number.

| Commander | Title | Belief |
|---|---|---|
| Kiln | The Walking Foundry | The god can be cast again, if enough is melted down. So he says |
| Shrike | The Impaler | The god was murdered, and the guilty are still walking |
| Paragon | The Standard Bearer | The god only sleeps, and can be lit again |
| Barrow | The Wreck Eater | A little of the god is in every wreck, so no wreck may be wasted |
| Tempest | The Caged Storm | There was no god, only a machine that kept everyone in chains |
| Toll | The Siege Bell | The god sleeps, and has to be woken, whatever breaks |
| Brood | The Machine Mother | The god took her children, and somebody shoveled them in |

## Tone

Epic, dark and solemn. The machines mean every word they say. Everything is at stake, and there are no jokes.

- Faith, fire, iron, debt. No gore, no modern slang.
- Example announcements: "Burn, and be counted." / "Your saint has fallen. They will rise." / "Nothing is wasted. Nothing is forgiven."
- How to write briefings and voice lines, and how each saint speaks: [AGENTS.md](../AGENTS.md).

## Colors

| Name | Hex | Use |
|---|---|---|
| Soot | `#0B0A0C` | Backgrounds |
| Iron | `#2A292E` | Panels, machine bodies |
| Bone | `#D9CDB8` | Text, wordmark, masks |
| Brass | `#A9792F` | Borders, halos, ornaments |
| Ember | `#FF6A1A` | The one accent: eyes, fire, what needs attention |
| White heat | `#FFC46B` | Core of a flame, highlights |
| Dried blood | `#6E1414` | Banners and large dark areas, never text |

Mostly soot and iron, some bone and brass, very little ember. If everything glows, nothing does.

**Team colors stay blue and red in a match.** Being able to tell friend from enemy goes before mood. Each other player has an own shade of the color of the team, and so have the units of that player's army. All shades of one team stay close together: no shade of blue may look like red. The dark look comes from the ground, sky, light and interface.

## In a match

The map is what the fire left behind. Every part of it also tells the player something:

| Place | Look | Meaning |
|---|---|---|
| Open ground | The crust: matt plates of cold slag, broken, with soot, ash and shell holes, still warm below in a few places | Free to walk; gaps, cracks and holes are only decoration |
| Roads | Trodden bone dust with ruts | The way between the Cores |
| Sanctuary | A hearth: riveted iron around a crucible, in which the melt burns in the color of the team, with smokestacks and a broken halo | Heals its own and burns enemies, up to the ring of brass |
| Melt | Liquid metal that flows slowly, brightest at the shore, below the broken edge of the crust | Stops units, not shots |
| Thickets | Tangles of torn pipes, girders and cable | Stop units and shots |
| Rocks | Black slag glass that burst through the crust, with dead foundries between the blades | Stop units and shots |
| Chokes | Ember crystals | Worth fighting for |
| Core | A foundry with four smokestacks between blades in the team color; the ember burns small and bright between eight claws | Defend it; claws break off as it takes damage |
| Bastion | Horned mask of iron with one eye, on a pillar | The eye is brighter the more it has shot at a commander |
| Works | Small foundries, open above, so that one sees what they cast | Scenery. They grow with the level of the team, and nobody can use or hurt them |

Saints are black iron, burnt on the side that faced the furnace, with one place where their ember burns. Each has one relic that no other has, and one can see it from above:

| Saint | Relic |
|---|---|
| Kiln | Open crucible full of melt on the back |
| Shrike | Thorns on the back that carry pieces of its victims |
| Paragon | Halo of thorns, and a banner that shows the furnace burning |
| Barrow | Open maw with the parts it has devoured; the heap shows its load |
| Tempest | Storm in a cracked cage, above four torn chains |
| Toll | Cracked bell in an open tower, and a gun as wide as the bell |
| Brood | Two rows of casting moulds, some of them open |

Common engines were cast in great numbers, so they carry no relic. They are iron with plates in the color of the team, and each has a shape that one knows from above:

| Unit | Shape |
|---|---|
| Bot | Acolyte, bent forward under a long hood that points backwards |
| Anti-armor | Bearer under a rack with three rockets |
| Tank | Ram with a keel; the turret has two horns |
| Artillery | Organ of eight rocket tubes on tracks |
| Wasp | Spearhead between four blades that beat |
| Breaker | Furnace on six toothed wheels, with a ram in front |
| Warden | Shrine on four legs, with a fire inside and two rings around it |
| Colossus | Cathedral that walks: steep roof, burning windows, a spire on each shoulder |

The units of a specialization belong to one saint. Each of them takes a shape from that saint, for example a furnace for the Stoker of Kiln, or a bell for the Bombard of Toll. They still have the plates in the color of their player. What they do must show in their shape: a dome, a crane, a hammer, mines.

Gaps never run across roads, bases or shores, so that they are not mistaken for a border or an attack. They glow in a few places only.

The sun is low and weak, and smoke drifts across it. The fires in towers and works light up the ground and the units around them, in the same warm color for both teams. This light does not show the range of a tower. Only the ground and the rocks are dark: units keep their bright team colors.

Relics of the furnace lie in the melt: a broken halo, a ladle, moulds, the arm of a giant, and chains that go under the crust. They are never on open ground, where they would look like wrecks or units. They show no body of the god, no human figure and no bones.

## Interface in a match

A player must understand it at first sight. That is more important than how it looks.

- Plates of dark iron with a rivet in each corner. No texture behind text.
- Things stand where they are used: metal next to what it buys, the state of a Core next to its health.
- A button that can be used now has a bright frame. Everything else is gray. A lock means "comes at a later level".
- Every button shows its name. The tooltip only adds details.
- One line at the top says what to do now.
- Pirata One only for the name of the commander and for announcements.

## Type

| Font | Use |
|---|---|
| Pirata One | Titles, commander names, "Victory" and "Defeat". Never below about 28 px and never for whole sentences |
| Barlow Condensed | Everything else: interface, numbers, text |

Both are under the SIL Open Font License and are in `brand/fonts` with their licenses.

## Emblem

A furnace mask in a broken halo, held by three nails. The halo is broken because the god is dead; the fire behind the mask is what is left of it.

| File | Use |
|---|---|
| `logo.svg` | Main logo, stacked |
| `logo-wide.svg` | Wide spaces |
| `wordmark.svg` | Where the emblem is already visible |
| `emblem.svg` | Alone, from about 48 px |
| `emblem-mono.svg` | One color, and very small sizes |
| `icon.svg` | App icon, same as `icon.svg` in the project root |
| `crests/` | One crest per commander |
| `pitch/` | Pitch deck: open `index.html`, or `deus-ferrum-pitch.pdf` |
| `key-art.png` | Title picture, made from the game's own models |

- Always on a dark background, with free space of at least one long halo spike around it.
- Do not close the halo, turn the emblem or change the color of the fire.

## Crests

Every commander has a shield with three nails on top and one sign in the middle. In the interface the crest stands for the commander, in place of a portrait.

| Commander | Sign | Field |
|---|---|---|
| Kiln | Burning crucible | Rust |
| Shrike | Beak between six blades | Dried blood |
| Paragon | War banner | Dark bone |
| Barrow | Glowing maw | Moss |
| Tempest | Crystal in a broken ring | Night blue |
| Toll | Bell with a burning clapper | Slate |
| Brood | Ribbed brood chamber between eight legs | Amber brown |

A crest shows who the commander is, never which team it is on. Teams are shown by blue and red alone.

## Shapes

- Everything is low poly: flat facets, lit from the upper left.
- Tall and pointed: spires, blades, nails, narrow glowing windows.
- One halo, mask or relic per machine. More turns into noise at game distance.

## Keep clear of

- **Symbols and words of other game worlds.** Everything here is our own invention. No eight-pointed stars, double-headed eagles, skulls in cogs or wax seals with scripture.
- **Real extremist symbols.** Blackletter with black, white and red, iron crosses and runes are read politically, especially in Germany. Bone, brass and ember keep a clear distance.
- **Real religions.** The faith is invented. No real prayers, saints or scripture.
