class_name GiantsMesh
## The two experimentals that are not the Colossus. Both are made in a hurry, from what the
## works had: the Breaker is a ram on wheels, the Warden a shrine that walks. Both have been
## through the fire, and what broke was patched or left as it is.


static func breaker() -> Rig:
	var rig := Rig.new(1.25)
	rig.hidden = [Vector3.DOWN]
	var body := rig.bone(0, Vector3(0, 1.0, 0), { "attack": 0.06, "jolt": -0.04, "idle": 0.01, "rate": 9.0 })
	for side: float in [-1.0, 1.0]:
		for x: float in [-1.15, 0.0, 1.15]:
			_wheel(rig, body, Vector3(x, 0.55, side * 1.02), side)
	_hull(rig, body)
	_boiler(rig, body)
	_ram(rig, body)
	return rig


## A toothed wheel with spokes, and a nail on its hub for whoever comes too close.
static func _wheel(rig: Rig, body: int, hub: Vector3, side: float) -> void:
	var out := Vector3(0, 0, side)
	rig.on(body, Rig.COLD)
	rig.gear(LowPoly.at(hub - Vector3(0, 0, 0.16), Vector3(90, 0, 0)), 0.56, 0.32, 10)
	rig.on(body, Rig.STEEL)
	rig.hoop(LowPoly.at(hub + out * 0.17, Vector3(90, 0, 0)), 0.40, Vector2(0.09, 0.07), 10)
	for i in 5:
		var way := Vector3(cos(i * TAU / 5.0), sin(i * TAU / 5.0), 0)
		rig.beam(hub + out * 0.18 + way * 0.12, hub + out * 0.18 + way * 0.40, Vector2(0.09, 0.07), Vector2(0.7, 1))
	rig.on(body, Rig.BRASS)
	rig.tube(hub + out * 0.12, hub + out * 0.27, 0.19, 0.15, 8)
	rig.on(body, Rig.STEEL)
	rig.beam(hub + out * 0.25, hub + out * 0.56, Vector2(0.15, 0.15), Vector2.ZERO)


static func _hull(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.15, 0.95, 0)), Vector3(3.0, 0.62, 1.70), Vector2(0.94, 0.92))
	for side: float in [-1.0, 1.0]:
		# A plate above each wheel, and a rail that holds them.
		rig.on(body, Rig.TEAM)
		for x: float in [-1.15, 0.0, 1.15]:
			if side > 0.0 and x == 0.0:
				continue
			rig.plate(LowPoly.at(Vector3(x, 1.25, side * 1.02), Vector3(side * 9, 0, 0)), Vector3(0.98, 0.14, 0.56), 0.05)
			rig.beam(Vector3(x, 1.22, side * 1.29), Vector3(x, 0.92, side * 1.34), Vector2(0.62, 0.06), Vector2(0.3, 1))
		rig.on(body, Rig.BRASS)
		rig.beam(Vector3(-1.62, 1.30, side * 0.76), Vector3(1.50, 1.30, side * 0.76), Vector2(0.12, 0.12))
		rig.on(body, Rig.STEEL)
		for x: float in [-1.48, -0.82, -0.33, 0.33, 0.82, 1.48]:
			rig.box(LowPoly.at(Vector3(x, 1.34, side * 0.90)), Vector3(0.09, 0.09, 0.09))
		# Hooks at the back, for the chain that it drags along.
		rig.beam(Vector3(-1.62, 0.98, side * 0.52), Vector3(-1.92, 0.72, side * 0.52), Vector2(0.18, 0.16), Vector2(0.4, 0.8))
	# The middle plate on the right is lost: half of another one and a girder stand in for it.
	rig.on(body, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(-0.24, 1.27, 1.04), Vector3(14, -11, 0)), Vector3(0.52, 0.10, 0.60))
	rig.on(body, Rig.STEEL)
	rig.beam(Vector3(-0.48, 1.34, 0.80), Vector3(0.62, 1.22, 1.36), Vector2(0.11, 0.11))
	rig.chain(Vector3(-1.84, 0.78, -0.52), Vector3(-1.94, 0.52, 0), 0.20)
	rig.chain(Vector3(-1.94, 0.52, 0), Vector3(-1.84, 0.78, 0.52), 0.20)
	# What it drives over does not come out behind it.
	for i in 5:
		rig.beam(Vector3(1.25, 0.78, (i - 2) * 0.30), Vector3(1.82, 0.22, (i - 2) * 0.36), Vector2(0.20, 0.17), Vector2(0.1, 0.3))


## A furnace that lies on its side, under a roof like that of a chapel.
static func _boiler(rig: Rig, body: int) -> void:
	rig.on(body, Rig.BURNT)
	rig.tube(Vector3(-1.55, 1.62, 0), Vector3(1.05, 1.62, 0), 0.74, 0.68, 12)
	rig.on(body, Rig.COLD)
	rig.tube(Vector3(1.03, 1.62, 0), Vector3(1.28, 1.58, 0), 0.68, 0.42, 12)
	for x: float in [-1.34, -0.49, 0.36]:
		rig.on(body, Rig.BRASS)
		rig.tube(Vector3(x, 1.62, 0), Vector3(x + 0.15, 1.62, 0), 0.81, -1.0, 12)
	rig.on(body, Rig.TEAM)
	rig.loft([
		UnitMeshes.arch(0.96, 0.46, 2.04, 2.20, 2.46), UnitMeshes.arch(0.10, 0.66, 2.00, 2.30, 2.70),
		UnitMeshes.arch(-1.20, 0.64, 2.02, 2.36, 2.80), UnitMeshes.arch(-1.62, 0.44, 2.14, 2.42, 2.74),
	])
	rig.on(body, Rig.BRASS)
	rig.beam(Vector3(1.0, 2.46, 0), Vector3(0.08, 2.72, 0), Vector2(0.10, 0.11))
	rig.beam(Vector3(0.12, 2.71, 0), Vector3(-1.64, 2.80, 0), Vector2(0.10, 0.11))
	for i in 5:
		rig.beam(Vector3(0.72 - i * 0.48, 2.56 + 0.055 * i, 0), Vector3(0.54 - i * 0.50, 2.94 + 0.06 * i, 0), Vector2(0.11, 0.11), Vector2.ZERO)
	rig.on(body, Rig.COLD)
	for side: float in [-1.0, 1.0]:
		for x: float in [0.10, -0.55, -1.20]:
			if side > 0.0 and x == -0.55:
				continue
			rig.beam(Vector3(x, 2.00, side * 0.67), Vector3(x, 2.33, side * 0.545), Vector2(0.09, 0.07))
			rig.beam(Vector3(x, 2.32, side * 0.55), Vector3(x, 2.74, side * 0.03), Vector2(0.08, 0.07))
	_split(rig, body)
	# The fire shows behind, through a grate.
	rig.on(body, Rig.BRASS)
	rig.hoop(LowPoly.at(Vector3(-1.60, 1.60, 0), Rig.FORWARD), 0.54, Vector2(0.15, 0.14), 12)
	rig.on(body, Rig.FIRE)
	rig.tube(Vector3(-1.61, 1.60, 0), Vector3(-1.54, 1.60, 0), 0.46, -1.0, 12)
	rig.on(body, Rig.COLD)
	for z: float in [-0.30, -0.10, 0.10, 0.30]:
		rig.box(LowPoly.at(Vector3(-1.65, 1.60, z)), Vector3(0.07, 0.98 - absf(z) * 0.7, 0.075))
	rig.box(LowPoly.at(Vector3(-1.66, 1.60, 0)), Vector3(0.07, 0.08, 0.96))
	# Chimneys that lean back with the speed. The right one is snapped off.
	for side: float in [-1.0, 1.0]:
		var low := Vector3(-0.92, 1.95, side * 0.72)
		var top := Vector3(-1.58, 3.34, side * 0.84)
		if side > 0.0:
			var stub := low.lerp(top, 0.48)
			rig.on(body, Rig.COLD)
			rig.tube(low, stub, 0.19, 0.17)
			rig.on(body, Rig.BRASS)
			rig.ring(low, top, 0.35, 0.215, 0.10)
			rig.on(body, Rig.FIRE)
			rig.tube(stub - Vector3(0.01, -0.01, 0), stub + Vector3(-0.012, 0.035, 0), 0.12, -1.0, 6)
			rig.on(body, Rig.BURNT)
			rig.beam(stub + Vector3(-0.13, -0.08, 0), stub + Vector3(-0.30, 0.34, 0.08), Vector2(0.08, 0.17), Vector2.ZERO)
			continue
		rig.on(body, Rig.COLD)
		rig.tube(low, top, 0.19, 0.15)
		rig.tube(top - Vector3(-0.02, 0.05, 0), top + Vector3(-0.09, 0.19, side * 0.01), 0.16, 0.25)
		rig.on(body, Rig.BRASS)
		for share: float in [0.35, 0.70]:
			rig.ring(low, top, share, 0.215, 0.10)
		rig.on(body, Rig.FIRE)
		rig.tube(top + Vector3(-0.085, 0.18, side * 0.01), top + Vector3(-0.095, 0.205, side * 0.01), 0.13, 0.12)


## The furnace split along its right flank. Two clamps hold it shut, as far as they can.
static func _split(rig: Rig, body: int) -> void:
	var slope := LowPoly.at(Vector3(-0.55, 2.56, 0.31), Vector3(39, 0, 0))
	ColossusMesh.gash(rig, body, slope, Vector2(1.55, 0.86))
	# The plate that tore off still stands up at one end.
	rig.on(body, Rig.TEAM)
	rig.box(slope * LowPoly.at(Vector3(0.74, 0.22, -0.04), Vector3(0, -14, 50)), Vector3(0.44, 0.07, 0.60), Vector2(0.6, 0.7))
	ColossusMesh.gash(rig, body, LowPoly.at(Vector3(-0.40, 2.18, 0.61), Vector3(68, 0, 0)), Vector2(0.95, 0.44))
	rig.on(body, Rig.POLISHED)
	for x: float in [-1.02, -0.06]:
		var ridge := Vector3(x, 2.82, 0.02)
		var shoulder := Vector3(x + 0.04, 2.44, 0.57)
		var hem := Vector3(x + 0.04, 1.96, 0.76)
		rig.beam(ridge, shoulder, Vector2(0.16, 0.10))
		rig.beam(shoulder, hem, Vector2(0.16, 0.10))
		rig.box(LowPoly.at(hem), Vector3(0.24, 0.16, 0.14))


## A slice through the head of the ram, seen from above: wide behind, and sharp in front.
static func _wedge(y: float, tip: float, half: float) -> PackedVector3Array:
	return [Vector3(1.70, y, -half * 0.8), Vector3(2.15, y, -half), Vector3(tip, y, 0), Vector3(2.15, y, half), Vector3(1.70, y, half * 0.8)]


## It strikes forward: a helmet of iron as wide as a gate, with a blade that splits walls.
static func _ram(rig: Rig, body: int) -> void:
	var ram := rig.bone(body, Vector3(1.2, 1.45, 0), { "way": Vector3.RIGHT, "pull": 1.1 })
	rig.on(ram, Rig.POLISHED)
	rig.tube(Vector3(0.6, 1.45, 0), Vector3(1.9, 1.45, 0), 0.25, -1.0)
	rig.on(ram, Rig.COLD)
	for side: float in [-1.0, 1.0]:
		rig.tube(Vector3(0.6, 1.20, side * 0.34), Vector3(1.9, 1.20, side * 0.34), 0.085, -1.0, 6)
	rig.on(ram, Rig.STEEL)
	rig.loft([_wedge(0.48, 3.10, 0.78), _wedge(0.82, 3.46, 0.98), _wedge(1.52, 3.20, 0.98), _wedge(2.02, 2.80, 0.84)])
	rig.on(ram, Rig.TEAM)
	rig.loft([_wedge(1.94, 3.02, 0.96), _wedge(2.10, 2.98, 0.94), _wedge(2.46, 2.36, 0.34)])
	rig.on(ram, Rig.BRASS)
	var edge: Array[Vector3] = [Vector3(1.86, 2.50, 0), Vector3(2.40, 2.48, 0), Vector3(3.04, 2.08, 0), Vector3(3.26, 1.52, 0), Vector3(3.52, 0.82, 0), Vector3(3.14, 0.42, 0)]
	for i in 5:
		rig.beam(edge[i], edge[i + 1], Vector2(0.17, 0.15))
	rig.on(ram, Rig.STEEL)
	for at: Array in [[Vector3(3.42, 0.92, 0), 0.62, 0.26], [Vector3(3.26, 1.42, 0), 0.46, 0.20], [Vector3(3.10, 1.88, 0), 0.34, 0.16]]:
		rig.beam(at[0], at[0] + Vector3(at[1], 0.05, 0), Vector2(at[2], at[2]), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		# Each half of its face looks a little to the side.
		var face := LowPoly.at(Vector3(2.70, 0, side * 0.53), Vector3(0, side * 40, 0))
		rig.on(ram, Rig.HOLE)
		rig.box(face * LowPoly.at(Vector3(0.0, 1.66, side * 0.03), Vector3(0, 0, -13)), Vector3(0.66, 0.17, 0.10))
		for i in 3:
			rig.box(face * LowPoly.at(Vector3(-0.20 + i * 0.21, 1.10 - i * 0.03, side * 0.095)), Vector3(0.085, 0.44, 0.08), Vector2(0.3, 1))
		rig.on(ram, Rig.GLOW)
		rig.box(face * LowPoly.at(Vector3(0.04, 1.655, side * 0.05), Vector3(0, 0, -13)), Vector3(0.44, 0.06, 0.10))
		rig.on(ram, Rig.COLD)
		rig.box(face * LowPoly.at(Vector3(-0.02, 1.40, side * 0.10)), Vector3(1.16, 0.10, 0.09))
		rig.on(ram, Rig.STEEL)
		for i in 4:
			var root := Vector3(3.10 - i * 0.28, 0.62, side * (0.10 + i * 0.23))
			rig.beam(root, root + Vector3(0.26, -0.40, side * 0.10), Vector2(0.20, 0.18), Vector2.ZERO)
		for y: float in [0.86, 1.78]:
			rig.box(LowPoly.at(Vector3(2.02, y, side * 0.95)), Vector3(0.12, 0.12, 0.12))
		rig.on(ram, Rig.BRASS)
		rig.tube(Vector3(2.0, 2.02, side * 0.72), Vector3(2.02, 2.16, side * 0.90), 0.25, 0.21, 7)
		if side < 0.0:
			rig.horn(Vector3(2.0, 2.06, side * 0.76), Vector3(2.05, 2.75, side * 1.95), Vector3(3.35, 2.95, side * 1.30), 0.40)
		else:
			# The right horn is broken off short.
			var end := Vector3(2.16, 2.50, 1.36)
			rig.beam(Vector3(2.0, 2.06, 0.76), end, Vector2(0.38, 0.38), Vector2(0.7, 0.7))
			rig.on(ram, Rig.EMBER)
			rig.beam(end - Vector3(0.02, 0.06, 0.08), end + Vector3(0.02, 0.06, 0.08), Vector2(0.20, 0.20), Vector2(0.6, 0.6))
			rig.on(ram, Rig.BRASS)
			rig.beam(end + Vector3(-0.06, 0, 0), end + Vector3(0.02, 0.34, 0.16), Vector2(0.14, 0.12), Vector2.ZERO)


# ------------------------------------------------------------------------- warden


static func warden() -> Rig:
	var rig := Rig.new(1.15)
	rig.hidden = [Vector3.DOWN]
	rig.gait = Vector4(0.9, 0.62, 0.45, 0.08)
	rig.weight = Vector4(0.10, 0.04, 0.02, 0.05)
	var body := rig.bone(0, Vector3(0, 2.0, 0), { "attack": 0.02 })
	# Four legs carry it with care.
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			_warden_leg(rig, side, end)
	_floor(rig, body)
	_walls(rig, body)
	_spire(rig, body)
	_flame(rig, body)
	for i in 2:
		_ward(rig, body, i)
	return rig


static func _warden_leg(rig: Rig, side: float, end: float) -> void:
	var hip := Vector3(end * 0.72, 1.95, side * 0.72)
	var knee := Vector3(end * 1.35, 1.55, side * 1.18)
	var foot := Vector3(end * 1.30, 0.20, side * 1.28)
	var out := Vector3(end * 0.74, 0, side * 0.67)
	var leg := rig.leg(hip, knee, foot, 0.0 if side * end > 0.0 else 0.5)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.beam(hip, knee, Vector2(0.42, 0.40), Vector2(0.8, 0.8))
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.beam(hip + Vector3(0, 0.24, 0) + out * 0.1, knee + Vector3(0, 0.25, 0), Vector2(0.46, 0.14), Vector2(0.7, 1))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.joint(knee, 0.25, 0.54)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(knee, foot, Vector2(0.34, 0.32), Vector2(0.6, 0.6))
	# A buttress in front of the shin, which ends in a point above the knee.
	rig.beam(foot + out * 0.20 + Vector3(0, 0.08, 0), knee + out * 0.24 + Vector3(0, 0.10, 0), Vector2(0.16, 0.30), Vector2(1.3, 1.1))
	rig.beam(knee + out * 0.24 + Vector3(0, 0.08, 0), knee + out * 0.34 + Vector3(0, 0.66, 0), Vector2(0.21, 0.30), Vector2.ZERO)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	rig.prism(LowPoly.at(foot + Vector3(0, -0.20, 0)), 8, 0.36, 0.22, 0.26)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for turn: float in [-42.0, 0.0, 42.0]:
		var toe := out.rotated(Vector3.UP, deg_to_rad(turn))
		rig.beam(foot + toe * 0.16 + Vector3(0, -0.06, 0), foot + toe * 0.66 + Vector3(0, -0.20, 0), Vector2(0.18, 0.18), Vector2(0.1, 0.2))


static func _floor(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 2.05, 0)), Vector3(2.0, 0.50, 2.0), Vector2(0.9, 0.9))
	rig.prism(LowPoly.at(Vector3(0, 1.50, 0), Vector3(0, 45, 0)), 4, 0.40, 1.10, 0.34)
	rig.on(body, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(0, 2.34, 0)), Vector3(2.0, 0.11, 2.0))
	for face in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, face * 90.0, 0))
		rig.on(body, Rig.STEEL)
		for z: float in [-0.78, -0.39, 0.39, 0.78]:
			rig.beam(place * Vector3(1.0, 2.30, z), place * Vector3(1.06, 1.90, z), Vector2(0.11, 0.13), Vector2(0.3, 0.1))
		# A torn banner of its army hangs on each side.
		rig.on(body, Rig.BRASS)
		rig.beam(place * Vector3(1.05, 2.26, -0.34), place * Vector3(1.05, 2.26, 0.34), Vector2(0.10, 0.10))
		var last := Vector3(1.07, 2.24, 0)
		for k in 3:
			var next := Vector3(1.09 + k * 0.02, 1.84 - k * 0.40, 0)
			rig.on(body, Rig.CLOTH)
			rig.hang(2.3, 0.7)
			if k < 2:
				rig.plank(place, last, next, Vector2(0.05, 0.56))
			else:
				for z: float in [-0.15, 0.15]:
					rig.plank(place * LowPoly.at(Vector3(0, 0, z)), last, next + Vector3(0, 0.12 * signf(z), 0), Vector2(0.05, 0.27), Vector2(1, 0.15))
			last = next


## Pillars with pointed arches between them, and a gable above each arch.
static func _walls(rig: Rig, body: int) -> void:
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.76, 0.76]:
			var low := Vector3(x, 2.35, z)
			var top := Vector3(x * 0.96, 3.86, z * 0.96)
			rig.on(body, Rig.STEEL)
			rig.tube(low, top, 0.13, 0.10)
			rig.on(body, Rig.BRASS)
			for share: float in [0.05, 0.52, 0.93]:
				rig.ring(low, top, share, 0.17, 0.10)
			# A small tower of its own on each corner.
			var corner := Vector3(x * 1.32, 3.72, z * 1.32)
			rig.on(body, Rig.COLD)
			rig.prism(LowPoly.at(corner, Vector3(0, 45, 0)), 4, 0.19, 0.21, 0.40)
			rig.on(body, Rig.TEAM)
			if x > 0.0 and z > 0.0:
				# One of the four has lost its roof.
				ColossusMesh.stump(rig, body, corner + Vector3(0, 0.40, 0), 0.25, [0.42, 0.14, 0.24, 0.10], 45.0)
			else:
				rig.prism(LowPoly.at(corner + Vector3(0, 0.40, 0), Vector3(0, 45, 0)), 4, 0.25, 0.0, 0.82)
	for face in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, face * 90.0, 0))
		rig.on(body, Rig.BRASS)
		for side: float in [-1.0, 1.0]:
			rig.beam(place * Vector3(0.78, 3.20, side * 0.66), place * Vector3(0.78, 3.62, side * 0.42), Vector2(0.09, 0.09))
			rig.beam(place * Vector3(0.78, 3.58, side * 0.45), place * Vector3(0.78, 3.90, side * 0.01), Vector2(0.09, 0.09))
			# The edge of the gable.
			rig.beam(place * Vector3(1.03, 3.84, side * 0.72), place * Vector3(0.96, 4.76, side * 0.01), Vector2(0.12, 0.12))
		rig.on(body, Rig.COLD)
		rig.box(place * LowPoly.at(Vector3(0.90, 4.26, 0)), Vector3(0.16, 0.90, 1.34), Vector2(0.7, 0.03))
		if face == 0:
			# Its face, so that one sees where it goes.
			rig.on(body, Rig.STEEL)
			rig.beam(Vector3(0.98, 4.50, 0), Vector3(1.14, 3.66, 0), Vector2(0.16, 0.46), Vector2(0.7, 0.2))
			rig.on(body, Rig.GLOW)
			for side: float in [-1.0, 1.0]:
				rig.box(LowPoly.at(Vector3(1.125, 4.16, side * 0.095), Vector3(side * 20, side * -12, 10)), Vector3(0.07, 0.06, 0.13))
		else:
			rig.on(body, Rig.FIRE)
			rig.box(place * LowPoly.at(Vector3(0.975, 4.10, 0)), Vector3(0.05, 0.36, 0.13), Vector2(1, 0.3))


## A roof that gets steeper up to its point, with thorns along its edges. It leans since the
## fire cracked it.
static func _spire(rig: Rig, body: int) -> void:
	var levels: Array[Vector2] = [Vector2(3.84, 1.10), Vector2(4.10, 0.82), Vector2(4.72, 0.44), Vector2(5.50, 0.10)]
	var way := Vector3(-0.3, 0, 1).normalized()
	var lean: Array[Vector3] = [Vector3.ZERO, way * 0.12, way * 0.48, way * 1.10]
	var rings: Array[PackedVector3Array] = []
	for k in levels.size():
		var level := levels[k]
		var ring := PackedVector3Array([Vector3(-level.y, level.x, -level.y), Vector3(level.y, level.x, -level.y), Vector3(level.y, level.x, level.y), Vector3(-level.y, level.x, level.y)])
		for i in 4:
			ring[i] += lean[k]
		rings.append(ring)
	rig.on(body, Rig.TEAM)
	rig.loft(rings)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for k in 3:
				var a := Vector3(x * levels[k].y, levels[k].x, z * levels[k].y) + lean[k]
				var b := Vector3(x * levels[k + 1].y, levels[k + 1].x, z * levels[k + 1].y) + lean[k + 1]
				rig.on(body, Rig.COLD)
				rig.beam(a, b, Vector2(0.10, 0.10))
				if k > 0:
					rig.on(body, Rig.BRASS)
					var at := a.lerp(b, 0.35)
					rig.beam(at, at + Vector3(x * 0.17, 0.20, z * 0.17), Vector2(0.10, 0.10), Vector2.ZERO)
	rig.on(body, Rig.BRASS)
	# The point leans further than what carries it.
	var tip := LowPoly.at(Vector3(0, 5.42, 0) + lean[3], Vector3(32, 0, 9))
	rig.prism(tip, 6, 0.15, 0.17, 0.12)
	rig.prism(tip * LowPoly.at(Vector3(0, 0.12, 0)), 6, 0.12, 0.0, 0.66)
	# The crack that it bends around, on the side that was torn.
	ColossusMesh.gash(rig, body, LowPoly.at(Vector3(-0.07, 4.42, -0.35), Vector3(-40, 0, 0)), Vector2(1.05, 0.76))


## The fire that it carries, and lamps that swing below the roof.
static func _flame(rig: Rig, body: int) -> void:
	rig.on(body, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(0, 2.38, 0)), 8, 0.30, 0.52, 0.40)
	rig.on(body, Rig.BRASS)
	rig.hoop(LowPoly.at(Vector3(0, 2.78, 0)), 0.50, Vector2(0.09, 0.09), 8)
	for i in 4:
		var way := Vector3(cos(PI * 0.5 * i), 0, sin(PI * 0.5 * i))
		rig.beam(Vector3(0, 2.72, 0) + way * 0.53, Vector3(0, 3.14, 0) + way * 0.44, Vector2(0.10, 0.10), Vector2.ZERO)
	var flame := rig.bone(body, Vector3(0, 2.8, 0), { "way": Vector3.UP, "pump": 0.07, "rate": 3.0 })
	rig.on(flame, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(0, 2.78, 0)), 6, 0.40, 0.24, 0.34)
	rig.prism(LowPoly.at(Vector3(0, 3.12, 0), Vector3(4, 20, -5)), 6, 0.24, 0.0, 0.62)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var top := Vector3(x * 1.16, 3.72, z * 1.16)
			var lamp := rig.bone(body, top, { "axis": Vector3(z, 0, x), "idle": 0.09, "walk": 0.22, "rate": 1.3 + 0.2 * x + 0.1 * z, "late": 0.08, "loose": 0.4, "brace": 0.3 })
			rig.on(lamp, Rig.STEEL)
			rig.chain(top, top - Vector3(0, 0.36, 0), 0.16)
			rig.on(lamp, Rig.BRASS)
			rig.prism(LowPoly.at(top - Vector3(0, 0.50, 0)), 6, 0.15, 0.03, 0.16)
			rig.prism(LowPoly.at(top - Vector3(0, 0.78, 0)), 6, 0.05, 0.14, 0.09)
			rig.on(lamp, Rig.FIRE)
			rig.prism(LowPoly.at(top - Vector3(0, 0.69, 0)), 6, 0.10, 0.10, 0.19)


## Two rings turn around it. They are the ward.
static func _ward(rig: Rig, body: int, i: int) -> void:
	var middle := Vector3(0, 3.1, 0)
	var ring := rig.bone(body, middle, { "axis": Vector3(0.25 - 0.5 * i, 1, 0.15), "spin": 0.9 - 1.6 * i })
	var radius := 1.78 + 0.34 * i
	var snapped := i == 1
	for k in 24:
		# The outer ring is snapped: a piece is gone, and the end before the gap hangs down.
		if k % 12 == 11 or (snapped and k in [4, 5, 6, 7, 8]):
			continue
		var a := Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0))
		var b := Vector3(cos(TAU * (k + 1) / 24.0), 0, sin(TAU * (k + 1) / 24.0))
		rig.on(ring, Rig.BRASS)
		if snapped and k == 3:
			var end := middle + b * (radius + 0.20) + Vector3(0, -0.74, 0)
			rig.beam(middle + a * radius, end, Vector2(0.09, 0.15))
			rig.on(ring, Rig.EMBER)
			rig.beam(end, end + (b - a) * 0.22 + Vector3(0, -0.07, 0), Vector2(0.13, 0.17), Vector2(0.3, 0.3))
			continue
		# Only the ends at a gap can be seen.
		var open := k % 12 not in [0, 10] and not (snapped and k == 9)
		rig.beam(middle + a * radius, middle + b * radius, Vector2(0.09, 0.15), Vector2.ONE, 0.0, not open)
		if snapped and k == 9:
			rig.on(ring, Rig.EMBER)
			rig.beam(middle + a * radius, middle + a * radius - (b - a) * 0.22 + Vector3(0, 0.05, 0), Vector2(0.13, 0.17), Vector2(0.3, 0.3))
			rig.on(ring, Rig.BRASS)
		if k % 6 == 2:
			rig.beam(middle + a * radius, middle + a * (radius + 0.34), Vector2(0.11, 0.15), Vector2.ZERO)
		if k % 6 in [4, 5]:
			rig.on(ring, Rig.GLOW)
			rig.beam((middle + a * (radius + 0.05)).lerp(middle + b * (radius + 0.05), 0.12), (middle + a * (radius + 0.05)).lerp(middle + b * (radius + 0.05), 0.88), Vector2(0.11, 0.07))
