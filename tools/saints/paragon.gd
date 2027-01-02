extends RefCounted
## Paragon after the last night. The furnace tore his right half open, and one sees that the armor
## is empty: only an ember hangs in it, on chains. He still carries all that he was given, in
## pieces that are nailed and wired together.

const Base := preload("res://tools/saints/paragon_parts.gd")
const Parts := preload("res://tools/saints/paragon_relics.gd")

const Tools := Base.Tools
## The inside of the armor, where the ember shines on it.
const INSIDE := 19.0
## Iron of other machines.
const PATCH := 20.0
const HIP := 3.05


static func rig() -> Rig:
	var rig := Parts.Posed.new(Base.SCALE)
	# It drags one leg, and each step costs it.
	rig.gait = Vector4(0.95, 0.62, 0.26, 0.20)
	rig.weight = Vector4(0.14, 0.045, 0.05, 0.06)
	rig.temper = Vector4(0.07, 1.9, 0.10, 0.52)
	var sunk := Transform3D(Basis.IDENTITY, Vector3(0, HIP - Base.HIP, 0))
	# Bent over, and hanging to the side that is gone.
	var waist := Vector3(0, 3.8, 0)
	var bent := sunk * Transform3D(Basis(Vector3.RIGHT, 0.13) * Basis(Vector3.BACK, -0.27), Vector3(0.10, 0, 0) + waist) * Transform3D(Basis.IDENTITY, -waist)
	var body := rig.bone(0, Vector3(0, HIP, 0), { "cast": Vector4(-0.08, -0.08, -0.14, 0.20), "push": Vector4(0, -0.10, -0.06, 0.10), "attack": 0.03, "idle": 0.012, "rate": 0.9 })
	rig.stand(bent)
	var torso := rig.bone(body, waist, {
		"axis": Vector3.UP, "aims": true, "walk": 0.09, "pump": 0.03, "rate": 1.0, "cast": Vector4(0.28, -0.20, -0.22, 0), "attack": -0.07, "late": 0.03, "jolt": 0.02,
	})
	_trunk(rig, torso)
	_shoulders(rig, torso)
	_head(rig, torso)
	_halo(rig, torso)
	_gate(rig, torso)
	_torch(rig, torso)
	_cape(rig, torso)
	_banner(rig, torso)
	rig.stand(sunk)
	_hips(rig, body)
	rig.stand()
	Parts.leg(rig, -1.0, Vector3(0, HIP, -0.34), Vector3(0.42, 1.72, -0.50), Vector3(0.10, 0.28, -0.62), 1.0)
	_strut(rig)
	return rig


## His right leg is a strut from a crane, with a spike for a foot.
static func _strut(rig: Rig) -> void:
	var hip := Vector3(0, HIP, 0.34)
	var knee := Vector3(0.30, 1.75, 0.56)
	var foot := Vector3(-0.22, 0.26, 0.76)
	var it := rig.leg(hip, knee, foot, 0.5)
	rig.on_leg(it, Rig.THIGH, Rig.COLD)
	rig.tube(hip, knee, 0.15, 0.13, 6)
	rig.on_leg(it, Rig.THIGH, PATCH)
	# What is left of the plate over it, held by a clamp.
	Tools.sweep(rig, [hip.lerp(knee, 0.12) + Vector3(0.13, 0, 0), hip.lerp(knee, 0.45) + Vector3(0.18, 0, 0.04), hip.lerp(knee, 0.72) + Vector3(0.10, 0, 0.12)], [Vector2(0.15, 0.22), Vector2(0.14, 0.20), Vector2(0.02, 0.03)], 6)
	rig.on_leg(it, Rig.THIGH, Rig.STEEL)
	rig.ring(hip, knee, 0.34, 0.27, 0.10, 6)
	rig.ring(hip, knee, 0.60, 0.24, 0.08, 6)
	rig.on_leg(it, Rig.SHIN, Rig.STEEL)
	rig.joint(knee, 0.24, 0.42)
	for z: float in [-0.13, 0.13]:
		rig.beam(knee + Vector3(0, 0, z), foot + Vector3(0, 0.05, z * 0.8), Vector2(0.14, 0.09))
	rig.on_leg(it, Rig.SHIN, PATCH)
	for i in 4:
		var a := knee.lerp(foot, 0.16 + i * 0.20)
		var b := knee.lerp(foot, 0.34 + i * 0.20)
		var z := 0.12 if i % 2 == 0 else -0.12
		rig.beam(a + Vector3(0.0, 0, z), b - Vector3(0.0, 0, z), Vector2(0.06, 0.06))
	rig.on_leg(it, Rig.SHIN, Rig.COLD)
	rig.chain(knee + Vector3(0.16, 0.10, 0.2), foot + Vector3(0.12, 0.5, -0.05), 0.15)
	rig.on_leg(it, Rig.FOOT, Rig.COLD)
	rig.boulder(LowPoly.at(foot + Vector3(0, 0.02, 0)), 0.22, RandomNumberGenerator.new())
	rig.beam(foot, foot + Vector3(0.50, -0.22, 0.05), Vector2(0.24, 0.24), Vector2(0.1, 0.1))
	rig.beam(foot, foot + Vector3(-0.34, -0.22, 0), Vector2(0.22, 0.24), Vector2(0.1, 0.1))


static func _hips(rig: Rig, body: int) -> void:
	# The plates of the left side are still there. On the right only a stump and rags are left.
	Base._skirt(rig, body, -1.0)
	rig.on(body, Rig.COLD)
	Tools.lathe(rig, Transform3D.IDENTITY, [Vector2(0.10, 2.9), Vector2(0.36, 3.1), Vector2(0.36, 3.45), Vector2(0.24, 3.95)] as Array[Vector2], 10)
	rig.on(body, Rig.BRASS)
	Tools.lathe(rig, LowPoly.at(Vector3(0, 3.76, 0)), [Vector2(0.34, 0), Vector2(0.46, 0.02), Vector2(0.43, 0.12), Vector2(0.32, 0.17)] as Array[Vector2], 12, 0.30, 1.05)
	for rag: Array in [[34.0, 2.75, 0.15], [64.0, 2.25, 0.22], [92.0, 2.55, 0.20], [122.0, 1.35, 0.27], [150.0, 0.75, 0.30]]:
		var turn := deg_to_rad(rag[0])
		var out := Vector3(cos(turn), 0, sin(turn))
		var across := Vector3(-out.z, 0, out.x)
		var low: float = rag[1]
		var half: float = rag[2]
		var last: Array[Vector3] = []
		for k in 5:
			var share := k / 4.0
			var y := lerpf(3.75, low, share)
			var middle := out * (0.40 + 0.30 * share + 0.04 * sin(k * 2.0 + turn)) + Vector3(0, y, 0) + across * 0.05 * sin(k * 1.7)
			var wide := half * (1.0 if k < 4 else 0.25)
			var now: Array[Vector3] = [middle - across * wide, middle + across * wide + Vector3(0, 0.12 * sin(k * 3.0), 0)]
			if k > 0:
				for way: float in [1.0, -1.0]:
					rig.on(body, Base.CAPE)
					rig.hang(3.75, 0.2)
					Tools.quad(rig, last[0], last[1], now[1], now[0], middle - out * way)
			last = now
	# Chains around his hips hold all of it.
	rig.on(body, Rig.STEEL)
	rig.chain(Vector3(0.40, 3.72, -0.20), Vector3(0.52, 3.30, 0.30), 0.17)
	rig.chain(Vector3(0.52, 3.30, 0.30), Vector3(0.10, 3.62, 0.48), 0.17)
	rig.on(body, Rig.BURNT)
	Base._leaf(rig, body, Rig.BURNT, [[Vector3(0.10, 3.82, 0.42), 0.26], [Vector3(0.18, 3.35, 0.66), 0.30], [Vector3(0.10, 2.90, 0.74), 0.06]], Vector3.RIGHT, Vector3(0, 0.2, 1).normalized(), 0.06, 0.08, 0.0)


## The breastplate is an empty shell, and its right side is torn away.
static func _trunk(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.COLD)
	rig.loft([Base._chest(3.80, 0.20, 0.22), Base._chest(4.02, 0.18, 0.20), Base._chest(4.20, 0.24, 0.28)])
	rig.on(torso, Rig.STEEL)
	rig.ring(Vector3(0, 3.9, 0), Vector3(0, 4.1, 0), 0.5, 0.27, 0.10, 8)
	# Each ring: height, half depth, half width, and where the metal begins and ends. It goes
	# around the left side; 0 is in front, 0.25 to the right.
	var levels: Array = [[4.10, 0.30, 0.34, 0.36, 0.96], [4.28, 0.38, 0.52, 0.42, 0.91], [4.50, 0.48, 0.76, 0.35, 0.85], [4.70, 0.54, 0.95, 0.40, 0.89], [4.90, 0.52, 1.00, 0.33, 0.84], [5.05, 0.44, 0.96, 0.37, 0.90], [5.20, 0.26, 0.58, 0.30, 0.95]]
	var columns := 14
	var grid: Array[Array] = []
	for s: Array in levels:
		var row: Array[Vector3] = []
		for i in columns + 1:
			var turn := TAU * lerpf(s[3], s[4], i / float(columns))
			row.append(Vector3(cos(turn) * s[1], s[0], sin(turn) * s[2]))
		grid.append(row)
	var heart := Vector3(0, 4.65, 0)
	for k in levels.size() - 1:
		for i in columns:
			var p: Vector3 = grid[k][i]
			var q: Vector3 = grid[k][i + 1]
			var r: Vector3 = grid[k + 1][i + 1]
			var s: Vector3 = grid[k + 1][i]
			rig.on(torso, Rig.TEAM)
			Tools.quad(rig, p, q, r, s, heart)
			var shrink := func(v: Vector3) -> Vector3: return heart + (v - heart) * 0.90
			var far := (p + r - heart * 2.0) * 3.0 + heart
			rig.on(torso, INSIDE)
			Tools.quad(rig, shrink.call(p), shrink.call(q), shrink.call(r), shrink.call(s), far)
	# The torn edges are thick and bent outwards.
	for i: int in [0, columns]:
		var edge: Array[Vector3] = []
		for row: Array in grid:
			edge.append(heart + ((row[i] as Vector3) - heart) * 0.96)
		rig.on(torso, Rig.BURNT)
		Tools.sweep(rig, edge, [Vector2(0.055, 0.055)], 4)
		for k: int in [1, 2, 4]:
			var out := (edge[k] - heart) * Vector3(1, 0, 1)
			rig.horn(edge[k], edge[k] + out * 0.35, edge[k] + out * 0.55 + Vector3(0, 0.16 - 0.1 * k, 0.16), 0.20)
	# In the empty suit hangs the ember. Nothing else was ever in there.
	var ember := rig.bone(torso, Vector3(0.05, 5.1, 0.12), { "axis": Vector3(1, 0, 0.4), "idle": 0.10, "rate": 1.3, "walk": 0.16, "late": 0.08, "loose": 0.5, "cast": Vector4(0.2, -0.2, 0.2, -0.3) })
	var at := Vector3(0.08, 4.60, 0.20)
	# A lump of slag, uneven, in a grip of iron.
	var random := RandomNumberGenerator.new()
	random.seed = 5
	rig.on(ember, Rig.FIRE)
	rig.boulder(LowPoly.at(at + Vector3(0, 0.05, 0)), 0.20, random, 7)
	rig.boulder(LowPoly.at(at + Vector3(0.03, -0.17, 0.02)), 0.14, random, 6)
	rig.on(ember, Rig.COLD)
	for i in 3:
		var out := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
		Tools.sweep(rig, Tools.bow(at + Vector3(0, 0.30, 0), at + out * 0.44 + Vector3(0, 0.08, 0), at + out * 0.10 + Vector3(0, -0.36, 0), 5), [Vector2(0.03, 0.03), Vector2(0.02, 0.02)], 4, out.cross(Vector3.UP))
	rig.on(ember, Rig.COLD)
	rig.chain(Vector3(0.02, 5.12, 0.12), at + Vector3(0, 0.28, 0), 0.13)
	rig.on(torso, Rig.COLD)
	rig.chain(Vector3(-0.30, 4.9, -0.35), at + Vector3(-0.1, 0, -0.1), 0.13)
	rig.chain(Vector3(-0.15, 4.25, 0.1), at + Vector3(0, -0.15, 0), 0.13)
	# Two struts carry the shoulder over the gap. A strap of iron closes it in front.
	rig.on(torso, PATCH)
	rig.beam(Vector3(0.22, 4.16, 0.20), Vector3(0.10, 5.05, 0.92), Vector2(0.11, 0.11))
	rig.beam(Vector3(-0.22, 4.16, 0.20), Vector3(-0.14, 5.05, 0.92), Vector2(0.11, 0.11))
	rig.on(torso, Rig.STEEL)
	Tools.sweep(rig, [Vector3(0.40, 5.10, -0.45), Vector3(0.60, 5.00, 0.10), Vector3(0.48, 4.96, 0.55), Vector3(0.20, 4.98, 0.86)], [Vector2(0.065, 0.03)], 4, Vector3(0.9, 0.1, 0.5).normalized())
	for p: Vector3 in [Vector3(0.48, 5.06, -0.26), Vector3(0.58, 5.00, 0.20), Vector3(0.44, 4.96, 0.62)]:
		rig.beam(p, p + Vector3(0.12, 0.0, 0.04), Vector2(0.09, 0.09), Vector2(0.5, 0.5))
	rig.chain(Vector3(0.36, 4.28, -0.34), Vector3(0.30, 4.26, 0.40), 0.16)
	rig.on(torso, Rig.COLD)
	Tools.lathe(rig, LowPoly.at(Vector3(0.04, 5.02, 0)), [Vector2(0.42, 0), Vector2(0.34, 0.14), Vector2(0.40, 0.36), Vector2(0.35, 0.34), Vector2(0.24, 0.12)] as Array[Vector2], 10, -0.34, 0.12)


## Only the left shoulder still stands. The right one is a joint in a clamp.
static func _shoulders(rig: Rig, torso: int) -> void:
	Base._pier(rig, torso, -1.0)
	var right := Base.SHOULDER
	rig.on(torso, Rig.COLD)
	rig.boulder(LowPoly.at(right + Vector3(0, 0.02, 0)), 0.34, RandomNumberGenerator.new())
	rig.on(torso, Rig.STEEL)
	rig.joint(right, 0.40, 0.12)
	# A piece of its plate, torn off below the roof.
	rig.on(torso, Rig.TEAM)
	Tools.slab(rig, Vector3(-0.52, 4.80, 0.84), Vector3(-0.44, 5.52, 0.80), Vector3(-0.30, 5.18, 1.34), Vector3(-0.40, 4.62, 1.52), 0.10, 0.02)
	rig.on(torso, Rig.BURNT)
	Tools.slab(rig, Vector3(-0.38, 5.20, 0.86), Vector3(0.20, 5.22, 0.86), Vector3(0.10, 5.02, 1.42), Vector3(-0.34, 5.10, 1.44), 0.10, 0.02)
	rig.horn(Vector3(-0.44, 5.40, 0.84), Vector3(-0.40, 5.70, 0.90), Vector3(-0.62, 6.00, 1.06), 0.22)
	rig.horn(Vector3(0.14, 5.16, 1.10), Vector3(0.26, 5.40, 1.24), Vector3(0.20, 5.62, 1.52), 0.18)


static func _head(rig: Parts.Posed, torso: int) -> void:
	var before := rig.pose
	# It hangs forward, as if the helmet was too heavy.
	var neck := Vector3(0.04, 5.2, 0)
	rig.stand(before * Transform3D(Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, -0.22), neck + Vector3(0.06, -0.04, 0)) * Transform3D(Basis.IDENTITY, -neck))
	Base._head(rig, torso)
	rig.stand(before)
	rig.on(torso, Rig.STEEL)
	rig.chain(Vector3(-0.30, 5.50, -0.20), Vector3(-0.62, 4.9, 0.30), 0.15)


## A third of the ring is left. It hangs on chains, and swings where it once turned. At the miracle
## it goes around one last time.
static func _halo(rig: Rig, torso: int) -> void:
	var middle := Vector3(-0.90, 5.85, -0.05)
	var lift := rig.bone(torso, middle, { "push": Vector4(0.15, 0, 0, 0.8), "pump": 0.05, "rate": 0.8, "late": 0.09, "loose": 0.25, "brace": -0.08 })
	var halo := rig.bone(lift, middle, { "axis": Vector3.RIGHT, "idle": 0.07, "rate": 0.7, "walk": 0.05, "late": 0.05, "loose": 0.2, "cast": Vector4(0.25, 0.1, -0.15, TAU) })
	var on := func(turn: float, radius: float) -> Vector3: return middle + Vector3(0, cos(turn * TAU), sin(turn * TAU)) * radius
	var from := -0.27
	var to := 0.09
	for ring: Array in [[Rig.COLD, 1.62, 0.07, 0.11, 0.0], [Rig.BRASS, 1.49, 0.075, 0.08, 0.015], [Rig.EMBER, 1.375, 0.040, 0.05, 0.02]]:
		rig.on(halo, ring[0])
		var path: Array[Vector3] = []
		for i in 19:
			path.append(on.call(lerpf(from + ring[4], to - ring[4], i / 18.0), ring[1]))
		Tools.sweep(rig, path, [Vector2(ring[2], ring[3]), Vector2(ring[2], ring[3]), Vector2(ring[2], ring[3]), Vector2(float(ring[2]) * 0.5, float(ring[3]) * 0.6)], 4, Vector3.RIGHT)
	var lengths: Array[float] = [0.34, 0.95, 0.14, 0.62, 1.05, 0.12, 0.48, 0.80]
	for i in lengths.size():
		var turn := lerpf(from + 0.015, to - 0.02, i / 7.0)
		rig.on(halo, Rig.COLD if i % 3 == 0 else Rig.BRASS)
		rig.horn(on.call(turn, 1.58), on.call(turn, 1.60 + lengths[i] * 0.55), on.call(turn + 0.022, 1.62 + lengths[i]), 0.22)
	# It melted where it broke, and ran down.
	rig.on(halo, Rig.BURNT)
	rig.beam(on.call(to, 1.52), on.call(to + 0.035, 1.40), Vector2(0.20, 0.26), Vector2(0.1, 0.3))
	rig.drips([on.call(to - 0.005, 1.42), on.call(to - 0.03, 1.40), on.call(from + 0.01, 1.40)], 0.42, 0.11)
	rig.on(lift, Rig.COLD)
	Tools.sweep(rig, Tools.bow(Vector3(-0.50, 4.60, -0.35), Vector3(-1.25, 4.55, -0.95), on.call(-0.25, 1.55) + Vector3(-0.15, 0, 0), 5), [Vector2(0.10, 0.10), Vector2(0.08, 0.08)], 6)
	# A chain holds its free end.
	rig.on(lift, Rig.STEEL)
	var last: Vector3 = on.call(to - 0.02, 1.50)
	for p: Vector3 in [Vector3(-0.86, 6.35, 0.86), Vector3(-0.60, 5.50, 0.72), Vector3(-0.30, 5.0, 0.62)]:
		rig.chain(last, p, 0.19)
		last = p


## What the fire left of the cape: single strips, and most of them on the left.
static func _cape(rig: Parts.Posed, torso: int) -> void:
	var before := rig.pose
	rig.stand()
	var cape := rig.bone(torso, Vector3(-0.30, 4.6, 0), { "cast": Vector4(0.08, 0.08, 0.14, -0.16), "late": 0.05, "loose": 0.10 })
	var hang := Vector2(4.6, 0.1)
	for strip: Array in [[-1.15, 0.34, 1.0], [-0.72, 0.30, 0.78], [-0.34, 0.26, 1.0], [0.02, 0.22, 0.55], [0.36, 0.20, 0.80], [0.70, 0.15, 0.42]]:
		var z: float = strip[0]
		var long: float = strip[2]
		var half: float = strip[1]
		var line: Array[Vector2] = [Vector2(-0.20, 4.78), Vector2(-0.58, 4.30), Vector2(-0.84, 3.30), Vector2(-1.10, 2.20), Vector2(-1.45, 1.10), Vector2(-1.95, 0.30), Vector2(-2.9, 0.05)]
		var last: Array[Vector3] = []
		for k in 9:
			var t := k / 8.0 * long * 6.0
			var i := mini(int(t), 5)
			var at := line[i].lerp(line[i + 1], t - i)
			var wide := half * (1.0 if k < 7 else 0.65 if k == 7 else 0.08) * (1.0 + 0.16 * sin(k * 2.3 + z * 9.0))
			var middle := Vector3(at.x + 0.07 * sin(k * 1.9 + z * 5.0), maxf(at.y, 0.03), z * (0.62 + 0.10 * t) + 0.06 * sin(k * 1.3 + z * 3.0))
			var now: Array[Vector3] = [middle + Vector3(0.04, 0, -wide), middle + Vector3(-0.10 * sin(k + z * 4.0), 0, 0), middle + Vector3(0.05, 0, wide)]
			if k > 0:
				for j in 2:
					Parts.weave(rig, cape, last[j], last[j + 1], now[j + 1], now[j], Base.CAPE, Base.LINING, hang)
			last = now
	rig.stand(before)


## Rags on a bent pole. Half of the arch broke off, but the door of the furnace still burns.
static func _banner(rig: Parts.Posed, torso: int) -> void:
	var before := rig.pose
	rig.stand(Transform3D(Basis(Vector3.RIGHT, 0.11) * Basis(Vector3.BACK, 0.05), Vector3(0.1, 0.1, -0.05)))
	var z := 2.10
	var x := -1.20
	var pole := rig.bone(torso, Vector3(x, 3.9, z), {
		"cast": Vector4(-0.10, 0.06, -0.10, 0.08), "push": Vector4(0.15, 0, -1.3, 0.35), "attack": 0.02, "walk": 0.035, "idle": 0.018, "late": 0.08, "loose": 0.25, "jolt": 0.03, "brace": -0.07,
	})
	rig.on(torso, Rig.COLD)
	Tools.sweep(rig, Tools.bow(Vector3(-0.15, 4.45, 0.75), Vector3(-1.0, 4.6, 1.1), Vector3(x, 4.2, z), 5), [Vector2(0.10, 0.10), Vector2(0.08, 0.08)], 6, Vector3.UP)
	rig.on(torso, Rig.STEEL)
	rig.ring(Vector3(x, 4.0, z), Vector3(x, 4.4, z), 0.5, 0.17, 0.26, 6)
	rig.on(pole, Rig.COLD)
	Tools.sweep(rig, [Vector3(x, 1.85, z), Vector3(x, 4.2, z), Vector3(x - 0.06, 5.6, z + 0.05), Vector3(x + 0.05, 6.8, z - 0.08), Vector3(x + 0.02, 7.9, z + 0.06)], [Vector2(0.085, 0.085), Vector2(0.06, 0.06)], 6)
	rig.beam(Vector3(x, 1.95, z), Vector3(x, 1.35, z), Vector2(0.22, 0.22), Vector2.ZERO)
	# It broke once, and two splints hold it.
	rig.on(pole, PATCH)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(x - 0.02, 5.1, z + side * 0.10), Vector3(x - 0.04, 6.1, z + side * 0.10), Vector2(0.09, 0.06))
	rig.on(pole, Rig.STEEL)
	for y: float in [5.25, 5.95]:
		rig.ring(Vector3(x - 0.03, y, z + 0.02), Vector3(x - 0.03, y + 0.1, z + 0.02), 0.5, 0.17, 0.08, 6)
	var front := x + 0.22
	var half := 0.66
	var place := LowPoly.at(Vector3(front, 0, z))
	var outline := Base._arch(half, 6.05, 6.60, 7.85, 6)
	rig.on(pole, Rig.BRASS)
	Base._frame(rig, place, outline.slice(6), 0.0, Vector2(0.06, 0.065))
	rig.on(pole, Rig.BURNT)
	Base._frame(rig, place, outline.slice(3, 8), 0.0, Vector2(0.055, 0.06))
	rig.horn(place * Vector3(0, outline[3].y, outline[3].x), place * Vector3(0, outline[3].y - 0.15, outline[3].x + 0.15), place * Vector3(0.1, outline[3].y - 0.05, outline[3].x + 0.42), 0.13)
	rig.on(pole, Rig.COLD)
	rig.beam(Vector3(front, 7.78, z), Vector3(front + 0.05, 8.35, z - 0.10), Vector2(0.12, 0.14), Vector2.ZERO)
	rig.beam(Vector3(x, 7.84, z), Vector3(front, 7.84, z), Vector2(0.10, 0.10))
	var hang := Vector2(7.8, 0.8)
	var gone: Array = [Vector2i(1, 6), Vector2i(1, 7), Vector2i(2, 6), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7), Vector2i(6, 1), Vector2i(7, 1), Vector2i(7, 3), Vector2i(6, 4), Vector2i(7, 4), Vector2i(6, 6), Vector2i(7, 6), Vector2i(7, 7)]
	Parts.banner(rig, pole, place, half - 0.03, 6.60, 7.82, 3.70, [0.5, 1.0, 0.2, 0.0, 0.3, 0.7, 0.9, 0.2, -0.3], hang, gone)
	Parts.furnace(rig, pole, place * LowPoly.at(Vector3(0, 4.95, 0)), hang, true)
	rig.on(pole, Rig.STEEL)
	rig.chain(place * Vector3(0, 6.1, -half), place * Vector3(0, 4.9, -half - 0.05), 0.16)
	rig.stand(before)


## The gate broke in two. Clamps and nails hold the pieces, and the fire shows in the crack.
static func _gate(rig: Rig, torso: int) -> void:
	var left := Base.SHOULDER * Vector3(1, 1, -1)
	var arm := rig.bone(torso, left, { "axis": Vector3.UP, "cast": Vector4(0.12, -0.55, 0.0, 0.30), "walk": 0.05, "late": 0.02 })
	Base._arm(rig, arm, Vector3(-0.12, 3.85, -1.50), Vector3(0.66, 3.55, -1.78), -1.0)
	var gate := rig.bone(arm, Vector3(0.8, 3.5, -1.86), { "push": Vector4(0.1, -0.20, 0.25, 0.3), "attack": 0.02, "jolt": -0.02 })
	# It leans against the bend of his body, so that it stands almost upright.
	var place := LowPoly.at(Vector3(1.72, 0.95, -1.98), Vector3(0, 14, 0)) * Transform3D(Basis(Vector3.BACK, 0.27) * Basis(Vector3.RIGHT, -0.10), Vector3.ZERO)
	var whole := Base._arch(0.84, 0.0, 3.05, 4.85, 6)
	var tear := Vector2(0.62, 1.0).normalized()
	var at := Vector2(0.0, 3.05)
	# Without its tip and without one corner.
	whole = Parts.clip(whole, Vector2(0.10, 4.52), Vector2(0.55, -1.0).normalized())
	whole = Parts.clip(whole, Vector2(-0.60, 0.0), Vector2(1.0, 0.75).normalized())
	rig.on(gate, Rig.EMBER)
	Base._cast(rig, place, Parts.clip(Parts.clip(whole, at - tear * 0.16, tear), at + tear * 0.16, -tear), -0.03, 0.03, 0.04)
	for upper: bool in [true, false]:
		var piece := Parts.clip(whole, at + tear * (0.04 if upper else -0.04), tear if upper else -tear)
		var stand := place * (Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0.10, 0.10, -0.10)) if upper else Transform3D.IDENTITY)
		rig.on(gate, Rig.COLD)
		Base._cast(rig, stand, piece, -0.10, 0.08)
		rig.on(gate, Rig.TEAM)
		Base._cast(rig, stand, piece, 0.05, 0.15, 0.13)
		var edge := piece.duplicate()
		edge.append(piece[0])
		rig.on(gate, Rig.BRASS)
		if upper:
			Base._frame(rig, stand, edge.slice(1, 5), 0.06, Vector2(0.05, 0.11))
		else:
			Base._frame(rig, stand, edge.slice(0, 3), 0.06, Vector2(0.05, 0.11))
	Parts.port(rig, gate, place * LowPoly.at(Vector3(0.15, 1.78, 0.04)) * Transform3D(Basis.from_scale(Vector3(1, 1.15, 1.15)), Vector3.ZERO), 9, 0.20)
	# Clamps over the crack, each with a nail at both ends.
	for share: float in [-0.56, -0.12, 0.40]:
		var on_crack := at + Vector2(tear.y, -tear.x) * share
		var a := place * Vector3(0.24, on_crack.y + tear.y * 0.42, on_crack.x + tear.x * 0.42)
		var b := place * Vector3(0.20, on_crack.y - tear.y * 0.42, on_crack.x - tear.x * 0.42)
		rig.on(gate, Rig.STEEL)
		rig.beam(a, b, Vector2(0.09, 0.17))
		rig.on(gate, Rig.COLD)
		for p: Vector3 in [a, b]:
			rig.beam(p, p + place.basis.x * 0.24, Vector2(0.13, 0.13), Vector2(0.4, 0.4))
	# A patch from another machine, and a chain around all of it.
	rig.on(gate, PATCH)
	rig.plate(place * LowPoly.at(Vector3(0.16, 0.72, 0.36), Vector3(8, 0, -90)), Vector3(0.95, 0.12, 0.70), 0.04)
	rig.on(gate, Rig.COLD)
	for p: Vector2 in [Vector2(0.10, 0.34), Vector2(0.62, 0.34), Vector2(0.10, 1.10), Vector2(0.62, 1.10)]:
		rig.beam(place * Vector3(0.18, p.y, p.x), place * Vector3(0.32, p.y, p.x), Vector2(0.11, 0.11), Vector2(0.5, 0.5))
	rig.on(gate, Rig.STEEL)
	rig.chain(place * Vector3(0.20, 2.35, -0.86), place * Vector3(0.27, 1.18, -0.10), 0.18)
	rig.chain(place * Vector3(0.27, 1.18, -0.10), place * Vector3(0.20, 1.42, 0.86), 0.18)


## A bare arm of pipes and wire. Two sides of the cage are gone, and the flame is too large for it.
static func _torch(rig: Rig, torso: int) -> void:
	var shoulder := Base.SHOULDER
	var elbow := Vector3(-0.16, 3.70, 1.50)
	var hand := Vector3(0.62, 3.25, 1.70)
	var arm := rig.bone(torso, shoulder, { "cast": Vector4(1.60, 0.1, 0.50, 1.80), "walk": -0.10, "attack": 0.07, "late": 0.03, "loose": 0.05 })
	rig.on(arm, Rig.COLD)
	for z: float in [-0.10, 0.10]:
		rig.beam(shoulder + Vector3(0, 0, z), elbow + Vector3(0, 0, z), Vector2(0.11, 0.08))
		rig.beam(elbow + Vector3(0, 0, z), hand + Vector3(0, 0, z * 0.5), Vector2(0.10, 0.07))
	rig.on(arm, PATCH)
	rig.joint(elbow, 0.19, 0.36)
	rig.tube(shoulder.lerp(elbow, 0.25) + Vector3(0.13, 0, 0), elbow + Vector3(0.14, 0.10, 0), 0.055)
	rig.on(arm, Rig.STEEL)
	for share: float in [0.35, 0.5]:
		rig.ring(shoulder, elbow, share, 0.20, 0.06, 6)
	rig.ring(elbow, hand, 0.72, 0.17, 0.16, 6)
	rig.on(arm, Rig.COLD)
	rig.boulder(LowPoly.at(hand), 0.19, RandomNumberGenerator.new())
	rig.chain(hand, elbow + Vector3(0.1, -0.25, 0.1), 0.14)
	var place := LowPoly.at(hand, Vector3(0, -22, 2))
	var staff := rig.bone(arm, hand, { "way": place.basis.x, "pull": -0.35, "cast": Vector4(0.25, 0.12, 0.10, 0.20), "late": 0.05, "loose": 0.18 })
	Parts.torch(rig, staff, place, 1.0, [0, 1, 3], 5, 1.2)
