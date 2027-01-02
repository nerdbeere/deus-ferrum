extends RefCounted
## TEMPEST, what the furnace did: the cage is almost gone, and she bends under what is left of it.
## The storm runs out below and drags her pieces around with it. One electrode of three stands,
## the ring hangs in pieces, and her left arm is only a cable.

const T := preload("res://tools/saints/tempest_parts.gd")
const P := preload("res://tools/saints/tempest_kit.gd")

const Form := T.Form
const MIDDLE := T.MIDDLE


static func rig() -> Rig:
	var rig := P.Placed.new(Rig.SAINT * 0.90, 0.25)
	var torso := P.stand(rig, 3.6)
	var upright := rig.frame
	# She leans to her open side and forward.
	var bent := Transform3D(Basis(Vector3.RIGHT, -0.24) * Basis(Vector3.BACK, -0.17), Vector3.ZERO)
	bent.origin = Vector3(-0.1, 3.3, 0.15) - bent.basis * Vector3(0, 3.3, 0)
	rig.frame = upright * bent
	_wreck(rig, torso)
	_electrodes(rig, torso)
	_mask(rig, torso)
	rig.frame = upright * LowPoly.at(MIDDLE - MIDDLE * 1.12 + Vector3(0, 0.0, -0.1)) * P.scaled(Vector3.ONE * 1.12)
	T._storm(rig, torso)
	rig.frame = upright
	_spill(rig, torso)
	_ring(rig, torso)
	# The gun is too heavy for what still holds it.
	rig.frame = upright * LowPoly.at(Vector3(0.15, -0.55, 0.15), Vector3(0, 0, -9))
	T._arm(rig, torso, 1.0)
	rig.frame = upright
	_cable(rig, torso, bent)
	P.chain(rig, torso, bent * (T._out(70.0) * 1.05 + Vector3(0, 2.75, 0)), Vector3(0.50, -0.20, 1.45), 9, 0.19, 0)
	P.chain(rig, torso, bent * (T._out(190.0) * 1.00 + Vector3(0, 2.70, 0)), Vector3(-2.7, -0.22, 0.50), 11, 0.19, 2)
	P.chain(rig, torso, bent * (T._out(250.0) * 1.00 + Vector3(0, 2.75, 0)), Vector3(-0.40, 0.75, -1.15), 6, 0.19, 4)
	return rig


static func _wreck(rig: Rig, torso: int) -> void:
	# The hearth has burst in front on the left.
	rig.on(torso, Rig.BURNT)
	Form.lathe(rig, Transform3D.IDENTITY, [Vector2(0.24, 2.10), Vector2(0.70, 2.38), Vector2(1.06, 2.80), Vector2(1.16, 3.04), Vector2(0.98, 3.10)], 10, 0.07, 0.80)
	rig.on(torso, Rig.HOLE)
	Form.lathe(rig, Transform3D.IDENTITY, [Vector2(0.98, 3.10), Vector2(0.84, 2.84), Vector2(0.50, 2.46), Vector2(0.16, 2.24)], 10, 0.07, 0.80)
	rig.on(torso, Rig.BURNT)
	for piece: Array in [[24.0, 1.0], [290.0, -1.0], [262.0, -1.0]]:
		var at := T._out(piece[0])
		rig.horn(at * 1.02 + Vector3(0, 2.95, 0), at * 1.5 + Vector3(0, 2.95, 0), T._out(piece[0] - piece[1] * 14.0) * 1.75 + Vector3(0, 2.45, 0), 0.42)
	# Bars that still stand, and one that bends under the roof.
	for degrees: float in [52.0, 98.0, 176.0]:
		T._bar(rig, torso, degrees, T.CAGE, [Vector2(0.12, 0.16), Vector2(0.11, 0.13), Vector2(0.12, 0.16)], Rig.COLD)
	T._bar(rig, torso, 138.0, [Vector2(0.72, 2.80), Vector2(1.30, 3.40), Vector2(1.75, 3.95), Vector2(1.34, 4.75), Vector2(0.88, 5.40)], [Vector2(0.12, 0.16)], Rig.BURNT)
	T._bar(rig, torso, 226.0, [Vector2(0.80, 2.80), Vector2(1.35, 3.35), Vector2(1.95, 3.55), Vector2(2.30, 3.15)], [Vector2(0.14, 0.17), Vector2(0.11, 0.13), Vector2(0.01, 0.02)], Rig.BURNT, 4.0)
	T._bar(rig, torso, 262.0, [Vector2(0.88, 5.45), Vector2(1.40, 5.30), Vector2(1.95, 4.75), Vector2(2.00, 4.20)], [Vector2(0.14, 0.17), Vector2(0.11, 0.13), Vector2(0.01, 0.02)], Rig.BURNT, 3.0)
	# A crude clamp and a chain around it all: without them she would fall apart.
	rig.on(torso, Rig.STEEL)
	T._band(rig, LowPoly.at(Vector3(0, 4.10, 0), Vector3(4, 0, 6)), 1.46, 34, 196, Vector2(0.09, 0.17))
	for degrees: float in [34.0, 196.0]:
		rig.box(LowPoly.at(T._out(degrees) * 1.50 + Vector3(0, 4.12, 0), Vector3(0, -degrees, 8)), Vector3(0.40, 0.50, 0.24))
	var around: Array[Vector3] = []
	for i in 17:
		around.append(T._out(20.0 + i * 15.0) * (1.42 + 0.05 * (i % 2)) + Vector3(0, 3.35 + i * 0.085, 0))
	P.links(rig, torso, around, 16, 0.16, 0.05, false)
	# What is left of the roof, and patches nailed over the worst.
	rig.on(torso, Rig.BURNT)
	Form.lathe(rig, Transform3D.IDENTITY, [Vector2(1.06, 5.30), Vector2(1.04, 5.58), Vector2(0.72, 5.72), Vector2(0.66, 5.34)], 10, 0.10, 0.76)
	for piece: Array in [[66.0, 2.16, 4.55, 21.0, 0.2], [112.0, 1.98, 4.30, 20.0, 0.0], [158.0, 1.55, 4.95, 18.0, 0.5]]:
		rig.on(torso, T.ENAMEL)
		var rows: Array[PackedVector3Array] = []
		for k in 4:
			var t := k / 3.0
			var r: float = lerpf(0.80, piece[1], t)
			var y: float = lerpf(5.90, piece[2], t) + 0.14 * sin(t * PI)
			rows.append(PackedVector3Array([T._out(piece[0] - piece[3]) * r + Vector3(0, y + piece[4] * t, 0), T._out(piece[0]) * (r + 0.12) + Vector3(0, y + 0.07 - 0.2 * t, 0), T._out(piece[0] + piece[3]) * (r - 0.25 * t) + Vector3(0, y + 0.2 * t, 0)]))
		T._plate(rig, rows, 0.10, Vector3.ZERO)
	for piece: Array in [[84.0, 3.55, 4.45, 17.0], [122.0, 3.10, 4.05, 15.0]]:
		rig.on(torso, Rig.RUST)
		var rows: Array[PackedVector3Array] = []
		for y: float in [piece[1], piece[2]]:
			rows.append(PackedVector3Array([T._out(piece[0] - piece[3]) * 1.40 + Vector3(0, y, 0), T._out(piece[0] + piece[3]) * 1.40 + Vector3(0, y + 0.14, 0)]))
		T._plate(rig, rows, 0.09, Vector3.ZERO)
		rig.on(torso, Rig.STEEL)
		for row in rows:
			for p in row:
				var nail := p.lerp(Vector3(0, p.y, 0), 0.10)
				rig.beam(nail, nail + (p * Vector3(1, 0, 1)).normalized() * 0.34, Vector2(0.14, 0.14), Vector2(0.4, 0.4))


static func _electrodes(rig: Rig, torso: int) -> void:
	# This one still burns, hotter than all three did.
	var tall := P.electrode(rig, torso, P.leaning(T._out(118.0) * 0.96 + Vector3(0, 5.45, 0), 118.0, 21.0), Vector3(1.10, 0.98, 1.10), 3, 7, 10, 9.0)
	# The left one broke in its winding, and the wire has sprung open.
	var stump := P.leaning(T._out(262.0) * 0.95 + Vector3(0, 5.35, 0), 262.0, 30.0)
	rig.on(torso, Rig.COLD)
	Form.lathe(rig, stump, [Vector2(0.52, -0.20), Vector2(0.56, 0.22), Vector2(0.30, 0.34)], 8)
	rig.on(torso, T.PALE)
	T._insulator(rig, stump * LowPoly.at(Vector3(0, 0.20, 0)), 0.44, 0.40, 2)
	rig.on(torso, Rig.BRASS)
	T._winding(rig, stump * LowPoly.at(Vector3(0, 0.60, 0)), 0.46, 0.36, 3, 10)
	var wire: Array[Vector3] = []
	for i in 9:
		wire.append(stump * (T._out(i * 62.0) * (0.44 + i * 0.045) + Vector3(0, 0.95 + i * 0.07, 0)))
	Form.sweep(rig, wire, [Vector2(0.055, 0.055)], 4, stump.basis.y)
	rig.on(torso, T.GRAPHITE)
	for k in 4:
		rig.beam(stump * (T._out(k * 90.0) * 0.12 + Vector3(0, 0.9, 0)), stump * (T._out(k * 90.0 + 20.0) * 0.22 + Vector3(0, 1.22 + 0.16 * (k % 3), 0)), Vector2(0.20, 0.20), Vector2(0.1, 0.3))
	# Its other half floats where it broke off.
	var moves := P.plunge(Vector3.UP)
	moves.merge({ "axis": Vector3(0.4, 0.3, 1), "idle": 0.16, "pump": 0.06, "rate": 2.1, "cast": Vector4(0.3, -0.35, 0.4, 0.6), "walk": 0.12 })
	var piece := rig.bone(torso, stump * Vector3(0.1, 1.9, 0), moves)
	var broken := stump * LowPoly.at(Vector3(0.15, 1.70, 0.15), Vector3(24, 0, 34))
	rig.on(piece, T.GRAPHITE)
	Form.lathe(rig, broken, [Vector2(0.01, -0.22), Vector2(0.20, 0.0), Vector2(0.23, 0.10), Vector2(0.23, 0.52), Vector2(0.20, 0.58)], 8)
	rig.on(piece, T.HOT)
	Form.lathe(rig, broken, [Vector2(0.20, 0.56), Vector2(0.20, 0.72), Vector2(0.06, 0.92), Vector2(0.0, 0.94)], 8)
	T._lightning(rig, torso, stump * Vector3(0, 1.15, 0), broken * Vector3(0, 0.0, 0), 0.20, 0.13, 3, 3)
	T._lightning(rig, torso, broken * Vector3(0, 0.75, 0), tall, 0.36, 0.12, 7, 5, P.plunge(Vector3.UP))


## The left half of her mask is gone, and behind it there is only light.
static func _mask(rig: Rig, torso: int) -> void:
	var place := LowPoly.at(Vector3(1.48, 5.62, 0.05), Vector3(5, 8, -12)) * P.scaled(Vector3.ONE * 1.25)
	var head := P.mask(rig, torso, Vector3(0.9, 5.45, -0.1), place, [
		[Vector3(0.0, 0.80, 0.10), Vector3(-0.10, 1.50, 0.16), Vector3(-0.45, 1.95, 0.42)],
		[Vector3(0.0, 0.60, 0.32), Vector3(-0.16, 0.95, 0.72), Vector3(-0.30, 0.78, 1.10)],
	], 0.22)
	var before := rig.frame
	rig.frame = before * place
	rig.on(head, T.HEART)
	rig.loft([
		PackedVector3Array([Vector3(-0.16, -0.50, -0.20), Vector3(0.12, -0.50, -0.10), Vector3(0.12, -0.50, 0.05), Vector3(-0.16, -0.50, 0.05)]),
		PackedVector3Array([Vector3(-0.18, 0.25, -0.36), Vector3(0.10, 0.25, -0.24), Vector3(0.14, 0.25, 0.05), Vector3(-0.18, 0.25, 0.05)]),
		PackedVector3Array([Vector3(-0.16, 0.78, -0.18), Vector3(0.04, 0.78, -0.10), Vector3(0.04, 0.78, 0.05), Vector3(-0.16, 0.78, 0.05)]),
	])
	rig.on(head, Rig.BURNT)
	for p: Array in [[Vector3(0.10, 0.90, -0.10), Vector3(0.06, 0.72, -0.44), Vector3(0.02, 0.46, -0.62)], [Vector3(0.14, -0.42, -0.06), Vector3(0.14, -0.34, -0.34), Vector3(0.05, -0.12, -0.50)]]:
		rig.horn(p[0], p[1], p[2], 0.22)
	# Wire holds the crack shut.
	rig.on(head, Rig.RUST)
	for y: float in [-0.75, -0.15, 0.66]:
		rig.beam(Vector3(0.40 + minf(y, 0.0) * 0.20, y, -0.12), Vector3(0.24 + minf(y, 0.0) * 0.16, y + 0.10, 0.28), Vector2(0.07, 0.09))
	rig.frame = before


## The storm runs to the ground, and what it tore off circles in it.
static func _spill(rig: Rig, torso: int) -> void:
	T._lightning(rig, torso, Vector3(0.35, 3.0, -0.35), Vector3(0.95, -0.22, -0.55), 0.34, 0.15, 6, 1)
	T._lightning(rig, torso, Vector3(0.15, 2.9, -0.1), Vector3(-0.35, -0.22, 0.35), 0.30, 0.11, 6, 3)
	var debris := rig.bone(torso, Vector3.ZERO, { "axis": Vector3.UP, "spin": 1.5, "cast": Vector4(1.5, 3, -2, 7), "pump": 0.10, "rate": 1.7 })
	for i in 11:
		var t := i / 10.0
		var at := T._out(i * 137.5) * lerpf(0.55, 1.75, t) + Vector3(0, lerpf(0.35, 2.7, t), 0)
		var way := (T._out(i * 137.5 + 90.0) + Vector3(0, 0.5 - 0.3 * (i % 3), 0)).normalized()
		rig.on(debris, [Rig.BURNT, Rig.COLD, Rig.RUST][i % 3])
		rig.beam(at - way * 0.18, at + way * (0.22 + 0.07 * (i % 4)), Vector2(0.26, 0.15), Vector2(0.15, 0.6), i * 31.0)


## Four pieces, each where it stopped.
static func _ring(rig: Rig, torso: int) -> void:
	var tilt := Basis(Vector3(-0.45, 0, -1).normalized(), 0.34)
	var i := 0
	var ends: Array[Vector3] = []
	# From and to in degrees, how far it has moved and turned, whether wire is left on it.
	for piece: Array in [[48.0, 104.0, Vector3(0, 0.25, 0.10), Vector3(0, 0, 0), true], [122.0, 178.0, Vector3(-0.30, -0.35, 0.25), Vector3(14, 0, -10), false], [196.0, 244.0, Vector3(-0.35, -1.30, -0.20), Vector3(-22, 0, 16), true], [282.0, 322.0, Vector3(0.10, -0.45, -0.05), Vector3(8, 0, 10), true]]:
		var place: Transform3D = Transform3D(tilt, T.RING) * LowPoly.at(piece[2], piece[3])
		var middle := place * (T._out((piece[0] + piece[1]) * 0.5) * 3.0)
		var ring := rig.bone(torso, middle, { "axis": Vector3(0.5, 1, 0.4 * (i - 1.5)), "idle": 0.13, "pump": 0.10, "rate": 1.3 + i * 0.6, "cast": Vector4(0.15, -0.2, 0.25, 0.35) * (1.0 if i % 2 == 0 else -1.0), "push": Vector4(0.05, 0.12, -0.12, 0.2), "late": 0.04 + i * 0.03, "loose": 0.2, "walk": 0.08, "attack": 0.08 })
		rig.on(ring, Rig.BURNT)
		T._band(rig, place, 3.0, piece[0] + 4.0, piece[1] - 4.0, Vector2(0.14, 0.21))
		for end: Array in [[piece[0] + 4.0, -1.0], [piece[1] - 4.0, 1.0]]:
			var path: Array[Vector3] = []
			for k in 3:
				path.append(place * (T._out(end[0] + end[1] * k * 4.0) * (3.0 + k * k * 0.06)))
			Form.sweep(rig, path, [Vector2(0.14, 0.21), Vector2(0.11, 0.15), Vector2(0.01, 0.02)], 4, place.basis.y)
			ends.append(path[1])
		if piece[4]:
			T._wound_band(rig, ring, place, 3.0, piece[0] + 12.0, piece[1] - 20.0, 7)
		rig.on(ring, Rig.STEEL)
		var a: float = piece[1] - 10.0
		rig.beam(place * (T._out(a) * 3.1), place * (T._out(a + 3.0) * 3.85 + Vector3(0, 0.1, 0)), Vector2(0.24, 0.24), Vector2.ZERO)
		i += 1
	# They still feel each other.
	for k in 3:
		T._lightning(rig, torso, ends[k * 2 + 1], ends[k * 2 + 2], 0.20, 0.09, 5, 6 + k * 2)


## Her left arm: a frayed cable with three hooks, and a spark that is too large for them.
static func _cable(rig: Rig, torso: int, bent: Transform3D) -> void:
	var top := bent * (T._out(268.0) * 1.15 + Vector3(0, 5.25, 0))
	var hand := Vector3(1.05, 2.60, -2.75)
	var arm := rig.bone(torso, top, { "cast": Vector4(1.0, 0.8, -0.7, 1.35), "attack": 0.14, "idle": 0.07, "rate": 2.2, "late": 0.06, "loose": 0.4, "brace": 0.25, "walk": 0.08 })
	var path := Form.spline([top, top + Vector3(-0.35, -0.35, -0.75), Vector3(-0.35, 2.75, -2.45), Vector3(0.35, 2.35, -2.75), hand], 4)
	rig.on(arm, Rig.COLD)
	Form.sweep(rig, path, [Vector2(0.19, 0.19), Vector2(0.15, 0.15), Vector2(0.17, 0.17)], 6, Vector3.BACK)
	rig.on(arm, Rig.BRASS)
	for k: int in [3, 7, 11]:
		rig.ring(path[k], path[k + 1], 0.5, 0.25, 0.26, 8)
	for k in 4:
		var around := Vector3.UP.rotated(Vector3.RIGHT, k * TAU / 4.0 + 0.5)
		rig.horn(path[9] + around * 0.10, path[10] + around * 0.34, path[11] + around * (0.45 + 0.12 * (k % 2)) - Vector3(0.2, 0, 0), 0.10)
	rig.on(arm, Rig.BURNT)
	for k in 3:
		var around := Vector3.UP.rotated(Vector3.RIGHT, k * TAU / 3.0 + 0.9)
		Form.sweep(rig, Form.spline([hand - Vector3(0.1, 0, 0) + around * 0.10, hand + Vector3(0.25, 0, 0) + around * 0.60, hand + Vector3(0.90, 0, 0) + around * 0.66, hand + Vector3(1.40, 0, 0) + around * (0.15 + 0.15 * k)], 3), [Vector2(0.13, 0.11), Vector2(0.11, 0.09), Vector2(0.01, 0.01)], 4, Vector3.RIGHT.cross(around))
	var at := hand + Vector3(0.68, 0, 0)
	var spark := rig.bone(arm, at, { "axis": Vector3(1, 0.4, 0.3), "spin": 5.0, "pump": 0.07, "rate": 9.0, "cast": Vector4(9, 4, 2, 9) })
	rig.on(spark, T.HEART)
	rig.prism(LowPoly.at(at), 5, 0.36, 0.0, 0.52)
	rig.prism(LowPoly.at(at - Vector3(0, 0.42, 0)), 5, 0.0, 0.36, 0.42)
	# Lightning does the work of the bones that she lost.
	T._lightning(rig, arm, top, hand, 0.34, 0.12, 7, 10)
