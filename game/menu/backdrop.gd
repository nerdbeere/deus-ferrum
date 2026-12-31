class_name Backdrop
extends Control
## Everything behind the menu: the march of the host, darker where the texts are, and embers in
## front of it.

var scene := WarScene.new()
var _embers := CPUParticles2D.new()
## Over the picture while a page or the lobby needs calm behind it.
var _veil := ColorRect.new()
var _calm := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	add_child(scene)
	_add_shade(Vector2(0, 0), Vector2(1, 0), [Color(Style.SOOT, 0.92), Color(Style.SOOT, 0.62), Color(Style.SOOT, 0.0)], [0.0, 0.22, 0.52])
	_add_shade(Vector2(0, 0), Vector2(0, 1), [Color(Style.SOOT, 0.45), Color(Style.SOOT, 0.0), Color(Style.SOOT, 0.0), Color(Style.SOOT, 0.85)], [0.0, 0.16, 0.7, 1.0])
	_add_embers()
	_veil.color = Color(Style.SOOT, 0.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## `calm` is from 0 to 1: how dark it gets.
func set_view(view: String, calm: float) -> void:
	scene.view = view
	_calm = calm


func _process(delta: float) -> void:
	_veil.color.a = lerpf(_veil.color.a, _calm, 1.0 - exp(-5.0 * delta))
	_embers.position = Vector2(size.x * 0.5, size.y + 10.0)
	_embers.emission_rect_extents = Vector2(size.x * 0.5, 4.0)


func _add_shade(from: Vector2, to: Vector2, colors: PackedColorArray, offsets: PackedFloat32Array) -> void:
	var gradient := Gradient.new()
	gradient.colors = colors
	gradient.offsets = offsets
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = from
	texture.fill_to = to
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_embers() -> void:
	_embers.amount = 42
	_embers.lifetime = 9.0
	_embers.preprocess = 9.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.direction = Vector2(0.25, -1)
	_embers.spread = 14.0
	_embers.gravity = Vector2(3, -6)
	_embers.initial_velocity_min = 22.0
	_embers.initial_velocity_max = 70.0
	_embers.scale_amount_min = 1.2
	_embers.scale_amount_max = 3.4
	_embers.angular_velocity_min = -90.0
	_embers.angular_velocity_max = 90.0
	var ramp := Gradient.new()
	ramp.colors = [Color(Style.WHITE_HEAT, 0.0), Color(Style.WHITE_HEAT, 0.95), Color(Style.EMBER, 0.7), Color(Style.DRIED_BLOOD, 0.0)]
	ramp.offsets = [0.0, 0.08, 0.5, 1.0]
	_embers.color_ramp = ramp
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_embers.material = glow
	add_child(_embers)
