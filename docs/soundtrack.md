# Soundtrack

Dark, epic and industrial: low brass, war drums, anvils, bells and a choir without words. All pieces are in D minor, so that they fit together.

| File in `game/audio` | Where | Length |
|---|---|---|
| `overture.ogg` | Under the narrator when the game starts | 22.5 s |
| `hymn.ogg` | Menu, repeats | 114.5 s |
| `battle.ogg` | Match, repeats. The website uses it for the trailer | 157.1 s, 72 bars at 110 bpm |

## Rights

ElevenLabs made the music (model `eleven_music_v2_5`), the voice of the narrator and the voices of the saints (model `eleven_v4`). The account has the Creator plan. Its [music terms](https://elevenlabs.io/music-terms) of 9 October 2026 allow the music in an indie game, without a credit. They end if:

- the game earns 500,000 US dollars or more in all, or
- the publisher earns 1,000,000 US dollars or more with games in one year.

Then the game needs a different plan within 60 days. The source code of the game does not include a license for the music. Do not offer the music as a library that others can use.

`tools/make_sounds.py` computes all other sounds. Nobody else has rights to them.

## Voices of the saints

Each saint speaks in the commander selection, at the start and the end of a match, and when it uses its ultimate, destroys a commander, falls or rises. A player hears only their own commander. The voices are English in every language, and the interface shows the translated line.

`tools/make_voices.py` makes the recordings in `game/audio/voices`. ElevenLabs speaks each line, and then effects turn the speaker into a machine:

| Saint | Voice at ElevenLabs | Machine |
|---|---|---|
| Kiln | Adam | A blast furnace: deep and overdriven, with fire below each word |
| Shrike | Lily | A blade: thin and cold, half whisper, half steel |
| Paragon | Daniel | An organ: the voice becomes a chord of D minor in a cathedral |
| Barrow | Sully | A hopper of dead machines: very deep and hollow, with loose scrap |
| Tempest | Laura | A storm on a wire: the pitch jumps, and sparks interrupt the words |
| Toll | Jahanara | A bell: always the same low note, and each word rings on |
| Brood | Kimberly | A mother and her swarm: small voices repeat each word |

To add or change a line:

1. Write the English line in `LINES` in `game/audio/saint_voice.gd`. The style is in [lore.md](lore.md#writing-lore-and-story).
2. Write the German line in `game/locale/de.po`.
3. Set `ELEVENLABS_API_KEY`, and run `python3 tools/make_voices.py kiln_fall`. The name limits what the script makes.
4. Open the project in Godot, so that it imports the recording.

The script keeps the clean recordings in `build/voices`. If you change only an effect, a new run costs nothing while these files exist.

A new saint also needs a voice and an effect in `SAINTS` in the script. No other saint may have the same ones.

## Make a new piece

Never use the name of an artist, a song or an album in a prompt. The terms forbid it. All prompts start with: "Dark epic orchestral industrial score in D minor, crisp modern cinematic production".

- **Overture:** the great hits come at 4.2, 8.3, 12.3 and 16.3 seconds, and each brings a new picture. The second bar is there twice. If the hits move, change the times in `STORY` in `game/ui/splash.gd`.
- **Menu:** begins and ends quietly. The last 3 seconds fade into the first 3.
- **Battle:** steady, without a finale or a melody that draws attention. Cut it after a whole number of bars.
- **Loudness:** -15 LUFS for the overture, -16 for the menu and -18 for the match.
