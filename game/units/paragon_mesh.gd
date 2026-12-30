class_name ParagonMesh
## The commander "Paragon, the Standard Bearer": an upright knight that leads from behind
## its tower shield, with a scepter gun on its right, a banner on its back and a halo that
## strengthens the army around it. It faces +X, and +Z is its right.
## Parts and paints are those of `KilnMesh`.

const HIP := 1.95 * KilnMesh.SIZE
const STRIDE := 1.1

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	_torso()
	_head()
	_halo()
	for side: float in [-1.0, 1.0]:
		_leg(side)
		_shoulder(side)
	_cape()
	_banner()
	_shield()
	_scepter()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


static func _leg(side: float) -> void:
	var motion := KilnMesh.LEFT_LEG if side < 0.0 else KilnMesh.RIGHT_LEG
	var hip := Vector3(0.0, 1.95, side * 0.38)
	var knee := Vector3(0.12, 1.12, side * 0.44)
	var ankle := Vector3(-0.04, 0.25, side * 0.48)
	_paint(motion, KilnMesh.IRON)
	_mesh.beam(hip, knee, Vector2(0.4, 0.38), Vector2(0.8, 0.8))
	_mesh.beam(knee, ankle, Vector2(0.34, 0.32), Vector2(0.8, 0.8))
	_paint(motion, KilnMesh.TEAM)
	_mesh.beam(ankle + Vector3(0.14, 0.05, 0), knee + Vector3(0.14, -0.05, 0), Vector2(0.24, 0.36), Vector2(1.2, 1.3))
	_paint(motion, KilnMesh.BRASS)
	_mesh.beam(knee + Vector3(0.18, -0.16, 0), knee + Vector3(0.22, 0.3, 0), Vector2(0.24, 0.42), Vector2(0.5, 0.3))
	# Pointed boots.
	_paint(motion, KilnMesh.STEEL)
	_mesh.box(LowPoly.at(ankle + Vector3(0.06, -0.12, 0)), Vector3(0.62, 0.26, 0.44), Vector2(0.7, 0.8))
	_mesh.beam(ankle + Vector3(0.3, -0.13, 0), ankle + Vector3(0.85, -0.2, 0), Vector2(0.22, 0.42), Vector2(0.4, 0.1))


static func _torso() -> void:
	_paint(KilnMesh.BODY, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.8, 0)), 8, 0.5, 0.44, 0.45)
	# Long plates over the hips.
	for side: float in [-1.0, 1.0]:
		_paint(KilnMesh.BODY, KilnMesh.STEEL)
		_mesh.beam(Vector3(0.05, 2.18, side * 0.48), Vector3(0.05, 1.3, side * 0.86), Vector2(0.72, 0.12), Vector2(1.1, 1))
		_paint(KilnMesh.BODY, KilnMesh.BRASS)
		_mesh.beam(Vector3(0.05, 1.36, side * 0.84), Vector3(0.05, 1.24, side * 0.89), Vector2(0.84, 0.16))
	_paint(KilnMesh.BODY, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.48, 2.15, 0), Vector3(0.64, 0.95, 0), Vector2(0.1, 0.5), Vector2(1, 0.75))
	_paint(KilnMesh.BODY, KilnMesh.BRASS)
	_mesh.beam(Vector3(0.63, 1.0, 0), Vector3(0.66, 0.72, 0), Vector2(0.13, 0.42), Vector2(1, 0.05))
	_mesh.prism(LowPoly.at(Vector3(0, 2.16, 0)), 8, 0.53, 0.53, 0.13)

	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 2.25, 0)), 8, 0.42, 0.54, 0.5)
	# Breastplate with a glowing gem.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(0.04, 3.05, 0)), Vector3(0.85, 0.85, 1.0), Vector2(1.05, 1.4))
	_mesh.box(LowPoly.at(Vector3(0.0, 3.58, 0)), Vector3(0.84, 0.24, 1.36), Vector2(0.6, 0.5))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.5, 2.78, 0), Vector3(0.52, 3.38, side * 0.56), Vector2(0.12, 0.13))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.box(LowPoly.at(Vector3(0.52, 3.2, 0), Vector3(45, 0, 0)), Vector3(0.14, 0.26, 0.26))


static func _head() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(0.05, 3.6, 0)), 6, 0.24, 0.22, 0.25)
	# Closed helmet with a T-shaped visor.
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.box(LowPoly.at(Vector3(0.1, 4.06, 0)), Vector3(0.56, 0.6, 0.5), Vector2(0.85, 0.8))
	_mesh.beam(Vector3(0.34, 3.74, 0), Vector3(0.4, 4.0, 0), Vector2(0.14, 0.26), Vector2(1, 1.5))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.box(LowPoly.at(Vector3(0.37, 4.13, 0)), Vector3(0.08, 0.09, 0.4))
	_mesh.box(LowPoly.at(Vector3(0.44, 4.03, 0)), Vector3(0.08, 0.2, 0.07))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.box(LowPoly.at(Vector3(0.1, 4.3, 0)), Vector3(0.62, 0.11, 0.54))
	# Plume.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.34, 4.34, 0), Vector3(0.0, 4.72, 0), Vector2(0.3, 0.13), Vector2(1.3, 1))
	_mesh.beam(Vector3(0.06, 4.68, 0), Vector3(-0.6, 4.4, 0), Vector2(0.36, 0.13), Vector2(0.2, 1))


static func _halo() -> void:
	var place := LowPoly.at(Vector3(-0.42, 4.15, 0), Vector3(0, 0, 80))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.hoop(place, 0.82, Vector2(0.12, 0.12))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.hoop(place, 0.7, Vector2(0.07, 0.07))
	# Rays, left out where the collar is.
	for i in 7:
		var angle := deg_to_rad(-90.0 + i * 30.0)
		var outward := Vector3(-0.17 * cos(angle), cos(angle), sin(angle))
		var length := 0.52 if i % 2 == 1 else 0.3
		_paint(KilnMesh.UPPER, KilnMesh.BRASS)
		_mesh.beam(place.origin + outward * 0.84, place.origin + outward * (0.88 + length), Vector2(0.09, 0.17), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.35, 3.3, 0), Vector3(-0.42, 3.45, 0), Vector2(0.2, 0.3))


static func _shoulder(side: float) -> void:
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0, 3.28, side * 0.5), Vector3(0, 3.24, side * 1.1), Vector2(0.4, 0.4))
	# Three overlapping plates.
	for i in 3:
		var tilt := Vector3(side * (12 + i * 16), 0, 0)
		var place := Vector3(0, 3.56 - i * 0.2, side * (0.98 + i * 0.17))
		_paint(KilnMesh.UPPER, KilnMesh.BRASS if i == 1 else KilnMesh.TEAM)
		_mesh.box(LowPoly.at(place, tilt), Vector3(0.98 - i * 0.1, 0.24, 0.66 - i * 0.06), Vector2(0.75, 0.75))


static func _cape() -> void:
	for i in 5:
		var across := i - 2.0
		var top := Vector3(-0.46, 3.45, across * 0.27)
		var low := Vector3(-0.95 + absf(across) * 0.06, 1.75, across * 0.33)
		var hem := Vector3(-1.3 + absf(across) * 0.1, 0.62 + absf(across) * 0.14, across * 0.4)
		_paint(KilnMesh.UPPER, KilnMesh.TEAM if i % 2 == 0 else KilnMesh.IRON)
		_mesh.beam(top, low, Vector2(0.08, 0.3), Vector2(1, 1.2))
		_mesh.beam(low, hem, Vector2(0.08, 0.36), Vector2(1, 1.15))
		_paint(KilnMesh.UPPER, KilnMesh.BRASS)
		_mesh.beam(hem, hem + Vector3(-0.05, -0.14, 0), Vector2(0.1, 0.42), Vector2(1, 0.5))


static func _banner() -> void:
	var z := 1.2
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.4, 3.1, 0.4), Vector3(-0.72, 3.3, z), Vector2(0.2, 0.2))
	_mesh.beam(Vector3(-0.72, 2.6, z), Vector3(-0.85, 6.1, z), Vector2(0.12, 0.12), Vector2(0.8, 0.8))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.beam(Vector3(-0.84, 5.8, z - 0.62), Vector3(-0.84, 5.8, z + 0.62), Vector2(0.12, 0.12))
	_mesh.beam(Vector3(-0.85, 6.05, z), Vector3(-0.88, 6.65, z), Vector2(0.16, 0.26), Vector2.ZERO)
	# Swallow-tailed cloth, blown back a little.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.9, 5.76, z), Vector3(-1.0, 4.9, z), Vector2(0.06, 1.08))
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(-1.0, 4.92, z + side * 0.27), Vector3(-1.2, 4.2, z + side * 0.36), Vector2(0.06, 0.54), Vector2(1, 0.15))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.box(LowPoly.at(Vector3(-0.945, 5.32, z), Vector3(45, 0, 0)), Vector3(0.12, 0.38, 0.38))


static func _shield() -> void:
	var elbow := Vector3(-0.15, 2.5, -1.28)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0, 3.25, -1.12), elbow, Vector2(0.32, 0.32), Vector2(0.8, 0.8))
	_mesh.beam(elbow, Vector3(0.7, 2.4, -1.3), Vector2(0.3, 0.3))
	# Turned outward a little, so that it covers the flank.
	var whole := _mesh.frame
	_mesh.frame = whole * LowPoly.at(Vector3(0.8, 2.2, -1.32), Vector3(0, 16, 0))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.beam(Vector3(0, -0.45, 0), Vector3(0, 1.05, 0), Vector2(0.14, 1.36), Vector2(1, 1.08))
	_mesh.beam(Vector3(0, -0.45, 0), Vector3(0, -1.6, 0), Vector2(0.14, 1.36), Vector2(1, 0.08))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.08, -0.45, 0), Vector3(0.08, 0.92, 0), Vector2(0.16, 1.14), Vector2(1, 1.08))
	_mesh.beam(Vector3(0.08, -0.45, 0), Vector3(0.08, -1.36, 0), Vector2(0.16, 1.14), Vector2(1, 0.08))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.16, -1.2, 0), Vector3(0.18, 0.86, 0), Vector2(0.14, 0.12), Vector2(1, 1.8))
	_mesh.beam(Vector3(0.17, 0.18, -0.52), Vector3(0.17, 0.18, 0.52), Vector2(0.12, 0.16))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	_mesh.box(LowPoly.at(Vector3(0.24, 0.18, 0), Vector3(45, 0, 0)), Vector3(0.12, 0.32, 0.32))
	_mesh.frame = whole


static func _scepter() -> void:
	var z := 1.34
	var elbow := Vector3(-0.3, 2.5, z)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0, 3.25, 1.14), elbow, Vector2(0.32, 0.32), Vector2(0.8, 0.8))
	_mesh.beam(elbow, Vector3(0.45, 2.38, z), Vector2(0.3, 0.3))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(elbow + Vector3(-0.05, 0.1, 0.06), Vector3(0.35, 2.5, z + 0.05), Vector2(0.3, 0.4), Vector2(0.8, 0.8))

	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	_mesh.beam(Vector3(-0.7, 2.3, z), Vector3(1.8, 2.42, z), Vector2(0.15, 0.15))
	_paint(KilnMesh.CANNON, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.48, 2.36, z)), Vector3(0.36, 0.34, 0.32))
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	_mesh.beam(Vector3(-0.6, 2.3, z), Vector3(-1.05, 2.28, z), Vector2(0.24, 0.24), Vector2.ZERO)
	_mesh.beam(Vector3(1.4, 2.4, z), Vector3(1.75, 2.42, z), Vector2(0.2, 0.2), Vector2(1.9, 1.9))
	# A crystal held by four prongs.
	for i in 4:
		var around := Vector3(0, 0.26, 0).rotated(Vector3.RIGHT, i * PI / 2)
		var root := Vector3(1.7, 2.42, z) + around * 0.6
		var bend := Vector3(2.05, 2.43, z) + around * 1.25
		_mesh.beam(root, bend, Vector2(0.1, 0.1))
		_mesh.beam(bend, Vector3(2.6, 2.45, z) + around * 0.6, Vector2(0.1, 0.1), Vector2.ZERO)
	_paint(KilnMesh.CANNON, KilnMesh.EYES)
	_mesh.beam(Vector3(2.1, 2.43, z), Vector3(1.78, 2.43, z), Vector2(0.3, 0.3), Vector2(0.3, 0.3))
	_mesh.beam(Vector3(2.1, 2.43, z), Vector3(2.5, 2.44, z), Vector2(0.3, 0.3), Vector2.ZERO)
