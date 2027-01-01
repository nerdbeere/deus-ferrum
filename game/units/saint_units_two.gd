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
	mesh.prism(LowPoly.at(Vector3(0, 0.36, 0), Vector3(180, 0, 0)), 6, 0.17, 0.05, 0.16)
	# The mask looks ahead.
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.16, 0.74, 0), Vector3(0.42, 0.48, 0), Vector2(0.20, 0.30), Vector2(0.6, 0.45))
	_part(mesh, BODY, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.36, 0.67, 0), Vector3(0, 0, -44)), Vector3(0.10, 0.06, 0.20))
	for side in SIDES:
		# Two rows of feathers, the upper one in the color of the team.
		_part(mesh, WING, Rig.STEEL)
		mesh.beam(Vector3(-0.06, 0.66, side * 0.16), Vector3(-0.56, 0.78, side * 0.88), Vector2(0.34, 0.04), Vector2(0.25, 0.6))
		_part(mesh, WING, Rig.TEAM)
		mesh.beam(Vector3(0.06, 0.72, side * 0.14), Vector3(-0.16, 0.90, side * 1.10), Vector2(0.46, 0.05), Vector2(0.35, 0.6))
	# The halo leans back, so that one sees it from the front as well.
	_part(mesh, BODY, Rig.FIRE)
	mesh.hoop(LowPoly.at(Vector3(-0.06, 0.98, 0), Vector3(0, 0, 14)), 0.25, Vector2(0.06, 0.05), 8)
	return mesh.commit()


static func cherub_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.40, 0.60, 0), Vector3(-0.78, 0.46, 0), Vector2(0.44, 0.50), Vector2(0.1, 0.1))
	_part(mesh, WING, Rig.IRON, [Vector3.UP])
	mesh.hidden.erase(Vector3.DOWN)
	for side in SIDES:
		mesh.beam(Vector3(-0.02, 0.70, side * 0.16), Vector3(-0.32, 0.84, side * 1.00), Vector2(0.60, 0.04), Vector2(0.5, 0.6), 0.0, false)
	return mesh.commit()


# --------------------------------------------------------------------------- templar


## A knight behind a shield that is as tall as the knight. The sword lies beside the shield.
static func templar() -> ArrayMesh:
	var mesh := _start(TEMPLAR_GAIT)
	var hip := TEMPLAR_GAIT.x
	for side in SIDES:
		UnitMeshes._leg(mesh, side, 0.32, hip, 0.30, Rig.STEEL, false)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 1.28, 0)), Vector3(0.62, 0.80, 0.78), Vector2(1.15, 1.25))
	# The cloak falls wide behind.
	_part(mesh, UPPER, Rig.CLOTH)
	mesh.beam(Vector3(-0.38, 1.72, 0), Vector3(-0.86, 0.42, 0), Vector2(0.10, 0.84), Vector2(0.8, 1.35))
	_part(mesh, UPPER, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(-0.06, 1.86, side * 0.34), Vector3(-0.06, 1.46, side * 0.92), Vector2(0.74, 0.20), Vector2(0.75, 0.9))
	_part(mesh, UPPER, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(-0.05, 1.74, 0)), Vector3(0.66, 0.12, 0.62), Vector2(0.8, 0.8))
	# A great helm with a cross of light.
	_part(mesh, UPPER, Rig.POLISHED)
	mesh.prism(LowPoly.at(Vector3(0.02, 1.74, 0)), 6, 0.25, 0.22, 0.42)
	_part(mesh, UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.14, 2.18, 0), Vector3(-0.44, 2.12, 0), Vector2(0.18, 0.10), Vector2(1.3, 0.6))
	_part(mesh, UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.22, 2.02, 0)), Vector3(0.08, 0.06, 0.28))
	# The shield leans back, so that its face shows from above.
	mesh.frame = LowPoly.at(Vector3(0.98, 0.10, -0.20), Vector3(0, 0, 13))
	_part(mesh, UPPER, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 1.10, 0)), Vector3(0.12, 2.10, 0.56))
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.10, 1.10, side * 0.46), Vector3(0, side * -28, 0)), Vector3(0.11, 1.98, 0.44))
	_part(mesh, UPPER, Rig.STEEL)
	mesh.beam(Vector3(0.0, 2.15, 0), Vector3(0.0, 2.30, 0), Vector2(0.20, 0.62), Vector2(0.8, 0.5))
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.20, 1.10, side * 0.68), Vector3(0, side * -28, 0)), Vector3(0.18, 2.06, 0.09))
		mesh.box(LowPoly.at(Vector3(-0.10, 2.11, side * 0.46), Vector3(0, side * -28, 0)), Vector3(0.18, 0.10, 0.46))
	# A cross of brass with a boss in the middle.
	_part(mesh, UPPER, Rig.BRASS, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.08, 1.06, 0)), Vector3(0.06, 1.80, 0.13))
	mesh.box(LowPoly.at(Vector3(0.08, 1.48, 0)), Vector3(0.06, 0.15, 0.54))
	_part(mesh, UPPER, Rig.GLOW)
	_pipe(mesh, Vector3(0.115, 1.48, 0), 0.08, 0.13, 0.05, 6)
	mesh.frame = Transform3D.IDENTITY
	# The arm with the sword.
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.04, 1.42, 0.72), Vector3(0.46, 1.22, 0.82), Vector2(0.22, 0.22), Vector2(0.8, 0.8))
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
## throws the lightning.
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
	mesh.frame = Transform3D.IDENTITY
	_part(mesh, BODY, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0, 1.00, 0)), 6, 0.24, 0.17, 1.40, false)
	# The rings get smaller towards the top, so that one sees all of them from above.
	_part(mesh, BODY, Rig.BRASS)
	for ring: Vector2 in [Vector2(1.28, 0.58), Vector2(1.66, 0.48), Vector2(2.02, 0.38)]:
		mesh.hoop(LowPoly.at(Vector3(0, ring.x, 0)), ring.y, Vector2(0.13, 0.13), 8)
	_part(mesh, BODY, Rig.IRON)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.5) * PI * 0.5)
		mesh.beam(out * 0.62 + Vector3(0, 0.96, 0), out * 0.26 + Vector3(0, 2.36, 0), Vector2(0.09, 0.09), Vector2(0.8, 0.8), 0.0, false)
	# The crown.
	_part(mesh, BODY, Rig.STEEL)
	mesh.prism(LowPoly.at(Vector3(0, 2.28, 0)), 8, 0.26, 0.46, 0.12, false)
	mesh.prism(LowPoly.at(Vector3(0, 2.40, 0)), 8, 0.46, 0.30, 0.12)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, (i + 0.5) * PI * 0.5)
		mesh.beam(out * 0.34 + Vector3(0, 2.42, 0), out * 0.50 + Vector3(0, 2.78, 0), Vector2(0.11, 0.11), Vector2.ZERO, 0.0, false)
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
	mesh.box(LowPoly.at(Vector3(-1.56, 0.98, 0)), Vector3(0.40, 0.30, 1.16), Vector2(0.8, 0.9))
	mesh.beam(Vector3(0.80, 1.13, 0), Vector3(1.80, 1.16, 0), Vector2(0.10, 0.56), Vector2(0.5, 0.05))
	# Plates with a gap along the spine.
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(0.82, 1.13, side * 0.52), Vector3(-1.34, 1.13, side * 0.60), Vector2(0.12, 0.62), Vector2(0.9, 1.1))
	# Insulators along the spine. The storm is loaded there.
	for x: float in [0.45, -0.25, -0.95]:
		_part(mesh, BODY, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(x, 1.09, 0)), 6, 0.24, 0.15, 0.20)
		_part(mesh, BODY, Rig.GLOW)
		mesh.prism(LowPoly.at(Vector3(x, 1.29, 0)), 6, 0.11, 0.03, 0.11)
	for side in SIDES:
		# The flanks hang down like the edge of a cloud. Light falls through their slits.
		_part(mesh, BODY, Rig.IRON)
		mesh.hidden = []
		mesh.beam(Vector3(-0.28, 1.00, side * 0.96), Vector3(-0.38, 0.66, side * 1.60), Vector2(2.20, 0.16), Vector2(0.76, 0.5))
		_part(mesh, BODY, Rig.GLOW)
		for i in 5:
			var x := 0.52 - i * 0.42
			mesh.beam(Vector3(x, 1.01, side * 1.12), Vector3(x * 0.84 - 0.12, 0.69, side * 1.66), Vector2(0.10, 0.08), Vector2(0.5, 0.8))
		# Engines below the heel.
		_part(mesh, BODY, Rig.STEEL)
		mesh.beam(Vector3(-1.00, 0.74, side * 0.84), Vector3(-1.74, 0.78, side * 0.84), Vector2(0.34, 0.36), Vector2(0.8, 0.8))
		_part(mesh, BODY, Rig.FIRE)
		mesh.beam(Vector3(-1.70, 0.79, side * 0.84), Vector3(-1.80, 0.79, side * 0.84), Vector2(0.20, 0.22))
	# More slits between the table and the foot, and the mouth of the storm.
	_part(mesh, BODY, Rig.GLOW)
	mesh.hidden = []
	for x: float in [0.52, -0.92]:
		mesh.box(LowPoly.at(Vector3(x, 0.75, 0)), Vector3(0.14, 0.08, 1.70))
	mesh.prism(LowPoly.at(Vector3(-0.20, 0.24, 0), Vector3(180, 0, 0)), 6, 0.34, 0.12, 0.16)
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


## A bell that lies on tracks and became a mortar. Its clapper is the shell.
static func bombard() -> ArrayMesh:
	var mesh := _start()
	# Higher tracks than those of a tank. Their lugs keep the distance that the shader needs.
	mesh.frame = Transform3D(Basis.from_scale(Vector3(1, 1.25, 1)), Vector3.ZERO)
	UnitMeshes._tracks(mesh, 3.30, 1.34, 0.56, false)
	mesh.frame = Transform3D.IDENTITY
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.10, 0.56, 0)), Vector3(3.00, 0.52, 2.16), Vector2(0.94, 0.94))
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.10, 0.80, side * 1.36), Vector3(side * 9, 0, 0)), Vector3(2.30, 0.10, 0.66), Vector2(0.9, 0.85))
	mesh.beam(Vector3(1.02, 0.84, 0), Vector3(1.66, 0.46, 0), Vector2(0.12, 1.90), Vector2(0.8, 0.8))
	# Spades that hold it when it fires, and the furnace between them.
	_part(mesh, BODY, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(-1.45, 0.66, side * 0.72), Vector3(-2.05, 0.04, side * 0.84), Vector2(0.18, 0.44), Vector2(0.6, 1.3))
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(-1.42, 0.82, 0)), Vector3(0.30, 0.08, 0.80))
	_part(mesh, BODY, Rig.IRON)
	for z: float in [-0.20, 0.20]:
		mesh.box(LowPoly.at(Vector3(-1.42, 0.86, z)), Vector3(0.40, 0.08, 0.08))
	# The yoke in which the bell hangs.
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.25, 0.80, 0)), 8, 1.00, 0.86, 0.12)
	_part(mesh, UPPER, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(-0.30, 0.84, side * 0.84), Vector3(-0.30, 1.50, side * 0.80), Vector2(0.72, 0.16), Vector2(0.45, 1))
		_part(mesh, UPPER, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(-0.30, 1.30, side * 0.86), Vector3(side * 90, 0, 0)), 6, 0.20, 0.15, 0.12)
		_part(mesh, UPPER, Rig.STEEL)
	mesh.frame = LowPoly.at(Vector3(-0.30, 1.20, 0), Vector3(0, 0, BELL_TILT))
	# The bell, from its crown to its mouth.
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-1.00, 0, 0)), Vector3(0.34, 0.26, 0.62), Vector2(0.8, 0.9))
	_part(mesh, CANNON, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.66, 0, 0), Vector3(0, 0, 90)), 10, 0.60, 0.34, 0.20)
	_pipe(mesh, Vector3(-0.66, 0, 0), 0.50, 0.60, 0.64, 10, false)
	_pipe(mesh, Vector3(0.14, 0, 0), 0.50, 0.66, 0.74, 10, false)
	_pipe(mesh, Vector3(0.64, 0, 0), 0.34, 0.74, 0.90, 10, false)
	_part(mesh, CANNON, Rig.TEAM)
	_pipe(mesh, Vector3(-0.16, 0, 0), 0.30, 0.70, 0.72, 10)
	_part(mesh, CANNON, Rig.STEEL)
	_pipe(mesh, Vector3(0.98, 0, 0), 0.14, 0.92, 0.88, 10)
	_part(mesh, CANNON, Rig.HOLE)
	_pipe(mesh, Vector3(1.10, 0, 0), 0.03, 0.77, 0.77, 10)
	_part(mesh, CANNON, Rig.EMBER)
	_pipe(mesh, Vector3(1.10, 0, 0), 0.20, 0.26, 0.10, 6)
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


## A mole of iron: almost half of it is the drill.
static func sapper() -> ArrayMesh:
	var mesh := _start()
	UnitMeshes._tracks(mesh, 2.05, 0.78, 0.42, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.22, 0.56, 0)), Vector3(1.70, 0.54, 1.18), Vector2(0.9, 0.9))
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.16, 0.67, side * 0.84), Vector3(side * 12, 0, 0)), Vector3(1.50, 0.09, 0.50), Vector2(0.8, 0.85))
	# Waste rock leaves through two pipes.
	for side in SIDES:
		_part(mesh, BODY, Rig.STEEL)
		mesh.beam(Vector3(-0.78, 0.76, side * 0.40), Vector3(-1.16, 1.46, side * 0.48), Vector2(0.24, 0.24), Vector2(0.85, 0.85), 0.0, false)
		_part(mesh, BODY, Rig.FIRE)
		mesh.beam(Vector3(-1.10, 1.35, side * 0.469), Vector3(-1.155, 1.45, side * 0.478), Vector2(0.17, 0.17))
	# The shell of three plates, one over the other, as on a beetle.
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.28, 0.94, 0)), Vector3(1.16, 0.38, 0.96), Vector2(0.8, 0.7))
	for i in 3:
		_part(mesh, UPPER, Rig.TEAM if i != 1 else Rig.STEEL)
		mesh.beam(Vector3(0.50 - i * 0.40, 1.04 + i * 0.03, 0), Vector3(-0.02 - i * 0.40, 1.17 + i * 0.03, 0), Vector2(0.12, 0.98 - i * 0.06), Vector2(0.8, 0.84))
	# The drill: a neck, a hot collar, and a cone with two edges that wind around it.
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(0.30, 0.68, 0), 0.50, 0.42, 0.50, 8, false)
	_part(mesh, CANNON, Rig.BRASS)
	_pipe(mesh, Vector3(0.74, 0.68, 0), 0.16, 0.68, 0.68, 8)
	_part(mesh, CANNON, Rig.FIRE)
	_pipe(mesh, Vector3(0.90, 0.68, 0), 0.05, 0.62, 0.62, 8)
	_part(mesh, CANNON, Rig.IRON)
	_pipe(mesh, Vector3(0.95, 0.68, 0), 1.25, 0.56, 0.0, 8, false)
	_part(mesh, CANNON, Rig.POLISHED)
	for start: float in [0.0, 0.5]:
		for i in 9:
			mesh.beam(_on_drill(start, i / 9.0), _on_drill(start, (i + 1) / 9.0), Vector2(0.15, 0.15) * (1.0 - i * 0.07), Vector2.ONE * 0.92, 0.0, false)
	return mesh.commit()


static func sapper_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.40, 0)), Vector3(2.05, 0.56, 1.98), Vector2(0.9, 1))
	mesh.beam(Vector3(-0.78, 0.76, 0), Vector3(-1.16, 1.46, 0), Vector2(0.24, 1.10), Vector2(0.85, 1))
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
## still glows.
static func hatchery() -> ArrayMesh:
	var mesh := _start(HATCHERY_GAIT)
	for side in SIDES:
		for i in 3:
			var x := (i - 1) * 0.86
			var part := _alternate(side, i)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(x * 0.8, 0.94, side * 0.80), Vector3(x * 1.18, 0.72, side * 1.50), Vector2(0.34, 0.38), Vector2(0.8, 0.8))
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
		if i % 2 == 0:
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
		mesh.box(LowPoly.at(Vector3(1.69, 0.90, side * 0.14), Vector3(0, 0, -26)), Vector3(0.10, 0.07, 0.15))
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
	mesh.prism(place * LowPoly.at(Vector3(0, height, 0)), 6, radius * 0.72, radius * 0.72, 0.02)
	if not taken:
		return
	_part(mesh, BODY, Rig.STEEL)
	mesh.prism(place * LowPoly.at(Vector3(0, height, 0)), 4, radius * 0.24, 0.0, 0.24, false)
	for side in SIDES:
		mesh.beam(place * Vector3(radius * 0.16, height + 0.08, 0), place * Vector3(-radius * 0.40, height + 0.05, side * radius * 0.60), Vector2(0.15, 0.15), Vector2(0.2, 0.2), 0.0, false)


## Three legs on each side: two of them and the middle one of the other side step together.
static func _alternate(side: float, index: int) -> float:
	return LEFT_LEG if (index % 2 == 0) == (side < 0.0) else RIGHT_LEG


# ---------------------------------------------------------------------------- weaver


## A spider with its abdomen up in the air. The spinneret points over its head.
static func weaver() -> ArrayMesh:
	var mesh := _start(WEAVER_GAIT)
	for side in SIDES:
		for i in 4:
			var part := _alternate(side, i)
			var foot := _weaver_foot(side, i)
			var knee := Vector3(foot.x * 0.68, 0.84, foot.z * 0.66)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.22, 0.52, side * 0.14), knee, Vector2(0.11, 0.11), Vector2(0.8, 0.8), 0.0, false)
			_part(mesh, part, Rig.STEEL)
			mesh.beam(knee + Vector3(0, 0.05, 0), foot, Vector2(0.12, 0.12), Vector2(0.2, 0.2), 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0.10, 0.42, 0)), 6, 0.30, 0.22, 0.24)
	_part(mesh, UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.22, 0.62, 0), Vector3(0.60, 0.44, 0), Vector2(0.24, 0.34), Vector2(0.6, 0.6))
	_part(mesh, UPPER, Rig.GLOW)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(0.50, 0.58, side * 0.07), Vector3(0, 0, -26)), Vector3(0.09, 0.05, 0.07))
	# The abdomen.
	mesh.frame = LowPoly.at(Vector3(-0.38, 0.72, 0), Vector3(0, 0, -20))
	_part(mesh, UPPER, Rig.TEAM)
	_pipe(mesh, Vector3(-0.14, 0, 0), 0.50, 0.36, 0.16, 6)
	mesh.prism(LowPoly.at(Vector3(-0.14, 0, 0), Vector3(0, 0, 90)), 6, 0.36, 0.12, 0.34)
	mesh.frame = Transform3D.IDENTITY
	# The spinneret.
	_part(mesh, CANNON, Rig.STEEL)
	mesh.beam(Vector3(-0.44, 0.90, 0), Vector3(0.10, 1.04, 0), Vector2(0.13, 0.14), Vector2(1.1, 1.1))
	_part(mesh, CANNON, Rig.GLOW)
	_pipe(mesh, Vector3(0.10, 1.04, 0), 0.20, 0.13, 0.05, 6)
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


## The feet stand in a wide fan.
static func _weaver_foot(side: float, index: int) -> Vector3:
	return Vector3([0.98, 0.40, -0.30, -0.88][index], 0.0, side * [0.66, 1.00, 1.02, 0.74][index])


# ---------------------------------------------------------------------------- zephyr


## A skiff without wheels or legs: a blade that glides on its own storm, with two fins and a
## fork for the lightning.
static func zephyr() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(-0.72, 0.50, 0), Vector3(1.12, 0.40, 0), Vector2(0.28, 0.76), Vector2(0.3, 0.05))
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(-0.60, 0.66, 0), Vector3(0.96, 0.50, 0), Vector2(0.10, 0.56), Vector2(0.5, 0.05))
	for side in SIDES:
		mesh.beam(Vector3(-0.28, 0.56, side * 0.28), Vector3(-0.92, 1.28, side * 0.78), Vector2(0.58, 0.07), Vector2(0.35, 0.6))
		# The storm that carries it shines out at both sides.
		_part(mesh, BODY, Rig.GLOW)
		mesh.beam(Vector3(-0.66, 0.34, side * 0.38), Vector3(0.62, 0.32, side * 0.17), Vector2(0.10, 0.12), Vector2(0.5, 0.4))
		_part(mesh, BODY, Rig.TEAM)
	_part(mesh, BODY, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(-0.75, 0.52, 0)), Vector3(0.08, 0.16, 0.40))
	# The fork.
	_part(mesh, UPPER, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.06, 0.62, 0)), 6, 0.24, 0.17, 0.20)
	_part(mesh, UPPER, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(-0.06, 0.82, 0)), 6, 0.13, 0.04, 0.12)
	_part(mesh, CANNON, Rig.STEEL)
	for side in SIDES:
		mesh.beam(Vector3(0.02, 0.74, side * 0.08), Vector3(0.58, 0.76, side * 0.21), Vector2(0.10, 0.09), Vector2.ONE, 0.0, false)
		mesh.beam(Vector3(0.56, 0.76, side * 0.21), Vector3(1.22, 0.72, side * 0.10), Vector2(0.10, 0.09), Vector2.ZERO, 0.0, false)
	_part(mesh, CANNON, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.62, 0.75, 0), Vector3(0, 45, 0)), Vector3(0.15, 0.10, 0.15), Vector2(0.4, 0.4))
	return mesh.commit()


static func zephyr_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(-0.72, 0.50, 0), Vector3(1.12, 0.40, 0), Vector2(0.24, 0.74), Vector2(0.3, 0.05))
	for side in SIDES:
		mesh.beam(Vector3(-0.28, 0.56, side * 0.28), Vector3(-0.92, 1.28, side * 0.78), Vector2(0.56, 0.05), Vector2(0.35, 0.6), 0.0, false)
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.74, 0), Vector3(1.22, 0.72, 0), Vector2(0.10, 0.40), Vector2(0.5, 0.4))
	return mesh.commit()


# --------------------------------------------------------------------------- rampart


## A carrier on tracks with one half of a bell on top. The open side looks ahead, and the
## light in it makes the dome.
static func rampart() -> ArrayMesh:
	var mesh := _start()
	UnitMeshes._tracks(mesh, 2.60, 1.02, 0.50, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 0.54, 0)), Vector3(2.40, 0.50, 1.56), Vector2(0.92, 0.94))
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(0.95, 0.58, 0), Vector3(1.46, 0.34, 0), Vector2(0.40, 1.50), Vector2(0.4, 0.85))
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.box(LowPoly.at(Vector3(-0.05, 0.64, side * 1.05), Vector3(side * 9, 0, 0)), Vector3(1.80, 0.09, 0.56), Vector2(0.88, 0.85))
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.10, 0.76, 0)), 10, 0.98, 0.88, 0.12)
	# Five staves from one side around the back to the other, of brass inside.
	for i in 5:
		mesh.frame = LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, (i - 2) * 40, 0))
		_part(mesh, UPPER, Rig.TEAM if i % 2 == 0 else Rig.STEEL)
		mesh.beam(Vector3(-1.04, 0.86, 0), Vector3(-0.78, 1.44, 0), Vector2(0.08, 0.78), Vector2(1, 0.76))
		mesh.beam(Vector3(-0.78, 1.44, 0), Vector3(-0.44, 2.12, 0), Vector2(0.08, 0.59), Vector2(1, 0.56))
		_part(mesh, UPPER, Rig.BRASS)
		mesh.beam(Vector3(-0.96, 0.86, 0), Vector3(-0.70, 1.44, 0), Vector2(0.08, 0.71), Vector2(1, 0.74))
		mesh.beam(Vector3(-0.70, 1.44, 0), Vector3(-0.36, 2.12, 0), Vector2(0.08, 0.53), Vector2(1, 0.52))
	mesh.frame = Transform3D.IDENTITY
	# The crown holds the staves together.
	_part(mesh, UPPER, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(-0.14, 2.08, 0)), 8, 0.50, 0.30, 0.18)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.14, 2.32, 0)), Vector3(0.16, 0.16, 0.40), Vector2(0.8, 0.7))
	# The light stands where the clapper was.
	_part(mesh, UPPER, Rig.GLOW)
	mesh.prism(LowPoly.at(Vector3(0.04, 1.06, 0)), 6, 0.14, 0.30, 0.34, false)
	mesh.prism(LowPoly.at(Vector3(0.04, 1.40, 0)), 6, 0.30, 0.06, 0.40)
	_part(mesh, UPPER, Rig.STEEL)
	mesh.prism(LowPoly.at(Vector3(0.04, 0.88, 0)), 6, 0.34, 0.20, 0.20)
	return mesh.commit()


static func rampart_shadow() -> ArrayMesh:
	var mesh := _start()
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.38, 0)), Vector3(2.60, 0.48, 2.50), Vector2(0.9, 1))
	_part(mesh, UPPER, Rig.IRON)
	for i in 5:
		mesh.frame = LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, (i - 2) * 40, 0))
		mesh.beam(Vector3(-0.98, 0.80, 0), Vector3(-0.40, 2.12, 0), Vector2(0.06, 0.72), Vector2(1, 0.46))
	mesh.frame = Transform3D.IDENTITY
	mesh.prism(LowPoly.at(Vector3(-0.14, 2.06, 0)), 6, 0.46, 0.20, 0.26)
	return mesh.commit()


# ----------------------------------------------------------------------------- leech


## A low insect that carries what it drank in a sac on its back.
static func leech() -> ArrayMesh:
	var mesh := _start(LEECH_GAIT)
	for side in SIDES:
		for i in 3:
			var part := _alternate(side, i)
			var foot := _leech_foot(side, i)
			var knee := Vector3(foot.x * 0.85, 0.46, foot.z * 0.80)
			_part(mesh, part, Rig.IRON)
			mesh.beam(Vector3(foot.x * 0.55, 0.36, side * 0.16), knee, Vector2(0.13, 0.13), Vector2(0.85, 0.85), 0.0, false)
			_part(mesh, part, Rig.STEEL)
			mesh.beam(knee + Vector3(0, 0.05, 0), foot, Vector2(0.15, 0.15), Vector2(0.25, 0.25), 0.0, false)
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.40, 0.36, 0), Vector3(-0.72, 0.34, 0), Vector2(0.26, 0.48), Vector2(0.7, 0.5))
	# The sac, held by two straps.
	_part(mesh, BODY, Rig.FIRE)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.40, 0)), 8, 0.30, 0.42, 0.20, false)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.60, 0)), 8, 0.42, 0.34, 0.20, false)
	mesh.prism(LowPoly.at(Vector3(-0.28, 0.80, 0)), 8, 0.34, 0.14, 0.15)
	_part(mesh, BODY, Rig.TEAM)
	for side in SIDES:
		mesh.beam(Vector3(-0.28, 0.99, 0), Vector3(-0.28, 0.80, side * 0.38), Vector2(0.17, 0.06), Vector2.ONE)
		mesh.beam(Vector3(-0.28, 0.82, side * 0.37), Vector3(-0.28, 0.44, side * 0.42), Vector2(0.17, 0.06), Vector2.ONE)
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
	mesh.beam(Vector3(0.80, 0.65, 0), Vector3(1.42, 0.34, 0), Vector2(0.12, 0.12), Vector2(0.2, 0.2), 0.0, false)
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
