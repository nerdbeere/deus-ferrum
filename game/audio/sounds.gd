class_name Sounds
extends Node
## Plays all sounds, the voices of the saints and the music. `tools/make_sounds.py` makes the
## sounds; the voices and the music are described in `docs/soundtrack.md`.

const FOLDER := "res://game/audio/"
const MUSIC := {
	"hymn": preload("res://game/audio/hymn.ogg"),
	"battle": preload("res://game/audio/battle.ogg"),
}
const BUSES := { "World": "sound/world", "Interface": "sound/interface", "Voices": "sound/voices", "Music": "sound/music" }
## In a big battle, the same sound again within this many seconds adds nothing.
const PAUSE := 0.055
const VOICES := 36
const FADE := 2.5
## Commanders come first: when all voices are busy, they take one from the others.
enum Rank { CROWD, WORLD, COMMANDER }
## How loud a sound of the world is, if not 0.8, and what matters more than the crowd.
const VOLUMES := {
	"gun": 0.4, "hit": 0.3, "crash_small": 0.55, "blast": 0.75, "giant_step": 0.7,
	"explosion_big": 0.9, "barrage": 1.0, "giant_fall": 1.0, "judgement": 1.0, "eruption": 1.0, "fall": 1.0,
}
const LOUD: Array[String] = ["explosion_big", "barrage", "giant_fall", "salvo", "judgement", "eruption"]
## A battle fades from the background within this many seconds.
const WAR_FADE := 5.0
## Rockets that start from higher up come from a wasp.
const WASP_HEIGHT := 4.5
## The music while somebody speaks, and how fast it gets there.
const DUCKED := 0.35
const DUCK_SECONDS := 0.4

static var _self: Sounds

## Every sound with its versions, by name.
static var _streams: Dictionary[String, Array] = {}

var _voices: Array[AudioStreamPlayer3D] = []
var _ranks: PackedInt32Array
var _started: PackedFloat64Array
var _ambience := AudioStreamPlayer.new()
var _war := AudioStreamPlayer.new()
## From 0 to 1: how much is fought at the moment.
var _heat := 0.0
var _distance_filter := AudioEffectLowPassFilter.new()
var _interface: AudioStreamPlayer
var _speaker := AudioStreamPlayer.new()
var _music: Array[AudioStreamPlayer] = []
var _listener := AudioListener3D.new()
var _track := ""
var _is_ducked := false
var _duck := 1.0
var _last := {}


func _ready() -> void:
	_self = self
	for bus: String in BUSES:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	# Hundreds of explosions must not overdrive the speakers.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), _distance_filter)
	# The music makes room for a loud battle.
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "World"
	duck.threshold = -26.0
	duck.ratio = 2.5
	duck.attack_us = 30000.0
	duck.release_ms = 900.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), duck)
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "World"
		voice.unit_size = 16.0
		voice.max_db = 0.0
		add_child(voice)
		_voices.append(voice)
	_ranks.resize(VOICES)
	_started.resize(VOICES)
	for player: AudioStreamPlayer in [_ambience, _war]:
		player.stream = _find("ambience" if player == _ambience else "war")
		(player.stream as AudioStreamOggVorbis).loop = true
		player.bus = "World"
		player.volume_linear = 0.0
		add_child(player)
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
	for track: String in MUSIC:
		(MUSIC[track] as AudioStreamOggVorbis).loop = true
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
	for player: AudioStreamPlayer in _music + [_ambience, _war]:
		player.stop()
		player.stream = null


func _process(delta: float) -> void:
	var duck := DUCKED if _is_ducked else 1.0
	if _duck != duck:
		_duck = move_toward(_duck, duck, delta / DUCK_SECONDS)
		apply_volumes()
	for i in 2:
		var player := _music[i]
		var wanted := 1.0 if player.stream and _track != "" and player.stream == MUSIC[_track] else 0.0
		player.volume_linear = move_toward(player.volume_linear, wanted, delta / FADE)
		if player.playing and player.volume_linear == 0.0:
			player.stop()
	# Wind and far guns belong to a match.
	_heat = move_toward(_heat, 0.0, delta / WAR_FADE)
	var is_match := _track == "battle"
	_follow(_ambience, 0.5 if is_match else 0.0, delta)
	_follow(_war, _heat * 0.55 if is_match else 0.0, delta)


static func _follow(player: AudioStreamPlayer, volume: float, delta: float) -> void:
	player.volume_linear = move_toward(player.volume_linear, volume, delta * 0.4)
	if player.volume_linear > 0.0 and not player.playing:
		player.play()
	elif player.volume_linear == 0.0 and player.playing:
		player.stop()


## One of the versions of a sound.
static func _find(name: String) -> AudioStream:
	if not _streams.has(name):
		var versions: Array[AudioStream] = []
		for ending: String in [".wav", ".ogg", "_2.wav", "_3.wav"]:
			if ResourceLoader.exists(FOLDER + name + ending):
				versions.append(load(FOLDER + name + ending))
		_streams[name] = versions
	return _streams[name].pick_random()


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
		var volume := _curve(Settings.read(BUSES[bus]))
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), volume * (_self._duck if bus == "Music" else 1.0))


## Ears hear ratios: half of the way on a slider should sound half as loud.
static func _curve(value: float) -> float:
	return value * value


## A sound of the interface.
static func play(name: String, pitch := 1.0) -> void:
	if _self:
		var playback: AudioStreamPlaybackPolyphonic = _self._interface.get_stream_playback()
		playback.play_stream(_find(name), 0.0, 0.0, pitch)


## A line of a saint. Only one speaks at a time, so this ends the line before it.
static func speak(line: AudioStream) -> void:
	if _self:
		_self._speaker.stream = line
		_self._speaker.play()


## Whether one hears this line, or any line.
static func is_speaking(line: AudioStream = null) -> bool:
	return _self and _self._speaker.playing and (not line or _self._speaker.stream == line)


## A sound in the world, with a little variation.
static func play_at(name: String, place: Vector3, volume := 1.0, rank := Rank.WORLD) -> void:
	if not _self:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _self._last.get(name, -1.0) < PAUSE:
		return
	var index := _self._free_voice(rank)
	if index < 0:
		return
	_self._last[name] = now
	_self._ranks[index] = rank
	_self._started[index] = now
	var voice := _self._voices[index]
	voice.stream = _find(name)
	voice.position = place
	voice.volume_linear = volume
	voice.pitch_scale = randf_range(0.95, 1.05)
	voice.play()


## A silent voice, or else the oldest one of a lower rank.
func _free_voice(rank: Rank) -> int:
	var oldest := -1
	for i in VOICES:
		if not _voices[i].playing:
			return i
		if _ranks[i] < rank and (oldest < 0 or _started[i] < _started[oldest]):
			oldest = i
	return oldest


## An attack or an ability of a commander: `what` is "shot", "hit", or 1 to 4.
static func play_commander(kind: int, what: String, place: Vector3, is_own: bool) -> void:
	var name: String = Commanders.of(kind).name.to_lower()
	play_at("%s_%s" % [name, what], place, 1.0 if is_own else 0.75, Rank.COMMANDER)


## Quieter music while somebody speaks.
static func duck(on: bool) -> void:
	if _self:
		_self._is_ducked = on


## Fade over to another piece; empty for silence.
static func music(track: String) -> void:
	if not _self or _self._track == track:
		return
	_self._track = track
	if track == "":
		return
	var players := _self._music
	var player := players[0] if players[0].volume_linear < players[1].volume_linear else players[1]
	player.stream = MUSIC[track]
	player.play()


## Where the player's ears are: above the middle of the screen, higher when zoomed out.
static func listen_from(camera: RtsCamera) -> void:
	if _self:
		_self._listener.make_current()
		var focus := Vector3(camera.focus.x, 0, camera.focus.y)
		_self._listener.global_transform = Transform3D(camera.global_basis, focus + Vector3(0, camera.distance * 0.45, 0))
		# From high above, a battle sounds dull.
		_self._distance_filter.cutoff_hz = remap(clampf(camera.distance, 40.0, 160.0), 40.0, 160.0, 20000.0, 3500.0)


## Everything that starts to make a noise in this tick. Of each sound, only the one
## closest to the middle of the screen. The own commander at `own` makes its noise itself.
static func hear(heard: PackedFloat32Array, focus: Vector2, own: Vector3) -> void:
	var closest := {}
	for i in range(0, heard.size(), 5):
		var kind := int(heard[i])
		var place := Vector3(heard[i + 1], heard[i + 2], heard[i + 3])
		if kind == GameSim.COMMANDER_HIT:
			var saint := int(heard[i + 4])
			play_commander(saint % GameSim.OWN_HIT, "hit", place, saint >= GameSim.OWN_HIT)
			continue
		if kind >= GameSim.COMMANDER_SHOT:
			var is_own := Vector2(place.x, place.z).distance_to(Vector2(own.x, own.z)) < 1.0
			if kind == GameSim.COMMANDER_SHOT:
				play_commander(int(heard[i + 4]), "shot", place, is_own)
			elif not is_own:
				play_commander(int(heard[i + 4]), str(kind - GameSim.COMMANDER_CAST + 1), place, false)
			continue
		var sound := _name_of(kind, heard[i + 4], place.y)
		var distance := Vector2(place.x, place.z).distance_squared_to(focus)
		if sound != "" and (not closest.has(sound) or distance < closest[sound][0]):
			closest[sound] = [distance, place]
	if _self:
		@warning_ignore("integer_division")
		_self._heat = minf(_self._heat + heard.size() / 5 * 0.006, 1.0)
	for sound: String in closest:
		play_at(sound, closest[sound][1], VOLUMES.get(sound, 0.8), Rank.WORLD if sound in LOUD else Rank.CROWD)


static func _name_of(kind: int, size: float, height: float) -> String:
	match kind:
		GameSim.MUZZLE:
			# The flash tells the weapon, see `World::shoot`: 0.3 and 0.12 for each meter of
			# the explosion.
			if size < 0.35:
				return "gun"
			if size < 0.50:
				return "rocket"
			if size < 0.54:
				# Wasps and turrets are the same in this.
				return "rocket" if height > WASP_HEIGHT else "cannon"
			if size < 0.59:
				return "cannon"
			if size < 0.7:
				return "beam"
			return "salvo" if size < 1.5 else "judgement"
		GameSim.IMPACT:
			return "hit"
		GameSim.EXPLOSION:
			if size < 2.0:
				return "blast"
			return "explosion" if size < 3.4 else "barrage"
		GameSim.DEATH:
			if size < 1.2:
				return "crash_small"
			return "crash" if size < 3.0 else "giant_fall"
		GameSim.STOKE:
			return "stoke"
		GameSim.CRASH:
			# The small one is a commander who lands after a jump.
			return "explosion_big" if size > 2.8 else "place"
		GameSim.ERUPTION:
			return "eruption"
		GameSim.GIANT_STEP:
			return "giant_step"
	return ""
