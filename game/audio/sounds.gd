class_name Sounds
extends Node
## Plays all sounds, the voices of the saints and the music. `tools/make_sounds.py` makes the
## sounds; the voices and the music are described in `docs/soundtrack.md`.

const STREAMS := {
	"gun": preload("res://game/audio/gun.wav"),
	"cannon": preload("res://game/audio/cannon.wav"),
	"rocket": preload("res://game/audio/rocket.wav"),
	"mortar": preload("res://game/audio/mortar.wav"),
	"hammer_shot": preload("res://game/audio/hammer_shot.wav"),
	"crash": preload("res://game/audio/crash.wav"),
	"explosion": preload("res://game/audio/explosion.wav"),
	"explosion_big": preload("res://game/audio/explosion_big.wav"),
	"slag": preload("res://game/audio/slag.wav"),
	"stoke": preload("res://game/audio/stoke.wav"),
	"dash": preload("res://game/audio/dash.wav"),
	"lance": preload("res://game/audio/lance.wav"),
	"judgement": preload("res://game/audio/judgement.wav"),
	"hunted": preload("res://game/audio/hunted.wav"),
	"cloak": preload("res://game/audio/cloak.wav"),
	"eruption": preload("res://game/audio/eruption.wav"),
	"meltdown": preload("res://game/audio/meltdown.wav"),
	"reclaim": preload("res://game/audio/reclaim.wav"),
	"hover": preload("res://game/audio/hover.wav"),
	"click": preload("res://game/audio/click.wav"),
	"order": preload("res://game/audio/order.wav"),
	"deny": preload("res://game/audio/deny.wav"),
	"ready": preload("res://game/audio/ready.wav"),
	"place": preload("res://game/audio/place.wav"),
	"horn": preload("res://game/audio/horn.wav"),
	"toll": preload("res://game/audio/toll.wav"),
	"triumph": preload("res://game/audio/triumph.wav"),
	"alarm": preload("res://game/audio/alarm.wav"),
	"hymn": preload("res://game/audio/hymn.ogg"),
	"battle": preload("res://game/audio/battle.ogg"),
}
const BUSES := { "World": "sound/world", "Interface": "sound/interface", "Voices": "sound/voices", "Music": "sound/music" }
## In a big battle, the same sound again within this many seconds adds nothing.
const PAUSE := 0.055
const VOICES := 28
const FADE := 2.5

static var _self: Sounds

var _voices: Array[AudioStreamPlayer3D] = []
var _interface: AudioStreamPlayer
var _speaker := AudioStreamPlayer.new()
var _music: Array[AudioStreamPlayer] = []
var _listener := AudioListener3D.new()
var _track := ""
var _last := {}


func _ready() -> void:
	_self = self
	for bus: String in BUSES:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	# Hundreds of explosions must not overdrive the speakers.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "World"
		voice.unit_size = 16.0
		voice.max_db = 0.0
		add_child(voice)
		_voices.append(voice)
	_interface = AudioStreamPlayer.new()
	_interface.bus = "Interface"
	_interface.stream = AudioStreamPolyphonic.new()
	add_child(_interface)
	_interface.play()
	_speaker.bus = "Voices"
	add_child(_speaker)
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_linear = 0.0
		add_child(player)
		_music.append(player)
	for name: String in ["hymn", "battle"]:
		(STREAMS[name] as AudioStreamOggVorbis).loop = true
	add_child(_listener)
	apply_volumes()


func _exit_tree() -> void:
	_self = null
	_interface.stop()
	_speaker.stop()
	_speaker.stream = null
	for voice in _voices:
		voice.stop()
		voice.stream = null
	for player in _music:
		player.stop()
		player.stream = null


func _process(delta: float) -> void:
	for i in 2:
		var player := _music[i]
		var wanted := 1.0 if player.stream and _track != "" and player.stream == STREAMS[_track] else 0.0
		player.volume_linear = move_toward(player.volume_linear, wanted, delta / FADE)
		if player.playing and player.volume_linear == 0.0:
			player.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, Settings.read("sound/quiet_in_background"))
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)


static func apply_volumes() -> void:
	if not _self:
		return
	AudioServer.set_bus_volume_linear(0, _curve(Settings.read("sound/master")))
	for bus: String in BUSES:
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), _curve(Settings.read(BUSES[bus])))


## Ears hear ratios: half of the way on a slider should sound half as loud.
static func _curve(value: float) -> float:
	return value * value


## A sound of the interface.
static func play(name: String) -> void:
	if _self:
		var playback: AudioStreamPlaybackPolyphonic = _self._interface.get_stream_playback()
		playback.play_stream(STREAMS[name])


## A line of a saint. Only one speaks at a time, so this ends the line before it.
static func speak(line: AudioStream) -> void:
	if _self:
		_self._speaker.stream = line
		_self._speaker.play()


## Whether one hears this line, or any line.
static func is_speaking(line: AudioStream = null) -> bool:
	return _self and _self._speaker.playing and (not line or _self._speaker.stream == line)


## A sound in the world, with a little variation.
static func play_at(name: String, place: Vector3, volume := 1.0) -> void:
	if not _self:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _self._last.get(name, -1.0) < PAUSE:
		return
	for voice in _self._voices:
		if not voice.playing:
			_self._last[name] = now
			voice.stream = STREAMS[name]
			voice.position = place
			voice.volume_linear = volume
			voice.pitch_scale = randf_range(0.9, 1.1)
			voice.play()
			return


## Fade over to another piece; empty for silence.
static func music(track: String) -> void:
	if not _self or _self._track == track:
		return
	_self._track = track
	if track == "":
		return
	var players := _self._music
	var player := players[0] if players[0].volume_linear < players[1].volume_linear else players[1]
	player.stream = STREAMS[track]
	player.play()


## Where the player's ears are: above the middle of the screen, higher when zoomed out.
static func listen_from(camera: RtsCamera) -> void:
	if _self:
		_self._listener.make_current()
		var focus := Vector3(camera.focus.x, 0, camera.focus.y)
		_self._listener.global_transform = Transform3D(camera.global_basis, focus + Vector3(0, camera.distance * 0.45, 0))


## Everything that starts to make a noise in this tick. Of each sound, only the one
## closest to the middle of the screen.
static func hear(heard: PackedFloat32Array, focus: Vector2) -> void:
	var closest := {}
	for i in range(0, heard.size(), 5):
		var place := Vector3(heard[i + 1], heard[i + 2], heard[i + 3])
		var sound := _name_of(int(heard[i]), heard[i + 4])
		var distance := Vector2(place.x, place.z).distance_squared_to(focus)
		if sound != "" and (not closest.has(sound) or distance < closest[sound][0]):
			closest[sound] = [distance, place]
	for sound: String in closest:
		play_at(sound, closest[sound][1], 0.45 if sound == "gun" else 0.8)


static func _name_of(kind: int, size: float) -> String:
	match kind:
		GameSim.MUZZLE:
			# The flash tells the weapon, see `World::shoot`.
			if size < 0.35:
				return "gun"
			if size < 0.5:
				return "rocket"
			if size < 0.7:
				return "cannon"
			return "mortar" if size < 1.5 else "judgement"
		GameSim.EXPLOSION:
			return "explosion" if size < 3.4 else "explosion_big"
		GameSim.DEATH:
			return "crash" if size < 3.0 else "explosion_big"
		GameSim.STOKE:
			return "stoke"
		GameSim.CRASH:
			# The small one is Toll, digging in.
			return "explosion_big" if size > 2.8 else "place"
		GameSim.ERUPTION:
			return "eruption"
		GameSim.COMMANDER_SHOT:
			return "hammer_shot"
	return ""
