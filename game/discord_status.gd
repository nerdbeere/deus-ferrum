class_name DiscordStatus
extends Node
## Tells the Discord app what the player does at the moment. See `rust/godot/src/discord.rs`.

const INTERVAL := 1.0

var session: Session
## The running match, as soon as it is on the screen.
var game: GameSim:
	set(value):
		game = value
		if game:
			_since = int(Time.get_unix_time_from_system() - game.seconds())

var _discord := Discord.new()
var _wait := 0.0
## What Discord knows, so that it only hears about changes.
var _shown: Array = []
## Unix time at which the match began.
var _since := 0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = INTERVAL
	var status := _status() if Settings.read("online/discord") else []
	if status == _shown:
		return
	_shown = status
	if status.is_empty():
		_discord.hide()
	else:
		_discord.callv("show", status)


## Two lines, since when, and a crest with its text.
func _status() -> Array:
	if session.phase() == Session.IN_LOBBY:
		return [tr("In the lobby"), "", 0, "", ""]
	if session.phase() != Session.PLAYING:
		return [tr("In the menu"), "", 0, "", ""]
	if not game:
		return _shown
	var commander := Commanders.of(game.commander_kind())
	var size_ := tr("%d vs %d") % [game.team_size(0), game.team_size(1)]
	if not game.has_cores():
		size_ = tr("Endless battle") + ", " + size_
	return [commander.name, size_, _since, commander.name.to_lower(), tr(commander.title)]
