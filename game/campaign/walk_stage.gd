class_name WalkStage
extends Node3D
## The place of `Walk`: the road from the plain to the furnace, and everything that stands
## next to it. The road runs from 0 to -LENGTH along z, and the furnace is at its end.

const LENGTH := 340.0
const SWING := 16.0
## Where the last ember lies, a little to the side, so that Kiln does not hide it.
const HEARTH := Vector3(6.5, 0, -376)
const HALO := Vector3(0, 58, -440)
const LEVER := Vector3(-6.0, 0, -333)
const RED := Color("8a1c18")
const COLUMNS := 116
const ROWS := 88
const GAP := 2.7

## 1 while the god burns, 0 when it is dead.
var fire := 1.0:
	set(value):
		fire = value
		_ground.set_shader_parameter("fire", fire)
		for part: Array in _burning:
			part[0].albedo_color = Color(part[1] * fire, 1.0)
		_sun.light_energy = 3.2 * fire
		_fill.light_energy = 0.75 * fire
		_night.light_energy = 0.2 * (1.0 - fire)
		_env.ambient_light_energy = lerpf(0.10, 0.2, fire)
## The light of the ten thousand when they wake.
var dawn := 0.0:
	set(value):
		dawn = value
		_fill.light_energy = 0.9 * dawn
		_plain_sky.albedo_color = Color("1c2740").lerp(Color("8a2608"), dawn)
		_env.background_color = Color("050405").lerp(Color("1c0a06"), dawn)
## How far around the start of the road the engines burn.
var reach := 1000.0:
	set(value):
		reach = value
		engines.set_shader_parameter("reach", reach)
## 0 is open, 1 is shut.
var door := 0.0:
	set(value):
		door = value
		for side in 2:
			_doors[side].position.x = lerpf(56.0, 17.0, door) * (-1.0 if side == 0 else 1.0)
		_handle.rotation.z = lerpf(0.9, -0.9, minf(door * 4.0, 1.0))
		_lamp.visible = _lamp.visible and door == 0.0
var engines := ShaderMaterial.new()
var halo: Node3D

var _doors: Array[Node3D] = []
var _handle := Node3D.new()
var _lamp := OmniLight3D.new()
var _random := RandomNumberGenerator.new()
var _ground := ShaderMaterial.new()
## Materials that shine with the god, each with its full color.
var _burning: Array[Array] = []
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _night: DirectionalLight3D
var _env := Environment.new()
## The sky behind the plain, at the start of the road.
var _plain_sky: StandardMaterial3D


## The middle of the road.
static func road(z: float) -> float:
	return SWING * sin(clampf(-z / LENGTH, 0.0, 1.0) * TAU)


func _init() -> void:
	_random.seed = 11
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("050405")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.5, 0.45, 0.52)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	_sun = _light(Vector3(-13, 180, 0), Color(1.0, 0.45, 0.15))
	_fill = _light(Vector3(-38, 25, 0), Color(0.9, 0.62, 0.55))
	_night = _light(Vector3(-24, 12, 0), Color(0.5, 0.6, 0.9))

	engines.shader = preload("res://game/shaders/walk_engine.gdshader")
	_ground.shader = preload("res://game/shaders/walk_ground.gdshader")
	_ground.set_shader_parameter("road", Vector2(LENGTH, SWING))
	var plane := PlaneMesh.new()
	plane.size = Vector2(1100, 1100)
	_mesh(plane, Transform3D(Basis.IDENTITY, Vector3(0, 0, -160)), _ground)

	_build_sky()
	_build_furnace()
	_build_door()
	_build_blades()
	_build_bell()
	_build_host()
	fire = 1.0
	reach = 1000.0
	dawn = 0.0
	door = 0.0
	_fill.light_energy = 0.75


func _light(degrees: Vector3, color: Color) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	add_child(light)
	return light


func _mesh(mesh: Mesh, place: Transform3D, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	node.material_override = material
	parent.add_child(node)
	return node


static func matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.12
	return material


static func shining(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


## Shines as long as the god burns.
func _burn(color: Color) -> StandardMaterial3D:
	var material := shining(color)
	_burning.append([material, color])
	return material


# ----------------------------------------------------------------------------- parts


func _build_sky() -> void:
	# In front of the player, and the last trace of light behind the plain.
	_quad(Vector3(0, 60, -620), 1500, _fading(Color("8a2608")), Vector3.ZERO, true)
	_quad(HALO - Vector3(0, 0, 40), 420, _fading(Color(1.0, 0.34, 0.07)), Vector3.ZERO, true)
	_plain_sky = _quad(Vector3(0, 6, 420), 900, _fading(Color.WHITE), Vector3(0, 180, 0), false)
	var disc := Gradient.new()
	disc.colors = [Color(1, 0.97, 0.86), Color(1.0, 0.76, 0.4), Color(1.0, 0.5, 0.14), Color.BLACK]
	disc.offsets = [0.0, 0.7, 0.92, 1.0]
	_quad(HALO - Vector3(0, 0, 30), 96, disc, Vector3.ZERO, true)


## Light in the haze. It is added to what is behind it.
func _quad(center: Vector3, width: float, gradient: Gradient, degrees: Vector3, burns: bool) -> StandardMaterial3D:
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 512
	var material := _burn(Color.WHITE) if burns else shining(Color.WHITE)
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	_mesh(quad, LowPoly.at(center, degrees), material)
	return material


static func _fading(near: Color) -> Gradient:
	var gradient := Gradient.new()
	var colors := PackedColorArray()
	var offsets := PackedFloat32Array()
	for i in 33:
		var away := i / 32.0
		offsets.append(away)
		colors.append(Color(near * (exp(-5.0 * away * away) * (1.0 - away * away)), 1.0))
	gradient.colors = colors
	gradient.offsets = offsets
	return gradient


## As wide as the horizon. The halo of thorns stands above its open mouth.
func _build_furnace() -> void:
	halo = Node3D.new()
	halo.position = HALO
	add_child(halo)
	_mesh(_thorns(62.0), Transform3D.IDENTITY, matte(Color(0.10, 0.065, 0.045)), halo)

	var iron := LowPoly.new()
	var windows := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		# The jaws of the mouth, the wall behind them, and stacks up to the horizon.
		iron.prism(LowPoly.at(Vector3(side * 34, -1, -392), Vector3(0, 0, side * 5)), 6, 17, 10, 46)
		iron.prism(LowPoly.at(Vector3(side * 34, 44, -392), Vector3(0, 0, side * -14)), 6, 10, 0, 34)
		iron.beam(Vector3(side * 28, 34, -388), Vector3(side * 6, 21, -386), Vector2(7, 7), Vector2(0.1, 0.1))
		iron.beam(Vector3(side * 26, 20, -388), Vector3(side * 11, 13, -386), Vector2(5, 5), Vector2(0.1, 0.1))
		for i in 9:
			var at := Vector3(side * (62 + i * 25 + _random.randf_range(-6, 6)), -1, -420 - _random.randf_range(0, 60))
			var width := _random.randf_range(8, 14)
			var height := _random.randf_range(48, 112)
			iron.prism(LowPoly.at(at), 6, width, width * 0.8, height * 0.6)
			iron.prism(LowPoly.at(at + Vector3(0, height * 0.6, 0)), 6, width * 0.86, 0.0, height * 0.5)
			for k in 4:
				windows.box(LowPoly.at(at + Vector3(0, height * (0.14 + k * 0.12), width * 0.86)), Vector3(1.4, 5.0, 0.8))
	_mesh(iron.commit(), Transform3D.IDENTITY, matte(Color(0.10, 0.085, 0.09)))
	_mesh(windows.commit(), Transform3D.IDENTITY, _burn(Color(1.0, 0.45, 0.1)))
	# Melt runs out of the mouth on both sides of the road.
	var melt := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		for i in 26:
			var z := -384.0 + i * 6.0
			melt.box(LowPoly.at(Vector3(road(z) + side * (26.0 + sin(i * 1.3) * 2.5), 0.05, z), Vector3(0, sin(i * 0.9) * 16, 0)), Vector3(3.6 * (1.0 - i / 28.0) + 0.8, 0.1, 7.4))
	_mesh(melt.commit(), Transform3D.IDENTITY, _burn(Color(1.0, 0.44, 0.1)))


## Two leaves of iron, as high as the sun behind them, and the lever that shuts them.
func _build_door() -> void:
	for side in 2:
		var leaf := LowPoly.new()
		leaf.box(LowPoly.at(Vector3(0, 31, 0)), Vector3(34, 64, 3.2))
		for k in 5:
			leaf.box(LowPoly.at(Vector3(0, 6 + k * 12.5, 2.0)), Vector3(34.6, 2.0, 1.6))
		for k in 3:
			leaf.box(LowPoly.at(Vector3(-11 + k * 11, 31, 2.0)), Vector3(1.8, 62, 1.4))
		var node := Node3D.new()
		node.position = Vector3(0, 0, -384)
		add_child(node)
		_mesh(leaf.commit(), Transform3D.IDENTITY, matte(Color(0.085, 0.07, 0.07)), node)
		_doors.append(node)
	var foot := LowPoly.new()
	foot.prism(LowPoly.at(LEVER + Vector3(0, -0.5, -2.5)), 6, 2.2, 1.5, 2.6)
	_mesh(foot.commit(), Transform3D.IDENTITY, matte(Color(0.12, 0.10, 0.10)))
	var bar := LowPoly.new()
	bar.beam(Vector3.ZERO, Vector3(0, 6.4, 0), Vector2(0.55, 0.55), Vector2(0.8, 0.8))
	bar.prism(LowPoly.at(Vector3(0, 6.2, 0)), 6, 0.75, 0.75, 1.1)
	_handle.position = LEVER + Vector3(0, 2.0, -2.5)
	add_child(_handle)
	_mesh(bar.commit(), Transform3D.IDENTITY, matte(Color(0.45, 0.30, 0.10)), _handle)
	_lamp.position = LEVER + Vector3(0, 6, 1.5)
	_lamp.light_color = Color(1.0, 0.75, 0.4)
	_lamp.light_energy = 7.0
	_lamp.omni_range = 13.0
	_lamp.hide()
	add_child(_lamp)


func show_lever() -> void:
	_lamp.show()


## A ring with long and short thorns, as in the emblem: broken at the upper right.
static func _thorns(radius: float) -> ArrayMesh:
	var mesh := LowPoly.new()
	var around := func(turn: float) -> Vector3: return Vector3(sin(turn * TAU), cos(turn * TAU), 0)
	for i in 48:
		if absf((i + 0.5) / 48.0 - 0.125) > 0.035:
			mesh.beam(around.call(i / 48.0) * radius, around.call((i + 1) / 48.0) * radius, Vector2(0.085, 0.068) * radius)
	for i in 24:
		var turn := i / 24.0
		if absf(turn - 0.125) < 0.047:
			continue
		var out: Vector3 = around.call(turn)
		var side: Vector3 = around.call(turn + 0.25)
		var length: float = radius * [0.62, 0.24, 0.4, 0.24][i % 4]
		mesh.beam(out * radius * 1.02, out * (radius * 1.02 + length) + side * length * 0.16, Vector2(0.075, 0.06) * radius, Vector2.ZERO)
		if i % 2 == 1:
			mesh.beam(out * radius * 0.97, out * radius * 0.84, Vector2(0.045, 0.04) * radius, Vector2.ZERO)
	return mesh.commit()


## Slag glass along the road. It leans away from the furnace.
func _build_blades() -> void:
	var glass := LowPoly.new()
	for i in 74:
		var z := -14.0 - i * 4.7
		var side := 1.0 if i % 2 == 0 else -1.0
		for k in 2:
			var away := 33.0 + k * 15.0 + _random.randf_range(0, 10)
			var height := _random.randf_range(7, 17) * (1.0 + k * 0.7)
			glass.prism(LowPoly.at(Vector3(road(z) + side * away, -1, z + _random.randf_range(-3, 3)), Vector3(_random.randf_range(4, 20), _random.randf_range(0, 90), side * _random.randf_range(-14, 4))), 5, height * 0.2, 0.0, height)
	var material := matte(Color(0.075, 0.07, 0.085))
	material.roughness = 0.6
	material.metallic_specular = 0.25
	_mesh(glass.commit(), Transform3D.IDENTITY, material)


## The bell of the morning, between two horns of iron.
func _build_bell() -> void:
	var frame := LowPoly.new()
	var bell := LowPoly.new()
	var foot := Vector3(road(-52) + 20, 0, -58)
	for side: float in [-1.0, 1.0]:
		frame.beam(foot + Vector3(side * 6.5, -1, 0), foot + Vector3(side * 5.5, 15, 0), Vector2(1.7, 1.7), Vector2(0.75, 0.75))
		frame.beam(foot + Vector3(side * 5.5, 14.6, 0), foot + Vector3(side * 8.5, 21, 0), Vector2(1.3, 1.3), Vector2.ZERO)
	frame.beam(foot + Vector3(-6.5, 14, 0), foot + Vector3(6.5, 14, 0), Vector2(1.4, 1.4))
	bell.prism(LowPoly.at(foot + Vector3(0, 6.0, 0)), 10, 4.1, 3.3, 1.2)
	bell.prism(LowPoly.at(foot + Vector3(0, 7.2, 0)), 10, 3.2, 2.1, 4.2)
	bell.prism(LowPoly.at(foot + Vector3(0, 11.4, 0)), 10, 2.1, 0.7, 1.4)
	_mesh(frame.commit(), Transform3D.IDENTITY, matte(Color(0.09, 0.08, 0.085)))
	_mesh(bell.commit(), Transform3D.IDENTITY, matte(Color(0.34, 0.22, 0.09)))


## The ten thousand on the plain, in blocks, so that nobody draws those behind the camera.
func _build_host() -> void:
	const BLOCK := 22
	@warning_ignore("integer_division")
	for from in range(0, ROWS, BLOCK):
		var places: Array[Transform3D] = []
		for row in range(from, mini(from + BLOCK, ROWS)):
			for column in COLUMNS:
				var at := Vector3((column - (COLUMNS - 1) * 0.5) * GAP + _random.randf_range(-0.4, 0.4), 0, 9.0 + row * GAP + _random.randf_range(-0.4, 0.4))
				# A clearing around the place where the road begins.
				if Vector2(at.x, at.z - 4.0).length() > 13.0:
					places.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + _random.randf_range(-0.08, 0.08)), at))
		add_child(stand(GameSim.BOT, places))


## Common engines that only stand.
func stand(kind: int, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var node := crowd(UnitLook.far_mesh(kind), engines, places.size())
	for i in places.size():
		node.multimesh.set_instance_transform(i, places[i])
		node.multimesh.set_instance_custom_data(i, Color(_random.randf(), 0, 0, 0))
	return node


## A saint, or anything else with a look of its own. `packed` is explained in `unit.gdshader`.
static func unit(kind: int, count := 1) -> MultiMeshInstance3D:
	var material := UnitLook.material(kind)
	# There are no teams yet: everyone wears the red of the banners.
	material.set_shader_parameter("team_colors", PackedColorArray([RED, RED, RED]))
	var node := crowd(UnitLook.mesh(kind), material, count)
	for i in count:
		node.multimesh.set_instance_color(i, Color(15 << 5, 0, 0, 0))
		node.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	return node


static func crowd(mesh: Mesh, material: Material, count: int) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	return node
