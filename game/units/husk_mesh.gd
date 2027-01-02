class_name HuskMesh
## What is left of a unit: its own model in pieces, burnt out, flat on the ground. So every kind has
## a husk that one knows, and a new model needs no extra work.
##
## VERTEX is where a corner lies in the end, and CUSTOM0 where it was while the unit lived, so
## `husk.gdshader` lets the pieces fall. UV.x is a number for each piece, UV.y the paint.

## Most faces of a husk. There can be hundreds of them, and the small parts burn anyway.
const FACES := 150
const FACES_GIANT := 420
const FACES_SAINT := 900
## No husk is higher, or players would take it for a unit or for an obstacle.
const HIGHEST := 1.5

static var _meshes: Dictionary[int, ArrayMesh] = {}


static func of(kind: int) -> ArrayMesh:
	if kind not in _meshes:
		# Few faces are enough, and then no large part is missing.
		var is_saint := kind in UnitLook.SAINTS
		var mesh := UnitLook.shadow(kind) if is_saint else UnitLook.far_mesh(kind)
		if mesh == null or not _has_paint(mesh):
			mesh = UnitLook.mesh(kind)
		_meshes[kind] = _break_apart(mesh, kind)
	return _meshes[kind]


static func _has_paint(mesh: ArrayMesh) -> bool:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] != null


static func _break_apart(mesh: ArrayMesh, kind: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var parts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var order: PackedInt32Array
	if arrays[Mesh.ARRAY_INDEX] != null:
		order = arrays[Mesh.ARRAY_INDEX]
	else:
		order = PackedInt32Array(range(corners.size()))
	var size := mesh.get_aabb()
	var random := RandomNumberGenerator.new()
	random.seed = kind * 31 + 7

	# The largest faces, from the largest down.
	var faces: Array[Vector2] = []
	for i in range(0, order.size(), 3):
		var a := corners[order[i]]
		faces.append(Vector2((corners[order[i + 1]] - a).cross(corners[order[i + 2]] - a).length_squared(), i))
	faces.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	var most := FACES_SAINT if kind in UnitLook.SAINTS else FACES_GIANT if size.size.y > 3.2 else FACES
	faces.resize(mini(faces.size(), most))

	# Each face belongs to the nearest of a few points, and breaks off together with its neighbors.
	var count := clampi(roundi(4.0 + size.size.length() * 0.7), 5, 12)
	var middles: PackedVector3Array = []
	for i in count:
		# Spread over the height, so that towers break into rings and not into columns.
		var share := (i + random.randf()) / count
		middles.append(size.position + size.size * Vector3(random.randf_range(0.1, 0.9), share, random.randf_range(0.1, 0.9)))
	var pieces: Array[PackedInt32Array] = []
	for i in count:
		pieces.append(PackedInt32Array())
	for face in faces:
		var i := int(face.y)
		var middle := (corners[order[i]] + corners[order[i + 1]] + corners[order[i + 2]]) / 3.0
		var best := 0
		for k in count:
			if middle.distance_squared_to(middles[k]) < middle.distance_squared_to(middles[best]):
				best = k
		pieces[best].append(i)

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for k in count:
		_drop(tool, pieces[k], corners, parts, order, size, random, float(k) / count)
	return tool.commit()


## Lays one piece on the ground. What stood at the bottom stays, all else falls outward.
static func _drop(tool: SurfaceTool, faces: PackedInt32Array, corners: PackedVector3Array, parts: PackedVector2Array, order: PackedInt32Array, size: AABB, random: RandomNumberGenerator, number: float) -> void:
	if faces.is_empty():
		return
	var box := AABB(corners[order[faces[0]]], Vector3.ZERO)
	for i in faces:
		for k in 3:
			box = box.expand(corners[order[i + k]])
	var middle := box.get_center()
	var reach := maxf(size.size.x, size.size.z) * 0.5
	var way := Vector3(middle.x - size.get_center().x, 0, middle.z - size.get_center().z)
	way = way.normalized() if way.length() > reach * 0.12 else Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
	way = way.rotated(Vector3.UP, random.randf_range(-0.5, 0.5))
	var is_foot := middle.y < size.size.y * 0.27
	var turn: Basis
	var place := Vector3(middle.x, 0, middle.z)
	if is_foot:
		turn = Basis(way.cross(Vector3.UP), random.randf_range(-0.22, 0.10))
	else:
		# Over its edge, until its longest side lies down.
		var is_tall := box.size.y > maxf(box.size.x, box.size.z) * 0.8
		var angle := random.randf_range(1.25, 1.75) if is_tall else random.randf_range(0.25, 0.75) * (1.0 if random.randf() < 0.6 else 4.5)
		turn = Basis(way.cross(Vector3.UP), -angle)
		turn = Basis(Vector3.UP, random.randf_range(-0.9, 0.9)) * turn
		place += way * (reach * random.randf_range(0.15, 0.55) + middle.y * 0.22)
	# It sinks into the ground a little, and no piece stands up.
	var low := INF
	var high := -INF
	for i in faces:
		for k in 3:
			var y := (turn * (corners[order[i + k]] - middle)).y
			low = minf(low, y)
			high = maxf(high, y)
	var flat := minf(1.0, HIGHEST / maxf(high - low, 0.01))
	var rest := Vector3(place.x, -low * flat - (high - low) * flat * 0.16, place.z)
	for i in faces:
		var fallen: PackedVector3Array = []
		for k in 3:
			var to := turn * (corners[order[i + k]] - middle)
			fallen.append(Vector3(to.x, to.y * flat, to.z) + rest)
		tool.set_normal((fallen[2] - fallen[0]).cross(fallen[1] - fallen[0]).normalized())
		for k in 3:
			var before := corners[order[i + k]]
			tool.set_uv(Vector2(number, parts[order[i + k]].y if parts else 0.0))
			tool.set_custom(0, Color(before.x, before.y, before.z))
			tool.add_vertex(fallen[k])


## Scrap that nobody can tell any more what it was: half a shell, bent ribs, torn plates and a hoop.
## About 2 m wide. There can be more than a thousand, so it has few faces.
static func scrap() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(0.1, Rig.IRON)
	for i in 3:
		var angle := 40.0 + i * 52.0
		var shell := LowPoly.at(Vector3(-0.35, 0.05, 0.1), Vector3(0, 35, 0)) * LowPoly.at(Vector3.ZERO, Vector3(0, 0, angle))
		mesh.box(shell * LowPoly.at(Vector3(0.50, 0, 0.1 * i)), Vector3(0.07, 0.50, 1.25 - 0.3 * i), Vector2(1, 0.75))
	mesh.uv = Vector2(0.3, Rig.BRASS)
	mesh.hoop(LowPoly.at(Vector3(0.62, 0.18, -0.42), Vector3(62, 30, 12)), 0.42, Vector2(0.13, 0.12), 6)
	mesh.uv = Vector2(0.5, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(0.50, 0.12, 0.62), Vector3(16, 50, 9)), Vector3(0.95, 0.07, 0.62), Vector2(0.5, 0.8), Vector2(0.1, 0))
	mesh.box(LowPoly.at(Vector3(-0.72, 0.16, -0.72), Vector3(-34, 15, 22)), Vector3(0.74, 0.07, 0.52), Vector2(0.8, 0.4))
	mesh.uv = Vector2(0.7, Rig.STEEL)
	mesh.beam(Vector3(-0.1, 0, -0.5), Vector3(0.2, 0.72, -0.80), Vector2(0.16, 0.16), Vector2(0.8, 0.8))
	mesh.beam(Vector3(0.18, 0.70, -0.79), Vector3(0.66, 0.66, -0.98), Vector2(0.13, 0.13), Vector2(0.1, 0.1))
	var made := mesh.commit()
	# It never lived, so it does not fall.
	var arrays := made.surface_get_arrays(0)
	var places: PackedFloat32Array = []
	for corner: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		places.append_array([corner.x, corner.y, corner.z])
	arrays[Mesh.ARRAY_CUSTOM0] = places
	arrays[Mesh.ARRAY_COLOR] = null
	arrays[Mesh.ARRAY_TEX_UV2] = null
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return result
