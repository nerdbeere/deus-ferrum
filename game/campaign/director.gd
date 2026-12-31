class_name Director
extends PanelContainer
## Leads through a mission of the campaign: says what to do next, and lets the saints speak
## when something happens. It only watches; the rules are in `rust/sim/src/mission.rs`.

## Between two lines, in seconds.
const PAUSE := 1.2
## A line that had to wait this long is about something that is over.
const STALE := 14.0

var _sim: GameSim
var _mission := 0
## Lines that were said, or wait for their turn: each is only said once.
var _said := {}
## Pairs of a line and the second at which it was asked for.
var _queue: Array[Array] = []
var _wait := 0.0
var _crest := TextureRect.new()
var _name := Style.title("", 24, Style.EMBER)
var _text := Style.label("", 20)
var _was_alive := true
var _had_saint := false


static func create(sim: GameSim) -> Director:
	var director := Director.new()
	director._sim = sim
	director._mission = sim.mission()
	return director


func _ready() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.custom_minimum_size = Vector2(66, 78)
	row.add_child(_crest)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	column.add_child(_name)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(330, 0)
	column.add_child(_text)
	for part: Control in [row, _crest, column]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	Sounds.duck(false)


## What to do now, in one sentence.
func goal() -> String:
	match _mission:
		0:
			if not _sim.is_core_guarded(1):
				return "Destroy the enemy Core and take the ember."
			if _sim.bastions(1) > 1:
				return "Advance with your waves and destroy the first enemy bastion."
			return "Destroy the last bastion on the road. It protects the enemy Core."
		1:
			if _sim.has_saint_come():
				return "Destroy Brood. Brood carries the ember."
			if _sim.mission_wave() == 0:
				return tr("Press %s and build turrets between the roads and your Core.") % Settings.key_label("build")
			return tr("Protect your Core. Wave %d of %d") % [_sim.mission_wave(), _sim.mission_waves()]
		_:
			if _sim.factories().is_empty():
				return tr("Press %s and build a factory near your Core.") % Settings.key_label("build")
			# It stays an attack when the army gets smaller.
			if not _said.has("foundry_army"):
				return "Make an army. Kiln reclaims metal from the wrecks in the two passes."
			return "Lead your army to the enemy Core. Destroy it and take the ember."


## Call this after every tick.
func watch() -> void:
	if _sim.result() != 0:
		return
	var seconds := _sim.seconds()
	if seconds > 1.5:
		_say(["ford_start", "night_start", "foundry_start"][_mission])
	if seconds > 13.0:
		_say(["ford_demand", "night_walls", "foundry_rest"][_mission])
	var is_alive := _sim.commander() >= 0
	if _was_alive and not is_alive:
		_say("fallen")
	_was_alive = is_alive
	# Away from the field, the saint has no health either.
	var has_saint := _sim.saint_health() > 0.0
	var has_fallen := _had_saint and not has_saint
	_had_saint = has_saint
	match _mission:
		0:
			_watch_ford(has_fallen)
		1:
			_watch_night()
		_:
			_watch_foundry(has_fallen)


func _watch_ford(has_fallen: bool) -> void:
	if _sim.is_reclaiming():
		_say("ford_iron")
	if _sim.bastions(1) < 2:
		_say("ford_wall")
	if _sim.has_saint_come():
		_say("ford_come")
	if has_fallen:
		_say("ford_fall")
	if _sim.bastions(1) == 0:
		_say("ford_open")
	if not _sim.is_core_guarded(1) and _sim.core_health(1) < 0.57:
		_say("ford_mercy")
		_say("ford_answer")


func _watch_night() -> void:
	match _sim.mission_wave():
		1:
			_say("night_wave")
		3:
			_say("night_fly")
		5:
			_say("night_hollow")
		6:
			_say("night_eldest")
	if _sim.core_health(0) < 0.7:
		_say("night_core")
	if _sim.has_saint_come():
		_say("night_come")
		if _sim.saint_health() < 0.55:
			_say("night_oda")


func _watch_foundry(has_fallen: bool) -> void:
	if not _sim.factories().is_empty():
		_say("foundry_names")
	if _sim.is_reclaiming():
		_say("foundry_wrecks")
	if _sim.army_size() >= 60:
		_say("foundry_army")
	if has_fallen:
		_say("foundry_fall")
	if _sim.core_health(1) < 0.45:
		_say("foundry_warm")
	if _sim.core_health(1) < 0.15:
		_say("foundry_carry")


func _say(line: String) -> void:
	if not _said.has(line):
		_said[line] = true
		_queue.append([line, _sim.seconds()])


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _sim.result() != 0 or Sounds.is_speaking():
		return
	while not _queue.is_empty() and _sim.seconds() - _queue[0][1] > STALE:
		_queue.pop_front()
	if _queue.is_empty():
		return
	var key: String = _queue.pop_front()[0]
	var line: Array = Campaign.LINES[key]
	var kind := Campaign.kind_of(line[0])
	_crest.texture = preload("res://game/ui/emblem.svg") if kind == Campaign.NARRATOR else Commanders.of(kind).crest
	_name.visible = kind != Campaign.NARRATOR
	_name.text = "" if kind == Campaign.NARRATOR else Commanders.of(kind).name
	_text.text = line[1]
	reset_size()
	var voice := Campaign.voice(key)
	Sounds.speak(voice)
	Sounds.duck(true)
	var length := voice.get_length()
	_wait = length + PAUSE
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.2)
	tween.tween_interval(length + 0.3)
	tween.tween_callback(Sounds.duck.bind(false))
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
