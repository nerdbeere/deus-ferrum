class_name SaintUnitsOne
## Common units that belong to one saint, and the block of a wall. They are built like those in
## `UnitMeshes`: they face +X, and `unit.gdshader` colors and moves them. Each of them has a
## second mesh that only casts its shadow.

const BOTH: Array[float] = [-1.0, 1.0]


# --------------------------------------------------------------------------- stoker


## A small runner that carries a furnace. The furnace is much too large for it, and it is about
## to burst. It has no gun, so nothing on it turns with a weapon.
static func stoker() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.40, 0.32)
	for side in BOTH:
		UnitMeshes._leg(mesh, side, 0.20, 0.40, 0.12, Rig.STEEL, false)
		# Arms that reach back and hold the load.
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.STEEL)
		mesh.beam(Vector3(0.40, 0.62, side * 0.20), Vector3(0.38, 0.42, side * 0.46), Vector2(0.12, 0.12), Vector2(0.8, 0.8), 0.0, false)
		mesh.beam(Vector3(0.42, 0.42, side * 0.46), Vector3(-0.06, 0.52, side * 0.44), Vector2(0.10, 0.10), Vector2(0.9, 0.9))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(-0.26, 0.44, 0), Vector3(0.52, 0.64, 0), Vector2(0.30, 0.40), Vector2(0.8, 0.8))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	mesh.beam(Vector3(0.52, 0.86, 0), Vector3(0.74, 0.36, 0), Vector2(0.24, 0.36), Vector2(0.4, 0.3))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.71, 0.68, 0), Vector3(0, 0, 22)), Vector3(0.05, 0.06, 0.24))
	# A drum that lies across the back. Its halves lean away from each other, and the fire shows.
	mesh.frame = LowPoly.at(Vector3(-0.16, 0.96, 0), Vector3(0, 0, -8))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.EMBER)
	mesh.prism(LowPoly.at(Vector3(0, 0, -0.12), Vector3(90, 0, 0)), 8, 0.45, 0.45, 0.24, false)
	for side in BOTH:
		var out := LowPoly.at(Vector3(0, -0.03, side * 0.03), Vector3(side * 97, 0, 0))
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
		mesh.prism(out * LowPoly.at(Vector3(0, 0.05, 0)), 8, 0.50, 0.46, 0.32)
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
		mesh.prism(out * LowPoly.at(Vector3(0, 0.36, 0)), 8, 0.50, 0.47, 0.10)
		mesh.prism(out * LowPoly.at(Vector3(0, 0.45, 0)), 6, 0.34, 0.26, 0.09)
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.FIRE)
		mesh.prism(out * LowPoly.at(Vector3(0, 0.50, 0)), 6, 0.17, 0.17, 0.05)
		# Smokestacks, blown back by the run.
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
		mesh.beam(Vector3(-0.28, 0.28, side * 0.24), Vector3(-0.62, 0.48, side * 0.27), Vector2(0.17, 0.17), Vector2(0.8, 0.8))
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.FIRE)
		mesh.beam(Vector3(-0.60, 0.468, side * 0.269), Vector3(-0.64, 0.492, side * 0.271), Vector2(0.08, 0.08))
	# One clamp is all that still holds it.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(0.44, 0.19, 0), Vector3(0, 0, 24)), Vector3(0.10, 0.12, 0.30))
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func stoker_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.40, 0.32)
	UnitMeshes._legs_shadow(mesh, 0.21, 0.40, 0.16)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.56, 0), Vector3(0.70, 0.60, 0), Vector2(0.40, 0.80), Vector2(0.8, 0.4))
	mesh.prism(LowPoly.at(Vector3(-0.16, 0.96, -0.50), Vector3(90, 0, 0)), 8, 0.49, 0.49, 1.00)
	mesh.beam(Vector3(-0.40, 1.24, 0), Vector3(-0.72, 1.58, 0), Vector2(0.15, 0.66), Vector2(0.8, 1))
	return mesh.commit()


# ------------------------------------------------------------------------- crucible


## A bowl of melt on tracks. The bowl hangs between two arms and throws what is in it.
static func crucible() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._tracks(mesh, 2.35, 0.94, 0.40, false)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 0.50, 0)), Vector3(2.05, 0.44, 1.50), Vector2(0.9, 0.9))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.beam(Vector3(0.62, 0.74, 0), Vector3(1.38, 0.40, 0), Vector2(0.14, 1.30), Vector2(0.6, 0.7))
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(-0.10, 0.64, side * 0.97), Vector3(side * 8, 0, 0)), Vector3(1.30, 0.08, 0.46), Vector2(0.8, 0.85))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(1.00, 0.67, 0), Vector3(0, 0, -24)), Vector3(0.10, 0.06, 0.56))
	# Two smokestacks behind.
	for side in BOTH:
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
		mesh.beam(Vector3(-0.96, 0.60, side * 0.48), Vector3(-1.20, 1.50, side * 0.54), Vector2(0.24, 0.24), Vector2(0.75, 0.75))
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.FIRE)
		mesh.box(LowPoly.at(Vector3(-1.205, 1.51, side * 0.54)), Vector3(0.11, 0.05, 0.11))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.70, 0)), 8, 0.66, 0.58, 0.16)
	for side in BOTH:
		UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.STEEL)
		mesh.beam(Vector3(-0.20, 0.76, side * 0.62), Vector3(0, 1.50, side * 0.92), Vector2(0.40, 0.14), Vector2(0.6, 1))
		UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(0, 1.42, side * 0.70), Vector3(side * 90, 0, 0)), 6, 0.13, 0.13, 0.34)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BURNT)
	mesh.prism(LowPoly.at(Vector3(0, 0.90, 0)), 8, 0.40, 0.74, 0.66, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.MELT)
	mesh.prism(LowPoly.at(Vector3(0, 1.40, 0)), 8, 0.60, 0.68, 0.12)
	# The hottest place, where it is never covered with slag.
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.EMBER)
	mesh.prism(LowPoly.at(Vector3(0.14, 1.50, 0), Vector3(0, 20, 0)), 5, 0.30, 0.22, 0.05)
	mesh.beam(Vector3(0.36, 1.53, 0), Vector3(1.10, 1.74, 0), Vector2(0.09, 0.20), Vector2(0.6, 0.7))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.hoop(LowPoly.at(Vector3(0, 1.56, 0)), 0.72, Vector2(0.15, 0.16), 8)
	# The lip over which the melt goes, and claws that hold the rim.
	mesh.beam(Vector3(0.66, 1.54, 0), Vector3(1.14, 1.68, 0), Vector2(0.14, 0.50), Vector2(0.5, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.TEAM)
	for degrees: float in [45.0, 135.0, 180.0, 225.0, 315.0]:
		mesh.frame = LowPoly.at(Vector3.ZERO, Vector3(0, degrees, 0))
		mesh.beam(Vector3(0.74, 1.10, 0), Vector3(0.86, 1.58, 0), Vector2(0.14, 0.34), Vector2(1, 1.25))
		mesh.beam(Vector3(0.88, 1.56, 0), Vector3(0.58, 1.86, 0), Vector2(0.14, 0.42), Vector2(0.5, 0.2))
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func crucible_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.36, 0)), Vector3(2.35, 0.50, 2.28), Vector2(0.9, 1))
	for side in BOTH:
		mesh.beam(Vector3(-0.96, 0.60, side * 0.48), Vector3(-1.20, 1.50, side * 0.54), Vector2(0.24, 0.24), Vector2(0.75, 0.75), 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.66, 0)), 8, 0.56, 0.84, 1.04)
	mesh.beam(Vector3(0.66, 1.54, 0), Vector3(1.12, 1.68, 0), Vector2(0.14, 0.50), Vector2(0.5, 0.4))
	return mesh.commit()


# ---------------------------------------------------------------------------- ghoul


## Legs of a beast that crawls: the knee stands higher than the back. The legs that are
## across from each other step together.
static func _crawler_leg(mesh: LowPoly, front: float, side: float) -> void:
	var moves := UnitMeshes.RIGHT_LEG if front * side > 0.0 else UnitMeshes.LEFT_LEG
	var hip := Vector3(front * 0.30 - 0.12, 0.52, side * 0.20)
	var knee := Vector3(front * 0.44 - 0.12, 0.80, side * 0.58)
	var foot := Vector3(front * 0.62 - 0.12, 0.0, side * 0.74)
	UnitMeshes._part(mesh, moves, Rig.IRON)
	mesh.beam(hip, knee, Vector2(0.16, 0.18), Vector2(0.8, 0.8))
	UnitMeshes._part(mesh, moves, Rig.STEEL)
	mesh.beam(knee + Vector3(0, 0.11, 0), foot, Vector2(0.17, 0.17), Vector2(0.25, 0.25))


## A scavenger: low, on four legs, and a third of it is jaw. The lower jaw is longer than the
## upper one, so that one sees its teeth from above.
static func ghoul() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.66, 0.36)
	mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * 1.12), Vector3(-0.08, 0, 0))
	for front in BOTH:
		for side in BOTH:
			_crawler_leg(mesh, front, side)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.20, 0.62, 0), Vector3(-0.78, 0.54, 0), Vector2(0.34, 0.46), Vector2(0.6, 0.5))
	# Plates along the back, each one under the one before it.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	for i in 3:
		var x := 0.12 - i * 0.32
		mesh.beam(Vector3(x, 0.80 - i * 0.05, 0), Vector3(x - 0.40, 0.96 - i * 0.07, 0), Vector2(0.10, 0.60 - i * 0.11), Vector2(0.6, 0.45))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.STEEL)
	mesh.beam(Vector3(-0.72, 0.56, 0), Vector3(-1.06, 0.82, 0), Vector2(0.14, 0.14), Vector2.ZERO, 0.0, false)
	# The head turns to what it eats.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.70, 0), Vector3(0.50, 0.72, 0), Vector2(0.34, 0.42), Vector2(0.9, 1.1))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.20, 0.92, 0), Vector3(0.78, 1.00, 0), Vector2(0.20, 0.62), Vector2(0.5, 0.58))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.GLOW)
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(0.60, 1.045, side * 0.15), Vector3(0, side * 14, 4)), Vector3(0.18, 0.07, 0.08))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	for side in BOTH:
		mesh.beam(Vector3(0.76, 0.95, side * 0.13), Vector3(0.86, 0.66, side * 0.14), Vector2(0.10, 0.09), Vector2.ZERO, 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.FIRE)
	mesh.box(LowPoly.at(Vector3(0.52, 0.62, 0)), Vector3(0.10, 0.26, 0.40))
	# A trap with teeth. It snaps back with each bite.
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.34, 0.38, 0), Vector3(1.14, 0.36, 0), Vector2(0.12, 0.78), Vector2(0.8, 0.72))
	for side in BOTH:
		mesh.beam(Vector3(0.24, 0.58, side * 0.42), Vector3(1.16, 0.44, side * 0.30), Vector2(0.28, 0.10), Vector2(0.6, 1))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	for side in BOTH:
		for x: float in [0.66, 0.88, 1.08]:
			mesh.prism(LowPoly.at(Vector3(x, 0.50, side * (0.485 - x * 0.14)), Vector3(side * -14, 0, 0)), 3, 0.10, 0.0, 0.32, false)
		mesh.prism(LowPoly.at(Vector3(1.13, 0.38, side * 0.11), Vector3(0, 0, -14)), 3, 0.11, 0.0, 0.42, false)
	return mesh.commit()


static func ghoul_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.66, 0.36)
	mesh.frame = Transform3D(Basis.from_scale(Vector3.ONE * 1.12), Vector3(-0.08, 0, 0))
	for front in BOTH:
		for side in BOTH:
			UnitMeshes._part(mesh, UnitMeshes.RIGHT_LEG if front * side > 0.0 else UnitMeshes.LEFT_LEG, Rig.IRON)
			mesh.beam(Vector3(front * 0.40 - 0.12, 0.84, side * 0.50), Vector3(front * 0.62 - 0.12, 0.0, side * 0.74), Vector2(0.20, 0.24), Vector2(0.4, 0.4), 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.20, 0.72, 0), Vector3(-0.96, 0.68, 0), Vector2(0.44, 0.62), Vector2(0.3, 0.3))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.beam(Vector3(0.10, 0.74, 0), Vector3(1.14, 0.48, 0), Vector2(0.44, 0.66), Vector2(0.5, 0.8))
	return mesh.commit()


## A long leg that ends in a claw, for those who are mostly legs.
static func _stilt(mesh: LowPoly, side: float, z: float, hip: float, thick: float) -> void:
	var moves := UnitMeshes.LEFT_LEG if side < 0.0 else UnitMeshes.RIGHT_LEG
	var knee := Vector3(hip * 0.26, hip * 0.62, side * z * 1.25)
	var heel := Vector3(-hip * 0.16, hip * 0.16, side * z * 1.35)
	UnitMeshes._part(mesh, moves, Rig.IRON)
	mesh.beam(Vector3(-0.04, hip * 1.10, side * z), knee, Vector2(thick * 1.5, thick * 1.3), Vector2(0.75, 0.8), 0.0, false)
	UnitMeshes._part(mesh, moves, Rig.STEEL)
	mesh.beam(knee + Vector3(0.02, hip * 0.07, 0), heel, Vector2(thick * 1.2, thick), Vector2(0.65, 0.75))
	mesh.beam(heel + Vector3(-0.02, hip * 0.04, 0), Vector3(hip * 0.22, 0.02, side * z * 1.35), Vector2(thick, thick * 1.5), Vector2(0.3, 0.6))


# ---------------------------------------------------------------------- gravedigger


## It bends under a coffin. It holds a shovel on its right, and a lantern in front of it.
static func gravedigger() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.95, 0.50)
	for side in BOTH:
		_stilt(mesh, side, 0.24, 0.95, 0.17)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.04, 1.02, 0)), Vector3(0.38, 0.26, 0.60), Vector2(1, 0.9))
	mesh.beam(Vector3(-0.10, 1.05, 0), Vector3(0.28, 1.82, 0), Vector2(0.38, 0.46), Vector2(1.1, 1.5))
	# It carries a coffin. What it raises comes out of there.
	mesh.frame = LowPoly.at(Vector3(-0.26, 1.72, 0), Vector3(0, 0, 40))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(0.24, 0, 0), Vector3(0.72, 0, 0), Vector2(0.28, 0.86), Vector2(1, 0.62))
	mesh.beam(Vector3(0.25, 0, 0), Vector3(-0.80, 0, 0), Vector2(0.28, 0.86), Vector2(1, 0.52))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.235, 0.17, 0), Vector3(0.66, 0.17, 0), Vector2(0.12, 0.74), Vector2(1, 0.62))
	mesh.beam(Vector3(0.24, 0.17, 0), Vector3(-0.74, 0.17, 0), Vector2(0.12, 0.74), Vector2(1, 0.50))
	# Straps, and three nails in the lid.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(0.24, 0.08, 0)), Vector3(0.09, 0.34, 0.92))
	mesh.box(LowPoly.at(Vector3(-0.44, 0.08, 0)), Vector3(0.09, 0.34, 0.66))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.STEEL)
	for x: float in [0.46, -0.10, -0.64]:
		mesh.prism(LowPoly.at(Vector3(x, 0.20, 0), Vector3(0, 0, 14)), 4, 0.055, 0.0, 0.26, false)
	mesh.frame = Transform3D.IDENTITY
	# A narrow cowl, and a mask with a long beak that looks at the ground.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(0.72, 1.74, 0), Vector3(0.14, 2.20, 0), Vector2(0.36, 0.38), Vector2(0.5, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.68, 1.82, 0), Vector3(0.96, 1.26, 0), Vector2(0.20, 0.30), Vector2(0.3, 0.2))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.80, 1.77, 0), Vector3(0, 0, 26)), Vector3(0.06, 0.08, 0.26))
	# The lantern hangs from a crook.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.STEEL)
	mesh.beam(Vector3(0.20, 1.78, -0.36), Vector3(0.30, 1.28, -0.64), Vector2(0.15, 0.15), Vector2(0.8, 0.8), 0.0, false)
	mesh.beam(Vector3(0.24, 1.30, -0.64), Vector3(0.80, 1.46, -0.64), Vector2(0.12, 0.12), Vector2(0.8, 0.8))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.62, 0.50, -0.64), Vector3(0.78, 2.36, -0.64), Vector2(0.08, 0.08), Vector2.ONE, 0.0, false)
	mesh.beam(Vector3(0.74, 2.34, -0.64), Vector3(1.18, 2.26, -0.64), Vector2(0.08, 0.08))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(1.12, 2.00, -0.64)), 4, 0.24, 0.04, 0.24, false)
	mesh.box(LowPoly.at(Vector3(1.12, 1.60, -0.64)), Vector3(0.32, 0.07, 0.32))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		mesh.beam(Vector3(1.12 + corner.x * 0.13, 1.60, -0.64 + corner.y * 0.13), Vector3(1.12 + corner.x * 0.13, 2.02, -0.64 + corner.y * 0.13), Vector2(0.045, 0.045), Vector2.ONE, 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.EMBER)
	mesh.box(LowPoly.at(Vector3(1.12, 1.80, -0.64)), Vector3(0.20, 0.40, 0.20), Vector2.ONE, Vector2.ZERO, false)
	# The shovel digs when it strikes.
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.20, 1.80, 0.36), Vector3(0.22, 1.24, 0.66), Vector2(0.20, 0.20), Vector2(0.8, 0.8), 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.beam(Vector3(-0.46, 1.70, 0.68), Vector3(0.84, 0.86, 0.68), Vector2(0.10, 0.10), Vector2.ONE, 0.0, false)
	mesh.box(LowPoly.at(Vector3(-0.48, 1.71, 0.68)), Vector3(0.09, 0.10, 0.32))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.POLISHED)
	mesh.beam(Vector3(0.70, 1.00, 0.68), Vector3(1.12, 0.66, 0.68), Vector2(0.10, 0.54), Vector2(1, 1.1))
	mesh.beam(Vector3(1.10, 0.68, 0.68), Vector3(1.40, 0.30, 0.68), Vector2(0.10, 0.594), Vector2(0.4, 0.15))
	return mesh.commit()


static func gravedigger_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.95, 0.50)
	UnitMeshes._legs_shadow(mesh, 0.28, 0.95, 0.20)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(-0.10, 1.00, 0), Vector3(0.30, 1.90, 0), Vector2(0.44, 0.60), Vector2(1, 1.2))
	mesh.frame = LowPoly.at(Vector3(-0.26, 1.72, 0), Vector3(0, 0, 40))
	mesh.beam(Vector3(0.24, 0.04, 0), Vector3(0.72, 0.04, 0), Vector2(0.36, 0.86), Vector2(1, 0.62))
	mesh.beam(Vector3(0.25, 0.04, 0), Vector3(-0.80, 0.04, 0), Vector2(0.36, 0.86), Vector2(1, 0.52))
	mesh.frame = Transform3D.IDENTITY
	mesh.beam(Vector3(0.20, 2.10, 0), Vector3(0.94, 1.34, 0), Vector2(0.34, 0.32), Vector2(0.3, 0.3))
	mesh.beam(Vector3(0.62, 0.50, -0.64), Vector3(0.78, 2.36, -0.64), Vector2(0.09, 0.09), Vector2.ONE, 0.0, false)
	mesh.box(LowPoly.at(Vector3(1.12, 1.84, -0.64)), Vector3(0.32, 0.54, 0.32))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.46, 1.70, 0.68), Vector3(0.84, 0.86, 0.68), Vector2(0.12, 0.12), Vector2.ONE, 0.0, false)
	mesh.beam(Vector3(0.70, 1.00, 0.68), Vector3(1.32, 0.40, 0.68), Vector2(0.12, 0.56), Vector2(1, 0.6))
	return mesh.commit()


# -------------------------------------------------------------------------- stalker


## Almost nothing but legs and one blade.
static func stalker() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.88, 0.55)
	for side in BOTH:
		_stilt(mesh, side, 0.13, 0.88, 0.095)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.88, 0), Vector3(0.12, 1.36, 0), Vector2(0.20, 0.24), Vector2(1.1, 1.3), 0.0, false)
	# A hood with two long tails, like the wings of a resting moth.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.38, 1.34, 0), Vector3(-0.16, 1.58, 0), Vector2(0.24, 0.26), Vector2(0.35, 0.6))
	for side in BOTH:
		mesh.beam(Vector3(0.10, 1.42, side * 0.15), Vector3(-0.82, 1.02, side * 0.36), Vector2(0.07, 0.30), Vector2(0.5, 0.1))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.37, 1.42, 0), Vector3(0.47, 1.08, 0), Vector2(0.10, 0.17), Vector2(0.4, 0.2))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.435, 1.32, 0), Vector3(0, 0, 16)), Vector3(0.05, 0.05, 0.15))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.STEEL)
	# The free arm is folded.
	mesh.beam(Vector3(0.06, 1.34, -0.20), Vector3(-0.02, 1.02, -0.30), Vector2(0.08, 0.08), Vector2.ONE, 0.0, false)
	mesh.beam(Vector3(-0.04, 1.03, -0.30), Vector3(0.34, 1.08, -0.22), Vector2(0.07, 0.07), Vector2(0.5, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.06, 1.36, 0.20), Vector3(-0.04, 1.06, 0.36), Vector2(0.12, 0.12), Vector2.ONE, 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.beam(Vector3(-0.12, 1.04, 0.36), Vector3(0.24, 1.08, 0.35), Vector2(0.15, 0.13))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.POLISHED)
	# It is bent, and as long as the whole bot is high.
	mesh.beam(Vector3(0.20, 1.08, 0.35), Vector3(0.80, 1.14, 0.38), Vector2(0.09, 0.20), Vector2(0.9, 1.30), 0.0, false)
	mesh.beam(Vector3(0.71, 1.15, 0.39), Vector3(1.56, 1.00, 0.18), Vector2(0.082, 0.27), Vector2(0.3, 0.0), 0.0, false)
	return mesh.commit()


static func stalker_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.88, 0.55)
	UnitMeshes._legs_shadow(mesh, 0.15, 0.88, 0.12)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.beam(Vector3(-0.10, 0.88, 0), Vector3(0.14, 1.52, 0), Vector2(0.28, 0.30), Vector2(1.2, 1.1))
	mesh.beam(Vector3(0.12, 1.42, 0), Vector3(-0.82, 1.02, 0), Vector2(0.10, 0.44), Vector2(0.5, 1.5))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.10, 1.06, 0.36), Vector3(1.50, 0.98, 0.22), Vector2(0.10, 0.20), Vector2(0.3, 0.2), 0.0, false)
	return mesh.commit()


# --------------------------------------------------------------------------- falcon


## The outer part of a wing starts below the inner one, so that no gap opens when they beat.
static func _falcon_wings(mesh: LowPoly, closed: bool) -> void:
	for side in BOTH:
		mesh.uv = Vector2(UnitMeshes.WING, Rig.TEAM)
		# A beam that goes to the side has its width first.
		mesh.beam(Vector3(0.12, 0.78, side * 0.10), Vector3(0.32, 0.94, side * 0.84), Vector2(0.62, 0.07), Vector2(0.74, 0.9), 0.0, closed)
		mesh.uv = Vector2(UnitMeshes.WING, Rig.STEEL)
		mesh.beam(Vector3(0.35, 0.87, side * 0.78), Vector3(-0.66, 0.82, side * 1.66), Vector2(0.05, 0.44), Vector2(0.5, 0.06), 0.0, closed)


## A bird of prey that is not much more than wings and the gun below it. Its wings have a
## bend, and the blades of the wasp do not.
static func falcon() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.62, 0.70, 0), Vector3(-0.72, 0.68, 0), Vector2(0.30, 0.32), Vector2(0.6, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.beam(Vector3(0.66, 0.84, 0), Vector3(-0.66, 0.84, 0), Vector2(0.12, 0.28), Vector2(0.6, 0.4))
	# The tail is a fork.
	for side in BOTH:
		mesh.beam(Vector3(-0.58, 0.74, side * 0.06), Vector3(-1.28, 0.82, side * 0.34), Vector2(0.06, 0.24), Vector2(0.6, 0.3))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	mesh.beam(Vector3(0.58, 0.76, 0), Vector3(0.94, 0.72, 0), Vector2(0.28, 0.30), Vector2(0.6, 0.5))
	mesh.beam(Vector3(0.90, 0.76, 0), Vector3(1.10, 0.52, 0), Vector2(0.15, 0.15), Vector2.ZERO, 0.0, false)
	for side in BOTH:
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.GLOW)
		mesh.box(LowPoly.at(Vector3(0.78, 0.86, side * 0.10), Vector3(0, side * 12, -12)), Vector3(0.20, 0.06, 0.07))
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.FIRE)
		mesh.box(LowPoly.at(Vector3(-0.50, 0.70, side * 0.16)), Vector3(0.26, 0.14, 0.08))
	UnitMeshes._part(mesh, UnitMeshes.WING, Rig.STEEL)
	_falcon_wings(mesh, true)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.06, 0.48, 0)), Vector3(0.56, 0.20, 0.18), Vector2(0.7, 0.8))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.prism(LowPoly.at(Vector3(0.20, 0.42, 0), UnitMeshes.FORWARD), 5, 0.075, 0.05, 1.50, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(1.62, 0.42, 0)), Vector3(0.24, 0.11, 0.15), Vector2(1, 0.8))
	return mesh.commit()


static func falcon_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(1.00, 0.72, 0), Vector3(-0.66, 0.74, 0), Vector2(0.34, 0.34), Vector2(0.5, 0.6))
	mesh.beam(Vector3(-0.58, 0.74, 0), Vector3(-1.28, 0.82, 0), Vector2(0.06, 0.30), Vector2(0.6, 2.4))
	# The wings are thin, so both of their sides count.
	mesh.hidden.clear()
	_falcon_wings(mesh, false)
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0.70, 0.42, 0)), Vector3(2.08, 0.14, 0.14))
	return mesh.commit()


# --------------------------------------------------------------------------- smith


## A heavy walker with a furnace in its chest. Its hammer is as wide as its shoulders.
static func smith() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.95, 0.55)
	for side in BOTH:
		UnitMeshes._leg(mesh, side, 0.36, 0.95, 0.34, Rig.STEEL, false)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.04, 1.06, 0)), Vector3(0.62, 0.34, 0.86), Vector2(1, 1.1))
	mesh.box(LowPoly.at(Vector3(0.0, 1.62, 0), Vector3(0, 0, -8)), Vector3(0.80, 0.94, 1.10), Vector2(1.15, 1.25))
	# The fire behind three bars.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.EMBER, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.45, 1.55, 0), Vector3(0, 0, -8)), Vector3(0.10, 0.50, 0.60), Vector2(1.3, 0.7))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	for z: float in [-0.17, 0.0, 0.17]:
		mesh.beam(Vector3(0.50, 1.26, z), Vector3(0.60, 1.86, z), Vector2(0.08, 0.06), Vector2.ONE, 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.54, 2.26, 0), Vector3(0.74, 1.84, 0), Vector2(0.28, 0.36), Vector2(0.5, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.735, 2.10, 0), Vector3(0, 0, 24)), Vector3(0.06, 0.07, 0.26))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.46, 2.22, 0), Vector3(-0.66, 2.00, 0), Vector2(0.20, 0.72), Vector2(0.8, 0.8))
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(0.02, 2.06, side * 0.80), Vector3(side * 16, 0, 0)), Vector3(0.94, 0.38, 0.66), Vector2(0.65, 0.6))
		UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
		mesh.beam(Vector3(-0.42, 1.90, side * 0.26), Vector3(-0.70, 2.60, side * 0.30), Vector2(0.24, 0.24), Vector2(0.75, 0.75))
		UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.FIRE)
		mesh.box(LowPoly.at(Vector3(-0.70, 2.60, side * 0.30)), Vector3(0.11, 0.05, 0.11))
		UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	# Both arms hold the hammer.
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.04, 1.94, 0.86), Vector3(0.20, 1.28, 0.84), Vector2(0.32, 0.30), Vector2(0.85, 0.85), 0.0, false)
	mesh.beam(Vector3(0.14, 1.32, 0.84), Vector3(0.78, 1.26, 0.40), Vector2(0.28, 0.26), Vector2(0.9, 0.9))
	mesh.beam(Vector3(0.04, 1.94, -0.86), Vector3(0.30, 1.28, -0.74), Vector2(0.32, 0.30), Vector2(0.85, 0.85), 0.0, false)
	mesh.beam(Vector3(0.24, 1.30, -0.76), Vector3(1.02, 1.18, 0.02), Vector2(0.28, 0.26), Vector2(0.9, 0.9))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.beam(Vector3(0.20, 1.30, 0.66), Vector3(1.52, 1.12, 0.0), Vector2(0.13, 0.13), Vector2.ONE, 0.0, false)
	mesh.frame = LowPoly.at(Vector3(1.50, 1.12, 0), Vector3(0, 0, -8))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3.ZERO), Vector3(0.46, 0.50, 0.90))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.POLISHED)
	for side in BOTH:
		mesh.beam(Vector3(0, 0, side * 0.44), Vector3(0, 0, side * 0.72), Vector2(0.50, 0.54), Vector2(1.2, 1.2))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3.ZERO), Vector3(0.52, 0.56, 0.16))
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func smith_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.95, 0.55)
	UnitMeshes._legs_shadow(mesh, 0.38, 0.95, 0.38)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0.0, 1.54, 0), Vector3(0, 0, -8)), Vector3(0.84, 1.30, 1.10), Vector2(1.15, 1.9))
	mesh.beam(Vector3(-0.42, 1.90, 0), Vector3(-0.70, 2.60, 0), Vector2(0.22, 0.80), Vector2(0.75, 1))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.beam(Vector3(0.10, 1.34, 0), Vector3(1.40, 1.14, 0), Vector2(0.20, 1.70), Vector2(1, 0.15))
	mesh.box(LowPoly.at(Vector3(1.50, 1.12, 0), Vector3(0, 0, -8)), Vector3(0.54, 0.56, 1.44))
	return mesh.commit()


# ------------------------------------------------------------------------- grapnel


## A low crane on tracks. Its claw is open, and comes back along the chain with each pull.
static func grapnel() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._tracks(mesh, 1.95, 0.76, 0.38, false)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.02, 0.48, 0)), Vector3(1.75, 0.40, 1.16), Vector2(0.9, 0.9))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.beam(Vector3(0.48, 0.68, 0), Vector3(1.12, 0.38, 0), Vector2(0.14, 1.04), Vector2(0.6, 0.6))
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(-0.08, 0.63, side * 0.79), Vector3(side * 8, 0, 0)), Vector3(1.05, 0.08, 0.44), Vector2(0.8, 0.85))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.66, 0)), 8, 0.56, 0.50, 0.14)
	# A weight behind, so that it does not tip over.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.66, 1.00, 0)), Vector3(0.46, 0.46, 0.96), Vector2(0.65, 0.8), Vector2(0.06, 0))
	# The drum with the chain, between two cheeks.
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.RUST)
	mesh.prism(LowPoly.at(Vector3(-0.14, 1.06, -0.28), Vector3(90, 0, 0)), 8, 0.28, 0.28, 0.56, false)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.STEEL)
	for side in BOTH:
		mesh.prism(LowPoly.at(Vector3(-0.14, 1.06, side * 0.26), Vector3(side * 90, 0, 0)), 8, 0.37, 0.37, 0.08)
		mesh.beam(Vector3(0.02, 0.78, side * 0.44), Vector3(1.00, 1.66, side * 0.12), Vector2(0.20, 0.12), Vector2(0.7, 0.9))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.34, 1.21, 0), Vector3(0.92, 1.73, 0), Vector2(0.08, 0.50), Vector2(1, 0.6))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(1.02, 1.64, -0.15), Vector3(90, 0, 0)), 6, 0.17, 0.17, 0.30)
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.30, 0.92, -0.50)), Vector3(0.10, 0.10, 0.12))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	for i in 4:
		mesh.box(LowPoly.at(Vector3(1.13 + i * 0.035, 1.56 - i * 0.12, 0), Vector3(0, i * 90, 0)), Vector3(0.05, 0.13, 0.11))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(1.26, 0.98, 0)), 6, 0.20, 0.12, 0.18)
	# Each finger goes out, and then its point comes back in.
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.POLISHED)
	for degrees: float in [0.0, 90.0, 180.0, 270.0]:
		mesh.frame = LowPoly.at(Vector3(1.26, 1.02, 0), Vector3(0, degrees + 45.0, 0))
		mesh.beam(Vector3(0.10, 0.04, 0), Vector3(0.46, -0.16, 0), Vector2(0.12, 0.17), Vector2(0.9, 0.9))
		mesh.beam(Vector3(0.44, -0.10, 0), Vector3(0.28, -0.60, 0), Vector2(0.13, 0.16), Vector2.ZERO, 0.0, false)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func grapnel_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.34, 0)), Vector3(1.95, 0.46, 1.90), Vector2(0.9, 1))
	UnitMeshes._part(mesh, UnitMeshes.UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.36, 0.98, 0)), Vector3(1.00, 0.70, 0.90), Vector2(0.7, 0.8))
	mesh.beam(Vector3(0.02, 0.84, 0), Vector3(1.10, 1.70, 0), Vector2(0.20, 0.84), Vector2(0.9, 0.4))
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(1.26, 0.50, 0)), 4, 0.34, 0.50, 0.42, false)
	mesh.prism(LowPoly.at(Vector3(1.26, 0.92, 0)), 4, 0.50, 0.05, 0.64, false)
	return mesh.commit()


# --------------------------------------------------------------------------- sower


## A thin runner on four legs. The mines on its back stand in two rows that lean apart.
static func sower() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.66, 0.42)
	mesh.frame = Transform3D(Basis.from_scale(Vector3(0.95, 1.10, 0.90)), Vector3(0.04, 0, 0))
	for front in BOTH:
		for side in BOTH:
			_crawler_leg(mesh, front, side)
	mesh.frame = Transform3D.IDENTITY
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.44, 0.74, 0), Vector3(-0.72, 0.68, 0), Vector2(0.24, 0.30), Vector2(0.7, 0.6))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.beam(Vector3(0.64, 0.84, 0), Vector3(0.10, 1.10, 0), Vector2(0.20, 0.34), Vector2(0.4, 0.7))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	mesh.beam(Vector3(0.62, 0.90, 0), Vector3(0.86, 0.60, 0), Vector2(0.18, 0.22), Vector2(0.3, 0.2))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.75, 0.83, 0), Vector3(0, 0, 38)), Vector3(0.05, 0.07, 0.18))
	for side in BOTH:
		mesh.frame = LowPoly.at(Vector3(-0.32, 0.92, side * 0.25), Vector3(side * 30, 0, 4))
		UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
		mesh.box(LowPoly.at(Vector3.ZERO), Vector3(0.96, 0.08, 0.42), Vector2(0.95, 0.9))
		for i in 3:
			var x := (i - 1) * 0.31
			UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
			mesh.prism(LowPoly.at(Vector3(x, 0.03, 0)), 6, 0.135, 0.10, 0.12)
			UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.POLISHED)
			mesh.prism(LowPoly.at(Vector3(x, 0.12, 0)), 4, 0.05, 0.0, 0.26, false)
			for way in BOTH:
				mesh.beam(Vector3(x, 0.10, way * 0.05), Vector3(x + way * 0.10, 0.25, way * 0.21), Vector2(0.06, 0.06), Vector2.ZERO, 0.0, false)
	mesh.frame = Transform3D.IDENTITY
	UnitMeshes._part(mesh, UnitMeshes.CANNON, Rig.STEEL)
	mesh.beam(Vector3(0.10, 0.54, 0), Vector3(0.98, 0.52, 0), Vector2(0.10, 0.10), Vector2(0.7, 0.7))
	return mesh.commit()


static func sower_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(0.66, 0.42)
	for front in BOTH:
		for side in BOTH:
			UnitMeshes._part(mesh, UnitMeshes.RIGHT_LEG if front * side > 0.0 else UnitMeshes.LEFT_LEG, Rig.IRON)
			mesh.beam(Vector3(front * 0.38 - 0.07, 0.92, side * 0.46), Vector3(front * 0.59 - 0.07, 0.0, side * 0.67), Vector2(0.18, 0.20), Vector2(0.4, 0.4), 0.0, false)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.82, 0.74, 0), Vector3(-0.10, 0.90, 0), Vector2(0.24, 0.24), Vector2(1.2, 1.5))
	mesh.box(LowPoly.at(Vector3(-0.32, 0.96, 0)), Vector3(0.96, 0.30, 0.70), Vector2(0.95, 1.3))
	return mesh.commit()


# -------------------------------------------------------------------------- seraph


## Three feathers on each side. They go to the side, so their width comes first.
static func _seraph_wings(mesh: LowPoly, closed: bool) -> void:
	for side in BOTH:
		mesh.beam(Vector3(0.28, 0.84, side * 0.16), Vector3(0.46, 1.06, side * 2.00), Vector2(0.44, 0.06), Vector2(0.35, 0.6), 0.0, closed)
		mesh.beam(Vector3(-0.06, 0.80, side * 0.16), Vector3(-0.36, 0.98, side * 1.72), Vector2(0.42, 0.06), Vector2(0.35, 0.6), 0.0, closed)
		mesh.beam(Vector3(-0.38, 0.76, side * 0.16), Vector3(-1.00, 0.88, side * 1.24), Vector2(0.38, 0.06), Vector2(0.35, 0.6), 0.0, closed)


## A bomber with golden wings and a halo. The bombs glow in its open belly.
static func seraph() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(0.80, 0.70, 0), Vector3(-0.90, 0.68, 0), Vector2(0.38, 0.54), Vector2(0.6, 0.5))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.beam(Vector3(0.78, 0.90, 0), Vector3(-0.96, 0.86, 0), Vector2(0.16, 0.50), Vector2(0.6, 0.4))
	# Tail, and a fin that stands on it.
	for side in BOTH:
		mesh.beam(Vector3(-0.80, 0.76, side * 0.08), Vector3(-1.44, 0.80, side * 0.44), Vector2(0.07, 0.34), Vector2(0.6, 0.4))
	mesh.beam(Vector3(-0.72, 0.84, 0), Vector3(-1.26, 1.28, 0), Vector2(0.34, 0.07), Vector2(0.4, 0.8))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	mesh.beam(Vector3(0.76, 0.82, 0), Vector3(1.22, 0.56, 0), Vector2(0.36, 0.44), Vector2(0.4, 0.3))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.GLOW)
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(0.97, 0.86, side * 0.12), Vector3(0, side * 14, -29)), Vector3(0.24, 0.07, 0.08))
	# The doors of the belly are open. Here one can see the faces below.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.STEEL)
	mesh.hidden.clear()
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(-0.04, 0.44, side * 0.36), Vector3(side * -32, 0, 0)), Vector3(0.90, 0.28, 0.05))
	mesh.uv = Vector2(UnitMeshes.BODY, Rig.EMBER)
	mesh.box(LowPoly.at(Vector3(-0.04, 0.48, 0)), Vector3(0.84, 0.12, 0.44))
	for x: float in [-0.30, 0.0, 0.30]:
		mesh.prism(LowPoly.at(Vector3(x - 0.04, 0.44, 0), Vector3(180, 0, 0)), 5, 0.12, 0.0, 0.22, false)
	UnitMeshes._part(mesh, UnitMeshes.WING, Rig.BRASS)
	_seraph_wings(mesh, true)
	# Armor where the wings begin.
	UnitMeshes._part(mesh, UnitMeshes.WING, Rig.TEAM)
	for side in BOTH:
		mesh.beam(Vector3(0.28, 0.90, side * 0.20), Vector3(0.36, 1.00, side * 0.94), Vector2(0.36, 0.07), Vector2(0.55, 0.8))
	# The halo stands above the head, and carries thorns.
	var halo := LowPoly.at(Vector3(0.34, 1.20, 0), Vector3(0, 0, 10))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.EMBER)
	mesh.hoop(halo, 0.40, Vector2(0.06, 0.05), 8)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BRASS)
	for i in 8:
		mesh.frame = halo * LowPoly.at(Vector3.ZERO, Vector3(0, i * 45.0 + 22.5, 0))
		mesh.beam(Vector3(0.40, 0, 0), Vector3(0.68 if i % 2 else 0.58, 0.04, 0), Vector2(0.06, 0.09), Vector2.ZERO, 0.0, false)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func seraph_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.beam(Vector3(1.14, 0.68, 0), Vector3(-0.90, 0.70, 0), Vector2(0.50, 0.54), Vector2(0.5, 0.5))
	mesh.beam(Vector3(-0.80, 0.76, 0), Vector3(-1.44, 0.80, 0), Vector2(0.07, 0.40), Vector2(0.6, 2.4))
	UnitMeshes._part(mesh, UnitMeshes.WING, Rig.IRON)
	# The wings are thin, so both of their sides count.
	mesh.hidden.clear()
	_seraph_wings(mesh, false)
	return mesh.commit()


# ---------------------------------------------------------------------------- scrap


## A crack that glows. It is widest in the middle and gets lost at both ends.
static func _crack(mesh: LowPoly, points: Array[Vector3], width: float) -> void:
	for i in points.size() - 1:
		var is_last := i == points.size() - 2
		var from := points[i + 1] if i == 0 else points[i]
		var to := points[i] if i == 0 else points[i + 1]
		mesh.beam(from, to, Vector2(width, width), Vector2.ZERO if i == 0 or is_last else Vector2.ONE, 45.0, false)


## A block of a wall: wrecks that were pressed together while they were hot. Parts of the
## common units are still in it.
static func scrap() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.BURNT)
	mesh.box(LowPoly.at(Vector3(0, 0.95, 0), Vector3(0, 4, 0)), Vector3(2.50, 1.90, 2.60), Vector2(0.84, 0.86))
	# Fire in the cracks between the plates.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.EMBER)
	_crack(mesh, [Vector3(-1.02, 1.88, -0.10), Vector3(-0.30, 1.90, 0.20), Vector3(0.16, 1.90, -0.14), Vector3(0.98, 1.88, 0.06)], 0.11)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.FIRE)
	for side in BOTH:
		_crack(mesh, [Vector3(side * 1.08, 1.75, side * -0.20), Vector3(side * 1.13, 1.25, side * 0.08), Vector3(side * 1.17, 0.85, side * -0.16), Vector3(side * 1.23, 0.20, side * 0.04)], 0.17)
		_crack(mesh, [Vector3(side * 0.20, 1.75, side * 1.15), Vector3(side * -0.06, 1.25, side * 1.19), Vector3(side * 0.12, 0.85, side * 1.23), Vector3(side * -0.14, 0.20, side * 1.28)], 0.17)
	# Plates of armor, bent over the edges.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(0.68, 2.05, 0.68), Vector3(8, 24, -7)), Vector3(1.10, 0.18, 0.90), Vector2(0.8, 0.6))
	mesh.box(LowPoly.at(Vector3(-0.66, 2.02, -0.66), Vector3(-9, 32, 8)), Vector3(1.05, 0.18, 0.84), Vector2(0.7, 0.8))
	mesh.box(LowPoly.at(Vector3(1.24, 1.14, 0.70), Vector3(6, 0, 8)), Vector3(0.14, 1.20, 0.96), Vector2(1, 0.6))
	mesh.box(LowPoly.at(Vector3(-1.24, 1.08, -0.68), Vector3(-8, 0, -8)), Vector3(0.14, 1.10, 0.92), Vector2(1, 0.7))
	# The hood of a bot.
	mesh.beam(Vector3(0.50, 0.78, 1.30), Vector3(1.10, 1.52, 1.20), Vector2(0.48, 0.26), Vector2(0.15, 0.4))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.RUST)
	mesh.box(LowPoly.at(Vector3(0.66, 1.94, -0.72), Vector3(-6, -18, -6)), Vector3(0.94, 0.42, 0.86), Vector2(0.8, 0.7))
	mesh.box(LowPoly.at(Vector3(-0.70, 1.90, 0.74), Vector3(9, 20, 8)), Vector3(0.92, 0.44, 0.80), Vector2(0.6, 0.8))
	mesh.box(LowPoly.at(Vector3(1.22, 0.58, -0.76), Vector3(0, 10, 8)), Vector3(0.34, 1.06, 0.80), Vector2(0.7, 0.8))
	mesh.box(LowPoly.at(Vector3(-1.20, 0.54, 0.78), Vector3(0, 8, -8)), Vector3(0.34, 1.00, 0.76), Vector2(0.7, 0.8))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	for side in BOTH:
		mesh.box(LowPoly.at(Vector3(side * 0.68, 0.72, side * 1.26), Vector3(side * -6, 6, side * 6)), Vector3(0.88, 1.24, 0.22), Vector2(0.8, 1))
		mesh.box(LowPoly.at(Vector3(side * -0.72, 0.62, side * 1.28), Vector3(side * -6, -8, side * -8)), Vector3(0.72, 1.04, 0.26), Vector2(0.7, 1))
	# A piece of a track that hangs over the edge.
	mesh.frame = LowPoly.at(Vector3(0.04, 1.96, 0.96), Vector3(0, 82, 0))
	mesh.box(LowPoly.at(Vector3(0.10, 0.06, 0)), Vector3(0.96, 0.14, 0.40))
	mesh.beam(Vector3(-0.34, 0.10, 0), Vector3(-0.52, -0.80, 0), Vector2(0.14, 0.40))
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.STEEL)
	for i in 4:
		mesh.box(LowPoly.at(Vector3(0.48 - i * 0.24, 0.15, 0)), Vector3(0.11, 0.07, 0.48))
	for i in 3:
		mesh.box(LowPoly.at(Vector3(-0.47 - i * 0.05, -0.12 - i * 0.24, 0), Vector3(0, 0, -11)), Vector3(0.08, 0.11, 0.48))
	mesh.frame = Transform3D.IDENTITY
	# A wheel on each side, and the gun of a tank.
	for side in BOTH:
		mesh.prism(LowPoly.at(Vector3(side * -0.70, 0.66, side * 1.34), Vector3(side * 84, 0, 0)), 8, 0.30, 0.21, 0.13)
	mesh.prism(LowPoly.at(Vector3(-0.50, 1.80, 0.50), Vector3(38, 0, 30)), 6, 0.15, 0.11, 0.95)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.HOLE)
	mesh.prism(LowPoly.at(Vector3(-0.50, 1.80, 0.50), Vector3(38, 0, 30)) * LowPoly.at(Vector3(0, 0.94, 0)), 6, 0.07, 0.07, 0.02)
	# Girders with sharp ends point out and up, so that nobody climbs over it.
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.STEEL)
	for spike: Array in [
		[Vector3(0.10, 1.80, -0.44), Vector3(0.34, 2.64, -0.62), 0.28],
		[Vector3(0.86, 1.80, 0.20), Vector3(1.34, 2.48, 0.12), 0.24],
		[Vector3(-0.96, 1.80, -0.20), Vector3(-1.40, 2.44, -0.34), 0.24],
		[Vector3(0.90, 1.70, 1.00), Vector3(1.16, 2.30, 1.46), 0.22],
		[Vector3(-0.86, 1.70, -1.00), Vector3(-1.10, 2.32, -1.46), 0.22],
		[Vector3(1.00, 1.00, -0.24), Vector3(1.80, 1.44, -0.36), 0.26],
		[Vector3(-1.00, 1.00, 0.34), Vector3(-1.80, 1.42, 0.46), 0.26],
		[Vector3(-0.28, 1.10, 1.00), Vector3(-0.38, 1.50, 1.80), 0.24],
		[Vector3(-0.14, 1.10, -1.00), Vector3(-0.28, 1.54, -1.80), 0.24],
	]:
		mesh.beam(spike[0], spike[1], Vector2.ONE * float(spike[2]), Vector2.ZERO, 20.0, false)
	return mesh.commit()


static func scrap_shadow() -> ArrayMesh:
	var mesh := UnitMeshes._start(1.0, 0.0)
	UnitMeshes._part(mesh, UnitMeshes.BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0, 1.03, 0), Vector3(0, 4, 0)), Vector3(2.66, 2.06, 2.76), Vector2(0.84, 0.84))
	mesh.beam(Vector3(0.10, 1.80, -0.44), Vector3(0.34, 2.64, -0.62), Vector2(0.28, 0.28), Vector2.ZERO, 0.0, false)
	mesh.beam(Vector3(0.86, 1.80, 0.20), Vector3(1.34, 2.48, 0.12), Vector2(0.24, 0.24), Vector2.ZERO, 0.0, false)
	mesh.beam(Vector3(-0.96, 1.80, -0.20), Vector3(-1.40, 2.44, -0.34), Vector2(0.24, 0.24), Vector2.ZERO, 0.0, false)
	mesh.beam(Vector3(-1.70, 1.38, 0.46), Vector3(1.70, 1.40, -0.36), Vector2(0.20, 0.20), Vector2.ONE, 0.0, false)
	return mesh.commit()
