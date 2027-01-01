class_name Splash
extends Control
## Opening: the emblem that the engine shows while loading catches fire. Then the narrator
## speaks over pictures, and the name appears. Any key or click skips it. At the end, the name
## goes to its place in the menu.

signal left

## Where the emblem is in `boot.png`, which `tools/make_boot_picture.gd` makes from these.
const BOOT_SIZE := Vector2(1920, 1080)
const EMBLEM_SIZE := 400.0
const EMBLEM_Y := 0.44
const COLD := Color(0.24, 0.22, 0.24)
## The story: a picture, when it comes, when its line is spoken, and how the camera moves over
## it, from one zoom and place to another. Times are in seconds from the start of the music and
## the voice, which begin together. Each picture stays for one bar of the music, about 4 seconds.
## See `docs/lore.md`; `tools/make_intro_pictures.gd` makes the pictures.
const STORY := [
	["god", 0.95, 1.75, "You were built to serve a burning god.", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.35)],
	["dead", 4.25, 4.85, "The god is dead.", Vector3(1.08, 0.2, 0.4), Vector3(1.03, 0.6, 0.5)],
	["ember", 8.3, 8.85, "And the fire is almost gone.", Vector3(1.0, 0.5, 0.5), Vector3(1.09, 0.5, 0.4)],
	["march", 12.3, 12.9, "Across the ash, they are coming for what is left.", Vector3(1.09, 0.5, 0.9), Vector3(1.02, 0.5, 0.5)],
	["rise", 16.25, 16.25, "Rise. And take theirs first.", Vector3(1.0, 0.5, 0.5), Vector3(1.08, 0.5, 0.3)],
]
const STORY_ENDS := 20.3
const VOICE := preload("res://game/audio/intro.ogg")
const MUSIC := preload("res://game/audio/overture.ogg")

var _session: Session
## The name in the menu.
var _logo: TextureRect
## Everything but the name.
var _stage := Control.new()
var _pictures := Control.new()
var _emblem := TextureRect.new()
var _glow := TextureRect.new()
var _name := TextureRect.new()
var _text := Style.label("", 30)
var _voice := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _tween: Tween


static func create(session: Session, logo: TextureRect) -> Splash:
	var splash := Splash.new()
	splash._session = session
	splash._logo = logo
	return splash


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Style.SOOT
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.colors = [Color(Style.EMBER, 0.55), Color(Style.DRIED_BLOOD, 0.35), Color(Style.SOOT, 0.0)]
	gradient.offsets = [0.0, 0.4, 1.0]
	var light := GradientTexture2D.new()
	light.gradient = gradient
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	light.width = 256
	light.height = 256
	_glow.texture = light
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Forged.dress(_emblem, Forged.EMBLEM, 0.0)
	Forged.dress(_name, Forged.NAME, 0.0)
	_stage.add_child(_glow)
	_stage.add_child(_emblem)
	_glow.modulate.a = 0.0
	_name.modulate.a = 0.0
	# In front of the emblem, which burns on behind them.
	_pictures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_pictures)
	_pictures.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_name)
	_emblem.modulate = COLD

	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("outline_size", 10)
	_text.add_theme_color_override("font_outline_color", Style.SOOT)
	_text.modulate.a = 0.0
	_stage.add_child(_text)
	_voice.bus = "Interface"
	_voice.stream = VOICE
	add_child(_voice)
	_music.bus = "Music"
	_music.stream = MUSIC
	add_child(_music)
	resized.connect(_arrange)
	_arrange()
	_tell()


func _tell() -> void:
	_tween = create_tween()
	_tween.tween_interval(0.35)
	_tween.tween_callback(Sounds.play.bind("stoke"))
	_tween.tween_callback(_burn)
	if Settings.read("display/story"):
		_tween.tween_interval(STORY_ENDS - 0.35)
		_show_story()
	else:
		_tween.tween_interval(1.0)
	_tween.tween_callback(Sounds.play.bind("toll"))
	_tween.tween_property(_name, "modulate:a", 1.0, 0.5)
	# The fire runs into the cold iron.
	_tween.tween_property(_name, Forged.FIRE, 2.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_name, Forged.FIRE, 1.0, 0.7)
	_tween.tween_interval(0.7)
	_tween.tween_callback(_leave)


func _show_story() -> void:
	_music.play()
	_voice.play()
	for i in STORY.size():
		var scene: Array = STORY[i]
		var ends: float = STORY[i + 1][1] if i + 1 < STORY.size() else STORY_ENDS
		var picture := Picture.new()
		picture.texture = load("res://game/ui/intro_%s.webp" % scene[0])
		picture.view = scene[4]
		picture.modulate.a = 0.0
		_pictures.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fade := 0.12 if scene[0] == "rise" else 0.6
		var tween := create_tween()
		tween.tween_interval(scene[1])
		tween.tween_property(picture, "modulate:a", 1.0, fade)
		# It goes on until the next one covers it.
		tween.parallel().tween_property(picture, "view", scene[5], ends - scene[1] + 0.6)
		var speech := create_tween()
		speech.tween_interval(scene[2])
		speech.tween_callback(_text.set_text.bind(scene[3]))
		speech.tween_property(_text, "modulate:a", 1.0, 0.25)
		speech.tween_interval(ends - scene[2] - 0.55)
		speech.tween_property(_text, "modulate:a", 0.0, 0.3)
	var rest := create_tween()
	rest.tween_interval(STORY[-1][1])
	rest.tween_callback(Sounds.play.bind("eruption"))
	rest.tween_interval(STORY_ENDS - STORY[-1][1] - 0.3)
	rest.tween_callback(_burn)
	rest.tween_property(_pictures, "modulate:a", 0.0, 0.5)


## The emblem catches fire, with a flash.
func _burn() -> void:
	_fade(_glow, Color.WHITE, 0.9)
	_fade(_emblem, Color(1.25, 1.18, 1.1), 0.7).tween_property(_emblem, "modulate", Color.WHITE, 0.5)
	var fire := create_tween()
	fire.tween_property(_emblem, Forged.FIRE, 1.8, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fire.tween_property(_emblem, Forged.FIRE, 1.0, 0.6)


func _fade(part: CanvasItem, color: Color, seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(part, "modulate", color, seconds)
	return tween


func _process(_delta: float) -> void:
	# The fire is not steady.
	var time := Time.get_ticks_msec() * 0.001
	_glow.self_modulate.a = 0.86 + 0.09 * sin(time * 7.3) + 0.05 * sin(time * 17.1)
	# Use the time for what the menu needs anyway.
	for map in _session.map_names().size():
		MapPictures.of(map)


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_leave()


## The same place and size as in the picture that the engine shows.
func _arrange() -> void:
	var scale_ := minf(size.x / BOOT_SIZE.x, size.y / BOOT_SIZE.y)
	var middle := Vector2(size.x * 0.5, size.y * 0.5 + (EMBLEM_Y - 0.5) * BOOT_SIZE.y * scale_)
	var emblem := Vector2.ONE * EMBLEM_SIZE * scale_
	_emblem.size = emblem
	_emblem.position = middle - emblem * 0.5
	_glow.size = emblem * 3.4
	_glow.position = middle - _glow.size * 0.5
	_name.size = Vector2(800, 130) * scale_
	_name.position = middle + Vector2(-_name.size.x * 0.5, emblem.y * 0.5 + 34.0 * scale_)
	_text.size = Vector2(size.x * 0.7, 120)
	_text.position = Vector2(size.x * 0.15, size.y * 0.84)


func _leave() -> void:
	# The menu gets the next click.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)
	_tween.kill()
	Sounds.music("hymn")
	left.emit()
	var tween := create_tween().set_parallel()
	tween.tween_property(_stage, "modulate:a", 0.0, 0.7)
	for player: AudioStreamPlayer in [_voice, _music]:
		tween.tween_property(player, "volume_linear", 0.0, 0.7)
	if Settings.read("player/name") == "":
		# The question for the name covers the menu.
		tween.tween_property(_name, "modulate:a", 0.0, 0.3)
	else:
		_logo.self_modulate.a = 0.0
		var place := _logo.get_global_rect()
		tween.tween_property(_name, "modulate:a", 1.0, 0.25)
		tween.tween_property(_name, Forged.FIRE, 1.0, 0.5)
		tween.tween_property(_name, "position", place.position, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(_name, "size", place.size, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_callback(func() -> void:
		_logo.self_modulate.a = 1.0
		queue_free()
	)


## A picture that fills the screen, seen by a camera that moves. It moves the part of the
## picture that is drawn: a control itself would jump from pixel to pixel.
class Picture:
	extends Control

	var texture: Texture2D
	## Zoom, and where the visible part is within the rest, from 0 to 1.
	var view := Vector3(1.0, 0.5, 0.5):
		set(value):
			view = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var whole := texture.get_size()
		var part := size * minf(whole.x / size.x, whole.y / size.y) / view.x
		draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2((whole - part) * Vector2(view.y, view.z), part))
