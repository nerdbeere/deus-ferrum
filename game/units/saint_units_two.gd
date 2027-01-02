class_name SaintUnitsTwo
## Common units that only one saint has, second half. They face +X, and `unit.gdshader` colors
## and moves them, as those in `UnitMeshes`. Each has a second, simpler mesh for its shadow.

const FORWARD := UnitMeshes.FORWARD
const BODY := UnitMeshes.BODY
const LEFT_LEG := UnitMeshes.LEFT_LEG
const RIGHT_LEG := UnitMeshes.RIGHT_LEG
const UPPER := UnitMeshes.UPPER
const CANNON := UnitMeshes.CANNON
const WING := UnitMeshes.WING

const SIDES: Array[float] = [-1.0, 1.0]

# Hip height and stride. The simulation needs the same stride for the walk phase.
const TEMPLAR_GAIT := Vector2(0.92, 0.45)
const COIL_GAIT := Vector2(0.80, 0.45)
const HATCHERY_GAIT := Vector2(0.80, 0.45)
const WEAVER_GAIT := Vector2(0.50, 0.30)
const LEECH_GAIT := Vector2(0.40, 0.22)

## Tilt of the bell of the Bombard, in degrees.
const BELL_TILT := 21.0


static func _start(gait := Vector2(1.0, 0.0)) -> LowPoly:
	return UnitMeshes._start(gait.x, gait.y)


static func _part(mesh: LowPoly, moves: float, paint: float, hidden: Array[Vector3] = []) -> void:
	UnitMeshes._part(mesh, moves, paint, hidden)


## A pipe along X. Its rear end is open.
static func _pipe(mesh: LowPoly, from: Vector3, length: float, radius: float, end: float, sides: int, closed := true) -> void:
	var hidden := mesh.hidden.duplicate()
	mesh.hidden.append(-(mesh.frame.basis * Vector3.RIGHT).normalized())
	mesh.prism(LowPoly.at(from, FORWARD), sides, radius, end, length, closed)
	mesh.hidden = hidden


## Part of a flat hoop around the y axis of `place`: `count` of its `sides` pieces. Only where
## it is broken off has a piece an end that one sees.
static func _arc(mesh: LowPoly, place: Transform3D, radius: float, thick: float, sides: int, first: int, count: int) -> void:
	mesh.frame = place
	var reach := (radius + thick * 0.5) * tan(PI / sides)
	for i in count:
		var angle := TAU * (first + i) / sides
		var out := Vector3(cos(angle), 0, sin(angle)) * radius
		var along := Vector3(-sin(angle), 0, cos(angle)) * reach
		var broken := count < sides and (i == 0 or i == count - 1)
		mesh.beam(out - along, out + along, Vector2(thick, thick), Vector2.ONE, 0.0, broken)
	mesh.frame = Transform3D.IDENTITY


## A glow that lies flat on `place`: only its faces that one sees.
static func _disc(mesh: LowPoly, place: Transform3D, sides: int, radius: float) -> void:
	mesh.prism(place, sides, radius, 0.0, 0.02, false)


## A crack, a band or a patch that lies on a surface: only the face along `normal`, because
## one sees no other. `tip` scales its width at `to`.
static func _mark(mesh: LowPoly, from: Vector3, to: Vector3, normal: Vector3, width: float, tip := 1.0) -> void:
	var along := (to - from).normalized()
	var side := normal.cross(along).normalized()
	var out := along.cross(side)
	var turn := mesh.frame.basis
	var hidden := mesh.hidden
	mesh.hidden = [-(turn * out).normalized(), (turn * side).normalized(), -(turn * side).normalized()]
	mesh.box(Transform3D(Basis(out, along, side), (from + to) * 0.5), Vector3(0.012, from.distance_to(to), width), Vector2(1, tip), Vector2.ZERO, false)
	mesh.hidden = hidden


# ---------------------------------------------------------------------------- cherub


## A censer that flies: a brass vessel between two wings, under a halo. The light of its
## repair beam comes out below.
static func cherub() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(0, 0.56, 0)), 6, 0.30, 0.17, 0.22)
	mesh.prism(LowPoly.at(Vector3(0, 0.34, 0)), 6, 0.13, 0.30, 0.22, false)
	# A tail that holds it straight.
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(-0.20, 0.56, 0), Vector3(-0.78, 0.44, 0), Vector2(0.14, 0.20), Vector2.ZERO, 0.0, false)
	# The lamp of the beam.
	_part(mesh, BODY, Rig.GLOW)
	mesh.hidden = []
	mesh.prism(LowPoly.at(Vector3(0, 0.36, 0), Vector3(180, 0, 0)), 6, 0.17, 0.05, 0.16, false)
	# The vessel burst at the shoulder, and the fire shows.
	_part(mesh, BODY, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(-0.07, 0.785, 0.07), Vector3(0, 30, 0)), Vector3(0.20, 0.03, 0.15), Vector2(0.5, 0.5))
	_part(mesh, BODY, Rig.FIRE)
	mesh.beam(Vector3(-0.16, 0.81, 0.11), Vector3(0.04, 0.81, 0.04), Vector2(0.02, 0.06), Vector2(0.2, 0.2), 0.0, false)
	# The mask looks ahead.
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.16, 0.74, 0), Vector3(0.42, 0.48, 0), Vector2(0.20, 0.30), Vector2(0.6, 0.45))
	_part(mesh, BODY, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.36, 0.67, 0), Vector3(0, 0, -44)), Vector3(0.10, 0.06, 0.20))
	for side in SIDES:
		# Two rows of feathers, the upper one in the color of the team.
		_part(mesh, WING, Rig.STEEL)
		if side < 0.0:
			mesh.beam(Vector3(-0.06, 0.66, side * 0.16), Vector3(-0.56, 0.78, side * 0.88), Vector2(0.34, 0.04), Vector2(0.25, 0.6))
			_part(mesh, WING, Rig.TEAM)
			mesh.beam(Vector3(0.06, 0.72, side * 0.14), Vector3(-0.16, 0.90, side * 1.10), Vector2(0.46, 0.05), Vector2(0.35, 0.6))
			continue
		# The right wing broke: a bare rod took the place of one feather, the other is short.
		mesh.beam(Vector3(-0.10, 0.66, 0.16), Vector3(-0.62, 0.80, 0.94), Vector2(0.07, 0.07), Vector2(0.7, 0.7), 0.0, false)
		_part(mesh, WING, Rig.TEAM)
		mesh.beam(Vector3(0.06, 0.72, 0.14), Vector3(-0.11, 0.86, 0.88), Vector2(0.46, 0.05), Vector2(0.52, 0.8))
		_part(mesh, WING, Rig.BURNT)
		mesh.beam(Vector3(-0.19, 0.86, 0.86), Vector3(-0.31, 0.93, 1.10), Vector2(0.10, 0.05), Vector2.ZERO, 0.0, false)
		_part(mesh, WING, Rig.FIRE)
		mesh.beam(Vector3(0.01, 0.885, 0.86), Vector3(-0.22, 0.885, 0.89), Vector2(0.03, 0.05), Vector2.ONE, 0.0, false)
	# The halo leans back, so that one sees it from the front as well. A piece of it is gone.
	_part(mesh, BODY, Rig.FIRE)
	_arc(mesh, LowPoly.at(Vector3(-0.06, 0.98, 0), Vector3(0, 0, 14)), 0.25, 0.06, 8, 3, 6)
	return mesh.commit()


static func cherub_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.40, 0.60, 0), Vector3(-0.78, 0.46, 0), Vector2(0.44, 0.50), Vector2(0.1, 0.1))
	_part(mesh, WING, Rig.IRON, [Vector3.UP])
	mesh.hidden.erase(Vector3.DOWN)
	mesh.beam(Vector3(-0.02, 0.70, -0.16), Vector3(-0.32, 0.84, -1.00), Vector2(0.60, 0.04), Vector2(0.5, 0.6), 0.0, false)
	mesh.beam(Vector3(-0.02, 0.70, 0.16), Vector3(-0.27, 0.82, 0.88), Vector2(0.56, 0.04), Vector2(0.5, 0.8), 0.0, false)
	return mesh.commit()


# --------------------------------------------------------------------------- templar


## A knight behind a shield that is as tall as the knight. The sword lies beside the shield,
## which is cracked and nailed together, under what is left of a halo.
static func templar() -> ArrayMesh:
	var mesh := _start(TEMPLAR_GAIT)
	var hip := TEMPLAR_GAIT.x
	for side in SIDES:
		UnitMeshes._leg(mesh, side, 0.32, hip, 0.30, false)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 1.28, 0)), Vector3(0.62, 0.80, 0.78), Vector2(1.15, 1.25))
	# The cloak falls wide behind.
	_part(mesh, UPPER, Rig.CLOTH)
	mesh.beam(Vector3(-0.38, 1.72, 0), Vector3(-0.86, 0.42, 0), Vector2(0.10, 0.84), Vector2(0.8, 1.35), 0.0, false)
	# The halo has lost the half on the side of the shield.
	_part(mesh, UPPER, Rig.BRASS)
	_arc(mesh, LowPoly.at(Vector3(-0.38, 2.14, 0), Vector3(0, 0, 30)), 0.44, 0.10, 8, -1, 3)
	_part(mesh, UPPER, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(-0.06, 1.86, side * 0.34), Vector3(-0.06, 1.46, side * 0.92), Vector2(0.74, 0.20), Vector2(0.75, 0.9))
	_part(mesh, UPPER, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(-0.05, 1.74, 0)), Vector3(0.66, 0.12, 0.62), Vector2(0.8, 0.8))
	# A great helm with a cross of light.
	_part(mesh, UPPER, Rig.POLISHED)
	mesh.prism(LowPoly.at(Vector3(0.02, 1.74, 0)), 6, 0.25, 0.22, 0.42)
	_part(mesh, UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.14, 2.18, 0), Vector3(-0.44, 2.12, 0), Vector2(0.18, 0.10), Vector2(1.3, 0.6), 0.0, false)
	_part(mesh, UPPER, Rig.GLOW)
	_mark(mesh, Vector3(0.262, 2.02, -0.14), Vector3(0.262, 2.02, 0.14), Vector3.RIGHT, 0.06)
	# The shield leans back, so that its face shows from above.
	mesh.frame = LowPoly.at(Vector3(0.98, 0.10, -0.20), Vector3(0, 0, 13))
	_part(mesh, UPPER, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 1.10, 0)), Vector3(0.12, 2.10, 0.56), Vector2.ONE, Vector2.ZERO, false)
	mesh.box(LowPoly.at(Vector3(-0.10, 1.10, 0.46), Vector3(0, -28, 0)), Vector3(0.11, 1.98, 0.44))
	# The left wing of the gate was struck off at the top.
	mesh.box(LowPoly.at(Vector3(-0.10, 0.82, -0.46), Vector3(0, 28, 0)), Vector3(0.11, 1.42, 0.44))
	mesh.beam(Vector3(-0.18, 1.52, -0.60), Vector3(-0.20, 2.04, -0.68), Vector2(0.09, 0.18), Vector2.ZERO, 0.0, false)
	_part(mesh, UPPER, Rig.STEEL)
	mesh.beam(Vector3(0.0, 2.15, 0), Vector3(0.0, 2.30, 0), Vector2(0.20, 0.62), Vector2(0.8, 0.5))
	mesh.box(LowPoly.at(Vector3(-0.20, 1.10, 0.68), Vector3(0, -28, 0)), Vector3(0.18, 2.06, 0.09), Vector2.ONE, Vector2.ZERO, false)
	mesh.box(LowPoly.at(Vector3(-0.10, 2.11, 0.46), Vector3(0, -28, 0)), Vector3(0.18, 0.10, 0.46))
	# A crack runs down from the break, and the ember shows in it.
	var crack: Array[Vector3] = [Vector3(0.07, 1.74, -0.31), Vector3(0.07, 1.48, -0.13), Vector3(0.07, 1.20, -0.25), Vector3(0.07, 0.72, -0.11)]
	for i in 3:
		_part(mesh, UPPER, Rig.HOLE)
		_mark(mesh, crack[i], crack[i + 1], Vector3.RIGHT, 0.16, 0.7)
		_part(mesh, UPPER, Rig.FIRE)
		_mark(mesh, crack[i] + Vector3(0.012, 0, 0), crack[i + 1] + Vector3(0.012, 0, 0), Vector3.RIGHT, 0.065, 0.7)
	# Iron straps hold it, each with a great nail.
	for strap: Vector2 in [Vector2(1.76, -0.14), Vector2(0.92, -0.08)]:
		_part(mesh, UPPER, Rig.STEEL)
		_mark(mesh, Vector3(0.10, strap.x - 0.02, strap.y - 0.23), Vector3(0.10, strap.x + 0.04, strap.y + 0.23), Vector3.RIGHT, 0.12)
		mesh.prism(LowPoly.at(Vector3(0.10, strap.x - 0.01, strap.y - 0.18), Vector3(0, 0, -90)), 4, 0.07, 0.0, 0.10, false)
	# A cross of brass with a boss in the middle.
	_part(mesh, UPPER, Rig.BRASS)
	_mark(mesh, Vector3(0.11, 0.16, 0), Vector3(0.11, 1.96, 0), Vector3.RIGHT, 0.13)
	_mark(mesh, Vector3(0.11, 1.48, -0.27), Vector3(0.11, 1.48, 0.27), Vector3.RIGHT, 0.15)
	_part(mesh, UPPER, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0.115, 1.48, 0), FORWARD), 6, 0.13, 0.0, 0.09, false)
	mesh.frame = Transform3D.IDENTITY
	# The arm with the sword.
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.04, 1.42, 0.72), Vector3(0.46, 1.22, 0.82), Vector2(0.22, 0.22), Vector2(0.8, 0.8), 0.0, false)
	_part(mesh, CANNON, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(0.50, 1.26, 0.82), Vector3(0, 0, 14)), Vector3(0.12, 0.16, 0.56))
	_part(mesh, CANNON, Rig.POLISHED)
	mesh.beam(Vector3(0.50, 1.26, 0.82), Vector3(1.66, 1.55, 0.82), Vector2(0.07, 0.24), Vector2(0.7, 0.75), 0.0, false)
	mesh.beam(Vector3(1.66, 1.55, 0.82), Vector3(1.94, 1.62, 0.82), Vector2(0.05, 0.18), Vector2.ZERO, 0.0, false)
	return mesh.commit()


static func templar_shadow() -> ArrayMesh:
	var mesh := _start(TEMPLAR_GAIT)
	UnitMeshes._legs_shadow(mesh, 0.34, TEMPLAR_GAIT.x, 0.34)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.10, 1.34, 0)), Vector3(0.80, 0.96, 1.70), Vector2(0.8, 0.5))
	mesh.box(LowPoly.at(Vector3(0.0, 1.98, 0)), Vector3(0.46, 0.40, 0.40))
	mesh.box(LowPoly.at(Vector3(0.62, 1.17, -0.20), Vector3(0, 0, 13)), Vector3(0.10, 2.10, 1.30))
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(0.30, 1.22, 0.82), Vector3(1.94, 1.62, 0.82), Vector2(0.10, 0.26), Vector2(0.5, 0.4))
	return mesh.commit()


# ------------------------------------------------------------------------------ coil


## A tower of copper rings on four legs. The core burns in the middle, and the crown on top
## throws the lightning. The lowest ring is broken, and so is one electrode.
static func coil() -> ArrayMesh:
	var mesh := _start(COIL_GAIT)
	for side in SIDES:
		for end in SIDES:
			var part := _diagonal(side, end)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(end * 0.36, 0.86, side * 0.36), Vector3(end * 0.84, 0.62, side * 0.76), Vector2(0.24, 0.24), Vector2(0.8, 0.8), 0.0, false)
			_part(mesh, part, Rig.STEEL)
			mesh.beam(Vector3(end * 0.80, 0.74, side * 0.72), Vector3(end * 0.96, 0.0, side * 0.86), Vector2(0.25, 0.25), Vector2(0.45, 0.45))
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.66, 0)), 8, 0.50, 0.66, 0.22, false)
	mesh.prism(LowPoly.at(Vector3(0, 0.88, 0)), 8, 0.66, 0.40, 0.16)
	# A skirt of four plates.
	_part(mesh, BODY, Rig.TEAM)
	for i in 4:
		mesh.frame = LowPoly.at(Vector3.ZERO, Vector3(0, i * 90, 0))
		mesh.beam(Vector3(0.40, 1.06, 0), Vector3(1.04, 0.72, 0), Vector2(0.09, 0.54), Vector2(1, 1.5))
	# One plate of the skirt was split and is clamped.
	mesh.frame = LowPoly.at(Vector3.ZERO, Vector3(0, 270, 0)) * LowPoly.at(Vector3(0.74, 0.94, 0), Vector3(0, 0, -28))
	_part(mesh, BODY, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(0.02, 0, 0), Vector3(0, 30, 0)), Vector3(0.56, 0.03, 0.17), Vector2(0.9, 0.5))
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(0.02, 0.02, 0), Vector3(0, 30, 0)), Vector3(0.46, 0.02, 0.07), Vector2(0.9, 0.4))
	_part(mesh, BODY, Rig.STEEL)
	mesh.box(LowPoly.at(Vector3(-0.04, 0.05, 0.02), Vector3(0, -12, 0)), Vector3(0.11, 0.05, 0.62))
	mesh.frame = Transform3D.IDENTITY
	_part(mesh, BODY, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0, 1.00, 0)), 6, 0.24, 0.17, 1.40, false)
	# The rings get smaller towards the top, so that one sees all of them from above.
	_part(mesh, BODY, Rig.BRASS)
	# The lowest one sprang open and hangs askew.
	_arc(mesh, LowPoly.at(Vector3(0, 1.32, 0), Vector3(-6, 0, 8)), 0.60, 0.14, 8, 3, 5)
	_arc(mesh, LowPoly.at(Vector3(0, 1.725, 0)), 0.48, 0.13, 8, 0, 8)
	_arc(mesh, LowPoly.at(Vector3(0, 2.09, 0)), 0.38, 0.13, 8, 0, 8)
	_part(mesh, BODY, Rig.IRON)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.5) * PI * 0.5)
		mesh.beam(out * 0.62 + Vector3(0, 0.96, 0), out * 0.26 + Vector3(0, 2.36, 0), Vector2(0.09, 0.09), Vector2(0.8, 0.8), 0.0, false)
	# The crown.
	_part(mesh, BODY, Rig.STEEL)
	mesh.prism(LowPoly.at(Vector3(0, 2.28, 0)), 8, 0.26, 0.46, 0.12, false)
	mesh.prism(LowPoly.at(Vector3(0, 2.40, 0)), 8, 0.46, 0.30, 0.12)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.5) * PI * 0.5)
		mesh.beam(out * 0.34 + Vector3(0, 2.42, 0), out * 0.50 + Vector3(0, 2.78, 0), Vector2(0.11, 0.11), Vector2.ZERO, 0.0, false)
	# The fourth electrode snapped. Its end dangles from a wire.
	var snapped := Vector3.RIGHT.rotated(Vector3.UP, 3.5 * PI * 0.5)
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(snapped * 0.34 + Vector3(0, 2.42, 0), snapped * 0.41 + Vector3(0, 2.57, 0), Vector2(0.13, 0.13), Vector2(0.9, 0.9))
	_part(mesh, BODY, Rig.FIRE)
	_disc(mesh, LowPoly.at(snapped * 0.41 + Vector3(0, 2.575, 0)), 4, 0.10)
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(snapped * 0.62 + Vector3(0, 2.44, 0), snapped * 0.96 + Vector3(0, 1.94, 0), Vector2(0.14, 0.14), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0, 2.50, 0)), 6, 0.20, 0.20, 0.12, false)
	mesh.prism(LowPoly.at(Vector3(0, 2.62, 0)), 6, 0.20, 0.0, 0.18, false)
	return mesh.commit()


static func coil_shadow() -> ArrayMesh:
	var mesh := _start(COIL_GAIT)
	for side in SIDES:
		for end in SIDES:
			_part(mesh, _diagonal(side, end), Rig.IRON)
			mesh.beam(Vector3(end * 0.66, 0.86, side * 0.60), Vector3(end * 0.96, 0.0, side * 0.86), Vector2(0.28, 0.28), Vector2(0.5, 0.5), 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.70, 0)), 6, 0.92, 0.64, 0.34)
	mesh.prism(LowPoly.at(Vector3(0, 1.04, 0)), 6, 0.64, 0.38, 1.20, false)
	mesh.prism(LowPoly.at(Vector3(0, 2.24, 0)), 6, 0.46, 0.20, 0.46)
	return mesh.commit()


## Four legs in a trot: those across from each other step together.
static func _diagonal(side: float, end: float) -> float:
	return LEFT_LEG if side * end > 0.0 else RIGHT_LEG


# ----------------------------------------------------------------------- thunderhead


## An anvil that flies, as broad as a storm cloud. It burns below, and its rods hang down.
## Its left rear corner was torn away.
static func thunderhead() -> ArrayMesh:
	var mesh := _start()
	# The waist and the foot of the anvil.
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.20, 0.34, 0)), Vector3(1.90, 0.24, 1.70), Vector2(0.72, 0.68))
	mesh.box(LowPoly.at(Vector3(-0.20, 0.60, 0)), Vector3(1.30, 0.34, 1.10), Vector2(1.5, 1.7), Vector2.ZERO, false)
	# The table, its heel, and the horn in front. One can look under it when it flies.
	mesh.hidden = []
	mesh.box(LowPoly.at(Vector3(-0.28, 0.94, 0)), Vector3(2.30, 0.32, 2.10), Vector2(0.96, 0.94))
	mesh.beam(Vector3(0.82, 0.96, 0), Vector3(2.00, 1.10, 0), Vector2(0.32, 1.84), Vector2(0.30, 0.05))
	_part(mesh, BODY, Rig.STEEL)
	mesh.box(LowPoly.at(Vector3(-1.56, 0.98, 0.20)), Vector3(0.40, 0.30, 0.76), Vector2(0.8, 0.9))
	mesh.beam(Vector3(0.80, 1.13, 0), Vector3(1.80, 1.16, 0), Vector2(0.10, 0.56), Vector2(0.5, 0.05))
	# Plates with a gap along the spine.
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(0.82, 1.13, side * 0.52), Vector3(-1.34, 1.13, side * 0.60), Vector2(0.12, 0.62), Vector2(0.9, 1.1), 0.0, false)
	# A hole in the deck where the storm struck back, and a girder across it.
	_part(mesh, BODY, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(-0.66, 1.19, -0.58), Vector3(0, 24, 0)), Vector3(0.76, 0.03, 0.50), Vector2(0.7, 0.6))
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(-0.64, 1.21, -0.58), Vector3(0, 38, 0)), Vector3(0.54, 0.02, 0.22), Vector2(0.4, 0.4))
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(Vector3(-0.92, 1.18, -0.50), Vector3(-1.14, 1.46, -0.44), Vector2(0.06, 0.30), Vector2(0.4, 0.1), 0.0, false)
	_part(mesh, BODY, Rig.RUST)
	mesh.beam(Vector3(-0.52, 1.24, -0.98), Vector3(-0.72, 1.24, -0.18), Vector2(0.10, 0.13), Vector2.ONE, 0.0, false)
	# Insulators along the spine. The storm is loaded there.
	for x: float in [0.45, -0.95]:
		_part(mesh, BODY, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(x, 1.09, 0)), 6, 0.24, 0.15, 0.20)
		_part(mesh, BODY, Rig.GLOW)
		mesh.prism(LowPoly.at(Vector3(x, 1.29, 0)), 6, 0.11, 0.03, 0.11)
	# The middle one is broken off.
	_part(mesh, BODY, Rig.BURNT)
	mesh.prism(LowPoly.at(Vector3(-0.25, 1.09, 0), Vector3(12, 0, 8)), 6, 0.23, 0.19, 0.10)
	_part(mesh, BODY, Rig.FIRE)
	_disc(mesh, LowPoly.at(Vector3(-0.27, 1.20, 0.02), Vector3(12, 0, 8)), 6, 0.13)
	for side in SIDES:
		# The flanks hang down like the edge of a cloud. Light falls through their slits. The
		# left one lost its rear part, and a rod holds what is left.
		var whole := side > 0.0
		_part(mesh, BODY, Rig.IRON)
		mesh.hidden = []
		var middle := -0.28 if whole else 0.08
		mesh.beam(Vector3(middle, 1.00, side * 0.96), Vector3(middle - 0.10, 0.66, side * 1.60), Vector2(2.20 if whole else 1.50, 0.16), Vector2(0.76, 0.5))
		_part(mesh, BODY, Rig.GLOW)
		for i in 5 if whole else 3:
			var x := 0.52 - i * 0.42
			mesh.hidden = []
			mesh.beam(Vector3(x, 1.01, side * 1.12), Vector3(x * 0.84 - 0.12, 0.69, side * 1.66), Vector2(0.10, 0.08), Vector2(0.5, 0.8), 0.0, false)
		if not whole:
			_part(mesh, BODY, Rig.RUST)
			mesh.beam(Vector3(-0.55, 0.88, -1.24), Vector3(-1.46, 0.90, -0.92), Vector2(0.11, 0.11), Vector2.ONE, 0.0, false)
			_part(mesh, BODY, Rig.FIRE)
			mesh.beam(Vector3(-0.66, 1.02, -1.02), Vector3(-0.66, 0.78, -1.46), Vector2(0.08, 0.10), Vector2(0.6, 0.6), 0.0, false)
		# Engines below the heel.
		_part(mesh, BODY, Rig.STEEL)
		mesh.beam(Vector3(-1.00, 0.74, side * 0.84), Vector3(-1.74, 0.78, side * 0.84), Vector2(0.34, 0.36), Vector2(0.8, 0.8), 0.0, false)
		_part(mesh, BODY, Rig.FIRE)
		mesh.beam(Vector3(-1.70, 0.79, side * 0.84), Vector3(-1.80, 0.79, side * 0.84), Vector2(0.20, 0.22))
	# More slits between the table and the foot, and the mouth of the storm.
	_part(mesh, BODY, Rig.GLOW)
	mesh.hidden = []
	for x: float in [0.52, -0.92]:
		mesh.beam(Vector3(x, 0.75, -0.85), Vector3(x, 0.75, 0.85), Vector2(0.14, 0.08), Vector2.ONE, 0.0, false)
	mesh.prism(LowPoly.at(Vector3(-0.20, 0.24, 0), Vector3(180, 0, 0)), 6, 0.34, 0.0, 0.16, false)
	# The rods of the lightning.
	_part(mesh, BODY, Rig.BRASS)
	for place: Vector2 in [Vector2(0.40, 0.45), Vector2(0.40, -0.45), Vector2(-0.80, 0.45), Vector2(-0.80, -0.45)]:
		mesh.beam(Vector3(place.x, 0.26, place.y), Vector3(place.x, 0.0, place.y), Vector2(0.16, 0.16), Vector2.ZERO, 0.0, false)
	return mesh.commit()


static func thunderhead_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.20, 0.46, 0)), Vector3(1.70, 0.50, 1.50))
	mesh.box(LowPoly.at(Vector3(-0.34, 0.86, 0)), Vector3(1.90, 0.40, 3.10), Vector2(1.15, 0.64))
	mesh.box(LowPoly.at(Vector3(-1.50, 0.94, 0)), Vector3(0.56, 0.30, 1.50))
	mesh.beam(Vector3(0.70, 0.94, 0), Vector3(2.00, 1.08, 0), Vector2(0.30, 1.84), Vector2(0.15, 0.05))
	return mesh.commit()


# --------------------------------------------------------------------------- bombard


## A bell that lies on tracks and became a mortar. Its clapper is the shell. It cracked and
## was strapped together.
static func bombard() -> ArrayMesh:
	var mesh := _start()
	# Higher tracks than those of a tank. Their lugs keep the distance that the shader needs.
	mesh.frame = Transform3D(Basis.from_scale(Vector3(1, 1.25, 1)), Vector3.ZERO)
	UnitMeshes._tracks(mesh, 3.30, 1.34, 0.56, false)
	mesh.frame = Transform3D.IDENTITY
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.10, 0.56, 0)), Vector3(3.00, 0.52, 2.16), Vector2(0.94, 0.94))
	_part(mesh, BODY, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.10, 0.80, 1.36), Vector3(9, 0, 0)), Vector3(2.30, 0.10, 0.66), Vector2(0.9, 0.85))
	mesh.box(LowPoly.at(Vector3(-0.37, 0.80, -1.36), Vector3(-9, 0, 0)), Vector3(1.76, 0.10, 0.66), Vector2(0.94, 0.85))
	# The front of the left fender is gone. A girder is all that is left.
	_part(mesh, BODY, Rig.RUST)
	mesh.beam(Vector3(0.42, 0.84, -1.52), Vector3(1.08, 0.76, -1.30), Vector2(0.09, 0.11), Vector2.ONE, 0.0, false)
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(1.02, 0.84, 0), Vector3(1.66, 0.46, 0), Vector2(0.12, 1.90), Vector2(0.8, 0.8))
	# Spades that hold it when it fires, and the furnace between them.
	_part(mesh, BODY, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(-1.45, 0.66, side * 0.72), Vector3(-2.05, 0.04, side * 0.84), Vector2(0.18, 0.44), Vector2(0.6, 1.3), 0.0, false)
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(-1.42, 0.82, 0)), Vector3(0.30, 0.08, 0.80))
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-1.42, 0.86, 0.14), Vector3(0, 14, 0)), Vector3(0.40, 0.08, 0.08))
	# The yoke in which the bell hangs.
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.25, 0.80, 0)), 8, 1.00, 0.86, 0.12)
	_part(mesh, UPPER, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(-0.30, 0.84, side * 0.84), Vector3(-0.30, 1.50, side * 0.80), Vector2(0.72, 0.16), Vector2(0.45, 1), 0.0, false)
		_part(mesh, UPPER, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(-0.30, 1.30, side * 0.86), Vector3(side * 90, 0, 0)), 5, 0.20, 0.15, 0.12)
		_part(mesh, UPPER, Rig.STEEL)
	mesh.frame = LowPoly.at(Vector3(-0.30, 1.20, 0), Vector3(0, 0, BELL_TILT))
	# The bell, from its crown to its mouth.
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-1.00, 0, 0)), Vector3(0.34, 0.26, 0.62), Vector2(0.8, 0.9))
	_part(mesh, CANNON, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.66, 0, 0), Vector3(0, 0, 90)), 8, 0.60, 0.34, 0.20)
	_pipe(mesh, Vector3(-0.66, 0, 0), 0.50, 0.60, 0.64, 8, false)
	_pipe(mesh, Vector3(0.14, 0, 0), 0.50, 0.66, 0.74, 8, false)
	_pipe(mesh, Vector3(0.64, 0, 0), 0.34, 0.74, 0.90, 8, false)
	_part(mesh, CANNON, Rig.TEAM)
	_pipe(mesh, Vector3(-0.16, 0, 0), 0.30, 0.70, 0.72, 8, false)
	_part(mesh, CANNON, Rig.STEEL)
	_pipe(mesh, Vector3(0.98, 0, 0), 0.14, 0.93, 0.89, 8)
	_part(mesh, CANNON, Rig.HOLE)
	_disc(mesh, LowPoly.at(Vector3(1.125, 0, 0), FORWARD), 8, 0.76)
	_part(mesh, CANNON, Rig.EMBER)
	mesh.prism(LowPoly.at(Vector3(1.13, 0, 0), FORWARD), 6, 0.30, 0.0, 0.16, false)
	# A piece broke out of the lip, and the crack runs from there back to the crown.
	var crack: Array[Vector3] = [Vector3(1.10, 0.89, 0.06), Vector3(0.72, 0.74, -0.16), Vector3(0.40, 0.70, 0.12), Vector3(-0.15, 0.70, -0.08)]
	_part(mesh, CANNON, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(1.06, 0.87, 0.06)), Vector3(0.22, 0.14, 0.52), Vector2(1, 0.7))
	for i in 3:
		_part(mesh, CANNON, Rig.HOLE)
		_mark(mesh, crack[i], crack[i + 1], Vector3.UP, 0.30 - i * 0.05, 0.8)
		_part(mesh, CANNON, Rig.EMBER)
		_mark(mesh, crack[i] + Vector3(0, 0.02, 0), crack[i + 1] + Vector3(0, 0.02, 0), Vector3.UP, 0.15 - i * 0.03, 0.7)
	# Two straps over the crack.
	_part(mesh, CANNON, Rig.STEEL)
	for strap: Vector2 in [Vector2(0.18, 0.75), Vector2(0.80, 0.87)]:
		for i in 3:
			var a := deg_to_rad(-67.5 + i * 45.0)
			var b := a + PI * 0.25
			var normal := Vector3(0, cos(a + PI * 0.125), sin(a + PI * 0.125))
			_mark(mesh, Vector3(strap.x, cos(a) * strap.y, sin(a) * strap.y), Vector3(strap.x, cos(b) * strap.y, sin(b) * strap.y), normal, 0.14)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func bombard_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.44, 0)), Vector3(3.30, 0.60, 3.24), Vector2(0.9, 1))
	mesh.beam(Vector3(-1.45, 0.66, 0), Vector3(-2.05, 0.04, 0), Vector2(0.18, 1.9))
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.30, 1.10, 0)), Vector3(0.72, 0.80, 1.84), Vector2(0.5, 1))
	mesh.frame = LowPoly.at(Vector3(-0.30, 1.20, 0), Vector3(0, 0, BELL_TILT))
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(-0.90, 0, 0), 1.50, 0.56, 0.74, 8, false)
	_pipe(mesh, Vector3(0.60, 0, 0), 0.52, 0.74, 0.95, 8)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


# ---------------------------------------------------------------------------- sapper


## A mole of iron: almost half of it is the drill. One of its pipes broke off.
static func sapper() -> ArrayMesh:
	var mesh := _start()
	UnitMeshes._tracks(mesh, 2.05, 0.78, 0.42, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.22, 0.56, 0)), Vector3(1.70, 0.54, 1.18), Vector2(0.9, 0.9))
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.16, 0.67, side * 0.84), Vector3(side * 12, 0, 0)), Vector3(1.50, 0.09, 0.50), Vector2(0.8, 0.85))
	# Waste rock leaves through two pipes.
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(-0.78, 0.76, 0.40), Vector3(-1.16, 1.46, 0.48), Vector2(0.24, 0.24), Vector2(0.85, 0.85), 0.0, false)
	_part(mesh, BODY, Rig.FIRE)
	mesh.beam(Vector3(-1.10, 1.35, 0.469), Vector3(-1.155, 1.45, 0.478), Vector2(0.17, 0.17))
	# The left one is a torn stump.
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(Vector3(-0.78, 0.76, -0.40), Vector3(-0.93, 1.04, -0.43), Vector2(0.26, 0.26), Vector2(0.95, 0.95), 0.0, false)
	mesh.beam(Vector3(-0.98, 1.00, -0.50), Vector3(-1.10, 1.24, -0.58), Vector2(0.08, 0.12), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.FIRE)
	_disc(mesh, LowPoly.at(Vector3(-0.93, 1.045, -0.43), Vector3(0, 0, 28)), 4, 0.16)
	# The shell of three plates, one over the other, as on a beetle.
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.28, 0.94, 0)), Vector3(1.16, 0.38, 0.96), Vector2(0.8, 0.7))
	for i in 3:
		_part(mesh, UPPER, Rig.TEAM if i != 1 else Rig.STEEL)
		mesh.beam(Vector3(0.50 - i * 0.40, 1.04 + i * 0.03, 0), Vector3(-0.02 - i * 0.40, 1.17 + i * 0.03, 0), Vector2(0.12, 0.98 - i * 0.06), Vector2(0.8, 0.84), 0.0, i == 0)
	# The first plate split, and a clamp holds it.
	var split := Vector3(0.24, 1.18, -0.22)
	var slant := Vector3(0.24, -0.06, -0.17)
	var up := Vector3(0.24, 0.97, 0)
	_part(mesh, UPPER, Rig.HOLE)
	_mark(mesh, split - slant, split + slant, up, 0.20, 0.5)
	_part(mesh, UPPER, Rig.FIRE)
	_mark(mesh, split - slant * 0.8 + up * 0.014, split + slant * 0.8 + up * 0.014, up, 0.09, 0.4)
	_part(mesh, UPPER, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(0.22, 1.20, -0.24), Vector3(0, -40, -14)), Vector3(0.11, 0.05, 0.40))
	# The drill: a neck, a hot collar, and a cone with two edges that wind around it.
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(0.30, 0.68, 0), 0.50, 0.42, 0.50, 8, false)
	_part(mesh, CANNON, Rig.BRASS)
	_pipe(mesh, Vector3(0.74, 0.68, 0), 0.16, 0.68, 0.68, 8)
	_part(mesh, CANNON, Rig.FIRE)
	_pipe(mesh, Vector3(0.90, 0.68, 0), 0.05, 0.62, 0.62, 8, false)
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(0.95, 0.68, 0), 1.25, 0.56, 0.0, 8, false)
	_part(mesh, CANNON, Rig.POLISHED)
	for start: float in [0.0, 0.5]:
		for i in 7:
			mesh.beam(_on_drill(start, i / 7.0), _on_drill(start, (i + 1) / 7.0), Vector2(0.15, 0.15) * (1.0 - i * 0.09), Vector2.ONE * 0.91, 0.0, false)
	return mesh.commit()


static func sapper_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.40, 0)), Vector3(2.05, 0.56, 1.98), Vector2(0.9, 1))
	mesh.beam(Vector3(-0.78, 0.76, 0.22), Vector3(-1.16, 1.46, 0.28), Vector2(0.24, 0.62), Vector2(0.85, 0.85))
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.20, 1.00, 0)), Vector3(1.36, 0.60, 0.98), Vector2(0.5, 0.8))
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(0.60, 0.68, 0), 0.34, 0.62, 0.62, 6, false)
	_pipe(mesh, Vector3(0.94, 0.68, 0), 1.24, 0.60, 0.0, 6, false)
	return mesh.commit()


## A place on the edge of the drill, from its base to its tip. `start` is in turns.
static func _on_drill(start: float, share: float) -> Vector3:
	var angle := (start + share * 1.5) * TAU
	var radius := lerpf(0.56, 0.03, share)
	return Vector3(0.98 + share * 1.20, 0.68 + sin(angle) * radius, cos(angle) * radius)


# -------------------------------------------------------------------------- hatchery


## A nest that walks on six thick legs. Each open cell is a mould in which a small machine
## still glows. One mould is torn open, and one leg was replaced.
static func hatchery() -> ArrayMesh:
	var mesh := _start(HATCHERY_GAIT)
	for side in SIDES:
		for i in 3:
			var x := (i - 1) * 0.86
			var part := _alternate(side, i)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(x * 0.8, 0.94, side * 0.80), Vector3(x * 1.18, 0.72, side * 1.50), Vector2(0.34, 0.38), Vector2(0.8, 0.8), 0.0, false)
			if side > 0.0 and i == 2:
				# The right front leg is two rods and a clamp.
				_part(mesh, part, Rig.RUST)
				for rod: float in [-0.10, 0.10]:
					mesh.beam(Vector3(x * 1.17 + rod, 0.80, side * 1.46), Vector3(x * 1.30 + rod * 0.4, 0.0, side * 1.62), Vector2(0.11, 0.11), Vector2(0.8, 0.8), 0.0, false)
				_part(mesh, part, Rig.BRASS)
				mesh.box(LowPoly.at(Vector3(x * 1.23, 0.46, side * 1.54)), Vector3(0.42, 0.12, 0.20))
				continue
			_part(mesh, part, Rig.STEEL)
			mesh.beam(Vector3(x * 1.17, 0.86, side * 1.46), Vector3(x * 1.30, 0.0, side * 1.62), Vector2(0.32, 0.32), Vector2(0.45, 0.45), 0.0, false)
	# The belly.
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.10, 0.52, 0)), 10, 0.90, 1.36, 0.50, false)
	mesh.prism(LowPoly.at(Vector3(-0.10, 1.02, 0)), 10, 1.36, 1.26, 0.40, false)
	mesh.prism(LowPoly.at(Vector3(-0.10, 1.42, 0)), 10, 1.26, 0.62, 0.66)
	_part(mesh, BODY, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.10, 0.98, 0)), 10, 1.42, 1.42, 0.10)
	# The cells grew without order: large ones that stand up, and small ones below them.
	for i in 6:
		var turn := Transform3D(Basis(Vector3.UP, (i + 0.5) * TAU / 6.0), Vector3(-0.10, 0, 0))
		if i == 4:
			_torn_cell(mesh, turn * LowPoly.at(Vector3(0.74, 1.62, 0), Vector3(0, 0, -36)), 0.46, 0.44)
		elif i % 2 == 0:
			_cell(mesh, turn * LowPoly.at(Vector3(0.74, 1.62, 0), Vector3(0, 0, -36)), 0.46, 0.44, true)
		else:
			_cell(mesh, turn * LowPoly.at(Vector3(0.96, 1.46, 0), Vector3(0, 0, -56)), 0.36, 0.30, false)
	_cell(mesh, LowPoly.at(Vector3(-0.14, 1.92, 0), Vector3(0, 30, 8)), 0.44, 0.32, true)
	# The head hangs low under a plate, with two long jaws.
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(1.00, 1.06, 0), Vector3(1.76, 0.72, 0), Vector2(0.36, 0.72), Vector2(0.6, 0.6))
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(1.10, 1.24, 0), Vector3(1.64, 1.00, 0), Vector2(0.12, 0.86), Vector2(0.8, 0.5))
	for side in SIDES:
		_part(mesh, BODY, Rig.GLOW)
		_mark(mesh, Vector3(1.74, 0.92, side * 0.06), Vector3(1.74, 0.92, side * 0.22), Vector3(0.9, 0.44, 0), 0.08)
		_part(mesh, BODY, Rig.BRASS)
		mesh.beam(Vector3(1.50, 0.76, side * 0.34), Vector3(1.86, 0.62, side * 0.44), Vector2(0.18, 0.18), Vector2(0.8, 0.8), 0.0, false)
		mesh.beam(Vector3(1.84, 0.63, side * 0.44), Vector3(2.22, 0.50, side * 0.10), Vector2(0.15, 0.15), Vector2.ZERO, 0.0, false)
	return mesh.commit()


static func hatchery_shadow() -> ArrayMesh:
	var mesh := _start(HATCHERY_GAIT)
	for side in SIDES:
		for i in 3:
			var x := (i - 1) * 0.86
			_part(mesh, _alternate(side, i), Rig.IRON)
			mesh.beam(Vector3(x * 1.10, 0.92, side * 1.30), Vector3(x * 1.30, 0.0, side * 1.62), Vector2(0.36, 0.40), Vector2(0.5, 0.5), 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.10, 0.60, 0)), 8, 1.10, 1.44, 0.44, false)
	mesh.prism(LowPoly.at(Vector3(-0.10, 1.04, 0)), 8, 1.44, 0.60, 1.20)
	mesh.beam(Vector3(1.04, 1.20, 0), Vector3(1.90, 0.76, 0), Vector2(0.34, 0.80), Vector2(0.5, 0.5))
	return mesh.commit()


## An open mould with a rim in the color of the team. If it is `taken`, the nose and the
## wings of a small machine already look out.
static func _cell(mesh: LowPoly, place: Transform3D, radius: float, height: float, taken: bool) -> void:
	_part(mesh, BODY, Rig.RUST)
	mesh.prism(place, 6, radius * 0.98, radius * 0.80, height * 0.7, false)
	_part(mesh, BODY, Rig.TEAM)
	mesh.prism(place * LowPoly.at(Vector3(0, height * 0.7, 0)), 6, radius * 0.92, radius, height * 0.3)
	_part(mesh, BODY, Rig.FIRE)
	_disc(mesh, place * LowPoly.at(Vector3(0, height + 0.005, 0)), 6, radius * 0.72)
	if not taken:
		return
	_part(mesh, BODY, Rig.STEEL)
	mesh.prism(place * LowPoly.at(Vector3(0, height, 0)), 4, radius * 0.24, 0.0, 0.24, false)
	for side in SIDES:
		mesh.beam(place * Vector3(radius * 0.16, height + 0.08, 0), place * Vector3(-radius * 0.40, height + 0.05, side * radius * 0.60), Vector2(0.15, 0.15), Vector2(0.2, 0.2), 0.0, false)


## A mould that burst: half of its wall is gone, and its bare hoops stand around the melt.
static func _torn_cell(mesh: LowPoly, place: Transform3D, radius: float, height: float) -> void:
	_part(mesh, BODY, Rig.HOLE)
	_disc(mesh, place * LowPoly.at(Vector3(0, height * 0.55, 0)), 6, radius)
	_part(mesh, BODY, Rig.FIRE)
	_disc(mesh, place * LowPoly.at(Vector3(0, height * 0.65, 0)), 5, radius * 0.62)
	# The wall that is left, on the side towards the middle of the nest.
	_part(mesh, BODY, Rig.TEAM)
	for i in 3:
		var angle := PI * (0.5 + i * 0.5)
		var along := Vector3(-sin(angle), 0, cos(angle)) * radius * 0.56
		var out := Vector3(cos(angle), 0, sin(angle)) * radius * 0.84
		var top := height * (1.35 if i == 1 else 1.05)
		mesh.box(place * LowPoly.at(out + Vector3(0, top * 0.5, 0), Vector3(0, -rad_to_deg(angle), 0)), Vector3(0.10, top, along.length() * 2.0), Vector2(1, 1.0 if i == 1 else 0.6))
	_part(mesh, BODY, Rig.STEEL)
	_arc(mesh, place * LowPoly.at(Vector3(0, height * 1.15, 0)), radius * 0.90, 0.09, 6, -1, 3)
	_arc(mesh, place * LowPoly.at(Vector3(0, height * 0.82, 0)), radius * 0.90, 0.09, 6, -1, 3)
	mesh.beam(place * Vector3(radius * 0.88, 0, 0), place * Vector3(radius * 1.10, height * 1.5, radius * 0.16), Vector2(0.09, 0.09), Vector2(0.6, 0.6), 0.0, false)


## Three legs on each side: two of them and the middle one of the other side step together.
static func _alternate(side: float, index: int) -> float:
	return LEFT_LEG if (index % 2 == 0) == (side < 0.0) else RIGHT_LEG


# ---------------------------------------------------------------------------- weaver


## A spider with its abdomen up in the air. The spinneret points over its head. It lost a leg
## and walks on a pair of foundry tongs instead.
static func weaver() -> ArrayMesh:
	var mesh := _start(WEAVER_GAIT)
	for side in SIDES:
		for i in 4:
			var part := _alternate(side, i)
			var foot := _weaver_foot(side, i)
			var knee := Vector3(foot.x * 0.68, 0.84, foot.z * 0.66)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.22, 0.52, side * 0.14), knee, Vector2(0.11, 0.11), Vector2(0.8, 0.8), 0.0, false)
			if side > 0.0 and i == 0:
				_tongs(mesh, part, knee, foot)
				continue
			_part(mesh, part, Rig.STEEL)
			mesh.beam(knee + Vector3(0, 0.05, 0), foot, Vector2(0.12, 0.12), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0.10, 0.42, 0)), 6, 0.30, 0.22, 0.24, false)
	_part(mesh, UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.22, 0.62, 0), Vector3(0.60, 0.44, 0), Vector2(0.24, 0.34), Vector2(0.6, 0.6))
	_part(mesh, UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.50, 0.58, 0), Vector3(0, 0, -26)), Vector3(0.09, 0.05, 0.21))
	# The abdomen.
	mesh.frame = LowPoly.at(Vector3(-0.38, 0.72, 0), Vector3(0, 0, -20))
	_part(mesh, UPPER, Rig.TEAM)
	_pipe(mesh, Vector3(-0.14, 0, 0), 0.50, 0.36, 0.16, 6)
	mesh.prism(LowPoly.at(Vector3(-0.14, 0, 0), Vector3(0, 0, 90)), 6, 0.36, 0.12, 0.34, false)
	# It burst at the side, and a strap of iron holds it.
	var burst := Vector3(-0.05, 0.31, 0.14)
	var up := Vector3(0, 0.9, 0.44)
	_part(mesh, UPPER, Rig.HOLE)
	_mark(mesh, burst + Vector3(-0.18, 0, 0), burst + Vector3(0.16, 0, 0), up, 0.17, 0.5)
	_part(mesh, UPPER, Rig.FIRE)
	_mark(mesh, burst + Vector3(-0.14, 0, 0) + up * 0.015, burst + Vector3(0.12, 0, 0) + up * 0.015, up, 0.08, 0.4)
	_part(mesh, UPPER, Rig.STEEL)
	_mark(mesh, Vector3(0.05, 0.37, -0.12), Vector3(0.05, 0.30, 0.22), up, 0.09)
	mesh.frame = Transform3D.IDENTITY
	# The spinneret.
	_part(mesh, CANNON, Rig.STEEL)
	mesh.beam(Vector3(-0.44, 0.90, 0), Vector3(0.10, 1.04, 0), Vector2(0.13, 0.14), Vector2(1.1, 1.1), 0.0, false)
	_part(mesh, CANNON, Rig.GLOW)
	_pipe(mesh, Vector3(0.10, 1.04, 0), 0.20, 0.13, 0.05, 5)
	return mesh.commit()


static func weaver_shadow() -> ArrayMesh:
	var mesh := _start(WEAVER_GAIT)
	for side in SIDES:
		for i in 4:
			var foot := _weaver_foot(side, i)
			_part(mesh, _alternate(side, i), Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.60, 0.86, foot.z * 0.58), foot, Vector2(0.14, 0.14), Vector2(0.5, 0.5), 0.0, false)
	_part(mesh, UPPER, Rig.IRON)
	mesh.beam(Vector3(0.56, 0.46, 0), Vector3(-0.16, 0.66, 0), Vector2(0.24, 0.30), Vector2(1.4, 1.4))
	mesh.beam(Vector3(-0.10, 0.66, 0), Vector3(-0.84, 0.86, 0), Vector2(0.56, 0.62), Vector2(0.5, 0.5))
	return mesh.commit()


## Two bowed jaws on one bolt, which reach the ground where the foot was.
static func _tongs(mesh: LowPoly, part: float, knee: Vector3, foot: Vector3) -> void:
	var bolt := knee.lerp(foot, 0.30)
	_part(mesh, part, Rig.STEEL)
	for jaw: float in [-1.0, 1.0]:
		# Each one crosses to the other side at the bolt.
		var bow := bolt.lerp(foot, 0.45) + Vector3(jaw * 0.17, 0, 0)
		mesh.beam(knee + Vector3(-jaw * 0.07, 0, 0), bow, Vector2(0.09, 0.09), Vector2.ONE, 0.0, false)
		mesh.beam(bow, foot + Vector3(jaw * 0.04, 0, 0), Vector2(0.09, 0.09), Vector2.ZERO, 0.0, false)
	_part(mesh, part, Rig.BRASS)
	mesh.box(LowPoly.at(bolt), Vector3(0.14, 0.14, 0.18))


## The feet stand in a wide fan.
static func _weaver_foot(side: float, index: int) -> Vector3:
	return Vector3([0.98, 0.40, -0.30, -0.88][index], 0.0, side * [0.66, 1.00, 1.02, 0.74][index])


# ---------------------------------------------------------------------------- zephyr


## A skiff without wheels or legs: a blade that glides on its own storm, with two fins and a
## fork for the lightning. The left fin and the left tine are broken.
static func zephyr() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(-0.72, 0.50, 0), Vector3(1.12, 0.40, 0), Vector2(0.28, 0.76), Vector2(0.3, 0.05))
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(-0.60, 0.66, 0), Vector3(0.96, 0.50, 0), Vector2(0.10, 0.56), Vector2(0.5, 0.05))
	mesh.beam(Vector3(-0.28, 0.56, 0.28), Vector3(-0.92, 1.28, 0.78), Vector2(0.58, 0.07), Vector2(0.35, 0.6))
	mesh.beam(Vector3(-0.28, 0.56, -0.28), Vector3(-0.66, 0.99, -0.58), Vector2(0.58, 0.07), Vector2(0.62, 0.8))
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(Vector3(-0.80, 0.96, -0.57), Vector3(-1.00, 1.16, -0.64), Vector2(0.13, 0.06), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.FIRE)
	mesh.beam(Vector3(-0.50, 1.01, -0.59), Vector3(-0.82, 1.01, -0.59), Vector2(0.05, 0.10), Vector2.ONE, 0.0, false)
	# A split in the deck.
	mesh.beam(Vector3(-0.46, 0.705, -0.20), Vector3(-0.10, 0.67, 0.10), Vector2(0.02, 0.09), Vector2(0.2, 0.2), 0.0, false)
	# The storm that carries it shines out at both sides.
	_part(mesh, BODY, Rig.GLOW)
	for side in SIDES:
		mesh.beam(Vector3(-0.66, 0.34, side * 0.38), Vector3(0.62, 0.32, side * 0.17), Vector2(0.10, 0.12), Vector2(0.5, 0.4), 0.0, false)
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(-0.75, 0.52, 0)), Vector3(0.08, 0.16, 0.40))
	# The fork.
	_part(mesh, UPPER, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.06, 0.62, 0)), 5, 0.24, 0.17, 0.20)
	_part(mesh, UPPER, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(-0.06, 0.82, 0)), 4, 0.15, 0.0, 0.14, false)
	_part(mesh, CANNON, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(0.02, 0.74, side * 0.08), Vector3(0.58, 0.76, side * 0.21), Vector2(0.10, 0.09), Vector2.ONE, 0.0, side < 0.0)
	mesh.beam(Vector3(0.56, 0.76, 0.21), Vector3(1.22, 0.72, 0.10), Vector2(0.10, 0.09), Vector2.ZERO, 0.0, false)
	_part(mesh, CANNON, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.62, 0.75, 0), Vector3(0, 45, 0)), Vector3(0.15, 0.10, 0.15), Vector2(0.4, 0.4))
	return mesh.commit()


static func zephyr_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(-0.72, 0.50, 0), Vector3(1.12, 0.40, 0), Vector2(0.24, 0.74), Vector2(0.3, 0.05))
	mesh.beam(Vector3(-0.28, 0.56, 0.28), Vector3(-0.92, 1.28, 0.78), Vector2(0.56, 0.05), Vector2(0.35, 0.6), 0.0, false)
	mesh.beam(Vector3(-0.28, 0.56, -0.28), Vector3(-0.68, 1.01, -0.59), Vector2(0.56, 0.05), Vector2(0.62, 0.8), 0.0, false)
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.74, 0), Vector3(1.22, 0.72, 0), Vector2(0.10, 0.40), Vector2(0.5, 0.4))
	return mesh.commit()


# --------------------------------------------------------------------------- rampart


## A carrier on tracks with one half of a bell on top. The open side looks ahead, and the
## light in it makes the dome. The bell is cracked and strapped, and one stave broke.
static func rampart() -> ArrayMesh:
	var mesh := _start()
	UnitMeshes._tracks(mesh, 2.60, 1.02, 0.50, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 0.54, 0)), Vector3(2.40, 0.50, 1.56), Vector2(0.92, 0.94))
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(0.95, 0.58, 0), Vector3(1.46, 0.34, 0), Vector2(0.40, 1.50), Vector2(0.4, 0.85), 0.0, false)
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.05, 0.64, side * 1.05), Vector3(side * 9, 0, 0)), Vector3(1.80, 0.09, 0.56), Vector2(0.88, 0.85))
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.10, 0.76, 0)), 8, 0.98, 0.88, 0.12)
	# Five staves from one side around the back to the other, of brass inside.
	for i in 5:
		mesh.frame = LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, (i - 2) * 40, 0))
		_part(mesh, UPPER, Rig.TEAM if i % 2 == 0 else Rig.STEEL)
		mesh.beam(Vector3(-1.04, 0.86, 0), Vector3(-0.78, 1.44, 0), Vector2(0.08, 0.78), Vector2(1, 0.76), 0.0, i == 3)
		if i == 3:
			# Only the lower half of this one still stands, with a splinter.
			mesh.beam(Vector3(-0.77, 1.42, -0.16), Vector3(-0.72, 1.80, -0.24), Vector2(0.07, 0.22), Vector2.ZERO, 0.0, false)
			_part(mesh, UPPER, Rig.FIRE)
			mesh.beam(Vector3(-0.77, 1.48, -0.28), Vector3(-0.77, 1.48, 0.28), Vector2(0.09, 0.12), Vector2.ONE, 0.0, false)
		else:
			mesh.beam(Vector3(-0.78, 1.44, 0), Vector3(-0.44, 2.12, 0), Vector2(0.08, 0.59), Vector2(1, 0.56), 0.0, false)
		_part(mesh, UPPER, Rig.BRASS)
		mesh.beam(Vector3(-0.96, 0.86, 0), Vector3(-0.70, 1.44, 0), Vector2(0.08, 0.71), Vector2(1, 0.74), 0.0, false)
		if i != 3:
			mesh.beam(Vector3(-0.70, 1.44, 0), Vector3(-0.36, 2.12, 0), Vector2(0.08, 0.53), Vector2(1, 0.52), 0.0, false)
	# A crack climbs the last stave, and a strap around the back holds them all.
	mesh.frame = LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, 80, 0))
	var outward := Vector3(-0.90, 0.44, 0)
	var crack: Array[Vector3] = [Vector3(-1.09, 0.90, 0.16), Vector3(-0.94, 1.28, -0.10), Vector3(-0.76, 1.66, 0.09), Vector3(-0.54, 2.06, -0.04)]
	for i in 3:
		_part(mesh, UPPER, Rig.HOLE)
		_mark(mesh, crack[i], crack[i + 1], outward, 0.20, 0.7)
		_part(mesh, UPPER, Rig.FIRE)
		_mark(mesh, crack[i] + outward * 0.014, crack[i + 1] + outward * 0.014, outward, 0.09, 0.7)
	mesh.frame = Transform3D.IDENTITY
	_part(mesh, UPPER, Rig.IRON)
	for i in 5:
		var a := deg_to_rad(-100.0 + i * 40.0)
		var b := a + deg_to_rad(40.0)
		var normal := Vector3(-cos(a + deg_to_rad(20.0)), 0, sin(a + deg_to_rad(20.0)))
		_mark(mesh, Vector3(-0.10 - cos(a) * 0.93, 1.60, sin(a) * 0.93), Vector3(-0.10 - cos(b) * 0.93, 1.60, sin(b) * 0.93), normal, 0.14)
	# The crown holds the staves together.
	_part(mesh, UPPER, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.14, 2.08, 0)), 8, 0.50, 0.30, 0.18)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.14, 2.32, 0)), Vector3(0.16, 0.16, 0.40), Vector2(0.8, 0.7))
	# The light stands where the clapper was.
	_part(mesh, UPPER, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0.04, 1.06, 0)), 5, 0.14, 0.31, 0.34, false)
	mesh.prism(LowPoly.at(Vector3(0.04, 1.40, 0)), 5, 0.31, 0.0, 0.42, false)
	_part(mesh, UPPER, Rig.STEEL)
	mesh.prism(LowPoly.at(Vector3(0.04, 0.88, 0)), 6, 0.34, 0.20, 0.20, false)
	return mesh.commit()


static func rampart_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.38, 0)), Vector3(2.60, 0.48, 2.50), Vector2(0.9, 1))
	_part(mesh, UPPER, Rig.IRON)
	for i in 5:
		mesh.frame = LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, (i - 2) * 40, 0))
		var high := Vector3(-0.74, 1.50, 0) if i == 3 else Vector3(-0.40, 2.12, 0)
		mesh.beam(Vector3(-0.98, 0.80, 0), high, Vector2(0.06, 0.72), Vector2(1, 0.46))
	mesh.frame = Transform3D.IDENTITY
	mesh.prism(LowPoly.at(Vector3(-0.14, 2.06, 0)), 6, 0.46, 0.20, 0.26)
	return mesh.commit()


# ----------------------------------------------------------------------------- leech


## A low insect that carries what it drank in a sac on its back. The sac is patched, one
## strap snapped, and one leg is a rod of scrap.
static func leech() -> ArrayMesh:
	var mesh := _start(LEECH_GAIT)
	for side in SIDES:
		for i in 3:
			var part := _alternate(side, i)
			var foot := _leech_foot(side, i)
			var knee := Vector3(foot.x * 0.85, 0.46, foot.z * 0.80)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.55, 0.36, side * 0.16), knee, Vector2(0.13, 0.13), Vector2(0.85, 0.85), 0.0, false)
			if side > 0.0 and i == 0:
				_part(mesh, part, Rig.RUST)
				mesh.beam(knee + Vector3(0, 0.10, 0), foot, Vector2(0.11, 0.11), Vector2(0.8, 0.8), 0.0, false)
				_part(mesh, part, Rig.BRASS)
				mesh.box(LowPoly.at(knee), Vector3(0.18, 0.18, 0.18))
				continue
			_part(mesh, part, Rig.STEEL)
			mesh.beam(knee + Vector3(0, 0.05, 0), foot, Vector2(0.15, 0.15), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.40, 0.36, 0), Vector3(-0.72, 0.34, 0), Vector2(0.26, 0.48), Vector2(0.7, 0.5), 0.0, false)
	# The sac, held by two straps.
	_part(mesh, BODY, Rig.FIRE)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.40, 0)), 8, 0.30, 0.42, 0.20, false)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.60, 0)), 8, 0.42, 0.34, 0.20, false)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.80, 0)), 8, 0.34, 0.14, 0.15)
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(-0.28, 0.99, 0), Vector3(-0.28, 0.80, side * 0.38), Vector2(0.17, 0.06), Vector2.ONE, 0.0, false)
	mesh.beam(Vector3(-0.28, 0.82, -0.37), Vector3(-0.28, 0.44, -0.42), Vector2(0.17, 0.06), Vector2.ONE, 0.0, false)
	# The other end of the right strap hangs loose.
	mesh.beam(Vector3(-0.28, 0.81, 0.37), Vector3(-0.44, 0.58, 0.60), Vector2(0.15, 0.05), Vector2(0.6, 0.6), 0.0, false)
	# A split in the sac, and beside it a crude patch over an older one.
	var up := Vector3(-0.45, 0.87, 0.20)
	_part(mesh, BODY, Rig.HOLE)
	_mark(mesh, Vector3(-0.66, 0.85, 0.02), Vector3(-0.40, 0.975, 0.16), up, 0.14, 0.4)
	_part(mesh, BODY, Rig.STEEL)
	up = Vector3(-0.40, 0.85, -0.34)
	_mark(mesh, Vector3(-0.60, 0.85, -0.24), Vector3(-0.40, 0.975, -0.07), up, 0.24, 0.8)
	# A wide plate above the head.
	_part(mesh, UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.10, 0.66, 0), Vector3(0.62, 0.44, 0), Vector2(0.11, 0.66), Vector2(0.7, 0.45))
	_part(mesh, UPPER, Rig.GLOW)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(0.60, 0.45, side * 0.13), Vector3(0, 0, -24)), Vector3(0.10, 0.08, 0.09))
	# The tube: it rises, and then points down at the prey.
	_part(mesh, CANNON, Rig.BRASS)
	mesh.beam(Vector3(0.40, 0.48, 0), Vector3(0.84, 0.64, 0), Vector2(0.13, 0.13), Vector2(0.9, 0.9), 0.0, false)
	_part(mesh, CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.80, 0.65, 0), Vector3(1.42, 0.34, 0), Vector2(0.12, 0.12), Vector2.ZERO, 0.0, false)
	return mesh.commit()


static func leech_shadow() -> ArrayMesh:
	var mesh := _start(LEECH_GAIT)
	for side in SIDES:
		for i in 3:
			var foot := _leech_foot(side, i)
			_part(mesh, _alternate(side, i), Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.80, 0.46, foot.z * 0.70), foot, Vector2(0.16, 0.16), Vector2(0.5, 0.5), 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.34, 0)), 6, 0.38, 0.40, 0.34, false)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.68, 0)), 6, 0.40, 0.14, 0.26)
	_part(mesh, UPPER, Rig.IRON)
	mesh.beam(Vector3(0.0, 0.54, 0), Vector3(0.62, 0.40, 0), Vector2(0.22, 0.60), Vector2(0.6, 0.45))
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(0.50, 0.60, 0), Vector3(1.42, 0.34, 0), Vector2(0.11, 0.11), Vector2(0.4, 0.4), 0.0, false)
	return mesh.commit()


static func _leech_foot(side: float, index: int) -> Vector3:
	return Vector3([0.52, -0.08, -0.70][index], 0.0, side * [0.60, 0.70, 0.58][index])
