# Soundtrack

Dark, epic and industrial: low brass, war drums, anvils, bells and a choir without words. All pieces are in D minor, so that they fit together.

| File in `game/audio` | Where | Length |
|---|---|---|
| `overture.ogg` | Under the narrator when the game starts | 18.5 s |
| `hymn.ogg` | Menu, repeats | 114.5 s |
| `battle.ogg` | Match, repeats. The website uses it for the trailer | 157.1 s, 72 bars at 110 bpm |

## Rights

ElevenLabs made the music (model `eleven_music_v2_5`) and the voice of the narrator. The account has the Creator plan. Its [music terms](https://elevenlabs.io/music-terms) of 9 October 2026 allow the music in an indie game, without a credit. They end if:

- the game earns 500,000 US dollars or more in all, or
- the publisher earns 1,000,000 US dollars or more with games in one year.

Then the game needs a different plan within 60 days. The source code of the game does not include a license for the music. Do not offer the music as a library that others can use.

`tools/make_sounds.py` computes all other sounds. Nobody else has rights to them.

## Make a new piece

Never use the name of an artist, a song or an album in a prompt. The terms forbid it. All prompts start with: "Dark epic orchestral industrial score in D minor, crisp modern cinematic production".

- **Overture:** the great hits must come at 4.2, 8.3 and 12.3 seconds. The voice starts at `VOICE_STARTS` in `game/ui/splash.gd`, so that each hit leads into a line. If the hits move, change `VOICE_STARTS` and `CUES`.
- **Menu:** begins and ends quietly. The last 3 seconds fade into the first 3.
- **Battle:** steady, without a finale or a melody that draws attention. Cut it after a whole number of bars.
- **Loudness:** -15 LUFS for the overture, -16 for the menu and -18 for the match.
