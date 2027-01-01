class_name BroodMesh
## The commander "Brood, the Machine Mother": casting moulds in a row on eight legs. Most
## are closed, some stand open: in one cools the next child, and one is empty. It holds a
## low shield before them. No insect: a foundry that crept out of the furnace.


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	# The legs hurry, the body glides, and the lids rattle on it.
	rig.gait = Vector4(0.62, 0.66, 0.46, 0.06)
	rig.weight = Vector4(0.07, 0.025, 0.04, 0.06)
	rig.temper = Vector4(0.08, 2.0, 0.12, 0.34)
	# With every birth it jerks.
	var body := rig.bone(0, Vector3(0, 1.3, 0), {
		"cast": Vector4(0.10, 0.16, -0.14, 0.22), "push": Vector4(0.12, -0.20, -0.15, 0.30), "attack": 0.025, "idle": 0.012, "rate": 1.1, "pump": 0.03,
	})
	var torso := rig.bone(body, Vector3(0.6, 1.6, 0), { "axis": Vector3.UP, "aims": true, "walk": 0.05, "late": 0.02 })
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_leg(rig, side, i)
	_frame(rig, body)
	_moulds(rig, body)
	_crucible(rig, body)
	_shield(rig, torso)
	_needle(rig, torso)
	_tongs(rig, torso)
	return rig


## A wave runs through them from front to back.
static func _leg(rig: Rig, side: float, i: int) -> void:
	var spread: float = [1.15, 0.40, -0.45, -1.25][i]
	var hip := Vector3(spread * 0.85, 1.25, side * 0.52)
	var knee := Vector3(spread * 1.25, 2.05, side * (1.52 - absf(spread) * 0.16))
	var foot := Vector3(spread * 1.62, 0.06, side * (2.15 - absf(spread) * 0.20))
	var leg := rig.leg(hip, knee, foot, fposmod(i * 0.25 + (0.5 if side > 0.0 else 0.0), 1.0), 0.7 if i == 0 else 0.0, 2)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.beam(hip, knee, Vector2(0.26, 0.26), Vector2(0.85, 0.85))
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.beam(hip.lerp(knee, 0.30) + Vector3(0, 0.15, 0), knee + Vector3(0, 0.12, 0), Vector2(0.34, 0.15), Vector2(0.8, 1))
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT if i == 3 else Rig.COLD)
	rig.beam(knee, knee.lerp(foot, 0.55), Vector2(0.24, 0.24), Vector2(0.8, 0.8))
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(knee.lerp(foot, 0.42), foot + Vector3(0, -0.06, 0), Vector2(0.24, 0.24), Vector2(0.15, 0.15))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.joint(knee, 0.18, 0.34)
	rig.ring(knee, foot, 0.44, 0.19, 0.10, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	# Thorns on each leg, and one that stands up from the knee.
	rig.beam(knee + Vector3(0, 0.06, 0), knee + Vector3(spread * 0.10, 0.60, side * 0.14), Vector2(0.20, 0.20), Vector2.ZERO)
	for share: float in [0.20, 0.34, 0.56]:
		var at := knee.lerp(foot, share)
		rig.beam(at, at + Vector3(spread * 0.05, 0.12, side * 0.34), Vector2(0.12, 0.12), Vector2.ZERO)
	rig.on_leg(leg, Rig.THIGH, Rig.POLISHED)
	rig.tube(hip + Vector3(0.14, 0.02, 0), hip.lerp(knee, 0.86) + Vector3(0.14, -0.10, 0), 0.05, -1.0, 6)


static func _frame(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.35, 1.15, 0)), Vector3(3.3, 0.42, 1.0), Vector2(0.95, 1.25))
	rig.on(body, Rig.RUST)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(-0.35, 1.42, side * 0.62)), Vector3(3.5, 0.15, 0.20))
	rig.on(body, Rig.STEEL)
	rig.beam(Vector3(-1.9, 1.25, 0), Vector3(-2.75, 0.95, 0), Vector2(0.40, 0.62), Vector2(0.3, 0.3))
	# From here it lays down what it has cast.
	rig.ring(Vector3(-1.9, 1.25, 0), Vector3(-2.75, 0.95, 0), 0.35, 0.34, 0.12)
	rig.ring(Vector3(-1.9, 1.25, 0), Vector3(-2.75, 0.95, 0), 0.68, 0.26, 0.12)
	for side: float in [-1.0, 1.0]:
		rig.horn(Vector3(-2.50, 1.02, side * 0.14), Vector3(-2.90, 1.06, side * 0.46), Vector3(-3.14, 0.66, side * 0.20), 0.17)
		rig.on(body, Rig.STEEL)
		for i in 8:
			rig.box(LowPoly.at(Vector3(-1.95 + i * 0.44, 1.44, side * 0.735)), Vector3(0.09, 0.09, 0.07))
		# Chains with hooks, for the moulds that are still to come.
		for x: float in [-1.45, -0.35]:
			rig.chain(Vector3(x, 1.34, side * 0.72), Vector3(x, 0.80, side * 0.76), 0.16)
			rig.beam(Vector3(x, 0.84, side * 0.76), Vector3(x + 0.05, 0.56, side * 0.76), Vector2(0.12, 0.12))
			rig.beam(Vector3(x + 0.05, 0.58, side * 0.76), Vector3(x - 0.20, 0.68, side * 0.76), Vector2(0.11, 0.11), Vector2.ZERO)
		rig.beam(Vector3(-0.9, 1.10, side * 0.60), Vector3(-0.9, 0.72, side * 0.20), Vector2(0.30, 0.12), Vector2(0.4, 1))
	rig.on(body, Rig.MELT)
	rig.tube(Vector3(-2.70, 0.965, 0), Vector3(-2.78, 0.94, 0), 0.10, 0.08, 6)
	# Pipes bring the melt to each mould.
	rig.on(body, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.tube(Vector3(0.6, 1.62, side * 0.92), Vector3(-2.0, 1.62, side * 0.92), 0.075, -1.0, 6)


## Its relic: from above a row of casting boxes, lit where they are open.
static func _moulds(rig: Rig, body: int) -> void:
	for row in 3:
		for side: float in [-1.0, 1.0]:
			var middle := Vector3(-0.25 - row * 0.86, 1.92 + (0.14 if row == 1 else 0.0), side * 0.50)
			var hinge := middle + Vector3(0, 0.30, -side * 0.42)
			var tilt := LowPoly.at(middle, Vector3(side * 12, 0, 0))
			rig.on(body, Rig.COLD)
			rig.box(tilt, Vector3(0.78, 0.62, 0.90), Vector2(0.95, 0.95))
			rig.on(body, Rig.STEEL)
			for x: float in [-0.36, 0.36]:
				rig.box(tilt * LowPoly.at(Vector3(x, 0.02, 0)), Vector3(0.10, 0.70, 0.98))
			# Clamps with nails on the outside.
			for x: float in [-0.36, 0.0, 0.36]:
				rig.beam(tilt * Vector3(x, -0.20, side * 0.46), tilt * Vector3(x, 0.30, side * 0.52), Vector2(0.12, 0.10), Vector2(0.7, 1))
			rig.beam(tilt * Vector3(0.0, 0.12, side * 0.48), tilt * Vector3(0.0, 0.34, side * 0.92), Vector2(0.17, 0.17), Vector2.ZERO)
			# What lies in it.
			var kind := row * 2 + (1 if side > 0.0 else 0)
			rig.on(body, Rig.HOLE)
			rig.box(tilt * LowPoly.at(Vector3(0, 0.31, 0)), Vector3(0.58, 0.02, 0.70))
			if kind == 3:
				# Cold and dead. Nobody took it out.
				rig.on(body, Rig.RUST)
				rig.beam(tilt * Vector3(-0.2, 0.36, 0.22), tilt * Vector3(0.24, 0.34, -0.2), Vector2(0.16, 0.24), Vector2(0.3, 0.3))
				for z: float in [-1.0, 1.0]:
					rig.beam(tilt * Vector3(0.02, 0.36, 0.02), tilt * Vector3(0.14 * z - 0.06, 0.42, 0.30 * z), Vector2(0.04, 0.14), Vector2(1, 0.1))
			elif kind != 4:
				rig.on(body, Rig.MELT)
				rig.box(tilt * LowPoly.at(Vector3(0, 0.33, 0)), Vector3(0.50, 0.03, 0.62))
				if kind == 1:
					# The next child. Its wings are free already, and its eyes are open.
					rig.on(body, Rig.COLD)
					rig.beam(tilt * Vector3(-0.20, 0.34, 0), tilt * Vector3(0.24, 0.40, 0), Vector2(0.17, 0.24), Vector2(0.3, 0.3))
					rig.on(body, Rig.STEEL)
					for z: float in [-1.0, 1.0]:
						rig.beam(tilt * Vector3(-0.02, 0.40, 0.08 * z), tilt * Vector3(-0.24, 0.62, 0.34 * z), Vector2(0.05, 0.18), Vector2.ZERO)
					rig.on(body, Rig.GLOW)
					for z: float in [-1.0, 1.0]:
						rig.box(tilt * LowPoly.at(Vector3(0.13, 0.475, 0.055 * z)), Vector3(0.09, 0.03, 0.035))
			# Lids open to give birth: two always stand open, all of them for its last ability.
			var ajar: float = [0.0, 1.75, 0.35, 1.95, 1.6, 0.0][kind]
			var casts := Vector4(1.2 if kind == 0 else 0.0, 1.3 if kind in [0, 2, 5] else 0.0, 0.0, maxf(1.7 - ajar, 0.0))
			var lid := rig.bone(body, hinge, {
				"axis": Vector3.RIGHT, "cast": casts * side, "idle": 0.03 * side, "rate": 1.4 + kind * 0.3,
				"late": 0.015 * kind, "loose": 0.12, "jolt": 0.06 * side, "brace": 0.08 * side,
			})
			var shut := LowPoly.at(hinge, Vector3(side * (12 + rad_to_deg(ajar)), 0, 0)) * LowPoly.at(Vector3(0, 0.08, side * 0.42))
			rig.on(lid, Rig.TEAM)
			rig.plate(shut, Vector3(0.76, 0.18, 0.86), 0.08)
			rig.on(lid, Rig.STEEL)
			for x: float in [-0.25, 0.25]:
				rig.box(shut * LowPoly.at(Vector3(x, 0.07, 0)), Vector3(0.07, 0.08, 0.74))
				for z: float in [-0.28, 0.28]:
					rig.beam(shut * Vector3(x, 0.08, z), shut * Vector3(x, 0.24, z), Vector2(0.11, 0.11), Vector2.ZERO)
			rig.on(lid, Rig.BRASS)
			rig.box(shut * LowPoly.at(Vector3(0, 0.05, 0)), Vector3(0.80, 0.08, 0.16))
			rig.on(lid, Rig.COLD)
			rig.box(shut * LowPoly.at(Vector3(0, -0.10, 0)), Vector3(0.76, 0.04, 0.86))


## Its ember burns in a small pot behind the shield, and feeds the moulds.
static func _crucible(rig: Rig, body: int) -> void:
	var middle := Vector3(0.62, 2.0, 0)
	var pot := rig.bone(body, middle + Vector3(0, 0.2, 0), { "cast": Vector4(0.35, 0.5, 0.2, 0.7), "idle": 0.04, "walk": 0.06, "late": 0.07, "loose": 0.3, "jolt": 0.04, "brace": -0.12 })
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.62, 1.4, side * 0.60), Vector3(0.62, 2.28, side * 0.62), Vector2(0.24, 0.16))
	rig.on(pot, Rig.COLD)
	rig.prism(LowPoly.at(middle - Vector3(0, 0.35, 0)), 8, 0.32, 0.54, 0.72)
	rig.on(pot, Rig.BRASS)
	rig.hoop(LowPoly.at(middle + Vector3(0, 0.38, 0)), 0.52, Vector2(0.13, 0.13), 8)
	for i in 8:
		var way := Vector3(cos((i + 0.5) * TAU / 8.0), 0, sin((i + 0.5) * TAU / 8.0))
		rig.beam(middle + way * 0.54 + Vector3(0, 0.40, 0), middle + way * 0.56 + Vector3(0, 0.74, 0), Vector2(0.13, 0.15), Vector2.ZERO)
	rig.on(pot, Rig.STEEL)
	rig.rivets(LowPoly.at(middle + Vector3(0, 0.12, 0)), 0.48, 10, 0.08)
	rig.on(pot, Rig.EMBER)
	rig.prism(LowPoly.at(middle + Vector3(0, 0.34, 0)), 8, 0.44, 0.40, 0.04)


## A low, wide front. It looks through a slit in it.
static func _shield(rig: Rig, torso: int) -> void:
	var front := rig.bone(torso, Vector3(1.2, 1.5, 0), { "cast": Vector4(0.10, -0.25, 0.10, 0.18), "attack": 0.03, "idle": 0.02, "late": 0.03, "jolt": -0.02 })
	for side: float in [-1.0, 1.0]:
		rig.on(front, Rig.COLD)
		rig.beam(Vector3(0.9, 1.35, side * 0.4), Vector3(1.45, 1.40, side * 0.5), Vector2(0.24, 0.24))
		rig.on(front, Rig.STEEL)
		rig.beam(Vector3(1.86, 0.55, side * 0.42), Vector3(1.40, 2.30, side * 0.46), Vector2(0.17, 0.86), Vector2(1, 0.85), side * -13)
		rig.on(front, Rig.TEAM)
		rig.beam(Vector3(1.93, 0.72, side * 0.44), Vector3(1.66, 1.62, side * 0.46), Vector2(0.14, 0.66), Vector2(1, 0.95), side * -13)
		# Bands and bolts hold the plates, a veil of torn cloth hangs below.
		rig.on(front, Rig.STEEL)
		rig.beam(Vector3(2.01, 0.86, side * 0.12), Vector3(1.97, 0.86, side * 0.80), Vector2(0.11, 0.07))
		rig.beam(Vector3(1.82, 1.50, side * 0.12), Vector3(1.78, 1.50, side * 0.80), Vector2(0.11, 0.07))
		for at: Vector3 in [Vector3(2.00, 0.86, 0.26), Vector3(1.98, 0.86, 0.66), Vector3(1.81, 1.50, 0.26), Vector3(1.79, 1.50, 0.66)]:
			rig.beam(Vector3(at.x, at.y, side * at.z), Vector3(at.x + 0.20, at.y, side * at.z), Vector2(0.13, 0.13), Vector2.ZERO)
		for i in 3:
			rig.on(front, Rig.CLOTH)
			rig.hang(0.7, 0.05)
			rig.beam(Vector3(1.86, 0.62, side * (0.20 + i * 0.25)), Vector3(1.84, 0.14 + 0.07 * (i % 2), side * (0.22 + i * 0.27)), Vector2(0.05, 0.24), Vector2(1, 0.3))
		rig.on(front, Rig.BURNT)
		rig.horn(Vector3(1.36, 2.16, side * 0.58), Vector3(1.06, 2.62, side * 1.20), Vector3(1.42, 3.20, side * 0.96), 0.38)
		# A crown of nails: one for each child that the furnace took.
		rig.on(front, Rig.BRASS)
		for i in 3:
			rig.beam(Vector3(1.42, 2.28, side * (0.15 + i * 0.16)), Vector3(1.30, 2.74 - i * 0.07, side * (0.17 + i * 0.19)), Vector2(0.12, 0.12), Vector2.ZERO)
	rig.on(front, Rig.BRASS)
	rig.beam(Vector3(2.02, 0.45, 0), Vector3(1.46, 2.46, 0), Vector2(0.20, 0.20), Vector2(0.8, 0.8))
	for side: float in [-1.0, 1.0]:
		rig.on(front, Rig.HOLE)
		rig.box(LowPoly.at(Vector3(1.63, 1.88, side * 0.38), Vector3(0, side * -13, 15)), Vector3(0.12, 0.17, 0.52))
		rig.on(front, Rig.GLOW)
		rig.box(LowPoly.at(Vector3(1.67, 1.88, side * 0.36), Vector3(0, side * -13, 15)), Vector3(0.11, 0.08, 0.34))


static func _needle(rig: Rig, torso: int) -> void:
	var z := 1.12
	var arm := rig.bone(torso, Vector3(0.5, 2.1, z), { "way": Vector3.RIGHT, "pull": -0.35, "cast": Vector4(0.2, 0, 0, 0.4), "late": 0.02 })
	rig.on(torso, Rig.COLD)
	rig.beam(Vector3(0.6, 1.6, 0.5), Vector3(0.5, 2.1, z), Vector2(0.28, 0.28))
	rig.on(arm, Rig.TEAM)
	rig.beam(Vector3(0.05, 2.15, z), Vector3(0.95, 2.15, z), Vector2(0.36, 0.34), Vector2(0.8, 0.8))
	rig.on(arm, Rig.STEEL)
	rig.tube(Vector3(0.9, 2.15, z), Vector3(2.3, 2.08, z), 0.10, 0.05, 6)
	rig.on(arm, Rig.BRASS)
	for x: float in [0.98, 1.26, 1.54]:
		rig.prism(LowPoly.at(Vector3(x, 2.15 - (x - 0.98) * 0.04, z), Rig.FORWARD), 8, 0.19 - (x - 0.98) * 0.06, 0.19 - (x - 0.98) * 0.06, 0.09)
	rig.on(arm, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(1.90, 2.10, z), Vector3(1.66, 2.10 + side * 0.20, z), Vector2(0.10, 0.08), Vector2.ZERO)
	rig.beam(Vector3(0.10, 2.28, z), Vector3(-0.20, 2.66, z + 0.12), Vector2(0.22, 0.20), Vector2.ZERO)
	rig.beam(Vector3(0.50, 2.30, z), Vector3(0.28, 2.64, z + 0.12), Vector2(0.20, 0.18), Vector2.ZERO)
	rig.on(arm, Rig.GLOW)
	rig.tube(Vector3(2.28, 2.08, z), Vector3(2.56, 2.07, z), 0.055, 0.0, 6)


## Tongs that lift the next child out.
static func _tongs(rig: Rig, torso: int) -> void:
	var z := -1.12
	var elbow := Vector3(1.05, 2.35, z)
	var arm := rig.bone(torso, Vector3(0.5, 2.1, z), {
		"cast": Vector4(0.9, 1.6, 0.3, 1.0), "attack": 0.08, "walk": 0.06, "idle": 0.06, "rate": 0.9, "late": 0.05, "loose": 0.15, "jolt": -0.04,
	})
	rig.on(torso, Rig.COLD)
	rig.beam(Vector3(0.6, 1.6, -0.5), Vector3(0.5, 2.1, z), Vector2(0.28, 0.28))
	rig.on(arm, Rig.COLD)
	rig.beam(Vector3(0.45, 2.1, z), elbow, Vector2(0.24, 0.24), Vector2(0.8, 0.8))
	rig.on(arm, Rig.BRASS)
	rig.joint(elbow, 0.17, 0.32)
	for side: float in [-1.0, 1.0]:
		var jaw := rig.bone(arm, elbow, { "axis": Vector3.UP, "cast": Vector4(-0.5, -0.4, 0, -0.5) * side, "idle": 0.04 * side, "late": 0.09, "loose": 0.2 })
		rig.on(jaw, Rig.STEEL)
		var bend := Vector3(1.50, 2.12, z + side * 0.30)
		rig.beam(elbow, bend, Vector2(0.13, 0.13))
		rig.beam(bend, Vector3(2.05, 1.90, z + side * 0.14), Vector2(0.13, 0.13), Vector2(0.5, 0.5))
		for share: float in [0.35, 0.75]:
			var at := bend.lerp(Vector3(2.05, 1.90, z + side * 0.14), share)
			rig.beam(at, at + Vector3(0.02, 0.0, -side * 0.15), Vector2(0.09, 0.09), Vector2.ZERO)
	rig.on(arm, Rig.BURNT)
	rig.beam(Vector3(1.60, 2.02, z), Vector3(2.12, 1.86, z), Vector2(0.20, 0.24), Vector2(0.3, 0.3))


## Few faces, because there are many: a hovering dart between two blades.
static func drone(is_close: bool) -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(0.4, 0.0)
	mesh.hidden = [Vector3.DOWN]
	mesh.uv = Vector2(UnitMeshes.UPPER, Rig.TEAM)
	# A shell that is pointed at both ends, like a seed, with a bare beak.
	mesh.loft([UnitMeshes.arch(0.26, 0.19, 0.60, 0.72, 0.84), UnitMeshes.arch(-0.20, 0.22, 0.62, 0.78, 0.91), UnitMeshes.arch(-0.46, 0.12, 0.66, 0.76, 0.84)])
	mesh.uv = Vector2(UnitMeshes.UPPER, Rig.STEEL)
	mesh.loft([UnitMeshes.arch(0.72, 0.01, 0.54, 0.56, 0.58), UnitMeshes.arch(0.25, 0.15, 0.60, 0.69, 0.79)], false)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.05, 0.72, side * 0.14), Vector3(-0.55, 0.95, side * 0.72), Vector2(0.1, 0.34), Vector2.ZERO)
	mesh.uv = Vector2(UnitMeshes.UPPER, Rig.GLOW)
	mesh.beam(Vector3(-0.38, 0.72, 0), Vector3(-0.62, 0.74, 0), Vector2(0.2, 0.26), Vector2(0.4, 0.4))
	if not is_close:
		return mesh.commit()
	for side: float in [-1.0, 1.0]:
		mesh.uv = Vector2(UnitMeshes.UPPER, Rig.GLOW)
		mesh.box(LowPoly.at(Vector3(0.36, 0.68, side * 0.085), Vector3(side * 30, side * 16, -22)), Vector3(0.12, 0.025, 0.035))
		mesh.uv = Vector2(UnitMeshes.UPPER, Rig.STEEL)
		# Jaws, and a second pair of blades below the first.
		mesh.horn(Vector3(0.28, 0.60, side * 0.14), Vector3(0.66, 0.56, side * 0.28), Vector3(0.86, 0.46, side * 0.04), 0.075)
		mesh.beam(Vector3(-0.10, 0.66, side * 0.14), Vector3(-0.72, 0.60, side * 0.52), Vector2(0.06, 0.20), Vector2.ZERO)
		mesh.uv = Vector2(UnitMeshes.UPPER, Rig.BRASS)
		mesh.beam(Vector3(0.10, 0.765, side * 0.17), Vector3(-0.50, 0.965, side * 0.68), Vector2(0.05, 0.05), Vector2.ZERO)
	mesh.uv = Vector2(UnitMeshes.UPPER, Rig.BRASS)
	for x: float in [0.10, -0.12, -0.34]:
		mesh.beam(Vector3(x, 0.86, 0), Vector3(x - 0.14, 1.00, 0), Vector2(0.05, 0.05), Vector2.ZERO, 0.0, false)
	mesh.uv = Vector2(UnitMeshes.UPPER, Rig.IRON)
	mesh.tube(Vector3(-0.36, 0.73, 0), Vector3(-0.48, 0.74, 0), 0.17, 0.15, 8)
	return mesh.commit()
