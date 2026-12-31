class_name Splash
extends Control
## Opening: the emblem that the engine shows while loading catches fire. Then the narrator
## speaks over pictures, and the name appears. Any key or click skips it.

## Where the emblem is in `boot.png`, which `tools/make_boot_picture.gd` makes from these.
const BOOT_SIZE := Vector2(1920, 1080)
const EMBLEM_SIZE := 400.0
const EMBLEM_Y := 0.44
const COLD := Color(0.24, 0.22, 0.24)
## What the narrator says, and when in the recording. See `docs/lore.md`.
const LINES: Array[String] = [
	"You were built to serve a burning god.",
	"The god is dead, and the fire is almost gone.",
	"Across the ash, they are coming for what is left.",
	"Rise. And take theirs first.",
]
const CUES: Array[float] = [0.0, 3.1, 7.1, 10.5]
const VOICE := preload("res://game/audio/intro.ogg")
## Its three great hits come just before the last three lines, if the voice starts then.
const MUSIC := preload("res://game/audio/overture.ogg")
const VOICE_STARTS := 1.75
## What is seen from when on, in seconds of the recording. `tools/make_intro_pictures.gd`
## makes the pictures.
const PICTURES := { "god": 0.0, "dead": 3.1, "ember": 4.6, "march": 7.1, "rise": 10.5 }
## The emblem comes back for "And take theirs first".
const PICTURES_END := 11.5
## Every picture comes a little closer while it is seen.
const APPROACH := 1.05

var _session: Session
var _pictures := Control.new()
var _emblem := TextureRect.new()
var _glow := TextureRect.new()
var _name := TextureRect.new()
var _text := Style.label("", 30)
var _voice := AudioStreamPlayer.new()
var _music := AudioStreamPlayer.new()
var _tween: Tween
var _is_leaving := false


static func create(session: Session) -> Splash:
	var splash := Splash.new()
	splash._session = session
	return splash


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
	_pictures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pictures)
	_pictures.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.texture = light
	_emblem.texture = preload("res://game/ui/emblem.svg")
	_name.texture = preload("res://game/ui/wordmark.svg")
	for part: TextureRect in [_glow, _emblem, _name]:
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(part)
	_glow.modulate.a = 0.0
	_name.modulate.a = 0.0
	_emblem.modulate = COLD

	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("outline_size", 10)
	_text.add_theme_color_override("font_outline_color", Style.SOOT)
	_text.modulate.a = 0.0
	add_child(_text)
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
	var has_story: bool = Settings.read("display/story")
	if has_story:
		_music.play()
	_tween = create_tween()
	_tween.tween_interval(0.35)
	_tween.tween_callback(Sounds.play.bind("stoke"))
	_tween.tween_callback(_burn)
	_tween.tween_interval(VOICE_STARTS - 0.35 if has_story else 1.0)
	if has_story:
		_tween.tween_callback(_voice.play)
		_tween.tween_callback(_show_pictures)
		for i in LINES.size():
			_tween.tween_callback(_show_line.bind(i))
			_tween.tween_interval((CUES[i + 1] if i + 1 < CUES.size() else VOICE.get_length()) - CUES[i])
		_tween.tween_property(_text, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(Sounds.play.bind("toll"))
	_tween.tween_property(_name, "modulate:a", 1.0, 0.8)
	_tween.tween_interval(1.3)
	_tween.tween_callback(_leave)


func _show_line(index: int) -> void:
	_text.text = LINES[index]
	_text.modulate.a = 0.0
	create_tween().tween_property(_text, "modulate:a", 1.0, 0.25)


func _show_pictures() -> void:
	var tween := create_tween()
	var now := 0.0
	for name: String in PICTURES:
		var picture := TextureRect.new()
		picture.texture = load("res://game/ui/intro_%s.webp" % name)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.modulate.a = 0.0
		_pictures.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tween.tween_interval(PICTURES[name] - now)
		tween.tween_callback(_show_picture.bind(picture, 0.1 if name == "rise" else 0.35))
		now = PICTURES[name]
	tween.tween_interval(PICTURES_END - now)
	tween.tween_callback(func() -> void:
		_fade(_pictures, Color(1, 1, 1, 0), 0.35)
		_burn()
	)


func _show_picture(picture: TextureRect, seconds: float) -> void:
	_fade(picture, Color.WHITE, seconds)
	picture.pivot_offset = size * 0.5
	create_tween().tween_property(picture, "scale", Vector2.ONE * APPROACH, 5.0)
	if picture.get_index() == 0:
		_fade(_emblem, Color(COLD, 0.0), seconds)
		_fade(_glow, Color(1, 1, 1, 0), seconds)
	elif picture.get_index() == PICTURES.size() - 1:
		Sounds.play("eruption")


## The emblem catches fire, with a flash.
func _burn() -> void:
	_fade(_glow, Color.WHITE, 0.9)
	_fade(_emblem, Color(1.25, 1.18, 1.1), 0.7).tween_property(_emblem, "modulate", Color.WHITE, 0.5)


func _fade(part: CanvasItem, color: Color, seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_property(part, "modulate", color, seconds)
	return tween


func _process(_delta: float) -> void:
	# The fire is not steady.
	var time := Time.get_ticks_msec() * 0.001
	_glow.self_modulate.a = 0.86 + 0.09 * sin(time * 7.3) + 0.05 * sin(time * 17.1)
	# Use the time for what the menu needs anyway.
	MatchOptions.prepare(_session)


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
	_name.size = Vector2(620, 130) * scale_
	_name.position = middle + Vector2(-_name.size.x * 0.5, emblem.y * 0.5 + 34.0 * scale_)
	_text.size = Vector2(size.x * 0.7, 120)
	_text.position = Vector2(size.x * 0.15, size.y * 0.84)


func _leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tween.kill()
	Sounds.music("hymn")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.7)
	for player: AudioStreamPlayer in [_voice, _music]:
		tween.parallel().tween_property(player, "volume_linear", 0.0, 0.7)
	tween.tween_callback(queue_free)
