class_name WarScene
extends SubViewportContainer
## The picture behind the menu, live: the host marches out of the light of the dead god, past
## the commander that the player likes most.
##
## Thousands of legs move, but a frame costs almost nothing: the units never get new places.
## `alpha` of their shader moves all of them from their last place to this one. After that, each
## stands where the one before it started, so it begins again and nobody sees it.

const PACE := 2.1
## Rows until the pattern repeats.
const PATTERN := 6
const COLUMNS := 25
const ROWS := 60
const GAP := 1.95
## It begins behind the light of the ember, where nobody sees a giant appear.
const GIANT_WAY := 230.0
## Seconds between two gestures of the commander.
const GESTURE_EVERY := 13.0
const WHERE_IT_STANDS := Vector3(10.7, 2.1, 6.0)
## The host leaves this much room on each side of the middle of the rock.
const ROCK_WIDTH := 8.9
## On this part of the way, the host parts in front of the rock.
const PARTS_FROM := -46.0
const PARTS_UNTIL := -5.0
## The first row. A whole pattern disappears at once, so all of it must be below the picture.
const FRONT := 31.0
## Behind this, units have fewer faces.
const DETAIL_FROM := -4.0
## Camera and what it looks at: in the menu, and in the lobby.
const VIEWS := {
	"menu": [Vector3(0.0, 3.7, 26.0), Vector3(1.8, 9.4, -30.0)],
	"lobby": [Vector3(-4.0, 9.0, 21.0), Vector3(0.0, 17.0, -40.0)],
}

## A part of those who march: where they are, the phases of their steps, and where they come from.
class Host:
	var places: Array[Transform3D] = []
	var phases := PackedFloat32Array()
	var moves: Array[Color] = []


var view := "menu"
var _port := SubViewport.new()
var _env := Environment.new()
var _camera := Camera3D.new()
var _random := RandomNumberGenerator.new()
var _clock := 0.0
## Everyone who walks: material, length of the way until it repeats, pace, and a head start.
var _walkers: Array[Array] = []
var _halo: Node3D
var _heart: StandardMaterial3D
var _ember: Node3D
## Guns behind the horizon: light, strength.
var _guns: Array[Array] = []
var _saint: MultiMeshInstance3D
var _saint_kind := -1
var _fire := OmniLight3D.new()
var _look := Vector2.ZERO
var _from := VIEWS.menu[0] as Vector3
var _to := VIEWS.menu[1] as Vector3


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	_random.seed = 11
	_port.own_world_3d = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.use_debanding = true
	add_child(_port)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("070506")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.5, 0.42, 0.45)
	_env.ambient_light_energy = 0.2
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_hdr_threshold = 1.0
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.42, 0.11, 0.035)
	_env.fog_density = 0.0085
	var world := WorldEnvironment.new()
	world.environment = _env
	_port.add_child(world)
	_camera.fov = 46.0
	_camera.far = 900.0
	_port.add_child(_camera)
	_build_sky()
	_build_land()
	_build_host()
	_build_saint()
	_build_sparks()


# ------------------------------------------------------------------------- parts


func _build_sky() -> void:
	_quad(Vector3(16, 26, -260), 560.0, Diorama.light(Diorama.fading(Color("8a240a"), Color("070506")), false))
	_quad(Vector3(16, 22, -205), 250.0, Diorama.light(Diorama.fading(Color(1.0, 0.30, 0.06) * 0.95, Color.BLACK), true))
	# What is left of the god: an ember in its broken halo.
	_halo = _mesh(Diorama.halo(38.0), Vector3(16, 41, -170), Diorama.matte(Color(0.10, 0.055, 0.035), 0.05))
	(_halo as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ember := LowPoly.new()
	ember.prism(LowPoly.at(Vector3.ZERO), 5, 6.0, 0.0, 15.0)
	ember.prism(LowPoly.at(Vector3.ZERO, Vector3(180, 0, 0)), 5, 6.0, 0.0, 10.0)
	for k in 5:
		var way := Vector2.from_angle(TAU * k / 5.0 + 0.4) * _random.randf_range(9.0, 13.0)
		var height := _random.randf_range(2.5, 5.0)
		ember.prism(LowPoly.at(Vector3(way.x, _random.randf_range(-7, 7), way.y), Vector3(_random.randf_range(-30, 30), 0, _random.randf_range(-30, 30))), 4, 1.5, 0.0, height)
	var burning := Diorama.matte(Color(1.0, 0.5, 0.15), 2.6)
	burning.emission = Color(1.0, 0.62, 0.26)
	burning.disable_fog = true
	_ember = _mesh(ember.commit(), Vector3(16, 39, -168), burning)
	_heart = Diorama.light(Diorama.fading(Color(1.0, 0.62, 0.24), Color.BLACK), true)
	_quad(Vector3(16, 41, -172), 78.0, _heart)
	_quad(Vector3(16, 41, -174), 120.0, Diorama.light(Diorama.fading(Color(1.0, 0.36, 0.08) * 0.8, Color.BLACK), true))
	for x: float in [-120.0, -64.0, 78.0, 128.0]:
		var light := Diorama.light(Diorama.fading(Color(1.0, 0.55, 0.22), Color.BLACK), true)
		_quad(Vector3(x, 5, -190), _random.randf_range(60, 95), light)
		_guns.append([light, 0.0])


func _build_land() -> void:
	_mesh(Diorama.ground(_random), Vector3.ZERO, Diorama.matte(Color(0.085, 0.06, 0.058)))
	var towers := Diorama.spires(_random)
	_mesh(towers[0], Vector3.ZERO, Diorama.matte(Color(0.09, 0.075, 0.08)))
	_mesh(towers[1], Vector3.ZERO, Diorama.shining(Color(1.6, 0.65, 0.14)))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-13, 172, 0)
	sun.light_color = Color(1.0, 0.40, 0.12)
	sun.light_energy = 4.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	_port.add_child(sun)
	var front := DirectionalLight3D.new()
	front.rotation_degrees = Vector3(-34, 32, 0)
	front.light_color = Color(0.95, 0.72, 0.66)
	front.light_energy = 0.75
	_port.add_child(front)
	# The rock that the commander stands on, with nails and chains like an altar.
	var rock := LowPoly.new()
	for part: Array in [[Vector3(0, -3.0, 0), 7, 6.4, 5.4, 3.6], [Vector3(-0.5, 0.5, 0.2), 8, 5.3, 4.3, 1.0], [Vector3(3.6, -2.6, -2.6), 6, 4.2, 2.6, 5.6], [Vector3(-4.8, -2.8, 1.6), 5, 2.8, 1.8, 3.2]]:
		rock.prism(LowPoly.at(part[0], Vector3(_random.randf_range(-3, 3), _random.randf_range(0, 60), _random.randf_range(-3, 3))), part[1], part[2], part[3], part[4])
	_mesh(rock.commit(), WHERE_IT_STANDS - Vector3(0, 1.5, 0), Diorama.matte(Color(0.10, 0.082, 0.085)))


func _build_host() -> void:
	# A full cycle of the steps is four strides.
	var stride := 0.0
	for uv: Vector2 in UnitLook.mesh(GameSim.BOT).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
		stride = maxf(stride, uv.y)
	var way := maxf(roundf(PATTERN * 2.1 / (4.0 * stride)), 1.0) * 4.0 * stride
	var files: Array[Vector3] = []
	for k in PATTERN * COLUMNS:
		@warning_ignore("integer_division")
		var x := (k % COLUMNS - (COLUMNS - 1) * 0.5) * GAP - 1.0
		@warning_ignore("integer_division")
		var z := -(k / COLUMNS) * way / PATTERN
		files.append(Vector3(x + _random.randf_range(-0.5, 0.5), _random.randf_range(0, TAU), z + _random.randf_range(-0.55, 0.55)))
	@warning_ignore("integer_division")
	_march(GameSim.BOT, files, ROWS / PATTERN, way, stride)
	# Tanks keep to the side.
	_march(GameSim.TANK, [Vector3(-27.5, 0, 0), Vector3(25.5, 0, 0)], 12, 12.0, 1.0)
	# One giant after the other comes out of the haze, outside of the tanks.
	var cycle: float = 4.0 * (UnitLook.material(GameSim.COLOSSUS).get_shader_parameter("gait") as Vector4).x
	for about: Array in [[-36.0, 0.12], [38.0, 0.46], [-36.0, 0.66]]:
		var size_ := 1.7
		var giant: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, deg_to_rad(-90)).scaled(Vector3.ONE * size_), Vector3(about[0], 0, 26))]
		var giant_way := roundf(GIANT_WAY / size_ / cycle) * cycle
		_walk(GameSim.COLOSSUS, giant, [0.0], [Color(-giant_way, 0, 0, 0)], giant_way, PACE / size_, about[1])


## Files of units, one behind the other. They part in front of the rock and pass it on both sides.
## `files` are the place where each file is first, far from the rock, and with y the phase of its
## steps.
func _march(kind: int, files: Array[Vector3], length: int, way: float, stride: float) -> void:
	var close := Host.new()
	var far := Host.new()
	for file in files:
		var phase := file.y
		# From the last one to the first: each comes from the place behind it.
		for k in range(length - 1, -1, -1):
			var z := FRONT + file.z - k * way
			var at := _on_path(file.x, z)
			var before := _on_path(file.x, z - way)
			var yaw := _yaw_on_path(file.x, z)
			var basis_ := Basis(Vector3.UP, yaw)
			var move := basis_.inverse() * (before - at)
			phase = fposmod(phase + move.length() * PI / (2.0 * stride), TAU)
			var host := close if z > DETAIL_FROM else far
			host.places.append(Transform3D(basis_, at))
			host.phases.append(phase)
			host.moves.append(Color(move.x, 0, move.z, yaw - _yaw_on_path(file.x, z - way)))
	for host: Host in [close, far]:
		_walk(kind, host.places, host.phases, host.moves, way, PACE, 0.0, host == close)


static func _on_path(x: float, z: float) -> Vector3:
	var middle := WHERE_IT_STANDS.x
	var side := signf(x - middle)
	var away := absf(x - middle)
	# The closest ones move the most. At the edge of the host, they only move a little.
	var push := maxf(ROCK_WIDTH * (1.0 - away / (ROCK_WIDTH * 6.0)), 0.0) if side < 0.0 else ROCK_WIDTH * (1.0 - away * 0.018)
	return Vector3(x + side * push * smoothstep(PARTS_FROM, PARTS_UNTIL, z), 0, z)


static func _yaw_on_path(x: float, z: float) -> float:
	var step := _on_path(x, z + 0.5) - _on_path(x, z - 0.5)
	return atan2(-step.z, step.x)


## `moves` lead from each place back to the one where the unit comes from, see `unit.gdshader`.
## They and `way` are in the units of the model.
func _walk(kind: int, places: Array[Transform3D], phases: PackedFloat32Array, moves: Array[Color], way: float, pace: float, start: float, is_close := true) -> void:
	var node := Diorama.units(kind, places, 15 << 5 | 31 << 9, phases, is_close)
	for i in places.size():
		node.multimesh.set_instance_custom_data(i, moves[i])
	node.custom_aabb = AABB(Vector3(-60, -1, -260), Vector3(120, 40, 300))
	_port.add_child(node)
	_walkers.append([node.material_override, way, pace, start])


func _build_saint() -> void:
	_saint = MultiMeshInstance3D.new()
	_port.add_child(_saint)
	_fire.position = WHERE_IT_STANDS + Vector3(-3.5, 3.0, 5.0)
	_fire.omni_range = 11.0
	_port.add_child(_fire)


func _show_saint(kind: int) -> void:
	if kind == _saint_kind:
		return
	_saint_kind = kind
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(-122)).scaled(Vector3.ONE * 1.32), WHERE_IT_STANDS)
	var made := Diorama.units(kind, [place], 0, [0.0])
	_saint.multimesh = made.multimesh
	_saint.material_override = made.material_override
	made.free()
	_fire.light_color = (Commanders.of(kind).charge_colors[1] as Color).lerp(Color(1.0, 0.40, 0.12), 0.7)


func _build_sparks() -> void:
	var sparks := CPUParticles3D.new()
	var flake := BoxMesh.new()
	flake.size = Vector3(0.07, 0.13, 0.07)
	flake.material = Diorama.shining(Color(1.5, 0.52, 0.12))
	sparks.mesh = flake
	sparks.amount = 190
	sparks.lifetime = 9.0
	sparks.preprocess = 9.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(30, 1, 26)
	sparks.position = Vector3(4, 1, -4)
	sparks.direction = Vector3(-0.35, 1, 0.3)
	sparks.spread = 22.0
	sparks.gravity = Vector3(-0.25, 0.12, 0.1)
	sparks.initial_velocity_min = 0.7
	sparks.initial_velocity_max = 2.6
	sparks.angular_velocity_min = -200.0
	sparks.angular_velocity_max = 200.0
	sparks.particle_flag_rotate_y = true
	var fade := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.1, 1), Vector2(0.7, 0.8), Vector2(1, 0)]:
		fade.add_point(point)
	sparks.scale_amount_curve = fade
	_port.add_child(sparks)


func _mesh(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	_port.add_child(node)
	return node


func _quad(center: Vector3, width: float, material: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	_mesh(quad, center, material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------------ motion


func _process(delta: float) -> void:
	_port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if not is_visible_in_tree():
		return
	_clock += delta
	for walker in _walkers:
		(walker[0] as ShaderMaterial).set_shader_parameter("alpha", fposmod(_clock * walker[2] / walker[1] + walker[3], 1.0))
	_move_camera(delta)
	_halo.rotation.z = -_clock * 0.011
	_ember.rotation.y = _clock * 0.12
	_ember.position.y = 39.0 + sin(_clock * 0.5) * 0.8
	# It beats, slowly.
	var beat := pow(0.5 + 0.5 * sin(_clock * 1.1), 3.0)
	_heart.albedo_color = Color.WHITE * (0.62 + 0.38 * beat + 0.05 * sin(_clock * 7.3))
	for gun in _guns:
		gun[1] = maxf(gun[1] - delta * 3.2, 0.0)
		if randf() < delta * 0.35:
			gun[1] = randf_range(0.35, 1.0)
		(gun[0] as StandardMaterial3D).albedo_color = Color.WHITE * gun[1] * gun[1]
	_move_saint()


func _move_camera(delta: float) -> void:
	var middle := size * 0.5
	var mouse := (get_local_mouse_position().clamp(Vector2.ZERO, size) - middle) / middle.max(Vector2.ONE)
	_look = _look.lerp(mouse, 1.0 - exp(-2.2 * delta))
	var pull := 1.0 - exp(-1.6 * delta)
	_from = _from.lerp(VIEWS[view][0], pull)
	_to = _to.lerp(VIEWS[view][1], pull)
	var breath := Vector3(sin(_clock * 0.11) * 1.1, sin(_clock * 0.17) * 0.25, 0)
	_camera.look_at_from_position(_from + breath + Vector3(_look.x * 1.5, -_look.y * 0.6, 0), _to + Vector3(_look.x * 0.8, 0, 0))


## It waits, breathes, and sometimes shows what it can do.
func _move_saint() -> void:
	_show_saint(Commanders.preferred())
	var since := fmod(_clock, GESTURE_EVERY)
	var ticks := since * 30.0
	var is_in_gesture := _clock > GESTURE_EVERY and ticks < 30.0
	var gesture := (int(_clock / GESTURE_EVERY) - 1) % 4 * 32 + ceili(maxf(ticks, 0.01)) if is_in_gesture else 0
	(_saint.material_override as ShaderMaterial).set_shader_parameter("alpha", 1.0 - (ceilf(ticks) - ticks) if is_in_gesture else 1.0)
	var charge := 0.35 + 0.35 * sin(_clock * 0.6)
	_saint.multimesh.set_instance_color(0, Color(15 << 5 | roundi(charge * 31.0) << 14, gesture * 8.0, 0, 0))
	var burst := exp(-pow((since - 0.4) / 0.25, 2.0)) if is_in_gesture or since < 2.0 and _clock > GESTURE_EVERY else 0.0
	_fire.light_energy = 2.4 + 0.5 * sin(_clock * 9.0) * sin(_clock * 5.3) + 7.0 * burst
