class_name LowPoly
extends RefCounted
## Builds flat shaded meshes from tapered boxes and prisms.
## Set `uv`, `uv2` and `color` before adding a shape; all its vertices get them.

var uv := Vector2.ZERO
var uv2 := Vector2.ZERO
var color := Color.WHITE
## Applied to every shape, on top of its own place.
var frame := Transform3D.IDENTITY
## Faces that look in one of these directions are left out, because nobody sees them.
var hidden: Array[Vector3] = []

var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit() -> ArrayMesh:
	_tool.index()
	return _tool.commit()


## A box around `at`. `top` scales its upper face, for wedges and armor plates. If it is not
## `closed`, it has no upper and lower face, because they are inside of other shapes.
func box(at: Transform3D, size: Vector3, top := Vector2.ONE, shift := Vector2.ZERO, closed := true) -> void:
	at = frame * at
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var s := top if y > 0.0 else Vector2.ONE
		var o := shift if y > 0.0 else Vector2.ZERO
		for p: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(at * Vector3(p.x * h.x * s.x + o.x, y * h.y, p.y * h.z * s.y + o.y))
	_solid(corners, 4, closed)


## An upright prism standing on `at`, wider or narrower at the top. A top radius of zero
## makes a pyramid.
func prism(at: Transform3D, sides: int, bottom: float, top: float, height: float, closed := true) -> void:
	at = frame * at
	var corners: Array[Vector3] = []
	for y: float in [0.0, 1.0]:
		var radius := bottom if y == 0.0 else top
		for i in sides:
			var angle := TAU * (i + 0.5) / sides
			corners.append(at * Vector3(cos(angle) * radius, y * height, sin(angle) * radius))
	_solid(corners, sides, closed)


## A tapered beam between two points. `size` is its thickness in the direction it faces and
## across, `tip` scales its end; a tip of zero makes a spike. `roll` turns it around itself.
## If it is not `closed`, its ends are open.
func beam(from: Vector3, to: Vector3, size: Vector2, tip := Vector2.ONE, roll := 0.0, closed := true) -> void:
	var y := (to - from).normalized()
	var x: Vector3
	var z: Vector3
	if absf(y.z) < 0.7:
		x = y.cross(Vector3.BACK).normalized()
		z = x.cross(y)
	else:
		z = Vector3.RIGHT.cross(y).normalized()
		x = y.cross(z)
	var turned := Basis(x, y, z) * Basis(Vector3.UP, deg_to_rad(roll))
	box(Transform3D(turned, (from + to) * 0.5), Vector3(size.x, from.distance_to(to), size.y), tip, Vector2.ZERO, closed)


## A skin over `rings`, which all have equally many corners, in the same order. It can bend and
## swell, as no box can. If it is not `closed`, its ends are open.
func loft(rings: Array[PackedVector3Array], closed := true) -> void:
	for k in rings.size() - 1:
		var sides := rings[k].size()
		var corners: Array[Vector3] = []
		for ring: PackedVector3Array in [rings[k], rings[k + 1]]:
			for corner in ring:
				corners.append(frame * corner)
		_solid(corners, sides, false)
		if not closed:
			continue
		var middle := Vector3.ZERO
		for corner in corners:
			middle += corner / corners.size()
		for end: int in [0, 1]:
			if k == (0 if end == 0 else rings.size() - 2):
				for i in range(1, sides - 1):
					var o := end * sides
					_face(middle, [corners[o], corners[o + i], corners[o + i + 1]])


## An armor plate: a box whose upper edges are cut off, so that they catch the light.
func plate(at: Transform3D, size: Vector3, cut: float, top := Vector2.ONE) -> void:
	var h := size * 0.5
	var rings: Array[PackedVector3Array] = []
	for level: Vector3 in [Vector3(-h.y, 1, 0), Vector3(h.y - minf(cut, size.y), 1, 0), Vector3(h.y, 1, cut)]:
		var share := Vector2.ONE.lerp(top, inverse_lerp(-h.y, h.y, level.x))
		var x := maxf(h.x * share.x - level.z, 0.0)
		var z := maxf(h.z * share.y - level.z, 0.0)
		rings.append(PackedVector3Array([at * Vector3(-x, level.x, -z), at * Vector3(x, level.x, -z), at * Vector3(x, level.x, z), at * Vector3(-x, level.x, z)]))
	loft(rings)


## A spike that bends on its way from `from` to `tip`, as if `over` pulled at its middle.
func horn(from: Vector3, over: Vector3, tip: Vector3, width: float) -> void:
	var rings: Array[PackedVector3Array] = []
	# Across the bend: the same for all slices, so that it does not twist.
	var z := (over - from).cross(tip - over).normalized()
	for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var at := from.lerp(over, share).lerp(over.lerp(tip, share), share)
		var along := (over - from).lerp(tip - over, share).normalized()
		var x := along.cross(z)
		var ring := PackedVector3Array()
		for i in 5:
			var angle := TAU * i / 5.0
			ring.append(at + (x * cos(angle) + z * sin(angle)) * width * 0.5 * (1.0 - share))
		rings.append(ring)
	loft(rings, false)


## A round pipe between two points.
func tube(from: Vector3, to: Vector3, radius: float, end := -1.0, sides := 8) -> void:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.7 else Vector3.RIGHT).normalized()
	prism(Transform3D(Basis(x, y, x.cross(y)), from), sides, radius, radius if end < 0.0 else end, from.distance_to(to))


## A round joint whose axis points sideways.
func joint(center: Vector3, radius: float, width: float) -> void:
	prism(at(center - Vector3(0, 0, width * 0.5), Vector3(90, 0, 0)), 6, radius, radius, width)


## A flat lying hoop around `place`. `size` is its thickness and height.
func hoop(place: Transform3D, radius: float, size: Vector2, sides := 12) -> void:
	var length := 2.0 * (radius + size.x * 0.5) * tan(PI / sides)
	for i in sides:
		var angle := TAU * i / sides
		var segment := at(Vector3(cos(angle), 0, sin(angle)) * radius, Vector3(0, -rad_to_deg(angle), 0))
		box(place * segment, Vector3(size.x, size.y, length))


## A lump with uneven sides.
func boulder(at: Transform3D, radius: float, random: RandomNumberGenerator, sides := 6) -> void:
	at = frame * at
	var rings: Array[Array] = []
	for level: Vector2 in [Vector2(0.75, -0.6), Vector2(1.0, 0.0), Vector2(0.65, 0.65)]:
		var ring: Array[Vector3] = []
		for i in sides:
			var angle := TAU * i / sides + level.y
			var r := radius * level.x * random.randf_range(0.82, 1.15)
			ring.append(at * Vector3(cos(angle) * r, level.y * radius, sin(angle) * r))
		rings.append(ring)
	var middle := at.origin
	for k in 2:
		for i in sides:
			var j := (i + 1) % sides
			_face(middle, [rings[k][i], rings[k][j], rings[k + 1][j]])
			_face(middle, [rings[k][i], rings[k + 1][j], rings[k + 1][i]])
	var cap := at * Vector3(0, radius * 0.95, 0)
	for i in sides:
		_face(middle, [rings[2][i], rings[2][(i + 1) % sides], cap])


## Two rings of corners, lower one first.
func _solid(corners: Array[Vector3], sides: int, closed := true) -> void:
	var middle := Vector3.ZERO
	for corner in corners:
		middle += corner / corners.size()
	for i in sides:
		var j := (i + 1) % sides
		_face(middle, [corners[i], corners[j], corners[sides + j]])
		_face(middle, [corners[i], corners[sides + j], corners[sides + i]])
	if not closed:
		return
	for ring in 2:
		for i in range(1, sides - 1):
			var o := ring * sides
			_face(middle, [corners[o], corners[o + i], corners[o + i + 1]])


## Turned so that it faces away from `middle`, whatever the order of its corners.
func _face(middle: Vector3, points: Array) -> void:
	var a: Vector3 = points[0]
	var b: Vector3 = points[1]
	var c: Vector3 = points[2]
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-10:
		return
	# Godot's front faces wind clockwise.
	if normal.dot((a + b + c) / 3.0 - middle) > 0.0:
		var swap := b
		b = c
		c = swap
	else:
		normal = -normal
	normal = normal.normalized()
	for direction in hidden:
		if normal.dot(direction) > 0.85:
			return
	_tool.set_normal(normal)
	_tool.set_uv(uv)
	_tool.set_color(color)
	for point: Vector3 in [a, b, c]:
		_tool.set_uv2(_uv2_at(point))
		_tool.add_vertex(point)


func _uv2_at(_point: Vector3) -> Vector2:
	return uv2


static func at(position: Vector3, degrees := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(degrees * PI / 180.0), position)
