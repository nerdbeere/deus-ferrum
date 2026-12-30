class_name BarrowMesh
## The commander "Barrow, the Wreck Eater": a six-legged scrapper that grinds up the fallen
## and carries them in the hopper on its back, with a scrap mortar on its right, a crusher
## claw on its left and a crane like a scorpion's tail. It faces +X, and +Z is its right.
## Parts and paints are those of `KilnMesh`.

const HIP := 1.5 * KilnMesh.SIZE
const STRIDE := 1.1
## Scrap that grows with the load.
const HEAP := 5.0
## Its load is no heat, so it does not glow at the seams.
const COLD_IRON := 6.0

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			_leg(side, i)
	_hull()
	_maw()
	_hopper()
	_crane()
	_mortar()
	_claw()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


## Three legs move at a time: two on one side and the middle one on the other.
static func _leg(side: float, i: int) -> void:
	var motion := side if i % 2 == 0 else -side
	var along := 1.0 - i
	var hip := Vector3(along * 0.72, 1.35, side * 0.75)
	var knee := Vector3(along * 1.12, 1.95, side * 1.5)
	var foot := Vector3(along * 1.5, 0.04, side * 1.95)
	var ankle := knee.lerp(foot, 0.6)
	_paint(motion, COLD_IRON)
	_mesh.beam(hip, knee, Vector2(0.36, 0.34), Vector2(0.8, 0.8))
	_mesh.beam(knee, ankle, Vector2(0.34, 0.32), Vector2(0.75, 0.75))
	_paint(motion, KilnMesh.STEEL)
	_mesh.beam(ankle + Vector3(0, 0.12, 0), foot, Vector2(0.34, 0.32), Vector2(0.12, 0.12))
	_paint(motion, KilnMesh.BRASS)
	_mesh.beam(ankle + Vector3(0, 0.16, 0), ankle, Vector2(0.38, 0.36))
	_paint(motion, KilnMesh.TEAM)
	_mesh.beam(hip.lerp(knee, 0.35) + Vector3(0, 0.16, 0), knee + Vector3(0, 0.2, side * 0.08), Vector2(0.46, 0.3), Vector2(0.8, 0.8))
	_mesh.beam(knee + Vector3(0, 0.22, side * 0.02), knee.lerp(foot, 0.42) + Vector3(0, 0, side * 0.18), Vector2(0.44, 0.22), Vector2(0.5, 0.7))


static func _hull() -> void:
	_paint(KilnMesh.BODY, COLD_IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.0, 0)), 8, 0.75, 1.15, 0.45)
	_paint(KilnMesh.BODY, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 1.45, 0)), 8, 1.22, 1.22, 0.12)
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.55, 0)), 8, 1.1, 1.3, 0.4)
	# Shell plates that overlap towards the back.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(0.68, 2.12, 0), Vector3(0, 0, -16)), Vector3(1.15, 0.42, 2.0), Vector2(0.75, 0.75))
	for side: float in [-1.0, 1.0]:
		_mesh.box(LowPoly.at(Vector3(-0.35, 2.05, side * 1.08), Vector3(side * 24, 0, 0)), Vector3(1.7, 0.6, 0.34), Vector2(0.8, 0.8))
		_paint(KilnMesh.UPPER, KilnMesh.STEEL)
		for x: float in [-0.9, -0.35, 0.2]:
			_mesh.beam(Vector3(x, 2.2, side * 1.05), Vector3(x - 0.25, 2.85, side * 1.5), Vector2(0.24, 0.24), Vector2.ZERO)
		_paint(KilnMesh.UPPER, KilnMesh.TEAM)


static func _maw() -> void:
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.box(LowPoly.at(Vector3(1.32, 1.72, 0)), Vector3(0.7, 0.66, 1.1), Vector2(0.8, 0.85))
	# Glowing throat between two rows of teeth.
	_paint(KilnMesh.UPPER, KilnMesh.FIRE)
	_mesh.box(LowPoly.at(Vector3(1.65, 1.62, 0)), Vector3(0.1, 0.26, 0.8))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.box(LowPoly.at(Vector3(1.66, 1.84, 0)), Vector3(0.24, 0.12, 1.06))
	_mesh.box(LowPoly.at(Vector3(1.7, 1.4, 0)), Vector3(0.36, 0.14, 1.0))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	for i in 5:
		var z := (i - 2) * 0.2
		_mesh.beam(Vector3(1.74, 1.8, z), Vector3(1.8, 1.54, z), Vector2(0.13, 0.15), Vector2.ZERO)
		if i < 4:
			_mesh.beam(Vector3(1.82, 1.44, z + 0.1), Vector3(1.8, 1.7, z + 0.1), Vector2(0.13, 0.15), Vector2.ZERO)
	# Two big eyes and two small ones.
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.box(LowPoly.at(Vector3(1.56, 1.99, side * 0.3), Vector3(0, 0, 20)), Vector3(0.14, 0.12, 0.22))
		_mesh.box(LowPoly.at(Vector3(1.48, 2.02, side * 0.56), Vector3(0, 0, 20)), Vector3(0.12, 0.09, 0.12))


## Open bin full of what is left of others.
static func _hopper() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.box(LowPoly.at(Vector3(-0.5, 2.32, 0)), Vector3(1.35, 0.75, 1.4), Vector2(1.15, 1.15))
	# Dark inside, as long as it is empty.
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.box(LowPoly.at(Vector3(-0.5, 2.69, 0)), Vector3(1.5, 0.03, 1.52))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	for side: float in [-1.0, 1.0]:
		_mesh.box(LowPoly.at(Vector3(-0.5, 2.7, side * 0.8)), Vector3(1.72, 0.14, 0.14))
		_mesh.box(LowPoly.at(Vector3(-0.5 + side * 0.79, 2.7, 0)), Vector3(0.14, 0.14, 1.7))
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i in 13:
		var place := Vector3(random.randf_range(-0.98, 0.0), random.randf_range(2.66, 2.8), random.randf_range(-0.55, 0.55))
		place.y += 0.32 * (1.0 - Vector2(place.x + 0.5, place.z).length() / 0.8)
		var turn := Vector3(random.randf_range(-40, 40), random.randf_range(0, 180), random.randf_range(-40, 40))
		_paint(HEAP, COLD_IRON if i % 3 == 0 else KilnMesh.STEEL)
		_mesh.box(LowPoly.at(place, turn), Vector3(random.randf_range(0.25, 0.55), random.randf_range(0.14, 0.32), random.randf_range(0.2, 0.42)), Vector2(0.8, 0.7))
	# A gun barrel, a wheel and a leg still stick out.
	_paint(HEAP, COLD_IRON)
	_mesh.beam(Vector3(-0.6, 2.8, -0.25), Vector3(-0.95, 3.6, -0.75), Vector2(0.17, 0.17))
	_mesh.beam(Vector3(-0.93, 3.55, -0.72), Vector3(-1.0, 3.72, -0.83), Vector2(0.25, 0.25))
	_mesh.prism(LowPoly.at(Vector3(-0.2, 2.95, -0.4), Vector3(65, 25, 0)), 8, 0.32, 0.32, 0.18)
	_paint(HEAP, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(-0.2, 2.95, -0.4), Vector3(65, 25, 0)), 6, 0.13, 0.13, 0.24)


static func _crane() -> void:
	var points: Array[Vector3] = [
		Vector3(-1.2, 2.2, 0.15), Vector3(-1.95, 3.1, 0.12), Vector3(-1.85, 4.15, 0.08),
		Vector3(-1.05, 4.8, 0.04), Vector3(-0.15, 4.75, 0),
	]
	for i in 4:
		var width := 0.42 - i * 0.05
		_paint(KilnMesh.UPPER, COLD_IRON)
		_mesh.beam(points[i], points[i + 1], Vector2(width, width), Vector2(0.85, 0.85))
		_paint(KilnMesh.UPPER, KilnMesh.TEAM)
		var outward := (points[i + 1] - points[i]).normalized().cross(Vector3.FORWARD) * width * 0.5
		_mesh.beam(points[i].lerp(points[i + 1], 0.15) + outward, points[i].lerp(points[i + 1], 0.9) + outward, Vector2(0.16, width * 1.15), Vector2(0.6, 0.8))
		_paint(KilnMesh.UPPER, KilnMesh.BRASS)
		_mesh.joint(points[i + 1], width * 0.56, width * 1.2)
	# Grabber with its latest find.
	var hand := points[4] + Vector3(0.05, -0.3, 0)
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.beam(points[4], hand, Vector2(0.2, 0.2), Vector2(1.6, 1.6))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	for i in 3:
		var around := Vector3(1, 0, 0).rotated(Vector3.UP, i * TAU / 3)
		var bend := hand + around * 0.42 + Vector3(0, -0.28, 0)
		_mesh.beam(hand, bend, Vector2(0.14, 0.14))
		_mesh.beam(bend, hand + around * 0.16 + Vector3(0, -0.78, 0), Vector2(0.14, 0.14), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.box(LowPoly.at(hand + Vector3(0, -0.36, 0), Vector3(20, 30, 15)), Vector3(0.36, 0.3, 0.32))


static func _mortar() -> void:
	var root := Vector3(0.0, 2.42, 1.12)
	var direction := Vector3(0.87, 0.5, 0)
	_paint(KilnMesh.UPPER, COLD_IRON)
	_mesh.box(LowPoly.at(Vector3(0.05, 2.2, 1.12)), Vector3(0.8, 0.5, 0.55), Vector2(0.7, 0.9))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.joint(root, 0.26, 0.84)
	# `beam` makes square tubes, so the barrel is made of prisms.
	var tilt := Vector3(0, 0, -60)
	_paint(KilnMesh.CANNON, COLD_IRON)
	_mesh.prism(LowPoly.at(root - direction * 0.45, tilt), 8, 0.32, 0.4, 0.8)
	_mesh.prism(LowPoly.at(root + direction * 0.35, tilt), 8, 0.34, 0.38, 1.05)
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(root + direction * 0.28, tilt), 8, 0.45, 0.45, 0.14)
	_mesh.prism(LowPoly.at(root + direction * 0.85, tilt), 8, 0.42, 0.42, 0.1)
	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	_mesh.prism(LowPoly.at(root + direction * 1.3, tilt), 8, 0.4, 0.5, 0.24)
	_paint(KilnMesh.CANNON, KilnMesh.FIRE)
	_mesh.prism(LowPoly.at(root + direction * 1.52, tilt), 8, 0.36, 0.34, 0.05)


static func _claw() -> void:
	var shoulder := Vector3(0.55, 2.1, -1.1)
	var elbow := Vector3(0.95, 2.5, -1.75)
	var wrist := Vector3(1.6, 2.0, -1.65)
	_paint(KilnMesh.HAMMER, COLD_IRON)
	_mesh.beam(shoulder, elbow, Vector2(0.42, 0.42), Vector2(0.9, 0.9))
	_mesh.beam(elbow, wrist, Vector2(0.4, 0.4))
	_paint(KilnMesh.HAMMER, KilnMesh.BRASS)
	_mesh.joint(elbow, 0.3, 0.56)
	_mesh.beam(wrist + Vector3(-0.12, 0.08, 0), wrist + Vector3(0.05, -0.03, 0), Vector2(0.58, 0.62))
	# Palm and two heavy jaws, one above the other.
	_paint(KilnMesh.HAMMER, KilnMesh.TEAM)
	_mesh.beam(wrist, wrist + Vector3(0.62, 0.02, 0), Vector2(0.6, 0.56), Vector2(1.45, 1.1))
	_paint(KilnMesh.HAMMER, KilnMesh.STEEL)
	var upper := wrist + Vector3(1.2, 0.5, 0)
	var lower := wrist + Vector3(1.1, -0.48, 0)
	_mesh.beam(wrist + Vector3(0.5, 0.24, 0), upper, Vector2(0.42, 0.42), Vector2(0.95, 0.9))
	_mesh.beam(upper - Vector3(0.1, -0.02, 0), wrist + Vector3(1.85, -0.02, 0), Vector2(0.42, 0.38), Vector2(0.1, 0.4))
	_mesh.beam(wrist + Vector3(0.5, -0.24, 0), lower, Vector2(0.34, 0.36), Vector2(0.95, 0.9))
	_mesh.beam(lower - Vector3(0.1, 0.02, 0), wrist + Vector3(1.7, -0.12, 0), Vector2(0.34, 0.32), Vector2(0.1, 0.4))
	_paint(KilnMesh.HAMMER, KilnMesh.BRASS)
	for x: float in [0.75, 1.0]:
		_mesh.beam(wrist + Vector3(x, 0.2, 0), wrist + Vector3(x + 0.05, -0.02, 0), Vector2(0.18, 0.26), Vector2.ZERO)
		_mesh.beam(wrist + Vector3(x, -0.28, 0), wrist + Vector3(x + 0.05, -0.08, 0), Vector2(0.18, 0.24), Vector2.ZERO)
