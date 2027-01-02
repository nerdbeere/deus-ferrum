extends RefCounted
## The hopper of BARROW, all that is in it, and the mask below it.

const T := preload("res://tools/saints/shapes.gd")

const EMBER := 14.0
const GROUND := 19.0
const FACE := 20.0
const MIDDLE := Vector3(-0.4, 2.6, 0)
## Back, front, half width, cut corner, height at the front and at the back. From the foot to the lip.
const LEVELS: Array[Array] = [
	[-1.20, 0.72, 0.78, 0.28, 1.76, 1.76],
	[-1.66, 1.02, 1.16, 0.38, 2.26, 2.36],
	[-1.96, 1.22, 1.40, 0.44, 2.72, 3.14],
	[-2.16, 1.44, 1.60, 0.50, 3.06, 3.90],
]


static func _plate(rig: Rig, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Vector3, thick := 0.12, cut := 0.05) -> void:
	load("res://tools/saints/barrow_parts.gd").plate(rig, a, b, c, d, inner, thick, cut)


## The corner `i` of eight on a level; levels may lie between two of the list. Corners 0 and 1 are
## in front, 2 and 3 on its right, 4 and 5 behind, 6 and 7 on its left.
static func _corner(level: float, i: int, shrink := 0.0) -> Vector3:
	var k := mini(int(level), LEVELS.size() - 2)
	var size: Array[float] = []
	for j in 6:
		size.append(lerpf(LEVELS[k][j], LEVELS[k + 1][j], level - k))
	var x0 := size[0] + shrink
	var x1 := size[1] - shrink
	var z := size[2] - shrink
	var cut := size[3]
	var flat: Vector2 = [Vector2(x1, -z + cut), Vector2(x1, z - cut), Vector2(x1 - cut, z), Vector2(x0 + cut, z), Vector2(x0, z - cut), Vector2(x0, -z + cut), Vector2(x0 + cut, -z), Vector2(x1 - cut, -z)][i % 8]
	return Vector3(flat.x, lerpf(size[4], size[5], inverse_lerp(x1, x0, flat.x)), flat.y)


## Two drums with hooked blades turn against each other, and below them lies the ember.
static func drums(rig: Rig, torso: int) -> void:
	rig.on(torso, EMBER)
	T.slab(rig, Vector3(-1.62, 2.50, -1.0), Vector3(0.94, 2.38, -1.0), Vector3(0.94, 2.38, 1.0), Vector3(-1.62, 2.50, 1.0), 0.06)
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(-0.42 + side * 0.60, 2.86 - side * 0.06, 0)
		var drum := rig.bone(torso, middle, { "axis": Vector3.BACK, "spin": -side * 0.9, "cast": Vector4(0, side * 9.0, side * 5.0, side * 7.0) })
		rig.on(drum, Rig.COLD)
		rig.tube(middle - Vector3(0, 0, 1.12), middle + Vector3(0, 0, 1.12), 0.30, -1.0, 10)
		rig.on(drum, Rig.RUST)
		for i in 5:
			rig.ring(middle - Vector3(0, 0, 1), middle + Vector3(0, 0, 1), i / 4.0, 0.37, 0.15, 10)
		rig.on(drum, Rig.STEEL)
		for i in 5:
			for k in 3:
				var angle := k * TAU / 3.0 + i * 0.55
				var out := Vector3(cos(angle), sin(angle), 0)
				var on := Vector3(out.y, -out.x, 0) * side
				var at := middle + Vector3(0, 0, (i - 2) * 0.5)
				rig.beam(at + out * 0.28, at + out * 0.62 + on * 0.17, Vector2(0.34, 0.17), Vector2(0.15, 0.9))


## Parts of those it devoured. More of them with every load.
static func heap(rig: Rig, torso: int) -> void:
	var random := RandomNumberGenerator.new()
	# A full load stands high above the lip.
	var lift := func(level: float) -> Vector3: return Vector3(0.18, 0.55, 0) * level
	random.seed = 7
	# Torn lumps of hull: where, how large, paint, from which load on.
	for lump: Array in [
		[Vector3(-1.50, 3.16, 0.72), 0.42, Rig.COLD, 0.0], [Vector3(-1.56, 3.10, -0.60), 0.44, Rig.RUST, 0.0], [Vector3(0.62, 2.84, 0.86), 0.32, Rig.COLD, 0.0],
		[Vector3(-0.95, 3.30, -0.72), 0.44, Rig.BURNT, 0.16], [Vector3(-0.30, 3.18, 0.80), 0.42, Rig.RUST, 0.16], [Vector3(-1.10, 3.52, 0.30), 0.52, Rig.COLD, 0.34],
		[Vector3(0.20, 3.22, -0.30), 0.46, Rig.RUST, 0.44], [Vector3(-0.40, 3.60, -0.30), 0.56, Rig.COLD, 0.58], [Vector3(-0.75, 4.00, 0.34), 0.48, Rig.BURNT, 0.72], [Vector3(-0.95, 4.28, -0.12), 0.46, Rig.COLD, 0.88],
	]:
		rig.on(torso, lump[2], lump[3])
		rig.boulder(LowPoly.at(lump[0] + lift.call(lump[3]), Vector3(random.randf() * 80, random.randf() * 360, random.randf() * 60)), lump[1] * (1.0 + 0.25 * lump[3]), random, 5)
	# Girders and plates stick out.
	for bar: Array in [
		[Vector3(-1.3, 2.9, 0.3), Vector3(-1.75, 4.25, 0.95), Vector2(0.20, 0.13), Rig.RUST, 0.0], [Vector3(-0.2, 2.9, -0.6), Vector3(0.95, 3.70, -0.50), Vector2(0.17, 0.17), Rig.STEEL, 0.26],
		[Vector3(-0.6, 3.1, 0.5), Vector3(-0.1, 4.45, 1.15), Vector2(0.24, 0.12), Rig.RUST, 0.50], [Vector3(-0.9, 3.7, -0.3), Vector3(-1.5, 5.05, -0.85), Vector2(0.22, 0.15), Rig.STEEL, 0.80],
	]:
		rig.on(torso, bar[3], bar[4])
		rig.beam(bar[0], bar[1] + lift.call(bar[4]), bar[2])
	# Among them are some that one knows: a wheel, a barrel, a rocket, a hood, a mask, a horn.
	rig.on(torso, Rig.RUST, 0.10)
	rig.gear(LowPoly.at(Vector3(0.50, 3.14, 0.42), Vector3(34, 10, 24)), 0.46, 0.13, 10)
	rig.on(torso, Rig.STEEL, 0.22)
	rig.tube(Vector3(-0.30, 3.05, 0.84), Vector3(0.86, 3.86, 0.96), 0.14, 0.12)
	rig.on(torso, Rig.BRASS, 0.34)
	rig.tube(Vector3(-0.9, 3.2, -0.50), Vector3(-1.25, 4.15, -0.82), 0.16, 0.15)
	rig.tube(Vector3(-1.25, 4.13, -0.82), Vector3(-1.38, 4.50, -0.94), 0.16, 0.0)
	rig.on(torso, Rig.COLD, 0.48)
	T.annulus(rig, LowPoly.at(Vector3(0.36, 3.95, 0.34), Vector3(62, 20, 0)), 0.30, 0.48, 0.16, 12)
	rig.on(torso, Rig.BRASS, 0.62)
	UnitMeshes.mask(rig, 0.42, 4.66, 3.96, 0.24)
	rig.on(torso, Rig.STEEL, 0.74)
	rig.horn(Vector3(-0.50, 4.20, -0.50), Vector3(-0.50, 5.00, -1.00), Vector3(0.0, 5.40, -1.10), 0.26)
	rig.on(torso, Rig.RUST, 0.86)
	rig.gear(LowPoly.at(Vector3(-0.66, 5.02, 0.26), Vector3(26, 0, 52)), 0.44, 0.13, 9)
	# God's warmth is still in them.
	for spark: Array in [[Vector3(0.50, 3.06, -0.78), 0.34], [Vector3(0.28, 3.64, -0.22), 0.44], [Vector3(-0.50, 4.10, 0.02), 0.72]]:
		rig.on(torso, EMBER, spark[1])
		rig.boulder(LowPoly.at(spark[0] + lift.call(spark[1])), 0.15, random, 5)


## Low between its shoulders, without a mouth: that is above. The brow falls to the sides, because
## it grieves for what it eats.
static func mask(rig: Rig, torso: int) -> void:
	var neck := Vector3(1.0, 1.95, 0)
	# It bows to what it devours.
	var nod := rig.bone(torso, neck, { "cast": Vector4(0.10, -0.32, -0.26, 0.28), "attack": 0.04, "late": 0.06, "jolt": -0.04 })
	var head := rig.bone(nod, Vector3(1.5, 2.0, 0), { "axis": Vector3.UP, "idle": 0.13, "rate": 0.7 })
	rig.on(nod, Rig.COLD)
	T.sweep(rig, [Vector3(0.5, 1.90, 0), Vector3(1.1, 2.02, 0), Vector3(1.75, 1.98, 0)], [Vector2(0.40, 0.46), Vector2(0.34, 0.38)], 8)
	rig.on(nod, Rig.RUST)
	for k in 3:
		rig.ring(Vector3(0.85, 1.98, 0), Vector3(1.55, 2.0, 0), k / 2.0, 0.45 - 0.02 * k, 0.10, 10)
	var before := rig.frame
	rig.frame = before * Transform3D(Basis(Vector3.BACK, 0.52).scaled(Vector3.ONE * 1.28), Vector3(1.90, 1.96, 0))
	# A forged face, longer than that of any other.
	rig.on(head, FACE)
	var rings: Array[PackedVector3Array] = []
	for cut: Vector3 in [Vector3(0.56, 0.40, 0.70), Vector3(0.24, 0.54, 1.06), Vector3(0.06, 0.52, 0.92), Vector3(-0.22, 0.50, 1.04), Vector3(-0.62, 0.27, 1.00), Vector3(-0.86, 0.13, 0.80)]:
		var w := cut.y
		var d := cut.z
		rings.append(PackedVector3Array([
			Vector3(-0.30, cut.x, -w * 0.8), Vector3(0.04 * d, cut.x, -w), Vector3(0.24 * d, cut.x, -w * 0.58), Vector3(0.37 * d, cut.x, 0),
			Vector3(0.24 * d, cut.x, w * 0.58), Vector3(0.04 * d, cut.x, w), Vector3(-0.30, cut.x, w * 0.8),
		]))
	rig.loft(rings)
	for side: float in [-1.0, 1.0]:
		rig.on(head, Rig.HOLE)
		T.slab(rig, Vector3(0.36, 0.15, side * 0.05), Vector3(0.22, 0.05, side * 0.43), Vector3(0.21, -0.12, side * 0.43), Vector3(0.35, 0.01, side * 0.06), 0.04)
		rig.on(head, Rig.GLOW)
		T.slab(rig, Vector3(0.385, 0.095, side * 0.09), Vector3(0.262, 0.005, side * 0.38), Vector3(0.255, -0.055, side * 0.38), Vector3(0.38, 0.035, side * 0.09), 0.04)
		# The brow, heavy and worn.
		rig.on(head, Rig.BRASS)
		_plate(rig, Vector3(0.43, 0.20, 0), Vector3(0.13, 0.02, side * 0.66), Vector3(0.02, 0.19, side * 0.64), Vector3(0.36, 0.42, 0), Vector3(-0.3, 0.1, 0), 0.11, 0.03)
		rig.on(head, Rig.TEAM if side > 0.0 else Rig.BURNT)
		_plate(rig, Vector3(0.20, -0.16, side * 0.36), Vector3(0.0, -0.14, side * 0.55), Vector3(-0.02, -0.56, side * 0.34), Vector3(0.20, -0.60, side * 0.18), Vector3(-0.2, -0.3, 0), 0.07, 0.03)
		# Tusks, the longer one on its right.
		rig.on(head, GROUND)
		var long := 1.0 if side > 0.0 else 0.82
		rig.horn(Vector3(0.06, -0.42, side * 0.34), Vector3(0.80 * long, -0.96, side * 0.82), Vector3(1.06 * long, 0.26 * long, side * 0.70), 0.30)
		rig.on(head, Rig.COLD)
		rig.ring(Vector3(0.06, -0.42, side * 0.34), Vector3(0.80 * long, -0.96, side * 0.82), 0.24, 0.17, 0.12)
		rig.on(head, Rig.STEEL)
		rig.horn(Vector3(0.14, -0.58, side * 0.20), Vector3(0.44, -0.86, side * 0.34), Vector3(0.56, -0.42, side * 0.34), 0.17)
	# It breathes through three slits.
	rig.on(head, Rig.HOLE)
	for z: float in [-0.10, 0.0, 0.10]:
		rig.beam(Vector3(0.385 - absf(z) * 0.5, -0.28, z), Vector3(0.36 - absf(z) * 0.5, -0.64, z * 0.8), Vector2(0.06, 0.045))
	# The nails of a crown that nobody gave to it.
	rig.on(head, Rig.COLD)
	for k in 5:
		var z := (k - 2) * 0.24
		var foot := Vector3(0.16 - absf(z) * 0.3, 0.46 - absf(z) * 0.25, z)
		rig.beam(foot, foot + Vector3(0.10, 0.74 - 0.15 * absi(k - 2), z * 0.45), Vector2(0.17, 0.17), Vector2.ZERO)
	rig.frame = before
