class_name Story
extends Control
## Tells a part of the campaign: pictures with a slow camera, a voice, and subtitles.
## A click or Space goes on to the next picture, Escape skips the rest.

signal ended

const FADE := 0.8
## Before a line begins, and after it.
const BREATH := 0.7
const REST := 0.9

var _scenes: Array
var _index := -1
var _pictures := Control.new()
var _voice := AudioStreamPlayer.new()
var _speaker := Style.title("", 26, Style.EMBER)
var _text := Style.label("", 30)
var _crest := TextureRect.new()
var _tween: Tween
var _is_over := false


static func create(scenes: Array) -> Story:
	var story := Story.new()
	story._scenes = scenes
	return story


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var back := ColorRect.new()
	back.color = Style.SOOT
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pictures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pictures)
	_pictures.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.anchor_left = 0.14
	column.anchor_right = 0.86
	column.anchor_top = 0.6
	column.anchor_bottom = 0.94
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.custom_minimum_size = Vector2(0, 54)
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_crest)
	for label: Label in [_speaker, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_constant_override("outline_size", 10)
		label.add_theme_color_override("font_outline_color", Style.SOOT)
		column.add_child(label)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(0, 84)

	var hint := Style.label("Click: next   Esc: skip", 15, Color(Style.BONE, 0.5))
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_voice.bus = "Voices"
	add_child(_voice)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
	Sounds.duck(true)
	_next()


func _exit_tree() -> void:
	Sounds.duck(false)


func _next() -> void:
	_index += 1
	if _index >= _scenes.size():
		_end()
		return
	var scene: Array = _scenes[_index]
	var line: Array = Campaign.LINES[scene[1]]
	var stream := Campaign.voice(scene[1])
	var seconds := BREATH + stream.get_length() + REST
	var old := _pictures.get_child(-1) as Splash.Picture if _pictures.get_child_count() > 0 else null
	var picture := Splash.Picture.new()
	picture.texture = Campaign.picture(scene[0])
	picture.view = scene[2]
	_pictures.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The same picture goes on without a cut.
	var is_same := old != null and old.texture == picture.texture
	picture.modulate.a = 1.0 if is_same else 0.0
	if old:
		create_tween().tween_callback(old.queue_free).set_delay(0.0 if is_same else FADE)
	var camera := picture.create_tween()
	camera.tween_property(picture, "view", scene[3], seconds + FADE)
	if not is_same:
		picture.create_tween().tween_property(picture, "modulate:a", 1.0, FADE)

	var kind := Campaign.kind_of(line[0])
	_crest.texture = null if kind == Campaign.NARRATOR else Commanders.of(kind).crest
	_speaker.text = "" if kind == Campaign.NARRATOR else Commanders.of(kind).name
	_text.text = line[1]
	for part: CanvasItem in [_crest, _speaker, _text]:
		part.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_voice.stop()
	_tween = create_tween()
	_tween.tween_interval(BREATH)
	_tween.tween_callback(func() -> void:
		_voice.stream = stream
		_voice.play()
	)
	for part: CanvasItem in [_crest, _speaker, _text]:
		_tween.parallel().tween_property(part, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(stream.get_length() + REST - 0.55)
	for part: CanvasItem in [_crest, _speaker, _text]:
		_tween.parallel().tween_property(part, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(_next)


func _input(event: InputEvent) -> void:
	if _is_over or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		_end()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT or event is InputEventKey and event.keycode in [KEY_SPACE, KEY_ENTER]:
		_next()
	else:
		return
	get_viewport().set_input_as_handled()


func _end() -> void:
	if _is_over:
		return
	_is_over = true
	if _tween:
		_tween.kill()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ended.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.parallel().tween_property(_voice, "volume_linear", 0.0, 0.4)
	tween.tween_callback(queue_free)
