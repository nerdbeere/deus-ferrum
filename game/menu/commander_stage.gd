class_name CommanderStage
extends SubViewportContainer
## The hall behind the selection. A commander stands on a pedestal under a broken halo, in the
## light of its ember. It turns slowly, and dragging turns it by hand.

const TURN_SPEED := 0.35
## From here one sees its front.
const FRONT := deg_to_rad(-62)
## Seconds from one gesture to the next, on its own and while the mouse is over an ability.
const GESTURE_EVERY := 2.6
const GESTURE_REPEATS := 1.5
## The passive ability, for `show_ability`.
const PASSIVE := -1
const NOTHING := -2
## The new commander falls from this height within these seconds. The old one sinks as fast.
const FALL_HEIGHT := 6.0
const FALL := 0.2
const EYE := Vector3(0, 6.6, 22.0)
const TARGET := Vector3(0, 2.6, 0)
const HALO := Vector3(0, 4.7, -6.5)
const HALO_IRON := Color(0.30, 0.22, 0.13)
## Bits of `VisualInstance3D.layers`: the light on the commander does not reach the hall.
const ON_STAGE := 1
const IN_HALL := 2
## The light of its ember, a little calmer where that would be too much for a hall.
const LIGHTS := {
	GameSim.KILN: Color(1.0, 0.34, 0.09),
	GameSim.BARROW: Color(0.56, 0.72, 0.26),
	GameSim.SHRIKE: Color(0.95, 0.10, 0.12),
	GameSim.PARAGON: Color(0.92, 0.80, 0.56),
	GameSim.TEMPEST: Color(0.52, 0.34, 1.0),
	GameSim.TOLL: Color(0.34, 0.74, 0.62),
	GameSim.BROOD: Color(1.0, 0.60, 0.10),
}

var _view := SubViewport.new()
var _env := Environment.new()
var _camera := Camera3D.new()
var _model := _new_model()
## The commander before, while it sinks.
var _old := _new_model()
var _materials: Dictionary[int, ShaderMaterial] = {}
var _rim := DirectionalLight3D.new()
var _fire := OmniLight3D.new()
var _halo := MeshInstance3D.new()
var _halo_iron := Diorama.matte(HALO_IRON)
var _glow := Diorama.light(Diorama.fading(Color.WHITE, Color.BLACK), true)
## The windows, and the seam of the pedestal.
var _far_light := Diorama.shining(Color.BLACK)
var _seam := Diorama.shining(Color.BLACK)
var _embers := CPUParticles3D.new()
var _burst := CPUParticles3D.new()

var _light := Color.BLACK
var _wanted_light := Color.BLACK
var _clock := 0.0
var _yaw := FRONT
var _rest := 0.0
## From 0 to 1 while the commander falls.
var _fall := 1.0
var _size := 1.0
var _charge := 0.0
var _slot := 0
var _since := 0.0
## Which ability the mouse is over.
var _held := NOTHING
## Blows of light and of the ground. They fade on their own.
var _flare := 0.0
var _jolt := 0.0
## The choice is final: the halo burns.
var _is_sworn := false
var _oath := 0.0


func _ready() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.use_debanding = true
	add_child(_view)
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.55, 0.6)
	_env.ambient_light_energy = 0.6
	_env.fog_enabled = true
	_env.fog_density = 0.016
	_env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _env
	_view.add_child(world)
	_view.add_child(_camera)
	_build_lights()
	_build_hall()
	_build_pedestal()
	_build_embers()
	_view.add_child(_old)
	_view.add_child(_model)
	visibility_changed.connect(_wake_or_sleep)
	_wake_or_sleep()


## The hall costs graphics time, but only while one sees it.
func _wake_or_sleep() -> void:
	var is_seen := is_visible_in_tree()
	set_process(is_seen)
	_view.process_mode = Node.PROCESS_MODE_INHERIT if is_seen else Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_seen else SubViewport.UPDATE_DISABLED


# ------------------------------------------------------------------------- parts


static func _new_model() -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var model := MultiMeshInstance3D.new()
	model.multimesh = multimesh
	model.layers = ON_STAGE
	return model


func _build_lights() -> void:
	# Warm from the front, and a rim in the color of its ember from behind.
	var front := DirectionalLight3D.new()
	front.rotation_degrees = Vector3(-38, 35, 0)
	front.light_color = Color(1.0, 0.88, 0.72)
	front.light_energy = 1.6
	front.light_cull_mask = ON_STAGE
	front.shadow_enabled = true
	front.directional_shadow_max_distance = 40.0
	_view.add_child(front)
	_rim.rotation_degrees = Vector3(-24, 205, 0)
	_rim.light_cull_mask = ON_STAGE
	_view.add_child(_rim)
	_fire.position = Vector3(0, 4.5, -4.5)
	_fire.omni_range = 34.0
	_fire.light_cull_mask = IN_HALL
	_view.add_child(_fire)


func _build_hall() -> void:
	var stone := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 5
	# Slabs in rings around the pedestal. They get darker until nothing is left of them.
	for ring in 9:
		var radius := 6.4 + ring * 3.1
		var count := 10 + ring * 5
		stone.color = Color(0.30, 0.27, 0.28) * pow(0.80, ring)
		for i in count:
			var turn := rad_to_deg(TAU * (i + ring * 0.37) / count)
			var slab := LowPoly.at(Vector3.ZERO, Vector3(0, turn, 0)) * LowPoly.at(Vector3(radius, -2.1 + random.randf_range(-0.05, 0.05), 0))
			stone.box(slab, Vector3(2.9, 0.4, TAU * radius / count * 0.96), Vector2(0.97, 0.98))
	# Two rows of pillars, each with a nail on its front, and pointed arches between them.
	stone.color = Color(0.34, 0.31, 0.32)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var foot := Vector3(side * 10.5, -2.0, -7.0 - i * 9.0)
			stone.prism(LowPoly.at(foot), 6, 2.3, 1.9, 1.6)
			stone.prism(LowPoly.at(foot + Vector3(0, 1.6, 0)), 6, 1.45, 1.2, 13.0)
			stone.prism(LowPoly.at(foot + Vector3(0, 14.6, 0)), 6, 1.3, 2.2, 1.4)
			stone.beam(foot + Vector3(-side * 1.75, 11.5, 0), foot + Vector3(-side * 1.5, 3.4, 0), Vector2(0.55, 0.55), Vector2.ZERO)
			var top := foot + Vector3(0, 15.6, 0)
			var peak := Vector3(0, 25.0, foot.z)
			var middle := (top + peak) * 0.5 + Vector3(side * 2.0, 2.4, 0)
			stone.beam(top, middle, Vector2(1.3, 1.1))
			stone.beam(middle, peak, Vector2(1.3, 1.1))
	# The wall at the end.
	stone.color = Color(0.13, 0.110, 0.10)
	stone.box(LowPoly.at(Vector3(0, 12, -46)), Vector3(70, 32, 1))
	_add(stone.commit(), _matte(), IN_HALL)
	var windows := LowPoly.new()
	for x: float in [-3.0, -1.0, 1.0, 3.0]:
		var height := 13.0 - absf(x) * 1.8
		# Dim at the foot.
		for i in 8:
			windows.color = Color.WHITE * smoothstep(0.0, 7.0, i)
			windows.box(LowPoly.at(Vector3(x * 2.4, 1.0 + height * (i + 0.5) / 8.0, -45.3)), Vector3(1.1, height / 8.0, 0.2))
		windows.prism(LowPoly.at(Vector3(x * 2.4, 1.0 + height, -45.3)), 4, 0.78, 0.0, 2.4)
	_far_light.vertex_color_use_as_albedo = true
	_add(windows.commit(), _far_light, IN_HALL)

	_halo.mesh = Diorama.halo(4.6)
	_halo.material_override = _halo_iron
	_halo.position = HALO
	_halo.layers = IN_HALL
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(_halo)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 25.0
	_add(quad, _glow, IN_HALL).position = HALO - Vector3(0, 0, 1.0)


func _build_pedestal() -> void:
	var stone := LowPoly.new()
	stone.color = Color(0.105, 0.092, 0.086)
	stone.prism(LowPoly.at(Vector3(0, -2.0, 0)), 10, 6.3, 6.0, 0.55)
	stone.color = Color(0.13, 0.114, 0.106)
	stone.prism(LowPoly.at(Vector3(0, -1.45, 0)), 10, 5.3, 4.8, 0.85)
	stone.color = Color(0.17, 0.150, 0.140)
	stone.prism(LowPoly.at(Vector3(0, -0.5, 0)), 10, 4.6, 4.4, 0.5)
	# Nails hold it.
	stone.color = Color(0.42, 0.30, 0.13)
	for i in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 10)
		stone.beam(way * 4.85 + Vector3(0, -0.15, 0), way * 5.75 + Vector3(0, -1.5, 0), Vector2(0.34, 0.34), Vector2(0.3, 0.3))
	_add(stone.commit(), _matte(), ON_STAGE)
	var seam := LowPoly.new()
	seam.prism(LowPoly.at(Vector3(0, -0.6, 0)), 10, 4.66, 4.66, 0.1)
	_add(seam.commit(), _seam, ON_STAGE)


func _build_embers() -> void:
	var fade := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.1, 1), Vector2(0.7, 0.8), Vector2(1, 0)]:
		fade.add_point(point)
	var burning := Diorama.shining(Color.WHITE)
	burning.vertex_color_use_as_albedo = true
	var flake := BoxMesh.new()
	flake.size = Vector3(0.06, 0.12, 0.06)
	flake.material = burning
	for sparks: CPUParticles3D in [_embers, _burst]:
		sparks.mesh = flake
		sparks.scale_amount_curve = fade
		sparks.angular_velocity_min = -200.0
		sparks.angular_velocity_max = 200.0
		sparks.particle_flag_rotate_y = true
		sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_view.add_child(sparks)
	_embers.amount = 45
	_embers.lifetime = 8.0
	_embers.preprocess = 8.0
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(8, 0.5, 9)
	_embers.position = Vector3(0, -1.5, -5)
	_embers.direction = Vector3(-0.25, 1, 0)
	_embers.spread = 20.0
	_embers.gravity = Vector3(-0.12, 0.08, 0)
	_embers.initial_velocity_min = 0.5
	_embers.initial_velocity_max = 1.6
	# Thrown from the edge of the pedestal when something lands on it.
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.amount = 54
	_burst.lifetime = 0.9
	_burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_burst.emission_ring_axis = Vector3.UP
	_burst.emission_ring_radius = 4.6
	_burst.emission_ring_inner_radius = 3.2
	_burst.emission_ring_height = 0.1
	_burst.direction = Vector3.UP
	_burst.spread = 50.0
	_burst.gravity = Vector3(0, -9.0, 0)
	_burst.initial_velocity_min = 2.5
	_burst.initial_velocity_max = 7.5


static func _matte() -> StandardMaterial3D:
	var material := Diorama.matte(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


func _add(mesh: Mesh, material: Material, layer: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.layers = layer
	if layer == IN_HALL:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(node)
	return node


# --------------------------------------------------------------- what it can show


## The commander stands within `place`, in pixels of this control. The hall fills the rest.
func frame(place: Rect2) -> void:
	var pixels_per_meter := minf(place.size.x / 11.6, place.size.y / 9.6)
	var focus := place.position + place.size * Vector2(0.5, 0.61)
	# The picture is cut out of a larger one, so the halo stays exactly behind the commander.
	var visible_height := size.y / pixels_per_meter / EYE.distance_to(TARGET)
	var shift := (size * 0.5 - focus) * Vector2(1, -1) * visible_height / size.y
	_camera.set_frustum(visible_height, shift, 1.0, 140.0)


## An empty hall, before the first commander arrives.
func clear() -> void:
	_model.multimesh.instance_count = 0
	_old.hide()
	_is_sworn = false
	_oath = 0.0
	_flare = 0.0
	_jolt = 0.0
	_held = NOTHING
	_light = Color.BLACK


func display(kind: int) -> void:
	if kind not in _materials:
		_materials[kind] = UnitLook.material(kind)
	if _model.multimesh.instance_count > 0:
		# The new one drives it into the ground.
		var last := _old
		_old = _model
		_model = last
	_fall = 0.0
	_model.show()
	_model.material_override = _materials[kind]
	var multimesh := _model.multimesh
	multimesh.instance_count = 0
	multimesh.mesh = UnitLook.mesh(kind)
	multimesh.instance_count = 1
	multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0))
	# Small ones come closer to the size of large ones, but not all of the way.
	_size = clampf(pow(6.8 / multimesh.mesh.get_aabb().size.y, 0.6), 0.92, 1.3)
	_yaw = FRONT
	_rest = 0.8
	_slot = 3
	_since = 1.0
	_wanted_light = LIGHTS[kind]


## As long as the mouse is over an ability, the commander shows this one again and again.
func show_ability(slot: int) -> void:
	_held = slot
	if slot >= 0:
		_slot = slot
		_since = 0.0


func release_ability(slot: int) -> void:
	if _held == slot:
		_held = NOTHING


## The player has decided.
func swear() -> void:
	_is_sworn = true
	_flare = 1.0
	_jolt = 1.0
	_slot = 3
	_since = 0.0
	_burst.restart()


## The light of the hall beats once.
func beat() -> void:
	_flare = maxf(_flare, 0.55)


# ------------------------------------------------------------------------ motion


func _process(delta: float) -> void:
	_clock += delta
	_flare *= exp(-4.5 * delta)
	_jolt *= exp(-11.0 * delta)
	_oath = move_toward(_oath, 1.0 if _is_sworn else 0.0, delta * 4.0)
	_halo.rotation.z = -_clock * 0.02
	_camera.look_at_from_position(EYE + Vector3(0, -0.28 * _jolt, -1.1 * _oath * _oath), TARGET)
	_move_light(delta)
	if _model.multimesh.instance_count > 0:
		_move_model(delta)


func _move_light(delta: float) -> void:
	_light = _light.lerp(_wanted_light, 1.0 - exp(-9.0 * delta))
	var power := 1.0 + 0.05 * sin(_clock * 9.0) * sin(_clock * 5.3) + 1.6 * _flare + 0.55 * _oath
	var dark := Style.SOOT.lerp(_light, 0.035)
	_env.background_color = dark
	_env.fog_light_color = dark
	_fire.light_color = _light
	_fire.light_energy = 5.0 * power
	_rim.light_color = _light.lerp(Color.WHITE, 0.25)
	_rim.light_energy = 1.5 * power
	_glow.albedo_color = _light * (0.5 * power)
	_far_light.albedo_color = _light * (0.42 * power)
	_seam.albedo_color = _light * (0.7 * power)
	_halo_iron.albedo_color = HALO_IRON.lerp(_light, 0.6 * _oath)
	_embers.color = _light.lerp(Color.WHITE, 0.08)
	_burst.color = _embers.color


func _move_model(delta: float) -> void:
	if _fall < 1.0:
		_fall = minf(_fall + delta / FALL, 1.0)
		_old.position.y = -9.0 * _fall * _fall
		if _fall == 1.0:
			_old.hide()
			_flare = maxf(_flare, 0.45)
			_jolt = maxf(_jolt, 0.8)
			_burst.restart()
			Sounds.play("place", 1.25)
	_model.position.y = FALL_HEIGHT * (1.0 - _fall * _fall)
	_rest -= delta
	if _held != NOTHING:
		_yaw = lerp_angle(_yaw, FRONT, 1.0 - exp(-7.0 * delta))
	elif _rest <= 0.0:
		_yaw += TURN_SPEED * delta
	_model.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _size), Vector3.ZERO))
	# Its charge comes and goes; Toll digs in with it. See `unit.gdshader` for the packing.
	var charge := 1.0 if _held == PASSIVE else smoothstep(-0.3, 0.6, sin(_clock * 0.9))
	_charge = lerpf(_charge, charge, 1.0 - exp(-8.0 * delta))
	var packed := 15 << 5 | roundi(_charge * 31.0) << 14
	# It shows the gestures of its four abilities in turn, for a second each.
	_since += delta
	if _since > (GESTURE_REPEATS if _held >= 0 else GESTURE_EVERY):
		_since = 0.0
		_slot = _held if _held >= 0 else (_slot + 1) % 4
	var ticks := _since * 30.0
	var gesture := _slot * 32 + ceili(maxf(ticks, 0.01)) if ticks < 30.0 else 0
	_model.material_override.set_shader_parameter("alpha", 1.0 - (ceilf(ticks) - ticks))
	_model.multimesh.set_instance_color(0, Color(packed, gesture * 8.0, 0, 0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += event.relative.x * 0.01
		_rest = 2.5
