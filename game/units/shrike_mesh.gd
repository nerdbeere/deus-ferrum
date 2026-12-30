class_name ShrikeMesh
## The commander "Shrike, the Impaler": a lean raptor that stalks giants and commanders,
## with a rail lance on its right, a hooked talon on its left and cloaking vanes folded
## on its back. It faces +X, and +Z is its right.
## Parts and paints are those of `KilnMesh`.

const HIP := 2.3 * KilnMesh.SIZE
const STRIDE := 1.1

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * KilnMesh.SIZE), Vector3.ZERO)
	_torso()
	_head()
	for side: float in [-1.0, 1.0]:
		_leg(side)
		_shoulder(side)
		_vanes(side)
	_lance()
	_talon()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


static func _leg(side: float) -> void:
	var motion := KilnMesh.LEFT_LEG if side < 0.0 else KilnMesh.RIGHT_LEG
	var hip := Vector3(-0.1, 2.25, side * 0.5)
	var knee := Vector3(0.55, 1.62, side * 0.62)
	var hock := Vector3(-0.5, 0.88, side * 0.66)
	var foot := Vector3(0.0, 0.16, side * 0.68)
	_paint(motion, KilnMesh.IRON)
	_mesh.beam(hip, knee, Vector2(0.44, 0.36), Vector2(0.7, 0.8))
	_mesh.beam(knee, hock, Vector2(0.3, 0.26), Vector2(0.7, 0.8))
	_mesh.beam(hock, foot, Vector2(0.24, 0.24), Vector2(0.9, 1.1))
	# Thigh and shin plates, drawn out into a spur at the hock.
	_paint(motion, KilnMesh.TEAM)
	_mesh.beam(hip + Vector3(0.08, 0.16, side * 0.12), knee + Vector3(0.14, 0.1, side * 0.06), Vector2(0.4, 0.34), Vector2(0.55, 0.8))
	_paint(motion, KilnMesh.STEEL)
	_mesh.beam(knee + Vector3(0.1, -0.1, 0), hock + Vector3(0.1, -0.06, 0), Vector2(0.22, 0.36), Vector2(0.6, 0.6))
	_mesh.beam(hock + Vector3(0.05, -0.02, 0), hock + Vector3(-0.5, 0.36, 0), Vector2(0.22, 0.2), Vector2.ZERO)
	_paint(motion, KilnMesh.BRASS)
	_mesh.joint(knee, 0.17, 0.4)
	_mesh.joint(hock, 0.15, 0.34)
	# Talons.
	_paint(motion, KilnMesh.IRON)
	_mesh.box(LowPoly.at(foot), Vector3(0.42, 0.3, 0.4), Vector2(0.6, 0.7))
	_paint(motion, KilnMesh.STEEL)
	for spread: float in [-0.34, 0.0, 0.34]:
		var reach := 0.8 - absf(spread) * 0.5
		var knuckle := foot + Vector3(reach * 0.55, 0.08, spread * 0.6)
		_mesh.beam(foot, knuckle, Vector2(0.2, 0.18), Vector2(0.9, 0.9))
		_mesh.beam(knuckle, foot + Vector3(reach, -0.15, spread), Vector2(0.18, 0.16), Vector2.ZERO)
	_mesh.beam(foot, foot + Vector3(-0.5, -0.13, 0), Vector2(0.2, 0.18), Vector2.ZERO)


static func _torso() -> void:
	_paint(KilnMesh.BODY, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(-0.1, 2.28, 0)), Vector3(0.6, 0.42, 0.72), Vector2(0.8, 0.7))
	_paint(KilnMesh.BODY, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.12, 2.5, 0), Vector3(0.34, 1.85, 0), Vector2(0.14, 0.42), Vector2(0.6, 0.3))
	# Tail that balances the lance.
	_paint(KilnMesh.BODY, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.3, 2.3, 0), Vector3(-0.95, 2.12, 0), Vector2(0.26, 0.34), Vector2(0.7, 0.7))
	_paint(KilnMesh.BODY, KilnMesh.STEEL)
	_mesh.beam(Vector3(-0.85, 2.15, 0), Vector3(-1.75, 2.3, 0), Vector2(0.14, 0.42), Vector2.ZERO)

	# Narrow waist under a deep, keeled chest.
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.prism(LowPoly.at(Vector3(-0.08, 2.46, 0)), 6, 0.33, 0.33, 0.1)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.prism(LowPoly.at(Vector3(-0.08, 2.5, 0)), 6, 0.26, 0.34, 0.4)
	_mesh.box(LowPoly.at(Vector3(0.05, 3.2, 0), Vector3(0, 0, -10)), Vector3(0.75, 0.85, 0.75), Vector2(1.45, 1.75))
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.38, 2.72, side * 0.13), Vector3(0.68, 3.58, side * 0.34), Vector2(0.3, 0.26), Vector2(1.3, 2.1), side * -18)
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.48, 2.62, 0), Vector3(0.94, 3.5, 0), Vector2(0.2, 0.12), Vector2(1.3, 1.2))
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.67, 2.98, side * 0.14), Vector3(0.88, 3.38, side * 0.42), Vector2(0.08, 0.07))
	# Collar and spine.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.box(LowPoly.at(Vector3(0.0, 3.68, 0), Vector3(0, 0, -10)), Vector3(1.0, 0.2, 1.15), Vector2(0.65, 0.6))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(-0.32, 2.75, 0), Vector3(-0.58, 3.65, 0), Vector2(0.24, 0.3), Vector2(1.2, 1.3))


static func _head() -> void:
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0.25, 3.62, 0), Vector3(0.66, 4.02, 0), Vector2(0.36, 0.34), Vector2(0.8, 0.8))
	# Dark mask with a hooked beak.
	_mesh.box(LowPoly.at(Vector3(0.78, 4.12, 0), Vector3(0, 0, -8)), Vector3(0.74, 0.36, 0.56), Vector2(0.8, 0.8))
	_paint(KilnMesh.UPPER, KilnMesh.STEEL)
	_mesh.beam(Vector3(1.05, 4.1, 0), Vector3(1.5, 4.02, 0), Vector2(0.28, 0.38), Vector2(0.7, 0.5))
	_mesh.beam(Vector3(1.44, 4.06, 0), Vector3(1.68, 3.74, 0), Vector2(0.2, 0.19), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.68, 4.27, side * 0.27), Vector3(1.16, 4.1, side * 0.21), Vector2(0.1, 0.08), Vector2(0.5, 1))
	# Brow that runs back into a crest.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(1.3, 4.18, 0), Vector3(0.55, 4.4, 0), Vector2(0.12, 0.26), Vector2(1.6, 2.0))
	_mesh.beam(Vector3(0.62, 4.36, 0), Vector3(-0.45, 4.86, 0), Vector2(0.3, 0.16), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		_mesh.beam(Vector3(0.62, 4.3, side * 0.2), Vector3(-0.2, 4.55, side * 0.48), Vector2(0.24, 0.12), Vector2.ZERO)


static func _shoulder(side: float) -> void:
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(0, 3.4, side * 0.5), Vector3(-0.05, 3.36, side * 1.3), Vector2(0.42, 0.4), Vector2(0.8, 0.8))
	# Pauldron that ends in a raised point.
	_paint(KilnMesh.UPPER, KilnMesh.TEAM)
	_mesh.beam(Vector3(0.05, 3.62, side * 0.72), Vector3(-0.1, 3.66, side * 1.4), Vector2(1.0, 0.34), Vector2(0.75, 0.9))
	_mesh.beam(Vector3(-0.1, 3.66, side * 1.38), Vector3(-0.42, 4.02, side * 1.95), Vector2(0.75, 0.3), Vector2.ZERO)
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.beam(Vector3(0.05, 3.45, side * 0.76), Vector3(-0.1, 3.47, side * 1.48), Vector2(1.08, 0.09), Vector2(0.75, 1))


## Folded like feathers. They bend light around it when it cloaks.
static func _vanes(side: float) -> void:
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.beam(Vector3(-0.5, 2.95, side * 0.3), Vector3(-0.62, 3.7, side * 0.38), Vector2(0.24, 0.22))
	var tips: Array[Vector3] = [
		Vector3(-1.55, 5.35, 0.95), Vector3(-2.1, 4.65, 1.35), Vector3(-2.2, 3.85, 1.55), Vector3(-1.95, 3.1, 1.5),
	]
	for i in tips.size():
		var root := Vector3(-0.6, 3.66 - i * 0.19, side * (0.4 + i * 0.03))
		var tip := tips[i] * Vector3(1, 1, side)
		var bend := root.lerp(tip, 0.55) + Vector3(-0.12, 0.05, side * 0.14)
		var roll := side * 40.0
		_paint(KilnMesh.UPPER, KilnMesh.TEAM if i % 2 == 0 else KilnMesh.STEEL)
		_mesh.beam(root, bend, Vector2(0.2, 0.07), Vector2(1.9, 1), roll)
		_mesh.beam(bend.lerp(root, 0.08), tip, Vector2(0.38, 0.07), Vector2(0, 1), roll)
		_paint(KilnMesh.UPPER, KilnMesh.EYES)
		_mesh.beam(root.lerp(bend, 0.35), bend.lerp(tip, 0.3), Vector2(0.05, 0.12), Vector2.ONE, roll)


static func _lance() -> void:
	var z := 1.42
	var forward := Vector3(0, 0, -90)
	var elbow := Vector3(-0.5, 2.78, z)
	_paint(KilnMesh.UPPER, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.05, 3.36, 1.24), elbow, Vector2(0.3, 0.3), Vector2(0.8, 0.8))
	_mesh.beam(elbow, Vector3(0.1, 2.6, z), Vector2(0.28, 0.28))
	_paint(KilnMesh.UPPER, KilnMesh.BRASS)
	_mesh.joint(elbow, 0.2, 0.38)

	_paint(KilnMesh.CANNON, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.2, 2.5, z)), Vector3(1.3, 0.46, 0.36), Vector2(0.85, 0.7))
	_mesh.beam(Vector3(-0.4, 2.48, z), Vector3(-1.0, 2.4, z), Vector2(0.34, 0.26), Vector2(0.6, 0.8))
	# Two rails with the charge between them.
	_paint(KilnMesh.CANNON, KilnMesh.STEEL)
	_mesh.beam(Vector3(0.7, 2.64, z), Vector3(3.1, 2.6, z), Vector2(0.13, 0.2), Vector2(0.7, 0.6))
	_mesh.beam(Vector3(0.7, 2.36, z), Vector3(2.75, 2.4, z), Vector2(0.15, 0.2), Vector2(0.7, 0.6))
	_paint(KilnMesh.CANNON, KilnMesh.EYES)
	_mesh.beam(Vector3(0.75, 2.5, z), Vector3(2.7, 2.5, z), Vector2(0.09, 0.07))
	_mesh.box(LowPoly.at(Vector3(0.42, 2.81, z)), Vector3(0.08, 0.11, 0.11))
	_paint(KilnMesh.CANNON, KilnMesh.BRASS)
	for x: float in [0.85, 1.35, 1.85]:
		_mesh.prism(LowPoly.at(Vector3(x, 2.5, z), forward), 6, 0.27, 0.25, 0.11)
	_paint(KilnMesh.CANNON, KilnMesh.IRON)
	_mesh.box(LowPoly.at(Vector3(0.16, 2.8, z)), Vector3(0.48, 0.18, 0.18))
	_paint(KilnMesh.CANNON, KilnMesh.TEAM)
	_mesh.beam(Vector3(-0.45, 2.56, z + 0.2), Vector3(0.95, 2.52, z + 0.18), Vector2(0.44, 0.12), Vector2(0.45, 1))


static func _talon() -> void:
	var z := -1.42
	var elbow := Vector3(-0.42, 2.74, z)
	var wrist := Vector3(0.35, 2.4, z)
	_paint(KilnMesh.HAMMER, KilnMesh.IRON)
	_mesh.beam(Vector3(-0.05, 3.36, -1.24), elbow, Vector2(0.3, 0.3), Vector2(0.8, 0.8))
	_mesh.beam(elbow, wrist, Vector2(0.32, 0.32), Vector2(0.9, 0.9))
	_paint(KilnMesh.HAMMER, KilnMesh.BRASS)
	_mesh.joint(elbow, 0.2, 0.38)
	_mesh.beam(wrist - Vector3(0.1, -0.05, 0), wrist + Vector3(0.05, -0.02, 0), Vector2(0.46, 0.44))
	_paint(KilnMesh.HAMMER, KilnMesh.TEAM)
	_mesh.beam(elbow + Vector3(-0.2, 0.2, -0.12), wrist + Vector3(0.05, 0.16, -0.1), Vector2(0.2, 0.42), Vector2(0.8, 0.75))
	# Hooked blade with a glowing edge, and a shorter claw under it.
	var bend := Vector3(1.35, 2.42, z)
	_paint(KilnMesh.HAMMER, KilnMesh.STEEL)
	_mesh.beam(wrist, bend, Vector2(0.34, 0.13), Vector2(1.1, 0.9))
	_mesh.beam(bend - Vector3(0.06, 0, 0), Vector3(2.15, 1.7, z), Vector2(0.37, 0.12), Vector2.ZERO)
	_mesh.beam(wrist + Vector3(0, -0.12, 0), Vector3(1.1, 1.75, z), Vector2(0.24, 0.12), Vector2.ZERO)
	_paint(KilnMesh.HAMMER, KilnMesh.EYES)
	_mesh.beam(wrist + Vector3(0.1, 0.17, 0), bend + Vector3(0.04, 0.2, 0), Vector2(0.05, 0.06))
	_mesh.beam(bend + Vector3(0.04, 0.2, 0), Vector3(2.12, 1.76, z), Vector2(0.05, 0.06))
