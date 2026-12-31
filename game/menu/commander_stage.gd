class_name CommanderStage
extends SubViewportContainer
## A commander on a pedestal that turns slowly. Dragging turns it by hand.

const TURN_SPEED := 0.35
const HEIGHT := 3.1
## Seconds.
const GESTURE_EVERY := 2.6

var _view := SubViewport.new()
var _table := Node3D.new()
var _model := MultiMeshInstance3D.new()
var _materials: Dictionary[int, ShaderMaterial] = {}
var _clock := 0.0
var _yaw := 0.0
var _rest := 0.0
var _rise := 0.0


func _ready() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)

	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.62, 0.55, 0.6)
	world.environment.ambient_light_energy = 0.75
	_view.add_child(world)
	# Warm from the front, and a cold rim from behind.
	_add_light(Vector3(-38, 35, 0), Color(1.0, 0.86, 0.68), 1.5, true)
	_add_light(Vector3(-20, 200, 0), Color(0.5, 0.62, 1.0), 0.9, false)
	var fire := OmniLight3D.new()
	fire.light_color = Style.EMBER
	fire.light_energy = 2.5
	fire.omni_range = 9.0
	fire.position = Vector3(0, 0.3, 3.4)
	_view.add_child(fire)

	var stone := LowPoly.new()
	stone.color = Color(0.17, 0.155, 0.17)
	stone.prism(LowPoly.at(Vector3(0, -1.1, 0)), 10, 5.2, 4.7, 0.7)
	stone.color = Color(0.25, 0.23, 0.245)
	stone.prism(LowPoly.at(Vector3(0, -0.4, 0)), 10, 4.4, 4.2, 0.4)
	stone.color = Color(0.5, 0.35, 0.14)
	stone.prism(LowPoly.at(Vector3(0, -0.46, 0)), 10, 4.62, 4.62, 0.12)
	var pedestal := MeshInstance3D.new()
	pedestal.mesh = stone.commit()
	var matte := StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo = true
	matte.vertex_color_is_srgb = true
	matte.roughness = 1.0
	pedestal.material_override = matte
	_view.add_child(_table)
	_table.add_child(pedestal)

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	_model.multimesh = multimesh
	_table.add_child(_model)

	var camera := Camera3D.new()
	camera.fov = 32.0
	_view.add_child(camera)
	camera.position = Vector3(0, 5.4, 18.6)
	camera.look_at(Vector3(0, HEIGHT - 0.95, 0))


func _add_light(degrees: Vector3, color: Color, energy: float, has_shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = has_shadow
	light.directional_shadow_max_distance = 40.0
	_view.add_child(light)


func display(kind: int) -> void:
	if kind not in _materials:
		_materials[kind] = UnitLook.material(kind)
	_model.material_override = _materials[kind]
	var multimesh := _model.multimesh
	multimesh.instance_count = 0
	multimesh.mesh = UnitLook.mesh(kind)
	multimesh.instance_count = 1
	multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0))
	_yaw = deg_to_rad(-62)
	_rest = 0.8
	_rise = 0.0
	_clock = 0.0


func _process(delta: float) -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if not is_visible_in_tree() or _model.multimesh.instance_count == 0:
		return
	_rest -= delta
	if _rest <= 0.0:
		_yaw += TURN_SPEED * delta
	_table.rotation.y = _yaw
	_rise = minf(_rise + delta * 3.5, 1.0)
	var size_ := 1.0 - pow(1.0 - _rise, 3.0)
	_model.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(0.8, 1.0, size_)), Vector3.ZERO))
	# Its charge comes and goes; Toll digs in with it. See `unit.gdshader` for the packing.
	var charge := smoothstep(-0.3, 0.6, sin(Time.get_ticks_msec() * 0.0009))
	var packed := 15 << 5 | roundi(charge * 31.0) << 14
	# It shows the gestures of its four abilities in turn, for a second each.
	_clock += delta
	var ticks := fmod(_clock, GESTURE_EVERY) * 30.0
	var gesture := 0
	if _clock > GESTURE_EVERY and ticks < 30.0:
		gesture = (int(_clock / GESTURE_EVERY) - 1) % 4 * 32 + ceili(maxf(ticks, 0.01))
	_model.material_override.set_shader_parameter("alpha", 1.0 - (ceilf(ticks) - ticks))
	_model.multimesh.set_instance_color(0, Color(packed, gesture * 8.0, 0, 0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += event.relative.x * 0.01
		_rest = 2.5
