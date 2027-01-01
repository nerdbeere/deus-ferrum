class_name EffectMeshes
## Meshes for shots, explosions and screen-space markers.

const SHARDS := 12
const PUFFS := 4
## Parts of the mesh for abilities.
const PIECES := 24
const DUST := 6


## Pointed at both ends, along X, 2 m long and wide.
static func shot() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_octahedron(tool)
	return tool.commit()


## A strip for `tracer.gdshader`, and a square for `flash.gdshader`.
static func strip() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_uv(corner)
		tool.add_vertex(Vector3(corner.x * 2.0 - 1.0, corner.y * 2.0 - 1.0, 0))
	return tool.commit()


## A cloud for `puff.gdshader`: UV.x rises from 0 in the middle to 1 at the ragged edge.
static func cloud() -> ArrayMesh:
	const SIDES := 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge: PackedVector3Array
	for i in SIDES:
		var angle := TAU * i / SIDES
		var radius := 0.78 + 0.14 * sin(angle * 3.0 + 1.0) + 0.09 * sin(angle * 5.0)
		edge.append(Vector3(cos(angle), sin(angle), 0) * radius)
	for i in SIDES:
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(Vector3.ZERO)
		tool.set_uv(Vector2(1, 0))
		tool.add_vertex(edge[i])
		tool.add_vertex(edge[(i + 1) % SIDES])
	return tool.commit()


## A rocket along X, from -1 to 1 and with radius 1, and the flame behind it.
static func missile() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv = Vector2(0, 0)
	mesh.prism(LowPoly.at(Vector3(-0.85, 0, 0), UnitMeshes.FORWARD), 6, 0.80, 0.80, 1.30)
	for i in 4:
		var turn := Basis(Vector3.RIGHT, TAU * i / 4.0)
		mesh.box(Transform3D(turn, turn * Vector3(-0.80, 1.25, 0)), Vector3(0.40, 1.5, 0.16), Vector2(0.4, 1), Vector2(-0.10, 0))
	mesh.uv = Vector2(1, 0)
	mesh.prism(LowPoly.at(Vector3(0.05, 0, 0), UnitMeshes.FORWARD), 6, 0.95, 0.95, 0.20)
	mesh.uv = Vector2(2, 0)
	mesh.prism(LowPoly.at(Vector3(0.45, 0, 0), UnitMeshes.FORWARD), 6, 0.85, 0.0, 0.55)
	mesh.uv = Vector2(3, 0)
	mesh.prism(LowPoly.at(Vector3(-0.85, 0, 0), Vector3(0, 0, 90)), 5, 0.75, 0.0, 1.25)
	return mesh.commit()


## A flash and shards; `burst.gdshader` moves them apart.
static func burst() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.ZERO)
	tool.set_uv(Vector2(0, 1))
	_octahedron(tool)
	for i in SHARDS:
		var angle := TAU * i / SHARDS + random.randf() * 0.4
		var direction := Vector3(cos(angle), random.randf_range(0.2, 1.3), sin(angle)).normalized()
		tool.set_normal(direction)
		tool.set_uv(Vector2(float(i * 5 % SHARDS) / SHARDS, 0))
		var turn := Basis(Vector3(random.randf(), random.randf(), 0.3).normalized(), random.randf() * TAU)
		var corners: Array[Vector3] = [
			turn * Vector3(1, 1, 1), turn * Vector3(1, -1, -1),
			turn * Vector3(-1, 1, -1), turn * Vector3(-1, -1, 1),
		]
		for face: Array in [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]]:
			for corner: int in face:
				tool.add_vertex(corners[corner])
	for i in PUFFS:
		var angle := TAU * i / PUFFS + random.randf()
		tool.set_normal(Vector3(cos(angle), 0.3, sin(angle)))
		tool.set_uv(Vector2(random.randf(), 0.5))
		_octahedron(tool)
	return tool.commit()


## The pieces, the dust and the flash of an ability. `spell.gdshader` moves them.
static func spell() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PIECES + DUST + 1:
		var part := 0.0 if i < PIECES else (0.5 if i < PIECES + DUST else 1.0)
		# Golden angle: any part of them is spread evenly.
		var angle := i * 2.39996 + random.randf() * 0.3
		tool.set_normal(Vector3(cos(angle), random.randf(), sin(angle)))
		tool.set_uv(Vector2((fmod(i * 0.618, 1.0) + random.randf() * 0.1) / 1.1, part))
		tool.set_uv2(Vector2(float(i) / PIECES if i < PIECES else random.randf(), random.randf()))
		_octahedron(tool)
	return tool.commit()


## Irregular flat patch with radius 1. UV.x rises from 0 in the middle to 1 at the edge.
static func scorch() -> ArrayMesh:
	const SIDES := 9
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var edge: PackedVector3Array
	for i in SIDES:
		edge.append(Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES)) * random.randf_range(0.7, 1.15))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(Vector3.ZERO)
		tool.set_uv(Vector2(1, 0))
		tool.add_vertex(edge[i])
		tool.add_vertex(edge[(i + 1) % SIDES])
	return tool.commit()


## Torn plates and a broken barrel, about 2 m wide.
static func wreck() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.color = Color(0.13, 0.12, 0.13)
	mesh.box(LowPoly.at(Vector3(0, 0.22, 0), Vector3(8, 20, 14)), Vector3(1.3, 0.5, 0.9), Vector2(0.7, 0.6))
	mesh.box(LowPoly.at(Vector3(0.55, 0.3, 0.45), Vector3(35, 60, 20)), Vector3(0.8, 0.12, 0.6), Vector2(0.6, 0.8))
	mesh.color = Color(0.32, 0.30, 0.29)
	mesh.box(LowPoly.at(Vector3(-0.6, 0.28, -0.3), Vector3(-30, 15, 40)), Vector3(0.7, 0.1, 0.55), Vector2(0.8, 0.5))
	mesh.prism(LowPoly.at(Vector3(-0.1, 0.35, 0.2), Vector3(20, 0, -65)), 5, 0.12, 0.1, 1.1)
	mesh.color = Color(0.45, 0.28, 0.12)
	mesh.box(LowPoly.at(Vector3(0.2, 0.5, -0.35), Vector3(20, 45, -25)), Vector3(0.45, 0.1, 0.4))
	return mesh.commit()


## Coarse sphere with radius 1.
static func bubble() -> ArrayMesh:
	const SIDES := 12
	const LEVELS := 7
	var mesh := LowPoly.new()
	for level in LEVELS:
		var low := PI * level / LEVELS - PI / 2.0
		var high := PI * (level + 1) / LEVELS - PI / 2.0
		var place := LowPoly.at(Vector3(0, sin(low), 0))
		mesh.prism(place, SIDES, cos(low), cos(high), sin(high) - sin(low), false)
	return mesh.commit()


## Marks where a unit will stand and which way it will look. For units of radius 1.
static func spot() -> ArrayMesh:
	const SIDES := 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		var b := Vector3(cos(TAU * (i + 1) / SIDES), 0, sin(TAU * (i + 1) / SIDES))
		for corner: Vector3 in [a, b, a * 0.8, b, b * 0.8, a * 0.8]:
			tool.add_vertex(corner)
	for corner: Vector3 in [Vector3(0.62, 0, 0), Vector3(-0.35, 0, 0.45), Vector3(-0.12, 0, 0), Vector3(0.62, 0, 0), Vector3(-0.12, 0, 0), Vector3(-0.35, 0, -0.45)]:
		tool.add_vertex(corner)
	return tool.commit()


## Flat disc with radius 1, fine enough to follow the terrain. UV.x is the radius.
static func disc() -> ArrayMesh:
	const SIDES := 36
	const RINGS := 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS:
		for i in SIDES:
			var corners: PackedVector2Array
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				corners.append(Vector2(float(ring + corner.y) / RINGS, TAU * (i + corner.x) / SIDES))
			for corner in corners:
				tool.set_uv(Vector2(corner.x, 0))
				tool.add_vertex(Vector3(cos(corner.y), 0, sin(corner.y)) * corner.x)
	tool.index()
	return tool.commit()


## A pane from -1 to 1 along X and from 0 to 1 upward, a narrow pane across it at the end of
## each window, and a strip on the ground. The camera often looks along the wall, and then only
## these narrow panes and the strip show it.
## UV is the place on the piece. UV2.x is 0 for the pane, 1 for a narrow one, 2 for the strip,
## and UV2.y is the place along the wall.
static func light_wall() -> ArrayMesh:
	const WINDOWS := 8
	const PARTS := WINDOWS * 3
	const PIER := 1.15
	const STRIP := 2.1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CORNERS: Array[Vector2] = [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]
	for part in PARTS:
		for corner in CORNERS:
			var x := (part + corner.x) / PARTS * 2.0 - 1.0
			tool.set_uv2(Vector2(0, x))
			tool.set_uv(Vector2(x, corner.y))
			tool.add_vertex(Vector3(x, corner.y, 0))
	for i in WINDOWS + 1:
		var x := 2.0 * i / WINDOWS - 1.0
		for corner in CORNERS:
			var z := corner.x * 2.0 - 1.0
			tool.set_uv2(Vector2(1, x))
			tool.set_uv(Vector2(z, corner.y))
			tool.add_vertex(Vector3(x, corner.y, z * PIER))
	for part in PARTS:
		for corner in CORNERS:
			var x := (part + corner.x) / PARTS * 2.0 - 1.0
			var z := corner.y * 2.0 - 1.0
			tool.set_uv2(Vector2(2, x))
			tool.set_uv(Vector2(x, z))
			tool.add_vertex(Vector3(x, 0, z * STRIP))
	return tool.commit()


## Flat ring with radius 1. UV.x rises from 0 inside to 1 at the edge.
static func shock() -> ArrayMesh:
	const SIDES := 40
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		var b := Vector3(cos(TAU * (i + 1) / SIDES), 0, sin(TAU * (i + 1) / SIDES))
		for band in 3:
			var inner := band / 3.0
			var outer := (band + 1) / 3.0
			for corner: Array in [[a, outer], [b, outer], [a, inner], [b, outer], [b, inner], [a, inner]]:
				tool.set_uv(Vector2(corner[1], 0))
				tool.add_vertex(corner[0] * lerpf(0.55, 1.0, corner[1]))
	return tool.commit()


static func _octahedron(tool: SurfaceTool) -> void:
	for x: float in [-1.0, 1.0]:
		for i in 4:
			var a := Vector3(0, cos(TAU * i / 4), sin(TAU * i / 4))
			var b := Vector3(0, cos(TAU * (i + 1) / 4), sin(TAU * (i + 1) / 4))
			tool.add_vertex(Vector3(x, 0, 0))
			tool.add_vertex(b if x > 0 else a)
			tool.add_vertex(a if x > 0 else b)
