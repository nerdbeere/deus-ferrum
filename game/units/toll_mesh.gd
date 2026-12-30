class_name TollMesh
## The commander "Toll, the Siege Bell": a bell tower on four pillar legs, with a long
## siege gun on its right and the anchor that holds it on its left. It faces +X, and +Z
## is its right. Parts and paints are those of `KilnMesh`.

const HIP := 1.45 * KilnMesh.SIZE
const STRIDE := 1.1
## Its charge is no heat, so it does not glow at the seams.
const COLD_IRON := 6.0

## Added to the parts, for `unit.gdshader`: they move when Toll digs in.
const DIGS := 10.0
## Spades that come down between the legs.
const SPADE := 7.0

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for along: float in [-1.0, 1.0]:
			_leg(side, along)
	_hull()
	_mask()
	_belfry()
	_gun()
	_anchor()
	for i in 4:
		_spade(i * 90.0)
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion + DIGS, color)


## Built as it stands in the ground.
static func _spade(degrees: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(degrees))
	_paint(SPADE, COLD_IRON)
	_mesh.beam(turn * Vector3(0.75, 1.35, 0), turn * Vector3(1.75, 0.75, 0), Vector2(0.3, 0.34), Vector2(0.9, 0.9))
	_paint(SPADE, KilnMesh.BRASS)
	_mesh.box(Transform3D(turn, turn * Vector3(1.75, 0.8, 0)), Vector3(0.4, 0.4, 0.5))
	_paint(SPADE, KilnMesh.STEEL)
	_mesh.beam(turn * Vector3(1.78, 0.95, 0), turn * Vector3(1.98, -0.35, 0), Vector2(0.26, 0.86), Vector2(0.5, 0.35))


## Like the piers of a bridge. Opposite corners move together.
static func _leg(side: float, along: float) -> void:
	var motion := side * along
	var hip := Vector3(along * 0.62, 1.5, side * 0.62)
	var knee := Vector3(along * 1.08, 1.2, side * 1.08)
	var foot := Vector3(along * 1.16, 0.0, side * 1.16)
	_paint(motion, COLD_IRON)
	_mesh.beam(hip, knee, Vector2(0.5, 0.5), Vector2(0.9, 0.9))
	_mesh.beam(knee + Vector3(0, 0.15, 0), foot + Vector3(0, 0.28, 0), Vector2(0.46, 0.46), Vector2(1.2, 1.2))
	_paint(motion, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(knee + Vector3(along * 0.06, -0.05, side * 0.06), Vector3(0, -45 * side * along, 0)), Vector3(0.66, 0.62, 0.6), Vector2(0.6, 0.6))
	_paint(motion, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(foot + Vector3(0, 0.26, 0)), 6, 0.36, 0.32, 0.12)
	_paint(motion, KilnMesh.STEEL)
	_mesh.prism(LowPoly.at(foot), 6, 0.52, 0.38, 0.28)
	_mesh.beam(knee + Vector3(along * 0.2, 0.42, side * 0.2), knee + Vector3(along * 0.42, 1.0, side * 0.42), Vector2(0.24, 0.24), Vector2.ZERO)


static func _hull() -> void:
	_paint(KilnMesh.BODY, COLD_IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.1, 0), Vector3(0, 22.5, 0)), 8, 0.6, 1.0, 0.5)
	_paint(KilnMesh.BODY, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 1.6, 0), Vector3(0, 22.5, 0)), 8, 1.04, 1.04, 0.14)
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.74, 0), Vector3(0, 22.5, 0)), 8, 0.98, 0.86, 0.62)
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	for i in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, 45.0 + i * 90.0, 0))
		_mesh.box(place * LowPoly.at(Vector3(0.88, 1.78, 0), Vector3(0, 0, 6)), Vector3(0.2, 0.62, 0.62), Vector2(0.7, 0.75))
	# Narrow lit windows, like those of a chapel.
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for degrees: float in [90.0, 180.0, 270.0]:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, degrees, 0))
		for z: float in [-0.17, 0.17]:
			_mesh.box(place * LowPoly.at(Vector3(0.88, 1.88, z)), Vector3(0.1, 0.38, 0.1))


## A hooded face under the bell.
static func _mask() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.86, 2.36, 0), Vector3(1.12, 1.55, 0), Vector2(0.3, 0.52), Vector2(0.6, 0.35))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(1.05, 2.12, side * 0.05), Vector3(1.0, 2.24, side * 0.24), Vector2(0.09, 0.09))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(1.18, 2.36, 0), Vector3(0.62, 2.62, 0), Vector2(0.2, 0.72), Vector2(1.0, 1.1))
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(1.08, 2.38, side * 0.32), Vector3(0.95, 1.8, side * 0.36), Vector2(0.22, 0.12), Vector2(0.4, 0.8))


## Four posts and a spire, with the bell hanging in between.
static func _belfry() -> void:
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.box(LowPoly.at(Vector3(-0.1, 2.34, 0)), Vector3(1.5, 0.18, 1.5), Vector2(0.95, 0.95))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_mesh.beam(Vector3(-0.1 + x * 0.6, 2.5, z * 0.6), Vector3(-0.1 + x * 0.56, 4.0, z * 0.56), Vector2(0.17, 0.17))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(-0.1, 4.0, 0)), Vector3(1.56, 0.26, 1.56), Vector2(0.84, 0.84))
	_mesh.box(LowPoly.at(Vector3(-0.1, 4.26, 0)), Vector3(1.16, 0.95, 1.16), Vector2(0.16, 0.16))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(-0.1, 5.1, 0), Vector3(-0.1, 5.85, 0), Vector2(0.16, 0.16), Vector2.ZERO)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_mesh.beam(Vector3(-0.1 + x * 0.68, 4.2, z * 0.68), Vector3(-0.1 + x * 0.74, 4.85, z * 0.74), Vector2(0.2, 0.2), Vector2.ZERO)
	# The bell, and its glowing clapper.
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(-0.1, 2.72, 0)), 10, 0.52, 0.46, 0.14)
	_mesh.prism(LowPoly.at(Vector3(-0.1, 2.86, 0)), 10, 0.44, 0.3, 0.6)
	_mesh.prism(LowPoly.at(Vector3(-0.1, 3.46, 0)), 10, 0.3, 0.12, 0.2)
	_mesh.beam(Vector3(-0.1, 3.62, 0), Vector3(-0.1, 4.02, 0), Vector2(0.14, 0.14))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.prism(LowPoly.at(Vector3(-0.1, 2.5, 0)), 6, 0.12, 0.2, 0.24)


static func _gun() -> void:
	var z := 1.28
	var forward := Vector3(0, 0, -78)
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.beam(Vector3(0, 2.1, 0.7), Vector3(0, 2.3, z), Vector2(0.5, 0.5))
	_paint(KilnMesh.CANNON, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.75, 2.2, z), Vector3(0.5, 2.46, z), Vector2(0.62, 0.62), Vector2(0.85, 0.85))
	_paint(KilnMesh.CANNON, COLD_IRON)
	_mesh.prism(LowPoly.at(Vector3(0.45, 2.44, z), forward), 8, 0.24, 0.17, 2.1)
	_mesh.beam(Vector3(-0.7, 2.2, z), Vector3(-1.2, 2.1, z), Vector2(0.44, 0.44), Vector2(0.6, 0.6))
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	for t: float in [0.1, 0.8, 1.4]:
		_mesh.prism(LowPoly.at(Vector3(0.45 + t * 0.978, 2.44 + t * 0.208, z), forward), 8, 0.28 - t * 0.02, 0.28 - t * 0.02, 0.12)
	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	_mesh.prism(LowPoly.at(Vector3(2.45, 2.865, z), forward), 8, 0.2, 0.32, 0.3)
	_paint(KilnMesh.CANNON, KilnMesh.EYES)
	_mesh.prism(LowPoly.at(Vector3(2.72, 2.925, z), forward), 8, 0.2, 0.2, 0.05)


static func _anchor() -> void:
	var z := -1.34
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.beam(Vector3(0, 2.1, -0.7), Vector3(0.05, 2.25, z), Vector2(0.46, 0.46))
	_paint(KilnMesh.HAMMER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(0.05, 2.0, z)), Vector3(0.7, 0.52, 0.5), Vector2(0.75, 0.8))
	_paint(KilnMesh.HAMMER, KilnMesh.BRASS)
	_mesh.joint(Vector3(0.35, 2.05, z), 0.22, 0.5)
	# Shank, crown and two flukes.
	_paint(KilnMesh.HAMMER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.35, 2.0, z), Vector3(1.25, 1.35, z), Vector2(0.18, 0.18))
	for side: float in [-1.0, 1.0]:
		var bend := Vector3(1.05, 1.0, z) if side < 0.0 else Vector3(1.6, 1.62, z)
		_mesh.beam(Vector3(1.25, 1.35, z), bend, Vector2(0.24, 0.2), Vector2(0.9, 0.9))
		var back := Vector3(-0.62, 0.12, 0) if side < 0.0 else Vector3(-0.2, 0.62, 0)
		_mesh.beam(bend, bend + back, Vector2(0.24, 0.24), Vector2.ZERO)
