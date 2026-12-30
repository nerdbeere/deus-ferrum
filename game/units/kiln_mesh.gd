class_name KilnMesh
## The commander "Kiln, the Walking Foundry": a furnace on legs, carrying an open crucible
## of molten metal between its shoulders, with a casting cannon
## on its right and a forge hammer on its left. It faces +X, and +Z is its right.

## Bigger than its footprint, so that it stands out in a crowd.
const SIZE := 1.2
const HIP := 1.75 * SIZE
const STRIDE := 1.1

# Which way a part moves, and what it is painted with; `unit.gdshader` reads these from UV.
const BODY := 0.0
const LEFT_LEG := -1.0
const RIGHT_LEG := 1.0
const UPPER := 2.0
const CANNON := 3.0
const HAMMER := 4.0

const IRON := 0.0
const TEAM := 1.0
const EYES := 2.0
const STEEL := 3.0
const BRASS := 4.0
const FIRE := 5.0

static var _mesh: LowPoly


static func build() -> ArrayMesh:
	_mesh = LowPoly.new()
	_mesh.uv2 = Vector2(HIP, STRIDE)
	_mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		_leg(side)
	_furnace()
	_head()
	for side: float in [-1.0, 1.0]:
		_shoulder(side)
		_chimney(side)
	_cannon()
	_hammer()
	return _mesh.commit()


static func _paint(motion: float, color: float) -> void:
	_mesh.uv = Vector2(motion, color)


static func _leg(side: float) -> void:
	var motion := LEFT_LEG if side < 0.0 else RIGHT_LEG
	var z := side * 0.62
	_paint(motion, IRON)
	_mesh.box(LowPoly.at(Vector3(0.05, 1.45, z), Vector3(0, 0, 18)), Vector3(0.5, 0.95, 0.46))
	_mesh.box(LowPoly.at(Vector3(-0.08, 0.72, z), Vector3(0, 0, -14)), Vector3(0.42, 0.9, 0.42))
	# Knee and shin plates.
	_paint(motion, TEAM)
	_mesh.box(LowPoly.at(Vector3(0.22, 1.12, z), Vector3(0, 0, 10)), Vector3(0.34, 0.5, 0.58), Vector2(0.6, 0.8))
	_paint(motion, STEEL)
	_mesh.box(LowPoly.at(Vector3(0.12, 0.62, z), Vector3(0, 0, -14)), Vector3(0.2, 0.6, 0.5), Vector2(0.7, 0.9))
	# Broad foot with a brass toe cap.
	_paint(motion, IRON)
	_mesh.box(LowPoly.at(Vector3(0.12, 0.17, z)), Vector3(1.15, 0.34, 0.7), Vector2(0.72, 0.8), Vector2(-0.1, 0))
	_paint(motion, BRASS)
	_mesh.box(LowPoly.at(Vector3(0.66, 0.15, z)), Vector3(0.28, 0.3, 0.74), Vector2(0.5, 0.85), Vector2(-0.07, 0))


static func _furnace() -> void:
	_paint(BODY, IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 1.62, 0)), 8, 0.62, 0.8, 0.4)
	_paint(BODY, BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 1.94, 0)), 8, 0.9, 0.9, 0.14)
	# Bellied kettle.
	_paint(UPPER, IRON)
	_mesh.prism(LowPoly.at(Vector3(0, 2.06, 0)), 8, 0.88, 1.12, 0.6)
	_mesh.prism(LowPoly.at(Vector3(0, 2.66, 0)), 8, 1.12, 0.98, 0.62)
	_paint(UPPER, BRASS)
	_mesh.prism(LowPoly.at(Vector3(0, 2.6, 0)), 8, 1.17, 1.17, 0.12)
	# Crucible of molten metal, open to the sky.
	_paint(UPPER, IRON)
	_mesh.prism(LowPoly.at(Vector3(-0.12, 3.2, 0)), 8, 0.86, 1.08, 0.42)
	_paint(UPPER, BRASS)
	for i in 8:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 8.0), Vector3(-0.12, 3.66, 0))
		_mesh.box(turn * LowPoly.at(Vector3(0.98, 0, 0)), Vector3(0.2, 0.18, 0.84))
	_paint(UPPER, FIRE)
	_mesh.prism(LowPoly.at(Vector3(-0.12, 3.6, 0)), 8, 0.96, 0.93, 0.05)
	_mesh.prism(LowPoly.at(Vector3(-0.3, 3.63, 0.2)), 5, 0.3, 0.12, 0.12)
	_mesh.prism(LowPoly.at(Vector3(0.12, 3.63, -0.3)), 5, 0.2, 0.08, 0.1)
	# Furnace door with its grate.
	_paint(UPPER, BRASS)
	_mesh.box(LowPoly.at(Vector3(1.02, 2.6, 0)), Vector3(0.24, 1.0, 1.04), Vector2(1, 0.8))
	_paint(UPPER, FIRE)
	for i in 4:
		var width := 0.78 - i * 0.05
		_mesh.box(LowPoly.at(Vector3(1.13, 2.27 + i * 0.21, 0)), Vector3(0.09, 0.115, width))
	# Armor over the hips.
	_paint(UPPER, TEAM)
	for side: float in [-1.0, 1.0]:
		_mesh.box(LowPoly.at(Vector3(0.1, 2.0, side * 0.98), Vector3(side * -14, 0, 0)), Vector3(0.95, 0.62, 0.18), Vector2(0.75, 1))


static func _head() -> void:
	_paint(UPPER, STEEL)
	_mesh.box(LowPoly.at(Vector3(1.12, 3.42, 0)), Vector3(0.66, 0.5, 0.6), Vector2(0.75, 0.8), Vector2(-0.06, 0))
	_paint(UPPER, EYES)
	_mesh.box(LowPoly.at(Vector3(1.43, 3.4, 0)), Vector3(0.07, 0.1, 0.42))
	# Heavy brow and a crest like a smith's visor.
	_paint(UPPER, TEAM)
	_mesh.box(LowPoly.at(Vector3(1.2, 3.66, 0), Vector3(0, 0, -8)), Vector3(0.72, 0.16, 0.68), Vector2(0.8, 0.8))
	_paint(UPPER, BRASS)
	_mesh.box(LowPoly.at(Vector3(1.02, 3.82, 0), Vector3(0, 0, 12)), Vector3(0.6, 0.3, 0.12), Vector2(0.5, 1), Vector2(-0.16, 0))


static func _shoulder(side: float) -> void:
	var tilt := Vector3(side * 16, 0, 0)
	_paint(UPPER, IRON)
	_mesh.box(LowPoly.at(Vector3(0, 3.0, side * 1.2)), Vector3(0.6, 0.55, 0.7))
	_mesh.box(LowPoly.at(Vector3(0, 3.34, side * 1.62), tilt), Vector3(1.4, 0.5, 1.0), Vector2(0.72, 0.68), Vector2(0, -side * 0.06))
	_paint(UPPER, BRASS)
	_mesh.box(LowPoly.at(Vector3(0, 3.07, side * 1.68), tilt), Vector3(1.52, 0.14, 1.12))
	# Raised stripe in the team's color.
	_paint(UPPER, TEAM)
	_mesh.box(LowPoly.at(Vector3(0, 3.62, side * 1.6), tilt), Vector3(0.52, 0.14, 0.74), Vector2(0.85, 0.85))
	_mesh.box(LowPoly.at(Vector3(0, 3.3, side * 2.14), tilt), Vector3(0.6, 0.42, 0.12), Vector2(0.8, 1))
	# Rivets.
	_paint(UPPER, BRASS)
	for x: float in [-0.42, 0.42]:
		_mesh.box(LowPoly.at(Vector3(x, 3.58, side * 1.62), tilt), Vector3(0.15, 0.1, 0.15))


static func _chimney(side: float) -> void:
	var z := side * 0.68
	_paint(UPPER, IRON)
	_mesh.prism(LowPoly.at(Vector3(-1.2, 2.5, z), Vector3(0, 0, 9)), 6, 0.36, 0.26, 2.2)
	_paint(UPPER, BRASS)
	_mesh.prism(LowPoly.at(Vector3(-1.52, 4.55, z), Vector3(0, 0, 9)), 6, 0.29, 0.4, 0.28)
	_mesh.prism(LowPoly.at(Vector3(-1.33, 3.35, z), Vector3(0, 0, 9)), 6, 0.37, 0.37, 0.12)
	_paint(UPPER, FIRE)
	_mesh.prism(LowPoly.at(Vector3(-1.56, 4.81, z), Vector3(0, 0, 9)), 6, 0.29, 0.27, 0.04)
	if side > 0.0:
		# Coal bunker between the stacks.
		_paint(UPPER, STEEL)
		_mesh.box(LowPoly.at(Vector3(-1.25, 2.55, 0)), Vector3(0.6, 0.85, 0.95), Vector2(1.1, 1.1))
		_paint(UPPER, IRON)
		_mesh.box(LowPoly.at(Vector3(-1.25, 3.0, 0), Vector3(0, 20, 8)), Vector3(0.45, 0.2, 0.8), Vector2(0.5, 0.6))


static func _cannon() -> void:
	var z := 1.75
	var forward := Vector3(0, 0, -90)
	_paint(UPPER, IRON)
	_mesh.box(LowPoly.at(Vector3(0.05, 2.6, z), Vector3(0, 0, 14)), Vector3(0.42, 0.75, 0.42))
	_paint(CANNON, IRON)
	_mesh.prism(LowPoly.at(Vector3(-0.25, 2.12, z), forward), 8, 0.44, 0.52, 1.15)
	_mesh.prism(LowPoly.at(Vector3(0.85, 2.12, z), forward), 8, 0.36, 0.32, 1.1)
	_paint(CANNON, BRASS)
	for x: float in [-0.1, 0.38, 0.8]:
		_mesh.prism(LowPoly.at(Vector3(x, 2.12, z), forward), 8, 0.55, 0.55, 0.12)
	_mesh.prism(LowPoly.at(Vector3(1.86, 2.12, z), forward), 8, 0.4, 0.5, 0.26)
	_paint(CANNON, FIRE)
	_mesh.prism(LowPoly.at(Vector3(2.1, 2.12, z), forward), 8, 0.38, 0.34, 0.05)
	_mesh.box(LowPoly.at(Vector3(0.62, 2.62, z)), Vector3(0.55, 0.08, 0.2))
	_paint(CANNON, TEAM)
	_mesh.box(LowPoly.at(Vector3(0.1, 2.2, z + 0.5)), Vector3(0.95, 0.5, 0.14), Vector2(0.8, 1))


static func _hammer() -> void:
	var z := -1.8
	_paint(HAMMER, IRON)
	_mesh.box(LowPoly.at(Vector3(0.0, 2.5, z), Vector3(0, 0, 10)), Vector3(0.44, 0.85, 0.44))
	_mesh.box(LowPoly.at(Vector3(0.28, 1.95, z), Vector3(0, 0, 40)), Vector3(0.42, 0.75, 0.42))
	# The fist is the hammer's head.
	_paint(HAMMER, STEEL)
	_mesh.box(LowPoly.at(Vector3(0.62, 1.5, z)), Vector3(1.2, 0.95, 0.98))
	_paint(HAMMER, BRASS)
	for x: float in [0.2, 1.04]:
		_mesh.box(LowPoly.at(Vector3(x, 1.5, z)), Vector3(0.15, 1.07, 1.1))
	_paint(HAMMER, IRON)
	_mesh.box(LowPoly.at(Vector3(1.33, 1.5, z), Vector3(0, 0, -90)), Vector3(0.9, 0.32, 0.92), Vector2(0.75, 0.75))
	_paint(HAMMER, FIRE)
	_mesh.box(LowPoly.at(Vector3(0.62, 1.5, z - 0.5)), Vector3(0.5, 0.1, 0.06))
	_mesh.box(LowPoly.at(Vector3(0.62, 1.7, z - 0.5)), Vector3(0.5, 0.06, 0.06))
