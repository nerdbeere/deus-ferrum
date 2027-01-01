class_name SceneryView
extends Node3D
## Everything that does not move: the crust, the melt, slag glass, dead foundries and the main buildings.

const CHAR := Color(0.15, 0.13, 0.135)
const IRON := Color(0.235, 0.215, 0.225)
const RUST := Color(0.31, 0.215, 0.175)
const BRASS := Color(0.50, 0.35, 0.14)
const HOT := Color(1.0, 0.42, 0.10)

var land: Land

var _fogged: Array[ShaderMaterial] = []
var _ground: ShaderMaterial
var _melt := ShaderMaterial.new()
var _cores: Array[MultiMeshInstance3D] = []
var _sleeper: Node3D


func build(sim: GameSim, fog: Texture2D, fog_extent: Vector2) -> void:
	land = Land.new(sim)
	var size := sim.map_size()

	_ground = ShaderMaterial.new()
	_ground.shader = preload("res://game/shaders/terrain.gdshader")
	_ground.set_shader_parameter("plates", Land.plates())
	var terrain := ArrayMesh.new()
	terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sim.terrain_arrays())
	# Flat, so it only receives shadows.
	_add_mesh(terrain, _ground).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_melt.shader = preload("res://game/shaders/water.gdshader")
	var sea := PlaneMesh.new()
	sea.size = Vector2(1500, 1300)
	var node := _add_mesh(sea, _melt)
	# A little lower than where the ground shows it, which is all that anybody can reach.
	node.position = Vector3(size.x * 0.5, sim.water_level() - 0.05, size.y * 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var plants := ShaderMaterial.new()
	plants.shader = preload("res://game/shaders/scenery.gdshader")
	_add_scatter(sim.scenery(GameSim.PIPE), _pipe(), plants, true)
	_add_scatter(sim.scenery(GameSim.GIRDER), _girder(), plants, true)
	_add_scatter(sim.scenery(GameSim.CABLE), _cable(), plants, true)
	_add_scatter(sim.scenery(GameSim.CHIPS), _chips(), plants, true)
	_add_scatter(sim.scenery(GameSim.CRYSTAL), _crystal(), plants, true)
	var works: Array[ArrayMesh] = [_furnace(), _stacks(), _crane()]
	var ruins := sim.scenery(GameSim.WORKS)
	for kind in works.size():
		# One after the other, so that neighbors differ.
		var some := PackedFloat32Array()
		for i in range(kind * 16, ruins.size(), works.size() * 16):
			some.append_array(ruins.slice(i, i + 16))
		_add_scatter(some, works[kind], plants, true)

	var glass := ShaderMaterial.new()
	glass.shader = preload("res://game/shaders/glass.gdshader")
	_add_mesh(SlagGlass.build(land, _places(ruins)), glass)

	var relics := _always_lit()
	relics.set_shader_parameter("melt_share", 0.7)
	_add_mesh(Relics.build(land, sim.water_level()), relics).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_sparks(sim.water_level())

	for material: ShaderMaterial in [_ground, _melt]:
		material.set_shader_parameter("clouds", Land.clouds())
	for material: ShaderMaterial in [_ground, _melt, glass, plants]:
		land.share(material)
	_fogged = [_ground, plants, glass]
	for material: ShaderMaterial in _fogged:
		material.set_shader_parameter("fog", fog)
		material.set_shader_parameter("fog_extent", fog_extent)
	if sim.has_cores():
		for side in 2:
			_cores.append(_add_core(sim, side))
			_add_sanctuary(sim, side)
		_pave(sim)


static func _places(buffer: PackedFloat32Array) -> PackedVector2Array:
	var places := PackedVector2Array()
	for i in range(0, buffer.size(), 16):
		places.append(Vector2(buffer[i + 3], buffer[i + 11]))
	return places


## Over the pools and along the coast.
func _add_sparks(level: float) -> void:
	const COUNT := 420
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	var count := 0
	for attempt in COUNT * 40:
		var at := Vector2(random.randf_range(-20, land.size.x + 20), random.randf_range(-20, land.size.y + 20))
		var depth := land.melt(at)
		if depth < 0.3 or depth > 14.0:
			continue
		multimesh.set_instance_transform(count, Transform3D(Basis.IDENTITY, Vector3(at.x, level, at.y)))
		multimesh.set_instance_custom_data(count, Color(random.randf_range(0.10, 0.24), random.randf(), random.randf_range(-1.5, 3.0), random.randf_range(0.07, 0.17)))
		count += 1
		if count == COUNT:
			break
	multimesh.visible_instance_count = count
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/spark.gdshader")
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## For a picture of the whole map: a dark sea, and roads that one sees from far away. Buildings
## are larger than in the match, because they are only a few pixels wide at their real size.
func draw_as_relief(sim: GameSim) -> void:
	for material: ShaderMaterial in [_ground, _melt]:
		material.set_shader_parameter("melt_fade", 0.075)
	_ground.set_shader_parameter("road_light", 2.0)
	for core in _cores:
		core.scale = Vector3.ONE * 1.5
	land.lamps.update(sim)
	update_cores(sim)
	update_sleeper(sim)
	if _sleeper:
		_sleeper.scale = Vector3.ONE * 2.2
		# It has not come yet.
		_sleeper.position.y = sim.ground_height(Vector2(_sleeper.position.x, _sleeper.position.z))


## Whether the sun casts shadows at the moment. If not, the ground draws those of the rocks.
func use_shadows(on: bool) -> void:
	_ground.set_shader_parameter("draws_shadows", not on)


## For shaders that include `ground.gdshaderinc`.
static func set_heights(material: ShaderMaterial, heights: Texture2D, area: Vector4) -> void:
	material.set_shader_parameter("ground_heights", heights)
	material.set_shader_parameter("ground_area", area)


static func _height_texture(sim: GameSim) -> ImageTexture:
	var size := sim.height_size()
	return ImageTexture.create_from_image(
		Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF, sim.height_data())
	)


## Shares the height texture with the shaders of effects on the ground.
func share_heights(materials: Array[ShaderMaterial], sim: GameSim) -> void:
	var heights := _height_texture(sim)
	var margin := sim.margin()
	var size := sim.map_size()
	for material in materials:
		set_heights(material, heights, Vector4(-margin, -margin, size.x + 2.0 * margin, size.y + 2.0 * margin))


## Draws an arrow or a bar on the ground; a width of zero hides it.
func aim_line(from: Vector2, to: Vector2, width: float, is_bar := false) -> void:
	_ground.set_shader_parameter("aim_is_bar", is_bar)
	_ground.set_shader_parameter("aim_line", Vector4(from.x, from.y, to.x, to.y))
	_ground.set_shader_parameter("aim_width", width)


## Up to three circles: center, radius, and 1 for an outline or 2 for a filled one.
func aim_circles(circles: Array[Vector4], color: Color) -> void:
	while circles.size() < 3:
		circles.append(Vector4.ZERO)
	_ground.set_shader_parameter("aim_circles", circles)
	_ground.set_shader_parameter("aim_color", color)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	add_child(node)
	return node


func _add_scatter(buffer: PackedFloat32Array, mesh: Mesh, material: Material, shadows: bool) -> void:
	if buffer.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	@warning_ignore("integer_division")
	multimesh.instance_count = buffer.size() / 16
	multimesh.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A pipe that was torn out of a wall, bent, with flanges and an open end.
static func _pipe() -> ArrayMesh:
	var mesh := LowPoly.new()
	var foot := Vector3(0, -0.2, 0)
	var knee := Vector3(0.25, 2.3, 0.1)
	var tip := Vector3(1.35, 3.2, 0.35)
	mesh.color = IRON
	mesh.prism(LowPoly.at(foot, Vector3(3, 0, -6)), 6, 0.30, 0.28, 2.5)
	mesh.beam(knee, tip, Vector2(0.48, 0.48), Vector2.ONE)
	mesh.color = RUST
	mesh.prism(LowPoly.at(Vector3(0.07, 0.75, 0.03), Vector3(3, 0, -6)), 6, 0.42, 0.42, 0.16)
	mesh.prism(LowPoly.at(Vector3(0.23, 2.05, 0.09), Vector3(3, 0, -6)), 6, 0.42, 0.40, 0.42)
	mesh.beam(tip, tip.lerp(knee, -0.14), Vector2(0.68, 0.68))
	mesh.color = CHAR
	mesh.prism(LowPoly.at(Vector3(-0.55, -0.2, 0.4), Vector3(-9, 0, 12)), 6, 0.17, 0.16, 1.7)
	return mesh.commit()


## Twisted girders that still hold each other up.
static func _girder() -> ArrayMesh:
	var mesh := LowPoly.new()
	var a := Vector3(-0.8, -0.2, 0.2)
	var b := Vector3(0.75, 3.5, -0.1)
	var c := Vector3(0.9, -0.2, -0.5)
	var d := Vector3(-0.6, 2.7, 0.35)
	mesh.color = IRON
	mesh.beam(a, b, Vector2(0.34, 0.12))
	mesh.beam(a + Vector3(0, 0, 0.36), b + Vector3(0, 0, 0.36), Vector2(0.34, 0.12))
	mesh.color = CHAR
	for k in 5:
		# The lattice between its two sides.
		var from := a.lerp(b, k / 5.0) + Vector3(0, 0, 0.36 * (k % 2))
		mesh.beam(from, a.lerp(b, (k + 1) / 5.0) + Vector3(0, 0, 0.36 * ((k + 1) % 2)), Vector2(0.09, 0.09))
	mesh.color = RUST
	mesh.beam(c, d, Vector2(0.30, 0.30), Vector2(0.9, 0.9))
	mesh.beam(d, d + Vector3(-0.9, -0.5, 0.3), Vector2(0.26, 0.26), Vector2(0.4, 0.4))
	return mesh.commit()


## Coils of cable with loose ends.
static func _cable() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.color = CHAR
	mesh.hoop(LowPoly.at(Vector3(0, 0.18, 0), Vector3(8, 0, 5)), 0.62, Vector2(0.16, 0.16), 8)
	mesh.color = IRON
	mesh.hoop(LowPoly.at(Vector3(0.12, 0.36, 0.05), Vector3(-12, 40, 9)), 0.52, Vector2(0.14, 0.14), 8)
	mesh.color = RUST
	mesh.beam(Vector3(0.5, 0.3, 0), Vector3(0.95, 0.95, 0.35), Vector2(0.11, 0.11), Vector2(0.5, 0.5))
	mesh.beam(Vector3(-0.45, 0.3, 0.2), Vector3(-0.6, 0.8, 0.7), Vector2(0.10, 0.10), Vector2(0.5, 0.5))
	return mesh.commit()


## Flat chips of slag glass. They lie still and dark, so that they do not look like units.
static func _chips() -> ArrayMesh:
	var mesh := LowPoly.new()
	for chip: Array in [[Vector3(0, 0, 0), Vector3(7, 20, 4), 0.62, 0.42], [Vector3(0.95, 0, 0.35), Vector3(-14, 75, 9), 0.40, 0.30], [Vector3(-0.45, 0, 0.85), Vector3(9, 140, -16), 0.28, 0.22]]:
		mesh.color = Color(0.255, 0.238, 0.268)
		mesh.prism(LowPoly.at(chip[0], chip[1]) * Transform3D(Basis.from_scale(Vector3(1.35, 1, 0.8)), Vector3.ZERO), 5, chip[2], chip[2] * 0.72, chip[3])
	return mesh.commit()


## Embers that grew into the rock. They mark the chokes.
static func _crystal() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(0, 1)
	for shard: Array in [[Vector3.ZERO, Vector3(6, 0, 8), 0.34, 2.2], [Vector3(0.4, 0, 0.2), Vector3(-18, 30, -20), 0.22, 1.4], [Vector3(-0.35, 0, 0.25), Vector3(20, 70, 22), 0.2, 1.2]]:
		mesh.color = Color(0.80, 0.24, 0.05)
		var place := LowPoly.at(shard[0], shard[1])
		mesh.prism(place, 5, shard[2] * 0.8, shard[2], shard[3] * 0.7)
		mesh.color = Color(1.0, 0.52, 0.16)
		mesh.prism(place * Transform3D(Basis.IDENTITY, Vector3(0, shard[3] * 0.7, 0)), 5, shard[2], 0.0, shard[3] * 0.4)
	return mesh.commit()


## The rock below a foundry, so that it stands on something between the blades.
static func _add_mound(mesh: LowPoly) -> void:
	mesh.color = Color(0.185, 0.171, 0.193)
	mesh.prism(LowPoly.at(Vector3(0, -6.5, 0), Vector3(0, 15, 0)), 7, 3.3, 2.7, 5.9)


## A blast furnace that went cold, except for what still glows behind its tap hole.
static func _furnace() -> ArrayMesh:
	var mesh := LowPoly.new()
	_add_mound(mesh)
	mesh.color = CHAR
	mesh.prism(LowPoly.at(Vector3(0, -1.0, 0)), 8, 1.9, 1.75, 1.8)
	mesh.color = IRON
	mesh.prism(LowPoly.at(Vector3(0, 0.8, 0)), 8, 1.35, 1.65, 1.3)
	mesh.prism(LowPoly.at(Vector3(0, 2.1, 0)), 8, 1.65, 0.95, 3.1)
	mesh.color = RUST
	for band: Array in [[1.95, 1.74, 1.72], [3.2, 1.38, 1.33], [4.35, 1.14, 1.08]]:
		mesh.prism(LowPoly.at(Vector3(0, band[0], 0)), 8, band[1], band[2], 0.22)
	mesh.color = CHAR
	mesh.prism(LowPoly.at(Vector3(0, 5.2, 0)), 8, 1.2, 0.8, 0.7)
	# The pipe that fed it with air, and its stack.
	mesh.color = IRON
	mesh.prism(LowPoly.at(Vector3(-2.1, -1.0, -0.9)), 7, 0.62, 0.50, 7.6)
	mesh.color = RUST
	mesh.prism(LowPoly.at(Vector3(-2.1, 5.9, -0.9)), 7, 0.64, 0.64, 0.35)
	mesh.beam(Vector3(-2.1, 4.6, -0.9), Vector3(-0.4, 5.5, -0.1), Vector2(0.6, 0.6))
	mesh.color = BRASS
	mesh.hoop(LowPoly.at(Vector3(0, 1.15, 0)), 1.95, Vector2(0.24, 0.24), 8)
	# The tap hole, and the channel in front of it.
	mesh.color = CHAR
	mesh.box(LowPoly.at(Vector3(0, 0.55, 1.75), Vector3(12, 0, 0)), Vector3(1.0, 0.3, 1.9))
	mesh.uv = Vector2(0, 1)
	mesh.color = HOT
	mesh.box(LowPoly.at(Vector3(0, 1.15, 1.40)), Vector3(0.62, 0.62, 0.35))
	mesh.box(LowPoly.at(Vector3(0, 0.70, 1.80), Vector3(12, 0, 0)), Vector3(0.30, 0.10, 1.7))
	return mesh.commit()


## What is left of a row of smokestacks.
static func _stacks() -> ArrayMesh:
	var mesh := LowPoly.new()
	_add_mound(mesh)
	mesh.color = CHAR
	mesh.box(LowPoly.at(Vector3(0, 0.3, 0)), Vector3(4.6, 2.6, 2.0), Vector2(0.94, 0.85))
	for stack: Array in [[-1.5, 7.4, 0.0], [0.05, 5.0, 3.0], [1.55, 2.6, -5.0]]:
		var place := LowPoly.at(Vector3(stack[0], 1.3, 0), Vector3(0, 0, stack[2]))
		var height: float = stack[1]
		mesh.color = IRON
		mesh.prism(place, 8, 0.66, 0.50, height)
		mesh.color = RUST
		mesh.prism(place * LowPoly.at(Vector3(0, height * 0.45, 0)), 8, 0.66, 0.64, 0.24)
		mesh.prism(place * LowPoly.at(Vector3(0, height - 0.1, 0)), 8, 0.60, 0.66, 0.4)
		mesh.color = Color(0.05, 0.04, 0.045)
		mesh.prism(place * LowPoly.at(Vector3(0, height + 0.3, 0)), 8, 0.46, 0.46, 0.03)
	mesh.color = IRON
	mesh.beam(Vector3(-2.2, 1.1, 1.05), Vector3(2.3, 0.7, 1.15), Vector2(0.42, 0.42))
	mesh.uv = Vector2(0, 1)
	mesh.color = HOT
	mesh.box(LowPoly.at(Vector3(-0.75, 0.75, 0.94)), Vector3(0.75, 0.42, 0.16))
	return mesh.commit()


## A crane that still holds its ladle.
static func _crane() -> ArrayMesh:
	var mesh := LowPoly.new()
	_add_mound(mesh)
	mesh.color = CHAR
	mesh.box(LowPoly.at(Vector3(-1.2, 0.0, 0)), Vector3(2.0, 2.2, 2.0), Vector2(0.85, 0.85))
	mesh.color = IRON
	var top := Vector3(-1.2, 6.4, 0)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			mesh.beam(Vector3(-1.2 + x, 1.0, z), top + Vector3(x, 0, z) * 0.6, Vector2(0.17, 0.17))
	for k in 5:
		var y := 1.3 + k * 1.0
		var side := 1.0 if k % 2 == 0 else -1.0
		mesh.beam(Vector3(-1.2 - 0.45 * side, y, 0.48), Vector3(-1.2 + 0.42 * side, y + 1.0, 0.44), Vector2(0.10, 0.10))
	mesh.color = RUST
	mesh.beam(top + Vector3(-1.7, -0.1, 0), top + Vector3(3.6, 0.35, 0), Vector2(0.42, 0.42), Vector2(0.7, 0.7))
	mesh.box(LowPoly.at(top + Vector3(-1.7, -0.2, 0)), Vector3(0.9, 0.9, 1.0))
	mesh.color = CHAR
	mesh.beam(top + Vector3(3.2, 0.2, 0), top + Vector3(3.2, -2.5, 0), Vector2(0.10, 0.10))
	mesh.color = IRON
	mesh.prism(LowPoly.at(top + Vector3(3.2, -4.0, 0), Vector3(6, 0, 9)), 8, 0.62, 0.90, 1.4)
	mesh.color = BRASS
	mesh.prism(LowPoly.at(top + Vector3(3.05, -2.85, 0.05), Vector3(6, 0, 9)), 8, 0.96, 0.98, 0.2)
	mesh.uv = Vector2(0, 0.8)
	mesh.color = HOT
	mesh.prism(LowPoly.at(top + Vector3(3.02, -2.68, 0.06), Vector3(6, 0, 9)), 8, 0.72, 0.72, 0.05)
	return mesh.commit()


## A team's main building, with the light of the ember in its claws.
func _add_core(sim: GameSim, side: int) -> MultiMeshInstance3D:
	var at := sim.core(side)
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = true
	one.use_custom_data = true
	one.mesh = UnitLook.mesh(GameSim.CORE)
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	one.set_instance_custom_data(0, Color(0, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = one
	var material := UnitLook.material(GameSim.CORE)
	land.share(material)
	node.material_override = material
	add_child(node)
	node.position = Vector3(at.x, sim.ground_height(at), at.y)
	var ember := OmniLight3D.new()
	ember.position = CoreMesh.EMBER
	ember.light_color = Color(1.0, 0.62, 0.28)
	ember.light_energy = 3.0
	ember.omni_range = 15.0
	node.add_child(ember)
	return node


## The ground shader draws the pavement, so that fog and aiming aids lie on top of it.
func _pave(sim: GameSim) -> void:
	var places: Array[Vector4] = []
	for side in 2:
		var at := sim.fountain(side)
		places.append(Vector4(at.x, at.y, signf(sim.core(side).x - at.x), side))
	_ground.set_shader_parameter("sanctuaries", places)
	_ground.set_shader_parameter("core_places", PackedVector2Array([sim.core(0), sim.core(1)]))
	_ground.set_shader_parameter("core_radius", 14.5)
	_ground.set_shader_parameter("sanctuary_size", Vector2(sim.sanctuary_size().x, sim.fountain_radius()))
	_ground.set_shader_parameter("sanctuary_colors", [WorldView.TEAM_COLORS[0], WorldView.TEAM_COLORS[1]])


## The stacks around a hearth, with pipes between them and a broken halo at the far end. The
## camera looks north: stacks are tall there, and stumps in the south, where they would hide
## commanders.
func _add_sanctuary(sim: GameSim, side: int) -> void:
	var at := sim.fountain(side)
	var ahead := signf(sim.core(side).x - at.x)
	var team: Color = WorldView.TEAM_COLORS[side]
	var stone := Color(0.265, 0.245, 0.262)
	var dark := Color(0.145, 0.133, 0.147)
	var brass := Color(0.50, 0.35, 0.14)
	var ring: float = sim.sanctuary_size().x + 1.7
	var mesh := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var joints: Array[Vector3] = []
	const STACKS := 15
	const OPEN := deg_to_rad(64.0)
	for i in STACKS:
		var angle := lerpf(OPEN, TAU - OPEN, i / (STACKS - 1.0))
		var place := Vector3(cos(angle) * ahead, 0, sin(angle)) * ring
		var north := smoothstep(-0.35, 0.75, -sin(angle))
		var turn := Transform3D(Basis(Vector3.UP, -atan2(place.z, place.x)), place)
		var is_broken := i == 9
		var height := lerpf(0.9, 6.6, north) * (0.5 if is_broken else random.randf_range(0.86, 1.12))
		joints.append(Vector3.INF)
		mesh.uv = Vector2.ZERO
		mesh.color = dark
		mesh.prism(turn * LowPoly.at(Vector3(0, -0.4, 0)), 8, 1.55, 1.3, 1.15)
		if i == 0 or i == STACKS - 1:
			# Bowls of the team's fire at the entrance.
			mesh.color = stone
			mesh.prism(turn * LowPoly.at(Vector3(0, 0.6, 0)), 8, 0.6, 0.46, 1.2)
			mesh.color = brass
			mesh.prism(turn * LowPoly.at(Vector3(0, 1.75, 0)), 8, 0.55, 1.3, 0.8)
			mesh.uv = Vector2(0, 1)
			mesh.color = team.darkened(0.15)
			mesh.prism(turn * LowPoly.at(Vector3(0, 2.45, 0)), 8, 1.05, 0.95, 0.14)
			mesh.prism(turn * LowPoly.at(Vector3(0.1, 2.5, 0), Vector3(6, 0, -5)), 5, 0.55, 0.0, 1.5)
			continue
		mesh.color = stone.lerp(Color(0.31, 0.215, 0.175), random.randf() * 0.3)
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.7, 0)), 8, 0.92, 0.70, height)
		mesh.color = brass
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.95, 0)), 8, 1.0, 0.98, 0.26)
		# The mouth: a dark hole, in which the team's fire still burns.
		var top := turn * LowPoly.at(Vector3(0, 0.7 + height, 0), Vector3(9, 0, -7) if is_broken else Vector3.ZERO)
		mesh.color = dark
		mesh.prism(top, 8, 0.78, 0.98, 0.55)
		mesh.color = Color(0.035, 0.03, 0.035)
		mesh.prism(top * LowPoly.at(Vector3(0, 0.55, 0)), 8, 0.74, 0.74, 0.03)
		mesh.uv = Vector2(0, 0.9)
		mesh.color = team.darkened(0.1)
		mesh.prism(top * LowPoly.at(Vector3(0, 0.58, 0)), 8, 0.50, 0.40, 0.05)
		if north > 0.5 and not is_broken:
			joints[i] = place + Vector3(0, 0.7 + height * 0.72, 0)
	# Pipes between those that still stand next to each other.
	mesh.uv = Vector2.ZERO
	for i in STACKS - 1:
		if joints[i].is_finite() and joints[i + 1].is_finite():
			mesh.color = stone.lerp(dark, 0.4)
			mesh.beam(joints[i], joints[i + 1], Vector2(0.62, 0.62), Vector2.ONE, 45.0)
			mesh.color = brass
			for share: float in [0.24, 0.76]:
				var middle := joints[i].lerp(joints[i + 1], share)
				var along := (joints[i + 1] - joints[i]).normalized() * 0.16
				mesh.beam(middle - along, middle + along, Vector2(0.86, 0.86), Vector2.ONE, 45.0)

	# The halo of the god, broken, on an altar. Turned a little towards the camera.
	var altar := Transform3D(Basis(Vector3.UP, 0.0), Vector3(-ahead * (ring + 0.6), 0, 0))
	mesh.color = dark
	mesh.prism(altar * LowPoly.at(Vector3(0, -0.4, 0)), 8, 4.0, 3.6, 1.2)
	mesh.color = stone
	mesh.prism(altar * LowPoly.at(Vector3(0, 0.8, 0)), 8, 3.0, 2.7, 0.7)
	mesh.prism(altar * LowPoly.at(Vector3(0, 1.5, 0)), 6, 1.5, 1.0, 1.6)
	var halo := altar * Transform3D(Basis(Vector3.UP, ahead * deg_to_rad(38.0)), Vector3(0, 6.6, 0))
	mesh.color = brass
	for i in 14:
		if i in [2, 3]:
			continue
		var angle := TAU * i / 14.0
		var from := Vector3(sin(angle), cos(angle), 0) * 3.3
		var to := Vector3(sin(angle + TAU / 14.0), cos(angle + TAU / 14.0), 0) * 3.3
		mesh.beam(halo * from, halo * to, Vector2(0.5, 0.5))
		mesh.beam(halo * (from * 1.05), halo * (from * (1.5 if i % 2 == 0 else 1.28)), Vector2(0.34, 0.34), Vector2.ZERO)
	mesh.uv = Vector2(0, 1)
	mesh.color = team.lightened(0.3)
	mesh.prism(halo * LowPoly.at(Vector3(0, -2.1, 0)), 6, 0.0, 1.15, 1.7)
	mesh.prism(halo * LowPoly.at(Vector3(0, -0.4, 0)), 6, 1.15, 0.0, 2.6)

	var node := _add_mesh(mesh.commit(), _always_lit())
	node.position = Vector3(at.x, sim.ground_height(at), at.y)

	# The pool lights up whoever stands around it.
	var light := OmniLight3D.new()
	light.light_color = team.lightened(0.2)
	light.light_energy = 3.0
	light.omni_range = 22.0
	light.position = Vector3(0, 4.0, 0)
	node.add_child(light)


func _always_lit() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/scenery.gdshader")
	# Everybody knows where the bases are.
	var white := Image.create_empty(1, 1, false, Image.FORMAT_R8)
	white.fill(Color.WHITE)
	material.set_shader_parameter("fog", ImageTexture.create_from_image(white))
	land.share(material)
	return material


## A giant that kneels half in the ground: a domed back with cooling fins, a horned skull
## bowed forward, and both arms propped on the ground. It is mostly seen from above.
static func _sleeping_giant() -> ArrayMesh:
	var stone := Color(0.30, 0.275, 0.28)
	var dark := Color(0.14, 0.13, 0.145)
	var brass := Color(0.50, 0.35, 0.14)
	var bone := Color(0.62, 0.57, 0.48)
	var mesh := LowPoly.new()
	mesh.color = dark
	mesh.prism(LowPoly.at(Vector3(-0.6, -0.6, 0)), 8, 3.0, 2.6, 2.6)
	# The back, in three steps.
	mesh.color = stone
	mesh.prism(LowPoly.at(Vector3(-0.6, 1.9, 0), Vector3(0, 0, -12)), 8, 2.5, 2.7, 1.1)
	mesh.color = brass
	mesh.prism(LowPoly.at(Vector3(-0.4, 3.0, 0), Vector3(0, 0, -12)), 8, 2.8, 2.7, 0.22)
	mesh.color = stone
	mesh.prism(LowPoly.at(Vector3(-0.35, 3.2, 0), Vector3(0, 0, -12)), 8, 2.5, 1.5, 1.2)
	mesh.color = dark
	for k in 4:
		# Fins along the spine, with a dying glow in between.
		var x := -2.0 + k * 0.85
		mesh.box(LowPoly.at(Vector3(x, 3.7 + 0.32 * sin(k * 1.0), 0), Vector3(0, 0, -20)), Vector3(0.26, 1.3, 2.3 - absf(k - 1.5) * 0.5), Vector2(0.8, 0.45))
	for side: float in [-1.0, 1.0]:
		# Shoulders, upper arms, forearms and fists.
		mesh.color = stone
		mesh.box(LowPoly.at(Vector3(0.5, 2.7, side * 3.2), Vector3(side * 16, 0, -12)), Vector3(2.5, 1.9, 1.9), Vector2(0.7, 0.65))
		mesh.color = brass
		mesh.beam(Vector3(0.3, 4.2, side * 3.3), Vector3(-0.4, 6.0, side * 4.2), Vector2(0.5, 0.5), Vector2.ZERO)
		mesh.color = dark
		mesh.beam(Vector3(1.2, 2.9, side * 3.5), Vector3(3.6, 1.5, side * 3.9), Vector2(1.0, 1.0), Vector2(0.9, 0.9))
		mesh.color = stone
		mesh.beam(Vector3(3.2, 1.7, side * 3.9), Vector3(5.2, 0.5, side * 2.5), Vector2(1.25, 1.25), Vector2(1.05, 1.05))
		mesh.color = brass
		mesh.beam(Vector3(4.2, 1.1, side * 3.2), Vector3(4.6, 0.86, side * 2.92), Vector2(1.4, 1.4), Vector2(1.4, 1.4))
		mesh.color = dark
		mesh.box(LowPoly.at(Vector3(5.5, -0.1, side * 2.2), Vector3(0, side * 30, 0)), Vector3(1.5, 1.1, 1.3), Vector2(0.8, 0.8))
		# Horns that sweep out and back.
		mesh.color = bone
		mesh.beam(Vector3(2.7, 3.7, side * 0.9), Vector3(2.4, 4.5, side * 2.0), Vector2(0.6, 0.6), Vector2(0.45, 0.45))
		mesh.beam(Vector3(2.4, 4.45, side * 1.95), Vector3(3.6, 5.4, side * 2.5), Vector2(0.45, 0.45), Vector2.ZERO)
	# The neck and the skull.
	mesh.color = dark
	mesh.beam(Vector3(1.2, 3.2, 0), Vector3(2.4, 2.9, 0), Vector2(1.4, 1.5), Vector2(1.2, 1.3))
	mesh.color = bone
	mesh.box(LowPoly.at(Vector3(2.9, 2.3, 0), Vector3(0, 0, -38)), Vector3(1.9, 1.7, 2.0), Vector2(0.75, 0.8))
	mesh.beam(Vector3(3.6, 2.9, 0), Vector3(4.7, 1.7, 0), Vector2(1.0, 1.2), Vector2(0.55, 0.8))
	mesh.color = dark
	mesh.beam(Vector3(3.2, 2.3, 0), Vector3(4.3, 1.2, 0), Vector2(0.8, 1.0), Vector2(0.5, 0.7))
	mesh.uv = Vector2(0, 1)
	mesh.color = Color(1.0, 0.42, 0.10)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(3.72, 2.95, side * 0.62), Vector3(0, side * -12, -42)), Vector3(0.5, 0.2, 0.34))
	for k in 3:
		mesh.box(LowPoly.at(Vector3(-1.58 + k * 0.85, 3.75 + 0.2 * sin(k * 1.0), 0), Vector3(0, 0, -20)), Vector3(0.28, 0.5, 0.7))
	return mesh.commit()


## It lies somewhere else after each time, and is gone while the next one is far off.
func update_sleeper(sim: GameSim) -> void:
	var sleeper := sim.sleeper()
	if sleeper.is_empty():
		return
	if not _sleeper:
		_sleeper = _add_mesh(_sleeping_giant(), _fogged[1])
	var at: Vector2 = sleeper.place
	_sleeper.position = Vector3(at.x, sim.ground_height(at), at.y)
	# It looks south, where the camera is.
	_sleeper.rotation.y = -PI * 0.5
	_sleeper.position.y -= clampf(sleeper.wait - 15.0, 0.0, 10.0) * 0.55


## Its claws break off as it takes damage, and once destroyed it is gone.
func update_cores(sim: GameSim) -> void:
	for side in _cores.size():
		var health := sim.core_health(side)
		_cores[side].visible = health > 0.0
		# See `unit.gdshader` for the packing: team, full size, health in place of the heat.
		_cores[side].multimesh.set_instance_color(0, Color(side | 15 << 5 | ceili(health * 31.0) << 14, 0, 0, 0))
