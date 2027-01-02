class_name SceneryView
extends Node3D
## Everything that does not move: the crust, the melt, slag glass, dead foundries and the main buildings.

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
	for material: ShaderMaterial in [glass, plants]:
		material.set_shader_parameter("noise_map", preload("res://game/shaders/noise.res"))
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


## A pipe that was torn out of a wall, bent, with flanges and a torn end.
static func _pipe() -> ArrayMesh:
	var mesh := Salvage.new()
	var stand := LowPoly.at(Vector3(0, -0.2, 0), Vector3(3, 0, -6))
	var knee := Vector3(0.25, 2.3, 0.1)
	var tip := Vector3(1.25, 3.0, 0.32)
	mesh.metal(Salvage.COPPER)
	mesh.prism(stand, 7, 0.31, 0.29, 2.5)
	mesh.enamel(Salvage.PATINA)
	mesh.prism(stand * LowPoly.at(Vector3(0, 0.3, 0)), 7, 0.34, 0.33, 0.7)
	mesh.tube(knee, tip, 0.27, -1.0, 7)
	mesh.metal(Salvage.CHAR)
	for height: float in [0.98, 1.95]:
		mesh.prism(stand * LowPoly.at(Vector3(0, height, 0)), 7, 0.44, 0.44, 0.15)
	mesh.joint(knee, 0.38, 0.5)
	var along := (tip - knee).normalized()
	mesh.metal(Salvage.COPPER)
	mesh.torn(Transform3D(Basis(Quaternion(Vector3.UP, along)), tip), 0.28, 0.45, 7, 3)
	# A thin one beside it, held by a clamp.
	mesh.metal(Salvage.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.48, -0.2, 0.3), Vector3(-5, 0, 6)), 6, 0.15, 0.14, 1.9)
	mesh.torn(LowPoly.at(Vector3(-0.67, 1.68, 0.14), Vector3(-5, 0, 6)), 0.14, 0.3, 6, 2)
	mesh.metal(Salvage.CHAR)
	mesh.beam(Vector3(-0.7, 0.95, 0.24), Vector3(0.35, 1.05, 0.10), Vector2(0.13, 0.20))
	return mesh.commit()


## Twisted girders that still hold each other up.
static func _girder() -> ArrayMesh:
	var mesh := Salvage.new()
	var a := Vector3(-0.8, -0.2, 0.2)
	var b := Vector3(0.75, 3.5, -0.1)
	var c := Vector3(0.9, -0.2, -0.5)
	var d := Vector3(-0.6, 2.7, 0.35)
	mesh.enamel(Salvage.CLAY)
	mesh.beam(a, b, Vector2(0.34, 0.12))
	mesh.beam(a + Vector3(0, 0, 0.36), b.lerp(a, 0.18) + Vector3(0, 0, 0.36), Vector2(0.34, 0.12))
	mesh.metal(Salvage.CHAR)
	for k in 5:
		# The lattice between its two sides.
		var from := a.lerp(b, k / 5.0) + Vector3(0, 0, 0.36 * (k % 2))
		mesh.beam(from, a.lerp(b, (k + 1) / 5.0) + Vector3(0, 0, 0.36 * ((k + 1) % 2)), Vector2(0.09, 0.09))
	# One side is torn, and its end bent down.
	mesh.beam(b, b + Vector3(0.45, 0.10, 0.1), Vector2(0.30, 0.10), Vector2(0.7, 1))
	mesh.beam(b + Vector3(0.42, 0.12, 0.1), b + Vector3(0.72, -0.55, 0.2), Vector2(0.20, 0.10), Vector2(0.2, 1))
	mesh.metal(Salvage.IRON)
	mesh.beam(c, d, Vector2(0.30, 0.30), Vector2(0.9, 0.9))
	mesh.beam(d, d + Vector3(-0.9, -0.5, 0.3), Vector2(0.26, 0.26), Vector2(0.4, 0.4))
	# Where they cross, somebody bound them.
	mesh.metal(Salvage.COPPER)
	var cross := c.lerp(d, 0.52)
	for turn: float in [-20.0, 25.0]:
		mesh.hoop(LowPoly.at(cross, Vector3(turn, 30, 70)), 0.30, Vector2(0.10, 0.10), 6)
	return mesh.commit()


## Coils of cable with frayed ends.
static func _cable() -> ArrayMesh:
	var mesh := Salvage.new()
	mesh.metal(Salvage.CHAR)
	mesh.hoop(LowPoly.at(Vector3(0, 0.18, 0), Vector3(8, 0, 5)), 0.62, Vector2(0.17, 0.17), 9)
	mesh.hoop(LowPoly.at(Vector3(0.12, 0.36, 0.05), Vector3(-12, 40, 9)), 0.52, Vector2(0.15, 0.15), 9)
	mesh.beam(Vector3(0.5, 0.3, 0), Vector3(0.85, 0.80, 0.30), Vector2(0.14, 0.14))
	mesh.metal(Salvage.COPPER)
	for to: Vector3 in [Vector3(1.10, 1.12, 0.30), Vector3(1.02, 1.02, 0.60), Vector3(0.88, 1.20, 0.42)]:
		mesh.beam(Vector3(0.84, 0.78, 0.30), to, Vector2(0.05, 0.05), Vector2(0.4, 0.4))
	return mesh.commit()


## Flat chips of slag glass. They lie still and dark, so that they do not look like units.
static func _chips() -> ArrayMesh:
	var mesh := Salvage.new()
	mesh.metal(Color(0.225, 0.200, 0.192))
	for chip: Array in [[Vector3(0, 0, 0), Vector3(7, 20, 4), 0.62, 0.42], [Vector3(0.95, 0, 0.35), Vector3(-14, 75, 9), 0.40, 0.30], [Vector3(-0.45, 0, 0.85), Vector3(9, 140, -16), 0.28, 0.22]]:
		mesh.prism(LowPoly.at(chip[0], chip[1]) * Transform3D(Basis.from_scale(Vector3(1.35, 1, 0.8)), Vector3.ZERO), 5, chip[2], chip[2] * 0.72, chip[3])
	return mesh.commit()


## Embers that grew into the rock, between claws of black slag that close around them. They mark the
## chokes.
static func _crystal() -> ArrayMesh:
	var mesh := Salvage.new()
	for shard: Array in [[Vector3.ZERO, Vector3(6, 0, 8), 0.34, 2.2], [Vector3(0.4, 0, 0.2), Vector3(-18, 30, -20), 0.22, 1.4], [Vector3(-0.35, 0, 0.25), Vector3(20, 70, 22), 0.2, 1.2]]:
		mesh.fire(1.0, Color(0.80, 0.24, 0.05))
		var place := LowPoly.at(shard[0], shard[1])
		mesh.prism(place, 5, shard[2] * 0.8, shard[2], shard[3] * 0.7)
		mesh.fire(1.0, Color(1.0, 0.52, 0.16))
		mesh.prism(place * Transform3D(Basis.IDENTITY, Vector3(0, shard[3] * 0.7, 0)), 5, shard[2], 0.0, shard[3] * 0.4)
	mesh.metal(Salvage.CHAR)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0 + 0.4)
		var tall := 1.05 + 0.45 * sin(i * 2.6)
		mesh.horn(out * 0.72 - Vector3(0, 0.2, 0), out * 0.80 + Vector3(0, tall * 0.55, 0), out * 0.42 + Vector3(0, tall, 0), 0.26)
	return mesh.commit()


## The rock below a foundry, so that it stands on something between the blades.
static func _add_mound(mesh: Salvage) -> void:
	mesh.metal(Color(0.175, 0.155, 0.150))
	mesh.prism(LowPoly.at(Vector3(0, -6.5, 0), Vector3(0, 15, 0)), 7, 3.3, 2.7, 5.9)


## A blast furnace that burst when the god died. Its clay shell has come off in plates, and clamps
## hold what is left. Something still glows behind the crack.
static func _furnace() -> ArrayMesh:
	var mesh := Salvage.new()
	_add_mound(mesh)
	mesh.metal(Salvage.CHAR)
	mesh.prism(LowPoly.at(Vector3(0, -1.0, 0)), 8, 1.9, 1.75, 1.8)
	mesh.prism(LowPoly.at(Vector3(0, 0.8, 0)), 8, 1.25, 1.55, 1.3)
	mesh.prism(LowPoly.at(Vector3(0, 2.1, 0)), 8, 1.55, 0.90, 3.0)
	mesh.enamel(Salvage.CLAY)
	mesh.plates(LowPoly.at(Vector3(0, 0.75, 0)), 9, 1.28, 1.58, 1.3, 4, 0.12)
	mesh.plates(LowPoly.at(Vector3(0, 2.15, 0)), 9, 1.58, 1.26, 1.35, 12, 0.18)
	mesh.plates(LowPoly.at(Vector3(0, 3.55, 0), Vector3(0, 20, 0)), 8, 1.22, 0.96, 1.25, 7, 0.34)
	mesh.metal(Salvage.COPPER)
	for band: Array in [[2.0, 1.72, 1.70], [3.42, 1.38, 1.34]]:
		mesh.prism(LowPoly.at(Vector3(0, band[0], 0)), 9, band[1], band[2], 0.20)
	mesh.metal(Salvage.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 4.95, 0), Vector3(2, 0, -3)), 8, 1.10, 0.92, 0.35)
	mesh.torn(LowPoly.at(Vector3(0, 5.28, 0), Vector3(2, 0, -3)), 0.90, 1.05, 8, 5, true)
	# The pipe that fed it with air, and its broken stack.
	mesh.metal(Salvage.IRON)
	mesh.prism(LowPoly.at(Vector3(-2.1, -1.0, -0.9)), 7, 0.62, 0.50, 7.0)
	mesh.enamel(Salvage.CLAY)
	mesh.prism(LowPoly.at(Vector3(-2.1, 2.2, -0.9)), 7, 0.60, 0.57, 1.6)
	mesh.metal(Salvage.IRON)
	mesh.torn(LowPoly.at(Vector3(-2.1, 6.0, -0.9)), 0.50, 1.3, 7, 9)
	mesh.metal(Salvage.COPPER)
	mesh.tube(Vector3(-2.1, 4.4, -0.9), Vector3(-0.5, 4.9, -0.2), 0.30, -1.0, 7)
	# The crack in front, with the fire behind it, and two clamps across.
	mesh.wound(LowPoly.at(Vector3(0.28, 2.85, 1.48), Vector3(78, 0, 72)), 2.1, 0.46)
	mesh.clamp_at(LowPoly.at(Vector3(0.24, 2.45, 1.62), Vector3(82, 0, 8)), 1.25, 0.20)
	mesh.clamp_at(LowPoly.at(Vector3(0.34, 3.30, 1.44), Vector3(76, 0, -12)), 1.05, 0.18)
	# The tap hole, and the channel in front of it.
	mesh.metal(Salvage.CHAR)
	mesh.box(LowPoly.at(Vector3(0, 0.55, 1.75), Vector3(12, 0, 0)), Vector3(1.0, 0.3, 1.9))
	for side: float in [-1.0, 1.0]:
		mesh.horn(Vector3(side * 0.42, 0.9, 1.45), Vector3(side * 0.72, 1.5, 1.85), Vector3(side * 0.20, 1.95, 1.95), 0.22)
	mesh.fire()
	mesh.box(LowPoly.at(Vector3(0, 1.15, 1.40)), Vector3(0.55, 0.55, 0.35))
	mesh.box(LowPoly.at(Vector3(0, 0.70, 1.80), Vector3(12, 0, 0)), Vector3(0.28, 0.10, 1.7))
	return mesh.commit()


## What is left of a row of smokestacks. One of them snapped, and its top hangs from a chain.
static func _stacks() -> ArrayMesh:
	var mesh := Salvage.new()
	_add_mound(mesh)
	mesh.metal(Salvage.CHAR)
	mesh.box(LowPoly.at(Vector3(0, 0.3, 0)), Vector3(4.6, 2.6, 2.0), Vector2(0.94, 0.85))
	mesh.enamel(Salvage.IVORY)
	for x: float in [-1.7, -0.1, 1.5]:
		mesh.box(LowPoly.at(Vector3(x, 0.45, 0.98), Vector3(8, 0, x * 2.0)), Vector3(1.35, 1.7, 0.12), Vector2(0.95, 1))
	for stack: Array in [[-1.5, 7.2, 0.0, 3], [0.05, 4.6, 3.0, 6], [1.55, 2.3, -5.0, 10]]:
		var place := LowPoly.at(Vector3(stack[0], 1.3, 0), Vector3(0, 0, stack[2]))
		var height: float = stack[1]
		mesh.metal(Salvage.IRON)
		mesh.prism(place, 8, 0.64, 0.50, height)
		mesh.enamel(Salvage.IVORY)
		mesh.plates(place * LowPoly.at(Vector3(0, 0.25, 0)), 8, 0.64, 0.60, height * 0.34, stack[3], 0.2)
		mesh.plates(place * LowPoly.at(Vector3(0, height * 0.50, 0)), 8, 0.57, 0.52, height * 0.30, stack[3] + 1, 0.45)
		mesh.metal(Salvage.COPPER)
		mesh.prism(place * LowPoly.at(Vector3(0, height * 0.43, 0)), 8, 0.70, 0.68, 0.22)
		mesh.metal(Salvage.CHAR)
		mesh.torn(place * LowPoly.at(Vector3(0, height, 0)), 0.50, 0.85, 8, stack[3], stack[3] == 3)
	# The piece that broke off.
	mesh.metal(Salvage.IRON)
	var fallen := LowPoly.at(Vector3(1.35, 3.55, 0.95), Vector3(28, 0, -66))
	mesh.prism(fallen, 8, 0.50, 0.46, 1.9)
	mesh.torn(fallen * LowPoly.at(Vector3(0, 1.9, 0)), 0.46, 0.5, 8, 4)
	mesh.chain(Vector3(0.15, 5.4, 0.35), Vector3(1.9, 4.0, 1.25), 0.36, 0.25)
	mesh.enamel(Salvage.CLAY)
	mesh.tube(Vector3(-2.2, 1.1, 1.10), Vector3(2.3, 0.7, 1.20), 0.20, -1.0, 7)
	mesh.wound(LowPoly.at(Vector3(-0.75, 0.55, 1.10), Vector3(86, 0, 4)), 1.1, 0.42)
	mesh.clamp_at(LowPoly.at(Vector3(-0.95, 0.55, 1.14), Vector3(86, 0, 80)), 0.95, 0.16)
	return mesh.commit()


## A crane that still holds its ladle. What was in it froze while it ran out.
static func _crane() -> ArrayMesh:
	var mesh := Salvage.new()
	_add_mound(mesh)
	mesh.metal(Salvage.CHAR)
	mesh.box(LowPoly.at(Vector3(-1.2, 0.0, 0)), Vector3(2.0, 2.2, 2.0), Vector2(0.85, 0.85))
	mesh.enamel(Salvage.PATINA)
	mesh.box(LowPoly.at(Vector3(-1.2, 0.15, 0.98), Vector3(7, 0, 3)), Vector3(1.5, 1.5, 0.12), Vector2(0.85, 1))
	mesh.metal(Salvage.IRON)
	var top := Vector3(-1.2, 6.4, 0)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			mesh.beam(Vector3(-1.2 + x, 1.0, z), top + Vector3(x, 0, z) * 0.6, Vector2(0.17, 0.17))
	mesh.metal(Salvage.CHAR)
	for k in 5:
		var y := 1.3 + k * 1.0
		var side := 1.0 if k % 2 == 0 else -1.0
		mesh.beam(Vector3(-1.2 - 0.45 * side, y, 0.48), Vector3(-1.2 + 0.42 * side, y + 1.0, 0.44), Vector2(0.10, 0.10))
	mesh.enamel(Salvage.PATINA)
	mesh.beam(top + Vector3(-1.7, -0.1, 0), top + Vector3(3.6, 0.35, 0), Vector2(0.44, 0.40), Vector2(0.7, 0.7))
	mesh.metal(Salvage.CHAR)
	mesh.box(LowPoly.at(top + Vector3(-1.7, -0.3, 0), Vector3(0, 0, 6)), Vector3(1.0, 1.1, 1.1), Vector2(0.8, 0.9))
	# The spike on its head, and the rope that still holds the arm.
	mesh.metal(Salvage.COPPER)
	mesh.beam(top + Vector3(0, 0.1, 0), top + Vector3(0.1, 1.7, 0), Vector2(0.36, 0.36), Vector2(0.1, 0.1))
	mesh.metal(Salvage.CHAR)
	mesh.beam(top + Vector3(0.1, 1.5, 0), top + Vector3(3.1, 0.5, 0), Vector2(0.07, 0.07))
	mesh.beam(top + Vector3(0.1, 1.5, 0), top + Vector3(-1.6, 0.2, 0), Vector2(0.07, 0.07))
	mesh.clamp_at(LowPoly.at(top + Vector3(1.35, 0.36, 0.0), Vector3(0, 0, 5)), 1.1, 0.22)
	mesh.metal(Salvage.IRON)
	mesh.chain(top + Vector3(3.2, 0.2, 0), top + Vector3(3.2, -2.4, 0), 0.42)
	var ladle := LowPoly.at(top + Vector3(3.2, -4.0, 0), Vector3(6, 0, 16))
	mesh.metal(Salvage.COPPER)
	mesh.prism(ladle, 9, 0.60, 0.92, 1.4)
	mesh.metal(Salvage.CHAR)
	mesh.prism(ladle * LowPoly.at(Vector3(0, 0.45, 0)), 9, 0.80, 0.84, 0.16)
	mesh.torn(ladle * LowPoly.at(Vector3(0, 1.38, 0)), 0.92, 0.34, 9, 2)
	mesh.fire(0.8)
	mesh.prism(ladle * LowPoly.at(Vector3(0, 1.30, 0)), 9, 0.70, 0.70, 0.12)
	# The last pour.
	mesh.metal(Color(0.205, 0.180, 0.172))
	mesh.horn(top + Vector3(2.45, -2.75, 0.1), top + Vector3(2.0, -3.1, 0.15), top + Vector3(1.9, -5.3, 0.1), 0.42)
	mesh.fire(0.7)
	mesh.beam(top + Vector3(2.02, -3.0, 0.36), top + Vector3(1.92, -4.4, 0.24), Vector2(0.10, 0.12), Vector2(0.4, 0.4))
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
	var ring: float = sim.sanctuary_size().x + 1.7
	var mesh := Salvage.new()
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
		var is_broken := i in [4, 9]
		var height := lerpf(0.9, 6.6, north) * (0.5 if is_broken else random.randf_range(0.86, 1.12))
		joints.append(Vector3.INF)
		mesh.metal(Salvage.CHAR)
		mesh.prism(turn * LowPoly.at(Vector3(0, -0.4, 0)), 8, 1.55, 1.3, 1.15)
		if i == 0 or i == STACKS - 1:
			# Bowls of the team's fire at the entrance, held by claws.
			mesh.metal(Salvage.IRON)
			mesh.prism(turn * LowPoly.at(Vector3(0, 0.6, 0)), 8, 0.6, 0.46, 1.2)
			mesh.metal(Salvage.COPPER)
			mesh.prism(turn * LowPoly.at(Vector3(0, 1.75, 0)), 8, 0.55, 1.3, 0.8)
			mesh.metal(Salvage.CHAR)
			for k in 5:
				var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 5.0)
				mesh.horn(turn * (out * 1.05 + Vector3(0, 2.1, 0)), turn * (out * 1.5 + Vector3(0, 2.9, 0)), turn * (out * 1.05 + Vector3(0, 3.6, 0)), 0.24)
			mesh.fire(1.0, team.darkened(0.15))
			mesh.prism(turn * LowPoly.at(Vector3(0, 2.45, 0)), 8, 1.05, 0.95, 0.14)
			mesh.prism(turn * LowPoly.at(Vector3(0.1, 2.5, 0), Vector3(6, 0, -5)), 5, 0.55, 0.0, 1.5)
			continue
		mesh.metal(Salvage.IRON)
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.7, 0)), 8, 0.88, 0.68, height)
		# The color of the team has blistered off most of it.
		mesh.enamel(team.lerp(Salvage.CHAR, 0.45))
		mesh.plates(turn * LowPoly.at(Vector3(0, 1.1, 0), Vector3(0, 22, 0)), 8, 0.88, 0.84, minf(height * 0.34, 1.7), 20 + i, 0.25)
		mesh.metal(Salvage.COPPER)
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.95, 0)), 8, 1.0, 0.98, 0.26)
		if height > 2.5:
			mesh.prism(turn * LowPoly.at(Vector3(0, 0.7 + height * 0.62, 0)), 8, 0.80, 0.79, 0.18)
		# The mouth: a dark hole, in which the team's fire still burns.
		var top := turn * LowPoly.at(Vector3(0, 0.7 + height, 0), Vector3(9, 0, -7) if is_broken else Vector3.ZERO)
		mesh.metal(Salvage.CHAR)
		if is_broken:
			mesh.torn(top, 0.70, 1.1, 8, i)
		else:
			mesh.prism(top, 8, 0.76, 0.94, 0.5)
			mesh.torn(top * LowPoly.at(Vector3(0, 0.5, 0)), 0.92, 0.42, 8, i)
		mesh.fire(0.9, team.darkened(0.1))
		mesh.prism(top * LowPoly.at(Vector3(0, 0.06 if is_broken else 0.56, 0)), 8, 0.50, 0.40, 0.05)
		if north > 0.5 and not is_broken:
			joints[i] = place + Vector3(0, 0.7 + height * 0.72, 0)
	# Pipes between those that still stand next to each other.
	for i in STACKS - 1:
		if joints[i].is_finite() and joints[i + 1].is_finite():
			mesh.metal(Salvage.IRON)
			mesh.tube(joints[i], joints[i + 1], 0.31, -1.0, 7)
			for share: float in [0.24, 0.76]:
				var middle := joints[i].lerp(joints[i + 1], share)
				var along := (joints[i + 1] - joints[i]).normalized() * 0.16
				mesh.metal(Salvage.COPPER)
				mesh.tube(middle - along, middle + along, 0.43, -1.0, 7)

	# The halo of the god, broken, on an altar. Turned a little towards the camera.
	var altar := Transform3D(Basis(Vector3.UP, 0.0), Vector3(-ahead * (ring + 0.6), 0, 0))
	mesh.metal(Salvage.CHAR)
	mesh.prism(altar * LowPoly.at(Vector3(0, -0.4, 0)), 8, 4.0, 3.6, 1.2)
	mesh.metal(Salvage.IRON)
	mesh.prism(altar * LowPoly.at(Vector3(0, 0.8, 0)), 8, 3.0, 2.7, 0.7)
	mesh.prism(altar * LowPoly.at(Vector3(0, 1.5, 0)), 6, 1.5, 1.0, 1.6)
	mesh.enamel(Salvage.CLAY)
	mesh.plates(altar * LowPoly.at(Vector3(0, 0.78, 0)), 8, 3.0, 2.72, 0.7, 5, 0.25)
	var halo := altar * Transform3D(Basis(Vector3.UP, ahead * deg_to_rad(38.0)), Vector3(0, 6.6, 0))
	for i in 14:
		if i in [2, 3]:
			continue
		var angle := TAU * i / 14.0
		var from := Vector3(sin(angle), cos(angle), 0) * 3.3
		var to := Vector3(sin(angle + TAU / 14.0), cos(angle + TAU / 14.0), 0) * 3.3
		mesh.metal(Salvage.CHAR if i in [1, 4, 8] else Salvage.BRASS)
		mesh.beam(halo * from, halo * to, Vector2(0.5, 0.5))
		mesh.metal(Salvage.BRASS)
		mesh.beam(halo * (from * 1.05), halo * (from * (1.5 if i % 2 == 0 else 1.28)), Vector2(0.34, 0.34), Vector2.ZERO)
	# Where it broke a second time, it was mended.
	for i: int in [6, 10]:
		var angle := TAU * (i + 0.5) / 14.0
		mesh.metal(Salvage.COPPER)
		mesh.box(halo * Transform3D(Basis(Vector3.BACK, -angle), Vector3(sin(angle), cos(angle), 0) * 3.26), Vector3(0.95, 0.70, 0.70))
	# It hangs from its altar.
	mesh.metal(Salvage.CHAR)
	for way: float in [-1.0, 1.0]:
		mesh.chain(halo * Vector3(way * 3.2, -0.9, 0), altar * Vector3(way * 1.9, 1.5, way * 1.2), 0.5, 0.35)
	mesh.fire(1.0, team.lightened(0.3))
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
	material.set_shader_parameter("noise_map", preload("res://game/shaders/noise.res"))
	# Everybody knows where the bases are.
	var white := Image.create_empty(1, 1, false, Image.FORMAT_R8)
	white.fill(Color.WHITE)
	material.set_shader_parameter("fog", ImageTexture.create_from_image(white))
	land.share(material)
	return material


## A Colossus that kneels half in the ground: its steep roof split open, one spire broken, both arms
## propped on the crust, and chains over its back. It is mostly seen from above.
static func _sleeping_giant() -> ArrayMesh:
	var mesh := Salvage.new()
	mesh.metal(Salvage.CHAR)
	mesh.prism(LowPoly.at(Vector3(-0.6, -0.6, 0)), 8, 3.1, 2.6, 2.6)
	var back := LowPoly.at(Vector3(-0.5, 2.0, 0), Vector3(0, 0, -14))
	mesh.metal(Salvage.IRON)
	mesh.box(back * LowPoly.at(Vector3(0, 0.45, 0)), Vector3(4.6, 1.1, 4.0), Vector2(0.96, 0.96))
	mesh.metal(Salvage.COPPER)
	mesh.box(back * LowPoly.at(Vector3(0, 1.08, 0)), Vector3(4.9, 0.20, 4.3))
	# The roof: plates on both sides, and the fire between them where it split.
	mesh.metal(Salvage.CHAR)
	mesh.box(back * LowPoly.at(Vector3(0, 1.95, 0)), Vector3(4.3, 1.6, 3.5), Vector2(0.95, 0.10))
	mesh.fire(0.75)
	mesh.box(back * LowPoly.at(Vector3(-0.2, 2.45, 0)), Vector3(3.3, 0.75, 0.8), Vector2(0.9, 0.3))
	for side: float in [-1.0, 1.0]:
		for i in 5:
			if side > 0.0 and i == 3:
				continue
			# One of them was replaced.
			mesh.enamel(Salvage.CLAY if side < 0.0 and i == 1 else Salvage.IVORY.darkened(0.10 * (i % 3)))
			var x := -1.85 + i * 0.90
			var low := back * Vector3(x, 1.15, side * 2.10)
			var high := back * Vector3(x + 0.04, 2.95 - 0.16 * float(i % 3), side * (0.34 + 0.10 * float(i % 2)))
			# Flat on the slope of the roof.
			var up := (high - low).normalized()
			var along := back.basis.x
			mesh.box(Transform3D(Basis(along, up, along.cross(up)), (low + high) * 0.5), Vector3(0.84, low.distance_to(high), 0.15), Vector2(0.92, 1))
		mesh.metal(Salvage.CHAR)
		for i in 3:
			mesh.beam(back * Vector3(-1.4 + i * 1.35, 3.0, side * 0.3), back * Vector3(-1.45 + i * 1.35, 3.62 - 0.2 * i, side * 0.5), Vector2(0.14, 0.14), Vector2(0.2, 0.2))
	# Clamps across the split, as if somebody had tried to close it.
	mesh.clamp_at(back * LowPoly.at(Vector3(-1.0, 2.86, 0), Vector3(0, 90, 0)), 1.7, 0.26)
	mesh.clamp_at(back * LowPoly.at(Vector3(0.9, 2.80, 0), Vector3(0, 84, 0)), 1.6, 0.26)
	for side: float in [-1.0, 1.0]:
		# Shoulders with a spire each, upper arms, forearms and fists.
		mesh.enamel(Salvage.CLAY)
		mesh.box(LowPoly.at(Vector3(0.5, 2.7, side * 3.2), Vector3(side * 16, 0, -12)), Vector3(2.5, 1.9, 1.9), Vector2(0.7, 0.65))
		var spire := LowPoly.at(Vector3(0.2, 3.5, side * 3.45), Vector3(side * 20, 0, 12))
		mesh.metal(Salvage.IRON)
		mesh.prism(spire, 6, 0.62, 0.48, 0.9)
		if side > 0.0:
			mesh.torn(spire * LowPoly.at(Vector3(0, 0.9, 0)), 0.46, 0.8, 6, 3, true)
		else:
			mesh.metal(Salvage.COPPER)
			mesh.prism(spire * LowPoly.at(Vector3(0, 0.9, 0)), 6, 0.58, 0.0, 2.1)
		mesh.metal(Salvage.CHAR)
		mesh.beam(Vector3(1.2, 2.9, side * 3.5), Vector3(3.6, 1.5, side * 3.9), Vector2(1.0, 1.0), Vector2(0.9, 0.9))
		mesh.metal(Salvage.IRON)
		mesh.beam(Vector3(3.2, 1.7, side * 3.9), Vector3(5.2, 0.5, side * 2.5), Vector2(1.25, 1.25), Vector2(1.05, 1.05))
		mesh.metal(Salvage.COPPER)
		mesh.beam(Vector3(4.2, 1.1, side * 3.2), Vector3(4.6, 0.86, side * 2.92), Vector2(1.4, 1.4))
		mesh.metal(Salvage.CHAR)
		mesh.box(LowPoly.at(Vector3(5.5, -0.1, side * 2.2), Vector3(0, side * 30, 0)), Vector3(1.5, 1.1, 1.3), Vector2(0.8, 0.8))
		# A chain from the crust over its back, which did not hold it the last time either.
		mesh.metal(Salvage.IRON)
		mesh.chain(back * Vector3(side * 1.55, 2.7, 0.3), Vector3(side * 2.2 - 1.1, -0.1, side * 5.4), 0.62, 0.15)
	# The head under its hood: a gate with a slit, in which the light is almost out.
	mesh.metal(Salvage.CHAR)
	mesh.beam(Vector3(1.2, 3.2, 0), Vector3(2.4, 2.9, 0), Vector2(1.4, 1.5), Vector2(1.2, 1.3))
	var head := LowPoly.at(Vector3(3.0, 2.5, 0), Vector3(0, 0, -34))
	mesh.metal(Salvage.IRON)
	mesh.box(head, Vector3(1.8, 1.7, 1.9), Vector2(0.8, 0.5))
	mesh.enamel(Salvage.IVORY)
	for side: float in [-1.0, 1.0]:
		mesh.box(head * LowPoly.at(Vector3(0.05, 0.55, side * 0.66), Vector3(side * 38, 0, 0)), Vector3(2.0, 0.14, 1.25), Vector2(0.95, 0.9))
		mesh.box(head * LowPoly.at(Vector3(0.93, -0.12, side * 0.55), Vector3(0, side * 8, -4)), Vector3(0.14, 1.35, 0.72), Vector2(1, 0.7))
	mesh.metal(Salvage.COPPER)
	mesh.beam(head * Vector3(-0.95, 1.02, 0), head * Vector3(1.35, 1.10, 0), Vector2(0.22, 0.26), Vector2(0.5, 0.5))
	mesh.fire()
	mesh.box(head * LowPoly.at(Vector3(0.98, 0.0, 0)), Vector3(0.10, 1.0, 0.14))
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
