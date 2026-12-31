class_name SceneryView
extends Node3D
## Everything that does not move: terrain, tar, burnt trees, ruins and the main buildings.

const CHAR := Color(0.15, 0.13, 0.135)
const ASH := Color(0.33, 0.30, 0.30)

var _fogged: Array[ShaderMaterial] = []
var _ground: ShaderMaterial
var _cores: Array[Node3D] = []
var _sleeper: Node3D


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
	_add_scatter(sim.scenery(GameSim.RUIN), _ruin(), plants, true)

	_fogged = [_ground, plants]
	for material: ShaderMaterial in _fogged:
		material.set_shader_parameter("fog", fog)
		material.set_shader_parameter("fog_extent", fog_extent)
	set_heights(water, heights, area)
	if sim.has_cores():
		for side in 2:
			_cores.append(_add_core(sim, side))
			_add_sanctuary(sim, side)
		_pave(sim)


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


## Charred trunk with what is left of its branches.
static func _pine() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.color = CHAR
	mesh.prism(LowPoly.at(Vector3.ZERO, Vector3(2, 0, 3)), 5, 0.2, 0.0, 4.4)
	for i in 7:
		var angle := i * 137.5
		var length := 1.25 - i * 0.13
		var root := Vector3(-0.04 * i, 1.0 + i * 0.42, 0)
		var tip := root + Vector3(length, -0.12 - 0.05 * (6 - i), 0).rotated(Vector3.UP, deg_to_rad(angle))
		mesh.color = CHAR.lerp(ASH, i / 9.0)
		mesh.beam(root, tip, Vector2(0.13, 0.13), Vector2.ZERO)
	return mesh.commit()


## Dead crown that claws at the sky.
static func _oak() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.color = CHAR
	var fork := Vector3(0.1, 1.5, 0)
	mesh.beam(Vector3.ZERO, fork, Vector2(0.42, 0.42), Vector2(0.7, 0.7))
	for i in 4:
		var turn := deg_to_rad(i * 95.0)
		var elbow := fork + Vector3(0.75, 0.75 + 0.15 * i, 0).rotated(Vector3.UP, turn)
		mesh.color = CHAR.lerp(ASH, i / 6.0)
		mesh.beam(fork, elbow, Vector2(0.24, 0.24), Vector2(0.65, 0.65))
		mesh.beam(elbow, elbow + Vector3(0.15, 1.15, 0.25).rotated(Vector3.UP, turn), Vector2(0.16, 0.16), Vector2.ZERO)
		mesh.beam(elbow, elbow + Vector3(0.75, 0.4, -0.3).rotated(Vector3.UP, turn), Vector2(0.13, 0.13), Vector2.ZERO)
	return mesh.commit()


## Thorns.
static func _bush() -> ArrayMesh:
	var mesh := LowPoly.new()
	for i in 7:
		var angle := deg_to_rad(i * 137.5)
		mesh.color = CHAR.lerp(ASH, i / 8.0)
		mesh.beam(Vector3.ZERO, Vector3(0.65 - i * 0.05, 0.45 + i * 0.08, 0).rotated(Vector3.UP, angle), Vector2(0.14, 0.14), Vector2.ZERO)
	return mesh.commit()


## Dry stalks.
static func _tuft() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(2.5, 0)
	for i in 3:
		mesh.color = Color(0.30, 0.26, 0.24).lerp(Color(0.42, 0.36, 0.31), i / 2.0)
		var angle := i * 120.0
		var foot := Vector3(0.1, 0, 0).rotated(Vector3.UP, deg_to_rad(angle))
		mesh.prism(LowPoly.at(foot, Vector3(12, angle, 14)), 3, 0.06, 0.0, 0.36 + i * 0.08)
	return mesh.commit()


static func _stone() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 2
	var mesh := LowPoly.new()
	mesh.color = Color(0.36, 0.33, 0.34)
	mesh.boulder(LowPoly.at(Vector3(0, 0.1, 0)), 0.32, random, 5)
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


## Abandoned chapel. A light still burns inside.
static func _ruin() -> ArrayMesh:
	var mesh := LowPoly.new()
	var wall := Color(0.24, 0.22, 0.24)
	mesh.color = wall
	mesh.box(LowPoly.at(Vector3(0, 1.9, 0)), Vector3(1.9, 4.2, 1.9), Vector2(0.8, 0.8))
	mesh.color = CHAR
	mesh.prism(LowPoly.at(Vector3(0, 4.0, 0)), 4, 1.18, 0.0, 3.6)
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		mesh.color = wall
		mesh.uv = Vector2.ZERO
		mesh.box(turn * LowPoly.at(Vector3(0.98, 1.2, 0.98)), Vector3(0.55, 2.9 - 0.5 * i, 0.55), Vector2(0.6, 0.6))
		mesh.color = CHAR
		mesh.prism(turn * LowPoly.at(Vector3(0.98, 2.6 - 0.25 * i, 0.98)), 4, 0.27, 0.0, 1.3)
		mesh.uv = Vector2(0, 1)
		mesh.color = Color(1.0, 0.42, 0.10)
		mesh.box(turn * LowPoly.at(Vector3(0.80, 2.7, 0)), Vector3(0.16, 1.0, 0.26), Vector2(1, 0.4))
	return mesh.commit()


## A team's main building: a reliquary around the last ember of its god, in team colors.
func _add_core(sim: GameSim, side: int) -> Node3D:
	var color: Color = WorldView.TEAM_COLORS[side]
	var at := sim.core(side)
	var stone := Color(0.31, 0.29, 0.31)
	var dark := Color(0.15, 0.14, 0.16)
	var mesh := LowPoly.new()
	mesh.color = stone
	mesh.prism(LowPoly.at(Vector3(0, -0.5, 0)), 8, 6.6, 6.1, 1.6)
	mesh.color = dark
	mesh.prism(LowPoly.at(Vector3(0, 1.1, 0)), 8, 5.0, 4.7, 0.5)
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0), Vector3.ZERO)
		# Buttress towers with colored spires.
		mesh.color = stone
		mesh.box(turn * LowPoly.at(Vector3(4.4, 3.0, 0)), Vector3(2.0, 4.6, 2.0), Vector2(0.72, 0.72))
		mesh.color = color
		mesh.box(turn * LowPoly.at(Vector3(4.4, 5.45, 0)), Vector3(1.75, 0.4, 1.75), Vector2(0.85, 0.85))
		mesh.prism(turn * LowPoly.at(Vector3(4.4, 5.6, 0)), 4, 0.95, 0.0, 3.6)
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

	var node := _add_mesh(mesh.commit(), _always_lit())
	node.position = Vector3(at.x, sim.ground_height(at), at.y)
	return node


## The ground shader draws the pavement, so that fog and aiming aids lie on top of it.
func _pave(sim: GameSim) -> void:
	var places: Array[Vector4] = []
	for side in 2:
		var at := sim.fountain(side)
		places.append(Vector4(at.x, at.y, signf(sim.core(side).x - at.x), side))
	_ground.set_shader_parameter("sanctuaries", places)
	_ground.set_shader_parameter("sanctuary_size", Vector2(sim.sanctuary_size().x, sim.fountain_radius()))
	_ground.set_shader_parameter("sanctuary_colors", [WorldView.TEAM_COLORS[0], WorldView.TEAM_COLORS[1]])


## What is left of the colonnade around a fountain, with a broken halo at its far end. The
## camera looks north: columns are tall there, and stumps in the south, where they would hide
## commanders.
func _add_sanctuary(sim: GameSim, side: int) -> void:
	var at := sim.fountain(side)
	var ahead := signf(sim.core(side).x - at.x)
	var team: Color = WorldView.TEAM_COLORS[side]
	var stone := Color(0.33, 0.31, 0.325)
	var dark := Color(0.17, 0.155, 0.17)
	var brass := Color(0.50, 0.35, 0.14)
	var ember := Color(1.0, 0.42, 0.10)
	var ring: float = sim.sanctuary_size().x + 1.7
	var mesh := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var tops: Array[Vector3] = []
	const COLUMNS := 19
	const OPEN := deg_to_rad(64.0)
	for i in COLUMNS:
		var angle := lerpf(OPEN, TAU - OPEN, i / (COLUMNS - 1.0))
		var place := Vector3(cos(angle) * ahead, 0, sin(angle)) * ring
		var north := smoothstep(-0.35, 0.75, -sin(angle))
		var turn := Transform3D(Basis(Vector3.UP, -atan2(place.z, place.x)), place)
		var is_end := i == 0 or i == COLUMNS - 1
		var is_broken := i in [12, 15]
		var height := lerpf(1.1, 7.6, north) * (random.randf_range(0.45, 0.65) if is_broken else 1.0)
		mesh.uv = Vector2.ZERO
		mesh.color = dark
		mesh.box(turn * LowPoly.at(Vector3(0, 0.1, 0)), Vector3(2.3, 1.1, 2.3), Vector2(0.86, 0.86))
		if is_end:
			# Bowls of fire at the entrance.
			mesh.color = stone
			mesh.prism(turn * LowPoly.at(Vector3(0, 0.6, 0)), 6, 0.55, 0.42, 1.3)
			mesh.color = brass
			mesh.prism(turn * LowPoly.at(Vector3(0, 1.85, 0)), 8, 0.5, 1.25, 0.75)
			mesh.uv = Vector2(0, 1)
			mesh.color = team.darkened(0.15)
			mesh.prism(turn * LowPoly.at(Vector3(0, 2.5, 0)), 6, 0.95, 0.55, 0.5)
			mesh.prism(turn * LowPoly.at(Vector3(0.1, 2.9, 0), Vector3(6, 0, -5)), 5, 0.55, 0.0, 1.5)
			tops.append(Vector3.INF)
			continue
		mesh.color = stone.lerp(dark, random.randf() * 0.35)
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.6, 0)), 8, 0.78, 0.64, height)
		mesh.color = brass
		mesh.prism(turn * LowPoly.at(Vector3(0, 0.6 + height * 0.16, 0)), 8, 0.86, 0.84, 0.24)
		if is_broken or north < 0.35:
			# The break, and a candle that someone still lights.
			mesh.color = stone
			mesh.prism(turn * LowPoly.at(Vector3(0, 0.55 + height, 0), Vector3(14, 40.0 * i, 9)), 5, 0.62, 0.2, 0.55)
			mesh.uv = Vector2(0, 1)
			mesh.color = ember
			mesh.prism(turn * LowPoly.at(Vector3(-0.95, 0.65, 0.3)), 4, 0.1, 0.05, 0.42)
			mesh.prism(turn * LowPoly.at(Vector3(-0.9, 0.65, -0.35)), 4, 0.09, 0.04, 0.3)
			tops.append(Vector3.INF)
			if is_broken and north > 0.35:
				# The rest of it lies next to it.
				mesh.uv = Vector2.ZERO
				mesh.color = stone.lerp(dark, 0.25)
				mesh.prism(turn * LowPoly.at(Vector3(0.5, 0.45, 1.5), Vector3(82, 25, 0)), 8, 0.66, 0.6, 2.3)
		else:
			mesh.color = dark
			mesh.box(turn * LowPoly.at(Vector3(0, 0.85 + height, 0)), Vector3(1.6, 0.55, 1.6), Vector2(1.2, 1.2))
			tops.append(place + Vector3(0, 1.4 + height, 0))
			mesh.color = team.darkened(0.25)
			mesh.prism(turn * LowPoly.at(Vector3(0, 1.75 + height, 0)), 4, 0.72, 0.0, 2.2)
	# Beams between those that still stand next to each other.
	mesh.uv = Vector2.ZERO
	mesh.color = stone.lerp(dark, 0.4)
	for i in COLUMNS - 1:
		if tops[i].is_finite() and tops[i + 1].is_finite():
			mesh.beam(tops[i], tops[i + 1], Vector2(0.75, 1.0))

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


static func _always_lit() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/scenery.gdshader")
	# Everybody knows where the bases are.
	var white := Image.create_empty(1, 1, false, Image.FORMAT_R8)
	white.fill(Color.WHITE)
	material.set_shader_parameter("fog", ImageTexture.create_from_image(white))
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


## A Core that was destroyed is gone.
func update_cores(sim: GameSim) -> void:
	for side in _cores.size():
		_cores[side].visible = sim.core_health(side) > 0.0
