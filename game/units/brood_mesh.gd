class_name BroodMesh
## The commander "Brood, the Machine Mother": a low, broad crawler on eight thin legs that
## carries a row of glowing brood chambers on its back. It faces +X, and +Z is its right.
## Parts and paints are those of `KilnMesh`.

const HIP := 1.3 * KilnMesh.SIZE
const STRIDE := 1.1
const DRONE_STRIDE := 0.0

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_leg(side, i)
	_thorax()
	_head()
	_chambers()
	_needle()
	_nurse()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


static func _leg(side: float, i: int) -> void:
	var motion := side if i % 2 == 0 else -side
	var spread: float = [1.15, 0.45, -0.35, -1.1][i]
	var hip := Vector3(spread * 0.45, 1.25, side * 0.5)
	var knee := Vector3(spread * 1.15, 2.05, side * (1.4 - absf(spread) * 0.2))
	var foot := Vector3(spread * 1.75, 0.02, side * (2.1 - absf(spread) * 0.25))
	_paint(motion, KilnMesh.IRON)
	_mesh.beam(hip, knee, Vector2(0.24, 0.24), Vector2(0.8, 0.8))
	_paint(motion, KilnMesh.TEAM)
	_mesh.beam(hip.lerp(knee, 0.3) + Vector3(0, 0.12, 0), knee + Vector3(0, 0.12, 0), Vector2(0.26, 0.2), Vector2(0.9, 0.8))
	_paint(motion, KilnMesh.STEEL)
	_mesh.beam(knee + Vector3(0, 0.12, 0), foot, Vector2(0.24, 0.22), Vector2(0.1, 0.1))
	_paint(motion, KilnMesh.BRASS)
	_mesh.joint(knee, 0.16, 0.3)


static func _thorax() -> void:
	_paint(KilnMesh.BODY, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.1, 1.0, 0)), Vector3(1.5, 0.55, 1.0), Vector2(0.85, 0.85))
	_paint(KilnMesh.BODY, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 1.5, 0)), 8, 0.62, 0.62, 0.12)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.35, 1.6, 0)), Vector3(1.1, 0.6, 1.1), Vector2(0.8, 0.7))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.95, 1.95, 0), Vector3(-0.2, 2.42, 0), Vector2(0.24, 0.95), Vector2(0.8, 0.9))


## A veiled mask above two mandibles.
static func _head() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0.75, 1.75, 0), Vector3(1.15, 2.1, 0), Vector2(0.4, 0.4), Vector2(0.9, 0.9))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(1.25, 2.62, 0), Vector3(1.5, 1.72, 0), Vector2(0.3, 0.54), Vector2(0.5, 0.25))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(1.47, 2.28, side * 0.06), Vector3(1.4, 2.42, side * 0.22), Vector2(0.09, 0.09))
		_mesh.beam(Vector3(1.5, 2.1, side * 0.06), Vector3(1.47, 2.15, side * 0.16), Vector2(0.07, 0.07))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(1.42, 2.6, 0), Vector3(0.5, 2.95, 0), Vector2(0.18, 0.62), Vector2(0.8, 1.3))
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(1.2, 2.66, side * 0.28), Vector3(0.72, 3.3, side * 0.62), Vector2(0.2, 0.14), Vector2.ZERO)
		_paint(KilnMesh.UPPER, KilnMesh.STEEL)
		_mesh.beam(Vector3(1.2, 1.72, side * 0.26), Vector3(1.75, 1.45, side * 0.4), Vector2(0.2, 0.16), Vector2(0.8, 0.8))
		_mesh.beam(Vector3(1.75, 1.45, side * 0.4), Vector3(2.05, 1.3, side * 0.08), Vector2(0.16, 0.14), Vector2.ZERO)
		_paint(KilnMesh.UPPER, KilnMesh.TEAM)


## Swollen, plated, and lit from within.
static func _chambers() -> void:
	var sizes: Array[float] = [0.78, 0.95, 0.72]
	var places: Array[Vector3] = [Vector3(-0.35, 2.15, 0), Vector3(-1.2, 2.4, 0), Vector3(-2.05, 2.25, 0)]
	for i in 3:
		var place := LowPoly.at(places[i], Vector3(0, 0, 90 + (i - 1) * 14))
		var size := sizes[i]
		_paint(KilnMesh.UPPER, KilnMesh.EYES)
		_mesh.prism(place * LowPoly.at(Vector3(0, -0.3, 0)), 8, size * 0.88, size * 0.88, 0.6)
		_paint(KilnMesh.UPPER, KilnMesh.IRON)
		_mesh.prism(place * LowPoly.at(Vector3(0, 0.22, 0)), 8, size, size * 0.7, 0.26)
		_mesh.prism(place * LowPoly.at(Vector3(0, -0.48, 0)), 8, size * 0.7, size, 0.26)
		for k in 8:
			var rib := place * LowPoly.at(Vector3.ZERO, Vector3(0, k * 45.0, 0))
			_mesh.box(rib * LowPoly.at(Vector3(size * 0.9, -0.3, 0)), Vector3(0.14, 0.6, 0.16))
		_paint(KilnMesh.UPPER, KilnMesh.TEAM)
		_mesh.beam(places[i] + Vector3(0.4, size + 0.02, 0), places[i] + Vector3(-0.42, size + 0.1, 0), Vector2(0.2, 0.75), Vector2(0.8, 0.7))
		_paint(KilnMesh.UPPER, KilnMesh.STEEL)
		_mesh.beam(places[i] + Vector3(-0.1, size + 0.1, 0), places[i] + Vector3(-0.55, size + 0.75, 0), Vector2(0.26, 0.14), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(-2.4, 2.2, 0), Vector3(-3.0, 1.85, 0), Vector2(0.4, 0.4), Vector2.ZERO)


static func _needle() -> void:
	var z := 0.98
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0.5, 1.9, 0.5), Vector3(0.45, 2.15, z), Vector2(0.28, 0.28))
	_paint(KilnMesh.CANNON, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.05, 2.15, z), Vector3(0.95, 2.15, z), Vector2(0.36, 0.34), Vector2(0.8, 0.8))
	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.9, 2.15, z), Vector3(2.1, 2.05, z), Vector2(0.18, 0.18), Vector2(0.4, 0.4))
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	for x: float in [0.98, 1.24]:
		_mesh.prism(LowPoly.at(Vector3(x, 2.14, z), Vector3(0, 0, -90)), 6, 0.18, 0.18, 0.09)
	_paint(KilnMesh.CANNON, KilnMesh.EYES)
	_mesh.beam(Vector3(2.0, 2.06, z), Vector3(2.3, 2.03, z), Vector2(0.1, 0.1), Vector2.ZERO)


## An arm that holds the next drone.
static func _nurse() -> void:
	var z := -0.98
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0.5, 1.9, -0.5), Vector3(0.45, 2.15, z), Vector2(0.28, 0.28))
	_paint(KilnMesh.HAMMER, KilnMesh.IRON)
	_mesh.beam(Vector3(0.4, 2.1, z), Vector3(1.1, 1.85, z), Vector2(0.24, 0.24), Vector2(0.8, 0.8))
	_paint(KilnMesh.HAMMER, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		var bend := Vector3(1.4, 1.85, z + side * 0.32)
		_mesh.beam(Vector3(1.08, 1.85, z), bend, Vector2(0.13, 0.13))
		_mesh.beam(bend, Vector3(1.85, 1.8, z + side * 0.2), Vector2(0.13, 0.13), Vector2.ZERO)
	_paint(KilnMesh.HAMMER, KilnMesh.EYES)
	_mesh.prism(LowPoly.at(Vector3(1.5, 1.85, z)), 6, 0.2, 0.0, 0.22)
	_mesh.prism(LowPoly.at(Vector3(1.5, 1.63, z)), 6, 0.0, 0.2, 0.22)


## Few faces, because there are many: a hovering dart between two blades.
static func drone() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(0.4, DRONE_STRIDE)
	_mesh.frame = Transform3D.IDENTITY
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.42, 0.72, 0), Vector3(0.62, 0.6, 0), Vector2(0.3, 0.4), Vector2(0.15, 0.1))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.05, 0.72, side * 0.14), Vector3(-0.55, 0.95, side * 0.72), Vector2(0.1, 0.34), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.beam(Vector3(-0.38, 0.72, 0), Vector3(-0.62, 0.74, 0), Vector2(0.2, 0.26), Vector2(0.4, 0.4))
	return _mesh.commit()
