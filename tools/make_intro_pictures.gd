extends SceneTree
## Takes the pictures of the opening from the game's own models:
##   godot --path . --script tools/make_intro_pictures.gd
## Each one is built around the halo of thorns from the emblem. They go to `game/ui`.

## Larger than most screens, because the opening moves closer.
const SIZE := Vector2i(2560, 1440)
const BRASS := Color(0.66, 0.42, 0.15)
const COLD_BRASS := Color(0.24, 0.19, 0.15)
const ASH := Color(0.10, 0.09, 0.10)

var _view: SubViewport
var _camera: Camera3D
var _env: Environment
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	root.unfocusable = true
	root.mouse_passthrough = true
	_run()


func _run() -> void:
	for scene in _scenes():
		_start()
		scene.call()
		for i in 6:
			await process_frame
		var picture := _view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		_darken_edges(picture)
		picture.save_webp("res://game/ui/%s_%s.webp" % [_prefix(), scene.get_method().trim_prefix("_")], true, 0.9)
		_view.queue_free()
		await process_frame
	quit()


func _prefix() -> String:
	return "intro"


func _scenes() -> Array[Callable]:
	return [_god, _dead, _ember, _march, _rise]


## The subtitles stand at the lower edge.
func _darken_edges(picture: Image) -> void:
	for y in SIZE.y:
		for x in SIZE.x:
			var from_middle := Vector2(x / float(SIZE.x) - 0.5, y / float(SIZE.y) - 0.45)
			var light := 1.0 - 0.75 * smoothstep(0.34, 0.78, from_middle.length())
			light *= 1.0 - 0.55 * smoothstep(0.72, 1.0, y / float(SIZE.y))
			# A little noise hides the steps in the dark gradients.
			var color := picture.get_pixel(x, y) * light + Color(1, 1, 1) * (_random.randf() - 0.5) * 0.016
			picture.set_pixel(x, y, Color(color, 1.0))


# ---------------------------------------------------------------------------- scenes


## It burns, and everyone stands before it.
func _god() -> void:
	_look(Vector3(0, 5.2, 26), Vector3(0, 19, -60), 46)
	_sky(Color("56160a"), Color("080607"), Vector3(0, 44, -210), 190)
	_glow(Vector3(0, 44, -178), 120, Color(1.0, 0.33, 0.07), 0.95)
	_disc(Vector3(0, 44, -176), 25, Color(1.0, 0.78, 0.42))
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 44, -150)), 33, Color(0.10, 0.06, 0.035), 0.0)
	_ground(Color(0.11, 0.075, 0.07))
	_light(Vector3(-13, 180, 0), Color(1.0, 0.45, 0.15), 3.4)
	_spires()
	_crowd(GameSim.BOT, 0.0, 30, 24, 3.4, Vector2(0, 14), 90)
	_unit(GameSim.COLOSSUS, Vector3(-27, 0, -22), 90, 1.25)
	_unit(GameSim.COLOSSUS, Vector3(27, 0, -22), 90, 1.25)
	_sparks(Vector3(0, 16, -10), Vector3(46, 18, 26), 110)


## The same place. The halo has fallen, and the fire is out.
func _dead() -> void:
	_look(Vector3(0, 5.2, 26), Vector3(0, 19, -60), 46)
	_sky(Color("363b4b"), Color("090a0d"), Vector3(0, 26, -210), 230)
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-14), deg_to_rad(16), deg_to_rad(-26)))
	_halo(Transform3D(tilt, Vector3(4, 19, -110)), 33, Color(0.13, 0.115, 0.11), 0.0, 0.2)
	_glow(Vector3(-9, 1.5, -84), 13, Color(1.0, 0.36, 0.03), 0.6)
	_ground(Color(0.05, 0.05, 0.058))
	_light(Vector3(-20, 162, 0), Color(0.55, 0.63, 0.85), 2.6)
	_light(Vector3(-40, 25, 0), Color(0.5, 0.56, 0.75), 0.5)
	_spires(false)
	# Where the army stood, all have fallen over.
	for i in 130:
		var place := Vector3(_random.randf_range(-40, 40), 0.4, _random.randf_range(-66, 15))
		var fallen := Basis.from_euler(Vector3(_random.randf_range(-0.4, 0.4), _random.randf_range(0, TAU), _random.randf_range(1.1, 1.8)))
		_mesh_at(UnitLook.mesh(GameSim.BOT), Transform3D(fallen, place), _dark())
	_mesh_at(UnitLook.mesh(GameSim.COLOSSUS), Transform3D(Basis.from_euler(Vector3(0.25, 0.6, 1.25)).scaled(Vector3.ONE * 1.25), Vector3(25, 2.2, -20)), _dark())


## What is left, and those who hold it.
func _ember() -> void:
	_look(Vector3(0, 5.6, 15.5), Vector3(0, 4.8, 0), 40)
	_sky(Color("160a08"), Color("040304"), Vector3(0, 6, -40), 34)
	_glow(Vector3(0, 5.2, 2.6), 5.2, Color(1.0, 0.34, 0.06), 0.8)
	for part: Array in [[0.4, Color(1.0, 0.5, 0.14), 2.9], [0.24, Color(1.0, 0.88, 0.62), 3.2]]:
		var ember := LowPoly.new()
		ember.prism(LowPoly.at(Vector3.ZERO), 5, part[0], 0.0, part[0] * 2.2)
		ember.prism(LowPoly.at(Vector3.ZERO, Vector3(180, 0, 0)), 5, part[0], 0.0, part[0] * 1.5)
		_mesh_at(ember.commit(), Transform3D(Basis.IDENTITY, Vector3(0, 5.05, part[2])), _shining(part[1]))
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 5.2, 2.0)), 1.9, Color(0.5, 0.29, 0.09), 0.0)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 5.2, 3.6)
	fire.light_color = Color(1.0, 0.46, 0.15)
	fire.light_energy = 6.5
	fire.omni_range = 12.0
	_view.add_child(fire)
	_ground(Color(0.05, 0.045, 0.05))
	_light(Vector3(-25, 200, 0), Color(0.4, 0.46, 0.7), 0.4)
	_unit(GameSim.KILN, Vector3(-6.0, 0, 0.0), -30, 1.0)
	_unit(GameSim.SHRIKE, Vector3(5.7, 0, 0.2), -150, 1.0)
	_sparks(Vector3(0, 6.5, 3), Vector3(4, 3, 2), 26, 0.35)


## The others come for it.
func _march() -> void:
	_look(Vector3(0, 3.4, 21), Vector3(0, 9.4, -20), 46)
	_sky(Color("6e1a08"), Color("070506"), Vector3(0, 10, -200), 150)
	_glow(Vector3(0, 10, -150), 95, Color(1.0, 0.28, 0.05), 0.85)
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 25, -72)), 19, Color(0.07, 0.05, 0.045), 0.0)
	_ground(Color(0.075, 0.055, 0.055))
	_light(Vector3(-12, 165, 0), Color(1.0, 0.38, 0.1), 3.4)
	_light(Vector3(-32, 28, 0), Color(0.85, 0.62, 0.6), 0.75)
	_crowd(GameSim.BOT, 0.8, 30, 20, 3.2, Vector2(0, -7), -90)
	_unit(GameSim.COLOSSUS, Vector3(-21, 0, -20), -82, 1.25)
	_unit(GameSim.COLOSSUS, Vector3(21, 0, -20), -98, 1.25)
	_unit(GameSim.PARAGON, Vector3(0, 0, 4), -90, 1.25)
	_unit(GameSim.BARROW, Vector3(-9.5, 0, 0), -78, 1.15)
	_unit(GameSim.TOLL, Vector3(9.8, 0, 0), -102, 1.15)
	_sparks(Vector3(0, 12, -8), Vector3(34, 13, 20), 110)


## One stands up again in front of the burning halo.
func _rise() -> void:
	_look(Vector3(0, 1.3, 15.0), Vector3(0, 5.5, 0), 48)
	_sky(Color("6a1a08"), Color("070506"), Vector3(0, 7, -60), 46)
	_glow(Vector3(0, 6.6, -16), 21, Color(1.0, 0.32, 0.05), 0.8)
	_disc(Vector3(0, 6.6, -15), 6.6, Color(1.0, 0.66, 0.28))
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 6.6, -8)), 7.6, Color(0.55, 0.32, 0.1), 0.22)
	_ground(Color(0.09, 0.06, 0.055))
	_light(Vector3(-14, 165, 0), Color(1.0, 0.46, 0.14), 4.0)
	_light(Vector3(-30, 32, 0), Color(1.0, 0.72, 0.6), 1.0)
	_unit(GameSim.KILN, Vector3(0, 0, 1), -82, 1.15)
	_sparks(Vector3(0, 7, 0), Vector3(11, 6.5, 7), 90, 0.4)


# ----------------------------------------------------------------------------- parts


func _start() -> void:
	_random.seed = 7
	_view = SubViewport.new()
	_view.size = SIZE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.use_debanding = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Style.SOOT
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.5, 0.42, 0.45)
	_env.ambient_light_energy = 0.16
	var world := WorldEnvironment.new()
	world.environment = _env
	_view.add_child(world)
	_camera = Camera3D.new()
	_camera.far = 900.0
	_view.add_child(_camera)


func _look(from: Vector3, to: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.position = from
	_camera.look_at_from_position(from, to)


func _light(degrees: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	_view.add_child(light)


func _mesh_at(mesh: Mesh, place: Transform3D, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	node.material_override = material
	_view.add_child(node)
	return node


func _matte(color: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.12
	# Units have no faces below, and fallen ones show that side.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(1.0, 0.42, 0.1)
		material.emission_energy_multiplier = glow
	return material


func _shining(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


## An engine without any fire in it.
func _dark() -> StandardMaterial3D:
	return _matte(Color(0.12, 0.12, 0.14))


## A ring with long and short thorns, as in the emblem: broken at the upper right.
## `gap` is the part of the ring that is missing.
func _halo(place: Transform3D, radius: float, color: Color, glow: float, gap := 0.07) -> void:
	var mesh := LowPoly.new()
	var steps := 48
	var break_at := 0.125
	var thick := radius * 0.085
	for i in steps:
		var turn := (i + 0.5) / steps
		if absf(turn - break_at) < gap * 0.5:
			continue
		var a := _around(float(i) / steps) * radius
		var b := _around(float(i + 1) / steps) * radius
		mesh.beam(a, b * 1.0, Vector2(thick, thick * 0.8))
	for i in 24:
		var turn := i / 24.0
		if absf(turn - break_at) < gap * 0.5 + 0.012:
			continue
		var out := _around(turn)
		var side := _around(turn + 0.25)
		var length: float = radius * [0.62, 0.24, 0.4, 0.24][i % 4]
		# Each thorn leans a little, so that the ring seems to turn.
		var from := out * radius * 1.02
		mesh.beam(from, from + out * length + side * length * 0.16, Vector2(radius * 0.075, radius * 0.06), Vector2.ZERO)
		if i % 2 == 1:
			from = out * radius * 0.97
			mesh.beam(from, from - out * radius * 0.13, Vector2(radius * 0.045, radius * 0.04), Vector2.ZERO)
	_mesh_at(mesh.commit(), place, _matte(color, glow))


## A turn of 0 is up, and goes clockwise.
static func _around(turn: float) -> Vector3:
	return Vector3(sin(turn * TAU), cos(turn * TAU), 0)


func _ground(color: Color) -> void:
	var plates := LowPoly.new()
	for x in range(-24, 24):
		for z in range(-26, 6):
			var at := Vector3(x * 9.0 + _random.randf_range(-2, 2), -0.6 + _random.randf_range(-0.12, 0.12), z * 9.0 + _random.randf_range(-2, 2))
			plates.prism(LowPoly.at(at, Vector3(_random.randf_range(-1, 1), _random.randf_range(0, 60), _random.randf_range(-1, 1))), 6, 6.6, 6.3, 0.6)
	_mesh_at(plates.commit(), Transform3D.IDENTITY, _matte(color))


func _spires(are_lit := true) -> void:
	var stone := LowPoly.new()
	var windows := LowPoly.new()
	for i in 16:
		var x := (54.0 + (i / 2) * 17.0 + _random.randf_range(-4, 4)) * (1 if i % 2 == 0 else -1)
		var z := -95.0 - _random.randf_range(0, 50)
		var width := _random.randf_range(5, 9)
		var height := _random.randf_range(34, 72)
		stone.prism(LowPoly.at(Vector3(x, -1, z)), 6, width, width * 0.8, height * 0.6)
		stone.prism(LowPoly.at(Vector3(x, height * 0.6 - 1, z)), 6, width * 0.86, 0.0, height * 0.5)
		for k in 3:
			windows.box(LowPoly.at(Vector3(x, height * (0.16 + k * 0.14), z + width * 0.86)), Vector3(0.9, 3.6, 0.6))
	_mesh_at(stone.commit(), Transform3D.IDENTITY, _matte(Color(0.09, 0.08, 0.09)))
	if are_lit:
		_mesh_at(windows.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.45, 0.1)))


func _unit(kind: int, place: Vector3, yaw: float, size_: float, walk := 0.0) -> void:
	var places: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * size_), place)]
	_units(kind, places, walk)


## Rows of the same unit, a little uneven.
func _crowd(kind: int, walk: float, columns: int, rows: int, gap: float, front: Vector2, yaw: float) -> void:
	var places: Array[Transform3D] = []
	for row in rows:
		for column in columns:
			var x := (column - (columns - 1) * 0.5) * gap + front.x + _random.randf_range(-0.7, 0.7)
			var z := front.y - row * gap + _random.randf_range(-0.7, 0.7)
			places.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw + _random.randf_range(-6, 6))), Vector3(x, 0, z)))
	_units(kind, places, walk)


func _units(kind: int, places: Array[Transform3D], walk: float) -> void:
	var material := UnitLook.material(kind)
	# No teams here: everyone wears the red of the banners.
	material.set_shader_parameter("team_colors", PackedColorArray([Color("8a1c18"), Color("8a1c18"), Color("8a1c18")]))
	var units := MultiMesh.new()
	units.transform_format = MultiMesh.TRANSFORM_3D
	units.use_colors = true
	units.use_custom_data = true
	units.mesh = UnitLook.mesh(kind)
	units.instance_count = places.size()
	var packed := 15 << 5 | roundi(walk * 31.0) << 9
	for i in places.size():
		units.set_instance_transform(i, places[i])
		units.set_instance_color(i, Color(packed, _random.randf_range(0, TAU), 0, 0))
		units.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = units
	node.material_override = material
	_view.add_child(node)


## Small flakes of fire in the air.
func _sparks(center: Vector3, spread: Vector3, count: int, size_ := 1.0) -> void:
	var sparks := LowPoly.new()
	for i in count:
		var at := center + Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), _random.randf_range(-1, 1)) * spread
		var width := _random.randf_range(0.05, 0.17) * size_
		sparks.box(LowPoly.at(at, Vector3(_random.randf_range(0, 90), 20, 45)), Vector3(width, width * 1.7, width))
	_mesh_at(sparks.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.5, 0.14)))


## Light in the haze: bright around `center`, dark towards the edges.
func _sky(near: Color, far: Color, center: Vector3, radius: float) -> void:
	_env.background_color = far
	_quad(center, radius * 2.8, _fading(near, far), false)


func _glow(center: Vector3, radius: float, color: Color, strength: float) -> void:
	_quad(center, radius * 2.6, _fading(color * strength, Color.BLACK), true)


## Without a visible edge.
static func _fading(near: Color, far: Color) -> Gradient:
	var gradient := Gradient.new()
	var colors := PackedColorArray()
	var offsets := PackedFloat32Array()
	for i in 33:
		var away := i / 32.0
		offsets.append(away)
		colors.append(Color(far.lerp(near, exp(-5.0 * away * away) * (1.0 - away * away)), 1.0))
	gradient.colors = colors
	gradient.offsets = offsets
	return gradient


func _disc(center: Vector3, radius: float, color: Color) -> void:
	var gradient := Gradient.new()
	gradient.colors = [Color(1, 0.97, 0.86), color, Color(1.0, 0.5, 0.14), Color.BLACK]
	gradient.offsets = [0.0, 0.7, 0.92, 1.0]
	_quad(center, radius * 2.0, gradient, true)


func _quad(center: Vector3, width: float, gradient: Gradient, adds: bool) -> void:
	var light := GradientTexture2D.new()
	light.gradient = gradient
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	light.width = 1024
	light.height = 1024
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = light
	if adds:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	_mesh_at(quad, Transform3D(Basis.IDENTITY, center), material)
