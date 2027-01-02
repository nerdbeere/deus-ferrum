extends RefCounted
## BARROW after the furnace. He broke down, and he built himself again from those he had eaten: no
## leg is like another, chains hold the jib, and through the torn hopper one sees the ember.

const P := preload("res://tools/saints/barrow_kit.gd")

const T := P.T
const F := P.F
const Maw := F.Maw
const SHOULDER := Vector3(0.35, 2.55, -1.90)
const HUB := Vector3(2.42, 0.42, 0)
const BUCKETS := 8


static func rig() -> Rig:
	var rig := P.Placed.new(Rig.SAINT * 0.88)
	var joints := P.start(rig)
	rig.gait.w = 0.13
	_legs(rig)
	# He hangs forward and to the left, where the wheel pulls.
	var sunk := Basis(Vector3.BACK, -0.13) * Basis(Vector3.RIGHT, -0.15)
	rig.put_around(Vector3(-0.4, 1.7, 0), sunk)
	F._belly(rig, joints[0])
	_hopper(rig, joints[1])
	Maw.drums(rig, joints[1])
	Maw.heap(rig, joints[1])
	_boiler(rig, joints[1])
	rig.put_around(Vector3(1.0, 1.95, 0), Basis(Vector3.BACK, -0.16) * Basis(Vector3.RIGHT, 0.24), Vector3(0.10, -0.10, 0))
	Maw.mask(rig, joints[1])
	_patch_mask(rig, rig.last())
	rig.put()
	_arm(rig, joints[1])
	_crane(rig, joints[1])
	return rig


## Two are still his own. The others come from wrecks.
static func _legs(rig: Rig) -> void:
	F._leg(rig, 1.0, 0)
	_girder_leg(rig, 1.0, 1)
	_drum_leg(rig, 1.0, 2)
	_girder_leg(rig, -1.0, 0)
	F._leg(rig, -1.0, 1)
	_drum_leg(rig, -1.0, 2)


## A crutch: a bare girder, tied on with a chain.
static func _girder_leg(rig: Rig, side: float, i: int) -> void:
	var hip := Vector3(0.50 - i * 1.10, 1.45, side * 0.72)
	var knee := Vector3(0.72 - i * 1.30, 2.30, side * 2.00)
	var foot := Vector3(0.80 - i * 1.36, 0.16, side * 2.45)
	var leg := rig.leg(hip, knee, foot, P.phase(side, i), 0.5 if i == 0 else 0.0, 2)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.beam(hip, knee + Vector3(0, 0.10, side * 0.18), Vector2(0.34, 0.40), Vector2(0.8, 0.8))
	rig.on_leg(leg, Rig.THIGH, Rig.STEEL)
	rig.chain(hip + Vector3(0.25, 0.25, side * 0.2), knee + Vector3(0.10, 0.20, 0), 0.26)
	rig.on_leg(leg, Rig.SHIN, Rig.RUST)
	F.truss(rig, knee + Vector3(0, 0.55, -side * 0.10), foot + Vector3(0, 0.1, 0), 0.19, 0.15, 5, 0.10)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.joint(knee, 0.22, 0.60)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	rig.beam(foot + Vector3(0, 0.30, 0), foot + Vector3(0, -0.16, 0), Vector2(0.44, 0.44), Vector2(0.9, 0.9))
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	for turn: float in [-60.0, 60.0, 180.0]:
		var toe := Vector3(0, 0, side).rotated(Vector3.UP, deg_to_rad(turn))
		rig.beam(foot + toe * 0.15, foot + toe * 0.62 + Vector3(0, -0.14, 0), Vector2(0.20, 0.20), Vector2(0.5, 0.3))


## The wheel of a tank, and the barrel of its gun.
static func _drum_leg(rig: Rig, side: float, i: int) -> void:
	var hip := Vector3(0.50 - i * 1.10, 1.45, side * 0.72)
	var knee := Vector3(0.66 - i * 1.34, 1.60, side * 1.80)
	var foot := Vector3(0.74 - i * 1.44, 0.46, side * 2.05)
	var leg := rig.leg(hip, knee, foot, P.phase(side, i))
	rig.on_leg(leg, Rig.THIGH, Rig.BURNT)
	T.sweep(rig, [hip, knee], [Vector2(0.30, 0.34), Vector2(0.38, 0.40)], 6, Vector3.RIGHT)
	rig.on_leg(leg, Rig.THIGH, F.OLD)
	T.slab(rig, hip + Vector3(-0.3, 0.38, 0.0), hip + Vector3(0.4, 0.34, 0.0), knee + Vector3(0.62, 0.42, side * 0.3), knee + Vector3(-0.40, 0.56, side * 0.2), 0.12, 0.04)
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.tube(knee, foot, 0.22, 0.20, 8)
	rig.on_leg(leg, Rig.SHIN, Rig.RUST)
	rig.ring(knee, foot, 0.35, 0.30, 0.20)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	T.lathe(rig, LowPoly.at(foot - Vector3(0, 0, 0.26), P.AXLE), [Vector2(0.14, 0), Vector2(0.40, 0), Vector2(0.46, 0.06), Vector2(0.46, 0.46), Vector2(0.40, 0.52), Vector2(0.14, 0.52)], 10)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	rig.joint(foot, 0.16, 0.66)


## A wall of the hopper from one corner to the next, with an upper edge that is torn to shreds.
static func _torn(rig: Rig, torso: int, i: int, edge: Array[float]) -> void:
	var inner := Maw.MIDDLE
	for k in edge.size() - 1:
		var s := k / float(edge.size() - 1)
		var e := (k + 1.0) / (edge.size() - 1)
		var a := Maw._corner(0.4, i).lerp(Maw._corner(0.4, i + 1), s)
		var b := Maw._corner(0.4, i).lerp(Maw._corner(0.4, i + 1), e)
		var c := Maw._corner(edge[k + 1], i).lerp(Maw._corner(edge[k + 1], i + 1), e)
		var d := Maw._corner(edge[k], i).lerp(Maw._corner(edge[k], i + 1), s)
		# Shreds bend outwards, where it burst.
		c += (c - inner) * Vector3(0.16, 0, 0.16)
		d += (d - inner) * Vector3(0.16, 0, 0.16)
		rig.on(torso, Rig.BURNT)
		F.plate(rig, a, b, c, d, inner, 0.09, 0.01)


static func _hopper(rig: Rig, torso: int) -> void:
	rig.on(torso, F.EMBER)
	T.slab(rig, Vector3(-1.5, 2.36, -0.9), Vector3(0.98, 2.24, -0.9), Vector3(0.98, 2.24, 0.95), Vector3(-1.5, 2.36, 0.95), 0.10)
	# The corner in front on his right has burst. What he carries shines through.
	_torn(rig, torso, 0, [2.6, 2.1, 1.5, 1.0])
	_torn(rig, torso, 1, [0.9, 0.7, 0.9])
	_torn(rig, torso, 2, [0.9, 1.2, 1.1, 1.9, 2.5])
	for i: int in [3, 4, 5, 6, 7]:
		rig.on(torso, Rig.COLD)
		for k in 3:
			T.quad(rig, Maw._corner(k, i), Maw._corner(k, i + 1), Maw._corner(k + 1, i + 1), Maw._corner(k + 1, i), Maw.MIDDLE)
		rig.on(torso, F.INSIDE)
		for k: float in [2.0, 1.0]:
			var a := Maw._corner(k, i, 0.14)
			T.quad(rig, a, Maw._corner(k, i + 1, 0.14), Maw._corner(k + 1, i + 1, 0.14), Maw._corner(k + 1, i, 0.14), (a - Maw.MIDDLE) * 3.0 + Maw.MIDDLE)
	# Bent ribs still stand in the gap, and melt ran out between them.
	rig.on(torso, Rig.COLD)
	for bar: Array in [[0.30, 0, 0.20], [0.80, 1, 0.10], [0.45, 2, 0.34]]:
		var path: Array[Vector3] = []
		for k in 4:
			var p := Maw._corner(k, bar[1]).lerp(Maw._corner(k, bar[1] + 1), bar[0])
			path.append(p + (p - Maw.MIDDLE) * Vector3(1, 0, 1) * bar[2] * (k / 3.0) * (1.0 if k < 3 else 1.9))
		T.sweep(rig, path, [Vector2(0.09, 0.09), Vector2(0.07, 0.07)], 4)
	rig.on(torso, F.EMBER)
	T.sweep(rig, [Vector3(0.72, 2.30, 0.62), Vector3(0.96, 2.12, 0.86), Vector3(0.94, 1.66, 0.92), Vector3(0.93, 1.05, 0.90)], [Vector2(0.10, 0.34), Vector2(0.09, 0.20), Vector2(0.07, 0.10), Vector2(0.01, 0.02)], 5, Vector3(0.7, 0, -0.7))
	T.sweep(rig, [Vector3(0.96, 2.20, 0.42), Vector3(1.10, 1.98, 0.50), Vector3(1.08, 1.52, 0.52)], [Vector2(0.07, 0.14), Vector2(0.06, 0.07), Vector2(0.01, 0.01)], 5, Vector3(0.7, 0, -0.7))
	# Patches, nailed on crooked, and what is left of the lip.
	for patch: Array in [[3, 0.1, 0.9, 0.7, 2.0, Rig.RUST], [4, -0.1, 0.8, 1.6, 2.9, F.OLD], [5, 0.1, 1.0, 0.8, 2.2, Rig.RUST], [6, 0.0, 0.46, 0.9, 2.5, F.OLD], [6, 0.5, 1.05, 1.5, 2.9, Rig.RUST], [7, 0.1, 1.1, 0.8, 1.9, Rig.TEAM]]:
		rig.on(torso, patch[5])
		var i: int = patch[0]
		var on_it := func(level: float, share: float) -> Vector3: return Maw._corner(level, i).lerp(Maw._corner(level, i + 1), share)
		F.plate(rig, on_it.call(patch[3] + 0.15, patch[1]), on_it.call(patch[3], patch[2]), on_it.call(patch[4] - 0.1, patch[2] - 0.05), on_it.call(patch[4], patch[1] + 0.07), Maw.MIDDLE, 0.11, 0.04)
	for piece: Array in [[3, 0.35, 1.0], [4, 0.0, 1.0], [5, 0.0, 1.0], [6, 0.0, 0.7], [7, 0.3, 1.1]]:
		rig.on(torso, Rig.STEEL if piece[0] != 4 else Rig.BRASS)
		var a := Maw._corner(3.0, piece[0]).lerp(Maw._corner(3.0, piece[0] + 1), piece[1])
		var b := Maw._corner(3.0, piece[0]).lerp(Maw._corner(3.0, piece[0] + 1), piece[2])
		rig.beam(a, b, Vector2(0.24, 0.26))
	rig.on(torso, F.GROUND)
	for tooth: Array in [[3, 0.55, 0.9], [4, 0.1, 1.5], [4, 0.6, 0.5], [5, 0.2, 1.2], [6, 0.15, 1.1], [6, 0.62, 0.45]]:
		var from := Maw._corner(3.0, tooth[0]).lerp(Maw._corner(3.0, tooth[0] + 1), tooth[1])
		var inward := (Vector3(Maw.MIDDLE.x, from.y, from.z * 0.3) - from).normalized()
		rig.horn(from, from - inward * 0.25 + Vector3(0, tooth[2] * 0.9, 0), from + inward * tooth[2] * 0.5 + Vector3(0, tooth[2] * 1.3, 0), 0.42)
	# A chain holds all of it together.
	rig.on(torso, Rig.STEEL)
	for i: int in [1, 2, 3, 4, 5, 6, 7, 8]:
		var push := Vector3(1.10, 1, 1.12)
		rig.chain(Maw._corner(1.25 + 0.25 * (i % 2), i) * push + Vector3(0.04, 0, 0), Maw._corner(1.25 + 0.25 * ((i + 1) % 2), i + 1) * push + Vector3(0.04, 0, 0), 0.34)


## He breathes through the boiler of a drowned engine. It burst too, and two clamps hold it.
static func _boiler(rig: Rig, torso: int) -> void:
	var back := LowPoly.at(Vector3(-1.35, 2.20, 0.10), Vector3(8, 0, 100))
	rig.on(torso, Rig.RUST)
	T.lathe(rig, back, [Vector2(0.80, 0), Vector2(0.84, 1.45), Vector2(0.60, 1.80), Vector2(0, 1.90)], 12, 0.10, 0.84)
	rig.on(torso, F.EMBER)
	T.lathe(rig, back, [Vector2(0.62, 0.1), Vector2(0.62, 1.40), Vector2(0, 1.6)], 8)
	rig.on(torso, Rig.COLD)
	for y: float in [0.32, 1.12]:
		T.lathe(rig, back, [Vector2(0.84, y), Vector2(0.94, y), Vector2(0.94, y + 0.20), Vector2(0.84, y + 0.20)], 12)
	var flue := T.spline([Vector3(-2.1, 2.9, 0.3), Vector3(-2.2, 3.8, 0.35), Vector3(-2.55, 4.25, 0.55)], 2)
	T.sweep(rig, flue, [Vector2(0.20, 0.20), Vector2(0.18, 0.18)], 7)
	# The other flue broke off, and lies against the boiler.
	rig.on(torso, Rig.BURNT)
	rig.tube(Vector3(-2.0, 2.8, -0.45), Vector3(-2.05, 3.25, -0.50), 0.20, 0.17, 7)
	rig.tube(Vector3(-2.15, 3.2, -0.60), Vector3(-2.9, 2.1, -1.10), 0.18, 0.18, 7)
	rig.on(torso, Rig.STEEL)
	rig.chain(Vector3(-2.6, 2.95, 0.3), Vector3(-2.65, 2.3, -1.05), 0.24)


## Nobody knows what he would see with the left eye. A plate is nailed over it.
static func _patch_mask(rig: Rig, head: int) -> void:
	var before := rig.frame
	rig.frame = before * Transform3D(Basis(Vector3.BACK, 0.52).scaled(Vector3.ONE * 1.28), Vector3(1.90, 1.96, 0))
	rig.on(head, Rig.RUST)
	F.plate(rig, Vector3(0.43, 0.20, -0.08), Vector3(0.20, 0.14, -0.56), Vector3(0.16, -0.24, -0.58), Vector3(0.42, -0.16, -0.05), Vector3(-0.3, 0, -0.2), 0.08, 0.02)
	rig.on(head, Rig.STEEL)
	for p: Vector3 in [Vector3(0.45, 0.10, -0.14), Vector3(0.30, 0.04, -0.50), Vector3(0.43, -0.10, -0.12), Vector3(0.27, -0.14, -0.50)]:
		rig.box(LowPoly.at(p), Vector3(0.12, 0.08, 0.08))
	# The other cheek is open.
	rig.on(head, F.EMBER)
	T.sweep(rig, [Vector3(0.29, -0.10, 0.30), Vector3(0.30, -0.30, 0.22), Vector3(0.24, -0.48, 0.26), Vector3(0.20, -0.72, 0.16)], [Vector2(0.03, 0.05), Vector2(0.03, 0.03), Vector2(0.01, 0.01)], 4)
	rig.frame = before


## Only one girder of the arm is left. The wheel hangs askew on it, and chains keep it there.
static func _arm(rig: Rig, torso: int) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(14.0)) * Basis(Vector3.RIGHT, 0.17)
	var across := turn * Vector3.BACK
	var hub := SHOULDER + turn * HUB
	rig.on(torso, Rig.COLD)
	T.sweep(rig, [Vector3(-0.1, 1.7, -0.7), Vector3(0.1, 1.9, -1.35), SHOULDER], [Vector2(0.34, 0.50), Vector2(0.28, 0.38)], 6, Vector3.RIGHT)
	var boom := rig.bone(torso, SHOULDER, { "axis": across, "cast": Vector4(-0.02, 0.24, 0.46, 0.30), "attack": -0.12, "idle": 0.016, "rate": 0.8, "walk": 0.02, "jolt": -0.01 })
	rig.on(boom, Rig.COLD)
	T.lathe(rig, Transform3D(turn, SHOULDER) * LowPoly.at(Vector3(0, 0, -0.70), P.AXLE), [Vector2(0, 0), Vector2(0.44, 0), Vector2(0.46, 0.30), Vector2(0.34, 0.36), Vector2(0.34, 1.1), Vector2(0, 1.1)], 9)
	var path: Array[Vector3] = []
	for p: Vector3 in [Vector3(-0.1, 0, 0.50), Vector3(0.75, 0.40, 0.56), Vector3(1.6, 0.46, 0.60), HUB + Vector3(0, 0, 0.60)]:
		path.append(SHOULDER + turn * p)
	rig.on(boom, Rig.RUST)
	T.sweep(rig, T.spline(path, 3), [Vector2(0.36, 0.10), Vector2(0.30, 0.10), Vector2(0.20, 0.10)], 4, across)
	# The outer one broke off.
	rig.on(boom, Rig.BURNT)
	rig.beam(SHOULDER + turn * Vector3(0, 0, -0.55), SHOULDER + turn * Vector3(0.95, 0.42, -0.62), Vector2(0.56, 0.18), Vector2(0.3, 0.6))
	rig.on(boom, Rig.STEEL)
	rig.joint(hub, 0.24, 1.5)
	rig.chain(SHOULDER + turn * Vector3(0.1, 0.45, -0.4), hub + turn * Vector3(0, 0.1, -0.66), 0.30)
	rig.chain(SHOULDER + turn * Vector3(0.1, 0.55, 0.1), SHOULDER + turn * Vector3(1.5, 0.75, 0.60), 0.28)
	# The chute is a sheet of tin.
	rig.on(boom, Rig.RUST)
	T.slab(rig, Vector3(1.75, 3.55, -1.62), Vector3(1.95, 3.60, -1.02), Vector3(0.55, 3.02, -0.40), Vector3(0.50, 3.02, -1.10), 0.07)
	rig.beam(Vector3(1.3, 3.35, -1.2), SHOULDER + turn * Vector3(1.0, 0.4, 0.5), Vector2(0.12, 0.12))
	_wheel(rig, boom, hub, turn)


static func _wheel(rig: Rig, boom: int, hub: Vector3, turn: Basis) -> void:
	var step := TAU / BUCKETS
	var wheel := rig.bone(boom, hub, { "axis": turn * Vector3.BACK, "spin": 0.42, "cast": Vector4(-3, -4, -6, -8) * step, "attack": -0.62 })
	var before := rig.frame
	rig.frame = before * Transform3D(turn, hub)
	for side: float in [-1.0, 1.0]:
		# The rims are broken at different places, and bent there.
		var from := 0.10 if side > 0.0 else 0.30
		var share := 0.78 if side > 0.0 else 0.66
		var rim: Array[Vector3] = []
		for k in 19:
			var t := k / 18.0
			var angle := TAU * (from + share * t)
			var bent := pow(absf(t * 2.0 - 1.0), 6.0)
			rim.append(Vector3(cos(angle), sin(angle), 0) * (1.28 - 0.24 * bent) + Vector3(0, 0, side * (0.34 + 0.22 * bent)))
		rig.on(wheel, Rig.COLD)
		T.sweep(rig, rim, [Vector2(0.15, 0.09)], 4, Vector3.BACK)
		for i in BUCKETS:
			var angle := (i + 0.5) * step
			var out := Vector3.RIGHT.rotated(Vector3.BACK, angle)
			var long := 1.22
			if (i + (2 if side > 0.0 else 0)) % 8 in [1, 6]:
				# Broken off.
				long = 0.62
			rig.on(wheel, [Rig.RUST, Rig.COLD, F.OLD, Rig.COLD][i % 4])
			rig.beam(out * 0.2 + Vector3(0, 0, side * 0.36), out * long + Vector3(0, 0, side * 0.34), Vector2(0.24, 0.13), Vector2(0.6, 0.8) if long > 1.0 else Vector2(0.2, 0.7))
		rig.on(wheel, Rig.COLD)
		T.lathe(rig, LowPoly.at(Vector3(0, 0, side * 0.38 - 0.12), P.AXLE), [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.44, 0.24), Vector2(0, 0.24)], 10)
	# His ember runs into the hub, where the grease once was.
	rig.on(wheel, F.EMBER)
	T.annulus(rig, LowPoly.at(Vector3.ZERO, P.AXLE), 0.0, 0.34, 0.46, 8)
	for i in BUCKETS:
		if i in [2, 5]:
			# A strap is all that is left of a bucket.
			var out := Vector3.RIGHT.rotated(Vector3.BACK, i * step)
			rig.on(wheel, Rig.STEEL)
			rig.beam(out * 1.1 + Vector3(0, 0, 0.3), out * 1.66 + Vector3.BACK.cross(out) * 0.2 + Vector3(0, 0, 0.2), Vector2(0.10, 0.20), Vector2(0.5, 0.6))
			continue
		if i in [1, 6]:
			# Instead of a bucket, a beam with one claw.
			var out := Vector3.RIGHT.rotated(Vector3.BACK, i * step)
			var on := Vector3.BACK.cross(out)
			rig.on(wheel, Rig.RUST)
			rig.beam(out * 1.45 - Vector3(0, 0, 0.5), out * 1.45 + Vector3(0, 0, 0.5), Vector2(0.30, 0.30))
			rig.on(wheel, F.GROUND)
			for z: float in [-0.3, 0.3]:
				rig.horn(out * 1.45 + Vector3(0, 0, z), out * 1.95 + on * 0.1 + Vector3(0, 0, z), out * 1.90 + on * 0.75 + Vector3(0, 0, z), 0.38)
			continue
		P.bucket(rig, wheel, i * step + 0.09 * sin(i * 2.4), 1.28 + 0.05 * sin(i * 1.7), 1.08)
	rig.frame = before


## The jib broke in the middle. He did not let go of the hook.
static func _crane(rig: Rig, torso: int) -> void:
	var foot := Vector3(-0.95, 3.00, 1.90)
	var top := Vector3(-1.85, 5.55, 2.25)
	var knee := foot.lerp(top, 0.66)
	var broke := Vector3(-0.55, 5.55, 3.30)
	var tip := Vector3(1.05, 4.20, 4.75)
	rig.on(torso, Rig.COLD)
	T.sweep(rig, [Vector3(-0.5, 1.95, 0.8), Vector3(-0.75, 2.2, 1.45), foot], [Vector2(0.34, 0.44), Vector2(0.36, 0.40)], 6, Vector3.RIGHT)
	var crane := rig.bone(torso, foot, { "cast": Vector4(-0.34, 0.16, 0.14, 0.24), "attack": 0.05, "walk": 0.03, "late": 0.02, "jolt": -0.015 })
	rig.on(crane, Rig.RUST)
	F.truss(rig, foot, top, 0.34, 0.16, 4, 0.13)
	rig.on(crane, Rig.STEEL)
	rig.joint(foot, 0.30, 0.90)
	rig.on(crane, Rig.COLD)
	for k in 3:
		rig.beam(top + Vector3(k * 0.10 - 0.1, -0.1, k * 0.08 - 0.08), top + Vector3(k * 0.26 - 0.4, 0.45 - k * 0.12, k * 0.3 - 0.3), Vector2(0.10, 0.10), Vector2(0.3, 0.3))
	rig.beam(foot + Vector3(-0.3, 0.9, 0.3), foot + Vector3(-0.05, 1.2, -0.5), Vector2(0.12, 0.30))
	var jib := rig.bone(crane, knee, { "cast": Vector4(-0.30, 0.22, 0.20, 0.26), "attack": 0.06, "idle": 0.02, "rate": 0.8, "late": 0.04, "loose": 0.10, "jolt": -0.02 })
	rig.on(jib, F.OLD)
	F.truss(rig, knee, broke, 0.28, 0.22, 3, 0.13)
	rig.on(jib, Rig.RUST)
	F.truss(rig, broke + Vector3(0.12, -0.10, 0.05), tip, 0.24, 0.13, 4, 0.12)
	# Splinters at the break, and a splint of two rails.
	rig.on(jib, Rig.COLD)
	for k in 4:
		var aside := Vector3(0, 0.24 if k < 2 else -0.22, 0.2 if k % 2 == 0 else -0.2)
		rig.beam(broke + aside, broke + aside * 1.5 + Vector3(0.36 - 0.1 * k, 0.16, 0.10), Vector2(0.11, 0.11), Vector2.ZERO)
	rig.on(jib, Rig.STEEL)
	rig.beam(broke + Vector3(-0.75, -0.10, -0.50), broke + Vector3(0.70, -0.46, 0.05), Vector2(0.10, 0.14))
	rig.ring(knee, broke, 0.86, 0.38, 0.10, 6)
	rig.chain(top + Vector3(0, -0.1, 0), broke.lerp(tip, 0.95) + Vector3(0, 0.1, 0), 0.32)
	rig.chain(top + Vector3(0, -0.3, 0), broke.lerp(tip, 0.45) + Vector3(0, 0.2, 0), 0.28)
	F.sheave(rig, tip + Vector3(0.10, -0.02, 0), 0.34, 0.20, -0.75)
	rig.put_around(tip, Basis.from_scale(Vector3.ONE * 0.94))
	F._hook(rig, jib, tip + Vector3(0.24, -0.06, 0.26))
	rig.put()
