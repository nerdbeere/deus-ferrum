class_name Backdrop
extends Control
## The title picture behind the menu: it follows the mouse a little, and embers rise.

## The picture is larger than the screen, which hides the name at its lower edge.
const ZOOM := 1.22
const DEPTH := 14.0

var _picture := TextureRect.new()
var _embers := CPUParticles2D.new()
var _shift := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_picture.texture = preload("res://game/ui/title.png")
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.modulate = Color(0.86, 0.86, 0.86)
	add_child(_picture)
	_add_shade(Vector2(0, 0), Vector2(1, 0), [Color(Style.SOOT, 0.96), Color(Style.SOOT, 0.72), Color(Style.SOOT, 0.0)], [0.0, 0.26, 0.62])
	_add_shade(Vector2(0, 0), Vector2(0, 1), [Color(Style.SOOT, 0.0), Color(Style.SOOT, 1.0)], [0.6, 0.98])
	_add_embers()


func _process(delta: float) -> void:
	var middle := size * 0.5
	var mouse := get_local_mouse_position().clamp(Vector2.ZERO, size)
	var wanted := (middle - mouse) / middle * DEPTH
	_shift = _shift.lerp(wanted, 1.0 - exp(-3.0 * delta))
	var drift := Vector2(sin(Time.get_ticks_msec() * 0.00013), 0) * 6.0
	_picture.size = size * ZOOM
	_picture.position = Vector2((size.x - _picture.size.x) * 0.5, -DEPTH * 0.5) + _shift * Vector2(1, 0.35) + drift
	_embers.position = Vector2(middle.x, size.y + 10.0)
	_embers.emission_rect_extents = Vector2(middle.x, 4.0)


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
	_embers.amount = 70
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
