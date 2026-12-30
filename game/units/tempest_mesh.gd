class_name TempestMesh
## The commander "Tempest, the Caged Storm": a hovering engine built around a crystal, with
## lightning coils for shoulders and arms that float beside it. A tuning fork on its right
## throws lightning, and the claw on its left holds a spare spark.
## It faces +X, and +Z is its right. Parts and paints are those of `KilnMesh`.

## It has no legs; these only make it sway as it moves.
const HIP := 1.75 * KilnMesh.SIZE
const STRIDE := 1.1

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	_skirt()
	_core()
	_head()
	for side: float in [-1.0, 1.0]:
		_coil(side)
	_fork()
	_spark()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


## A point around the middle axis.
static func _around(degrees: float, radius: float, height: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


## Long blades that hang from the waist, without touching the ground.
static func _skirt() -> void:
	for i in 8:
		var degrees := i * 45.0
		var is_front := i % 2 == 0
		var whole := _mesh.frame
		_mesh.frame = whole * LowPoly.at(Vector3.ZERO, Vector3(0, -degrees, 0))
		_paint(KilnMesh.BODY, KilnMesh.TEAM if is_front else KilnMesh.STEEL)
		_mesh.beam(Vector3(0.36, 1.72, 0), Vector3(0.74, 1.2, 0), Vector2(0.12, 0.3), Vector2(1, 1.6))
		_mesh.beam(Vector3(0.73, 1.22, 0), Vector3(0.8 if is_front else 0.66, 0.3 if is_front else 0.6, 0), Vector2(0.12, 0.48), Vector2(0.6, 0))
		if is_front:
			_paint(KilnMesh.BODY, KilnMesh.EYES)
			_mesh.beam(Vector3(0.8, 1.15, 0), Vector3(0.84, 0.62, 0), Vector2(0.06, 0.06))
		_mesh.frame = whole
	_paint(KilnMesh.BODY, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 0.75, 0)), 6, 0.0, 0.36, 0.95)
	_paint(KilnMesh.BODY, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 1.66, 0)), 8, 0.46, 0.46, 0.14)


static func _core() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.prism(LowPoly.at(Vector3(0, 1.85, 0)), 6, 0.0, 0.46, 0.65)
	_mesh.prism(LowPoly.at(Vector3(0, 2.5, 0)), 6, 0.46, 0.0, 0.7)
	# Cage, open to the front.
	for degrees: float in [48.0, 132.0, -132.0, -48.0]:
		var ends: Array[Vector3] = [
			_around(degrees, 0.34, 1.75), _around(degrees, 0.86, 2.2), _around(degrees, 0.9, 2.85), _around(degrees, 0.45, 3.35),
		]
		_paint(KilnMesh.UPPER, KilnMesh.IRON)
		for i in 3:
			_mesh.beam(ends[i], ends[i + 1], Vector2(0.2, 0.2))
		_paint(KilnMesh.UPPER, KilnMesh.BRASS)
		for i in [1, 2]:
			_mesh.prism(LowPoly.at(ends[i] - Vector3(0, 0.1, 0)), 6, 0.18, 0.18, 0.2)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 3.22, 0)), 8, 0.36, 0.62, 0.22)
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.prism(LowPoly.at(Vector3(0, 3.42, 0)), 8, 0.76, 0.4, 0.3)
	# Loose hoop around the storm.
	var place := LowPoly.at(Vector3(0, 2.5, 0), Vector3(10, 0, 14))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.hoop(place, 1.22, Vector2(0.1, 0.16), 16)
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	for i in 4:
		_mesh.box(place * LowPoly.at(_around(i * 90.0, 1.22, 0), Vector3(0, -i * 90.0, 0)), Vector3(0.24, 0.28, 0.3))


static func _head() -> void:
	# A narrow mask without a mouth.
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.05, 4.02, 0)), Vector3(0.46, 0.66, 0.42), Vector2(0.8, 0.8))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.3, 4.05, 0), Vector3(0.36, 3.55, 0), Vector2(0.14, 0.46), Vector2(0.6, 0.15))
	_mesh.beam(Vector3(0.3, 4.03, 0), Vector3(0.18, 4.5, 0), Vector2(0.14, 0.46), Vector2(0.6, 0.6))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.38, 4.0, side * 0.06), Vector3(0.33, 4.16, side * 0.22), Vector2(0.08, 0.08))
	# Swept horns.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.22, 4.36, 0), Vector3(-0.3, 5.05, 0), Vector2(0.26, 0.14), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.05, 4.1, side * 0.2), Vector3(-0.2, 4.45, side * 0.5), Vector2(0.28, 0.12), Vector2(0.8, 1))
		_mesh.beam(Vector3(-0.19, 4.43, side * 0.49), Vector3(-0.32, 4.95, side * 0.56), Vector2(0.22, 0.12), Vector2.ZERO)


## A floating shoulder with a lightning coil on top.
static func _coil(side: float) -> void:
	var z := side * 1.35
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(0, 3.42, z), Vector3(side * 14, 0, 0)), Vector3(1.05, 0.42, 0.85), Vector2(0.65, 0.65))
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0, 3.12, z - side * 0.05), Vector3(side * 14 + 180, 0, 0)), Vector3(0.84, 0.24, 0.6), Vector2(0.5, 0.5))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.0, 3.32, z + side * 0.2), Vector3(-0.2, 3.6, z + side * 0.9), Vector2(0.4, 0.18), Vector2.ZERO)
	var lean := LowPoly.at(Vector3(-0.1, 3.58, z), Vector3(side * 8, 0, 8))
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.prism(lean, 6, 0.2, 0.12, 1.2)
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	for i in 4:
		_mesh.prism(lean * LowPoly.at(Vector3(0, 0.2 + i * 0.22, 0)), 8, 0.36 - i * 0.045, 0.36 - i * 0.045, 0.1)
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.prism(lean * LowPoly.at(Vector3(0, 1.16, 0)), 6, 0.1, 0.22, 0.16)
	_mesh.prism(lean * LowPoly.at(Vector3(0, 1.32, 0)), 6, 0.22, 0.06, 0.2)


static func _fork() -> void:
	var z := 1.6
	_paint(KilnMesh.CANNON, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.45, 2.36, z), Vector3(0.6, 2.36, z), Vector2(0.3, 0.3), Vector2(1.3, 1.3))
	_paint(KilnMesh.CANNON, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.75, 2.5, z), Vector3(0.45, 2.5, z), Vector2(0.24, 0.42), Vector2(1.5, 1.2))
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	for x: float in [0.52, 0.74]:
		_mesh.prism(LowPoly.at(Vector3(x, 2.36, z), Vector3(0, 0, -90)), 8, 0.36, 0.36, 0.1)
	# Two prongs with a bolt between them.
	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		var bend := Vector3(1.1, 2.36, z + side * 0.32)
		_mesh.beam(Vector3(0.74, 2.36, z + side * 0.1), bend, Vector2(0.2, 0.16))
		_mesh.beam(bend - Vector3(0.05, 0, 0), Vector3(2.35, 2.36, z + side * 0.24), Vector2(0.22, 0.14), Vector2(0.4, 0.6))
	_paint(KilnMesh.CANNON, KilnMesh.EYES)
	var bolt: Array[Vector3] = [
		Vector3(0.8, 2.36, z), Vector3(1.15, 2.36, z + 0.14), Vector3(1.4, 2.36, z - 0.13), Vector3(1.75, 2.36, z + 0.12), Vector3(2.15, 2.36, z),
	]
	for i in 4:
		_mesh.beam(bolt[i], bolt[i + 1], Vector2(0.08, 0.08))


static func _spark() -> void:
	var z := -1.6
	_paint(KilnMesh.HAMMER, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.45, 2.36, z), Vector3(0.55, 2.36, z), Vector2(0.3, 0.3), Vector2(1.3, 1.3))
	_paint(KilnMesh.HAMMER, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.75, 2.5, z), Vector3(0.45, 2.5, z), Vector2(0.24, 0.42), Vector2(1.5, 1.2))
	_paint(KilnMesh.HAMMER, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(0.5, 2.36, z), Vector3(0, 0, -90)), 8, 0.36, 0.36, 0.12)
	_paint(KilnMesh.HAMMER, KilnMesh.STEEL)
	var palm := Vector3(0.6, 2.36, z)
	for i in 4:
		var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, PI / 4 + i * PI / 2)
		var bend := palm + Vector3(0.4, 0, 0) + around * 0.5
		_mesh.beam(palm + around * 0.15, bend, Vector2(0.15, 0.15))
		_mesh.beam(bend, palm + Vector3(1.05, 0, 0) + around * 0.22, Vector2(0.15, 0.15), Vector2.ZERO)
	_paint(KilnMesh.HAMMER, KilnMesh.EYES)
	var middle := palm + Vector3(0.52, 0, 0)
	_mesh.prism(LowPoly.at(middle), 6, 0.26, 0.0, 0.3)
	_mesh.prism(LowPoly.at(middle - Vector3(0, 0.3, 0)), 6, 0.0, 0.26, 0.3)
