![Deus Ferrum](brand/key-art.png)

# Deus Ferrum

A low poly strategy game with thousands of units, in which you fight in the front line yourself, as a commander. Early playtest version: numbers are not balanced, and a lot is missing.

- Waves march down the lanes on their own. Lead them as a commander, and break the towers that stop them.
- Order squads for your waves, and pick a specialization with units that only your commander has.
- 1v1 to 5v5 over the internet or in your own network, with bots for empty places, or alone against bots.

## Download

Get the latest version from the [website](https://deusferrum.dev/) or from [Releases](https://github.com/nerdbeere/deus-ferrum/releases/latest). After that, the game updates itself.

**macOS 11 or later:** `deus-ferrum-<version>-macos.zip`

1. Unpack it and move the app to your Applications folder. Updates need this step.
2. Open it. macOS refuses the first time, because the app is not registered with Apple.
3. Go to System Settings, Privacy & Security, and choose "Open Anyway".
4. Allow access to the local network if macOS asks. It is needed to find matches.

**Windows 10 or later:** `deus-ferrum-<version>-windows.zip`

1. Unpack it into a folder of your own, for example in Documents.
2. Start `Deus Ferrum.exe`. If Windows warns, choose "More info" and "Run anyway".
3. Allow access to private networks, to play over LAN.

All players of a LAN match need the same version.

## Development

Needs Godot 4.8 and Rust 1.93.

```sh
cd rust && cargo build && cargo test
```

Then open the project in Godot. After changing Rust code, build again and restart the editor.

`tools/release.sh 0.2.0` publishes a new version from `main`: it runs all tests on your computer, GitHub builds the downloads, and installed games update themselves. Write what is new for players under "Next" in `CHANGELOG.md` first.

- [Game design](docs/game-design.md)
- [Balance](docs/balance.md)
- [Technical decisions](docs/technical.md)
- [Identity](docs/identity.md)
- [Lore](docs/lore.md)
- [Campaign](docs/campaign.md) (contains the whole story)
- [Soundtrack](docs/soundtrack.md)
- [Translation](docs/translation.md)
