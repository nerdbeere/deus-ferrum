class_name SceneryView
extends Node3D
## Everything that does not move: terrain, water, plants, stones and the main buildings.

const BARK := Color(0.36, 0.25, 0.18)

var _fogged: Array[ShaderMaterial] = []
var _ground: ShaderMaterial
var _cores: Array[Node3D] = []


func build(sim: GameSim, fog: Texture2D, fog_extent: Vector2) -> void:
	var heights := _height_texture(sim)
	var margin := sim.margin()
	var size := sim.map_size()
	var area := Vector4(-margin, -margin, size.x + 2.0 * margin, size.y + 2.0 * margin)

	_ground = ShaderMaterial.new()
	_ground.shader = preload("res://game/shaders/terrain.gdshader")
	var terrain := ArrayMesh.new()
	terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sim.terrain_arrays())
	_add_mesh(terrain, _ground)

	var water := ShaderMaterial.new()
	water.shader = preload("res://game/shaders/water.gdshader")
	var sea := PlaneMesh.new()
	sea.size = Vector2(1500, 1300)
	sea.subdivide_width = 250
	sea.subdivide_depth = 216
	var node := _add_mesh(sea, water)
	node.position = Vector3(size.x * 0.5, sim.water_level(), size.y * 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var plants := ShaderMaterial.new()
	plants.shader = preload("res://game/shaders/scenery.gdshader")
	_add_scatter(sim.scenery(GameSim.PINE), _pine(), plants, true)
	_add_scatter(sim.scenery(GameSim.OAK), _oak(), plants, true)
	_add_scatter(sim.scenery(GameSim.BUSH), _bush(), plants, true)
	_add_scatter(sim.scenery(GameSim.TUFT), _tuft(), plants, false)
	_add_scatter(sim.scenery(GameSim.STONE), _stone(), plants, true)
	_add_scatter(sim.scenery(GameSim.CRYSTAL), _crystal(), plants, true)

	_fogged = [_ground, plants]
	for material: ShaderMaterial in _fogged:
		material.set_shader_parameter("fog", fog)
		material.set_shader_parameter("fog_extent", fog_extent)
	set_heights(water, heights, area)
	if sim.has_cores():
		for side in 2:
			_cores.append(_add_core(sim, side))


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


## Draws an arrow on the ground; a width of zero hides it.
func aim_line(from: Vector2, to: Vector2, width: float) -> void:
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


static func _pine() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.color = BARK
	mesh.prism(LowPoly.at(Vector3.ZERO), 5, 0.22, 0.16, 1.1)
	mesh.uv = Vector2(1, 0)
	for i in 3:
		mesh.color = Color(0.17, 0.36, 0.25).lerp(Color(0.32, 0.52, 0.30), i / 2.0)
		var width := 1.45 - i * 0.38
		mesh.prism(LowPoly.at(Vector3(0, 0.8 + i * 1.05, 0), Vector3(0, i * 25, 0)), 6, width, 0.0, 1.9 - i * 0.15)
	return mesh.commit()


static func _oak() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var mesh := LowPoly.new()
	mesh.color = BARK
	mesh.prism(LowPoly.at(Vector3.ZERO), 5, 0.26, 0.17, 1.5)
	mesh.uv = Vector2(1, 0)
	mesh.color = Color(0.36, 0.52, 0.22)
	mesh.boulder(LowPoly.at(Vector3(0, 2.3, 0)), 1.3, random)
	mesh.color = Color(0.45, 0.60, 0.26)
	mesh.boulder(LowPoly.at(Vector3(0.55, 3.0, 0.3)), 0.85, random)
	mesh.boulder(LowPoly.at(Vector3(-0.6, 2.8, -0.35)), 0.75, random)
	return mesh.commit()


static func _bush() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var mesh := LowPoly.new()
	mesh.uv = Vector2(0.6, 0)
	mesh.color = Color(0.31, 0.47, 0.22)
	mesh.boulder(LowPoly.at(Vector3(0, 0.35, 0)), 0.6, random, 5)
	mesh.color = Color(0.40, 0.55, 0.25)
	mesh.boulder(LowPoly.at(Vector3(0.5, 0.25, 0.2)), 0.4, random, 5)
	return mesh.commit()


static func _tuft() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(2.5, 0)
	for i in 3:
		mesh.color = Color(0.45, 0.60, 0.27).lerp(Color(0.62, 0.66, 0.33), i / 2.0)
		var angle := i * 120.0
		var foot := Vector3(0.1, 0, 0).rotated(Vector3.UP, deg_to_rad(angle))
		mesh.prism(LowPoly.at(foot, Vector3(12, angle, 14)), 3, 0.075, 0.0, 0.42 + i * 0.08)
	return mesh.commit()


static func _stone() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 2
	var mesh := LowPoly.new()
	mesh.color = Color(0.56, 0.53, 0.50)
	mesh.boulder(LowPoly.at(Vector3(0, 0.1, 0)), 0.32, random, 5)
	return mesh.commit()


static func _crystal() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(0, 1)
	for shard: Array in [[Vector3.ZERO, Vector3(6, 0, 8), 0.34, 2.2], [Vector3(0.4, 0, 0.2), Vector3(-18, 30, -20), 0.22, 1.4], [Vector3(-0.35, 0, 0.25), Vector3(20, 70, 22), 0.2, 1.2]]:
		mesh.color = Color(0.30, 0.78, 0.82)
		var place := LowPoly.at(shard[0], shard[1])
		mesh.prism(place, 5, shard[2] * 0.8, shard[2], shard[3] * 0.7)
		mesh.color = Color(0.62, 0.95, 0.95)
		mesh.prism(place * Transform3D(Basis.IDENTITY, Vector3(0, shard[3] * 0.7, 0)), 5, shard[2], 0.0, shard[3] * 0.4)
	return mesh.commit()


## A team's main building: a stepped fortress around a glowing reactor.
func _add_core(sim: GameSim, side: int) -> Node3D:
	var color: Color = WorldView.TEAM_COLORS[side]
	var at := sim.core(side)
	var stone := Color(0.45, 0.46, 0.50)
	var dark := Color(0.20, 0.21, 0.25)
	var mesh := LowPoly.new()
	mesh.color = stone
	mesh.prism(LowPoly.at(Vector3(0, -0.5, 0)), 8, 6.6, 6.1, 1.6)
	mesh.color = dark
	mesh.prism(LowPoly.at(Vector3(0, 1.1, 0)), 8, 5.0, 4.7, 0.5)
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0), Vector3.ZERO)
		# Buttress towers with colored caps.
		mesh.color = stone
		mesh.box(turn * LowPoly.at(Vector3(4.4, 3.0, 0)), Vector3(2.0, 4.6, 2.0), Vector2(0.72, 0.72))
		mesh.color = color
		mesh.box(turn * LowPoly.at(Vector3(4.4, 5.6, 0)), Vector3(1.9, 0.7, 1.9), Vector2(0.55, 0.55))
		mesh.color = dark
		mesh.box(turn * LowPoly.at(Vector3(2.9, 3.6, 0), Vector3(0, 0, 38)), Vector3(3.0, 0.5, 0.7))
	mesh.color = color
	mesh.prism(LowPoly.at(Vector3(0, 1.6, 0)), 8, 3.0, 2.3, 1.5)
	mesh.color = dark
	mesh.prism(LowPoly.at(Vector3(0, 3.1, 0)), 8, 1.9, 1.5, 1.0)
	mesh.uv = Vector2(0, 1)
	mesh.color = color.lightened(0.35)
	mesh.prism(LowPoly.at(Vector3(0, 4.1, 0)), 6, 0.9, 1.3, 1.8)
	mesh.prism(LowPoly.at(Vector3(0, 5.9, 0)), 6, 1.3, 0.0, 2.1)

	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/scenery.gdshader")
	# Everybody knows where the bases are.
	var white := Image.create_empty(1, 1, false, Image.FORMAT_R8)
	white.fill(Color.WHITE)
	material.set_shader_parameter("fog", ImageTexture.create_from_image(white))
	var node := _add_mesh(mesh.commit(), material)
	node.position = Vector3(at.x, sim.ground_height(at), at.y)
	return node


## A Core that was destroyed is gone.
func update_cores(sim: GameSim) -> void:
	for side in _cores.size():
		_cores[side].visible = sim.core_health(side) > 0.0
