class_name Splash
extends Control
## Opening: the emblem that the engine shows while loading catches fire, then the name
## appears. Any key or click skips it.

## Where the emblem is in `boot.png`, which `tools/make_boot_picture.gd` makes from these.
const BOOT_SIZE := Vector2(1920, 1080)
const EMBLEM_SIZE := 400.0
const EMBLEM_Y := 0.44
const COLD := Color(0.24, 0.22, 0.24)

var _session: Session
var _emblem := TextureRect.new()
var _glow := TextureRect.new()
var _name := TextureRect.new()
var _tween: Tween
var _is_leaving := false


static func create(session: Session) -> Splash:
	var splash := Splash.new()
	splash._session = session
	return splash


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	resized.connect(_arrange)
	_arrange()

	_tween = create_tween()
	_tween.tween_interval(0.35)
	_tween.tween_callback(Sounds.play.bind("stoke"))
	_tween.tween_property(_emblem, "modulate", Color(1.25, 1.18, 1.1), 0.7).set_trans(Tween.TRANS_QUAD)
	_tween.parallel().tween_property(_glow, "modulate:a", 1.0, 0.9)
	_tween.tween_property(_emblem, "modulate", Color.WHITE, 0.5)
	_tween.tween_callback(Sounds.play.bind("toll"))
	_tween.tween_property(_name, "modulate:a", 1.0, 0.8)
	_tween.tween_interval(1.3)
	_tween.tween_callback(_leave)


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


func _leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tween.kill()
	Sounds.music("hymn")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.7)
	tween.tween_callback(queue_free)
