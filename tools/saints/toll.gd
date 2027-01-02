extends RefCounted
## Toll after the last night. Her bell is torn open from the lip to the shoulder, and straps hold it
## together. The pier on her left has broken, so the bell hangs askew from the one on her right, and
## its weight has bent her down to that side. The furnace has opened her left flank. One leg is a
## crude strut, and a chain behind her drags the piece that broke out of the bell.

const Toll := preload("res://tools/saints/toll_parts.gd")
const Parts := preload("res://tools/saints/toll_kit.gd")
const Tools := preload("res://tools/saints/shapes.gd")

## `game/shaders/saints/toll.gdshaderinc` has a copy of the place of the mouth, of TURN and of HIGH.
const HINGE := Vector3(0.05, 6.55, 0.35)
const TURN := Vector3(21, 0, 9)
const HANGS := 3.10
const LIP := 1.72
const HIGH := 2.62
## The tear, with a broken edge on both sides.
const TEAR: Array[Vector2] = [
	Vector2(0.18, 0.62), Vector2(0.20, 0.58), Vector2(0.14, 0.56), Vector2(0.22, 0.45), Vector2(0.17, 0.47), Vector2(0.25, 0.36),
	Vector2(0.17, 0.42), Vector2(0.27, 0.33), Vector2(0.16, 0.38), Vector2(0.25, 0.28), Vector2(0.14, 0.32), Vector2(0.22, 0.20),
	Vector2(0.15, 0.0),
]


static func rig() -> Rig:
	var rig := Rig.new(Rig.SAINT)
	var bones := Parts.skeleton(rig, 2.1, 1.35)
	var body := bones[0]
	var torso := bones[1]
	for side: float in [-1.0, 1.0]:
		for along: float in [-1.0, 1.0]:
			if side < 0.0 and along > 0.0:
				_strut(rig)
			else:
				_leg(rig, side, along)
	for face in 4:
		Toll._spade(rig, body, face * 90.0)
	# Her back is bent to the left, and down in front.
	var bent := LowPoly.at(Vector3(0, 2.72, 0), Vector3(-11, 0, -7))
	_hull(rig, body, torso, bent)
	_mask(rig, torso)
	_gallows(rig, torso)
	_bell(rig, torso)
	_mortar(rig, torso)
	_load(rig, torso)
	_shard(rig)
	return rig


## A pillar that has lost pieces. Clamps hold what is left.
static func _leg(rig: Rig, side: float, along: float) -> void:
	var made := Parts.leg(rig, side, along, [Vector3(along * 0.62, 1.90, side * 0.66), Vector3(along * 1.55 + 0.05, 2.02, side * 1.55), Vector3(along * 1.80 + 0.05, 0.52, side * 1.72)], 0.36)
	var leg: int = made[0]
	var place: Transform3D = made[1]
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT if side < 0.0 else Rig.COLD)
	Tools.lathe(rig, place, [Vector2(0.54, -0.34), Vector2(0.50, 0.06), Vector2(0.38, 0.22), Vector2(0.34, 0.70), Vector2(0.40, 1.05), Vector2(0.52, 1.28), Vector2(0.46, 1.58), Vector2(0.20, 1.78), Vector2(0.0, 1.80)], 7)
	# Each pillar misses another buttress.
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	var lost := 90.0 if along > 0.0 else 0.0
	for degrees: float in [-90.0, 0.0, 90.0]:
		var turn := place * Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3.ZERO)
		if degrees != lost:
			Toll._buttress(rig, turn, -0.42, [Vector2(0.84, 0.26), Vector2(0.66, 0.90)], 0.36)
		else:
			rig.beam(turn * Vector3(0.50, -0.40, 0), turn * Vector3(0.56, 0.22, 0.06), Vector2(0.42, 0.34), Vector2(0.25, 0.5))
	rig.on_leg(leg, Rig.SHIN, Rig.RUST)
	for y: float in [0.62, 1.14]:
		rig.ring(place * Vector3(0, y, 0), place * Vector3(0.05, y + 0.1, 0), 0.5, 0.50, 0.15, 7)
		rig.box(place * LowPoly.at(Vector3(0.52, y + 0.05, 0.10)), Vector3(0.22, 0.24, 0.26))
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(place * Vector3(0.36, 1.50, 0), place * Vector3(0.72, 2.16, 0.10), Vector2(0.26, 0.26), Vector2.ZERO)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	Tools.lathe(rig, LowPoly.at(Vector3(place.origin.x, 0, place.origin.z), Vector3(0, along * side * 17, 0)), [Vector2(1.0, 0.0), Vector2(0.96, 0.17), Vector2(0.80, 0.20), Vector2(0.74, 0.36), Vector2(0.62, 0.40), Vector2(0.30, 0.54)], 7)


## Two girders and a plate, where her front left pillar was.
static func _strut(rig: Rig) -> void:
	var hip := Vector3(0.62, 1.80, -0.66)
	var knee := Vector3(1.66, 2.10, -1.66)
	var foot := Vector3(2.02, 0.26, -1.98)
	var leg: int = Parts.leg(rig, -1.0, 1.0, [hip, knee, foot], 0.26)[0]
	var side := Vector3(0.60, 0, 0.66).normalized()
	rig.on_leg(leg, Rig.SHIN, Rig.RUST)
	for way: float in [-1.0, 1.0]:
		rig.beam(foot + side * way * 0.20, knee + side * way * 0.34 + Vector3(0, 0.20 + way * 0.16, 0), Vector2(0.20, 0.17))
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	for i in 4:
		var way := 1.0 if i % 2 == 0 else -1.0
		rig.beam(foot.lerp(knee, 0.12 + i * 0.22) + side * way * 0.24, foot.lerp(knee, 0.30 + i * 0.22) - side * way * 0.28, Vector2(0.09, 0.13))
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	for share: float in [0.80, 0.90, 1.0]:
		rig.ring(foot, knee, share, 0.46 + share * 0.06, 0.10, 7)
	rig.joint(knee, 0.34, 0.80)
	rig.beam(knee + Vector3(0.1, 0.2, -0.1), knee + Vector3(0.45, 1.0, -0.5), Vector2(0.26, 0.26), Vector2.ZERO)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	rig.box(LowPoly.at(foot + Vector3(0, -0.16, 0), Vector3(0, 40, 0)), Vector3(1.25, 0.20, 0.95), Vector2(0.85, 0.8))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for z: float in [-0.26, 0.26]:
		rig.beam(foot + Vector3(0.34, -0.12, -0.3 + z), foot + Vector3(0.98, -0.24, -0.72 + z * 1.4), Vector2(0.24, 0.22), Vector2(0.1, 0.1))


## Width of her back, and height above its middle, at a share of its length.
static func _back(x: float) -> Vector2:
	var t := clampf((x + 1.9) / 3.5, 0.0, 1.0)
	return Vector2(0.48 + 0.92 * sin(pow(t, 0.9) * PI * 0.84), 0.26 + 0.34 * sin(t * PI * 0.88))


static func _on_back(bent: Transform3D, x: float, angle: float, out := 0.0) -> Vector3:
	var size := _back(x)
	return bent * Vector3(x, sin(angle) * (size.y + out), cos(angle) * (size.x + out))


static func _hull(rig: Rig, body: int, torso: int, bent: Transform3D) -> void:
	rig.on(body, Rig.COLD)
	Tools.lathe(rig, Transform3D.IDENTITY, [Vector2(0.0, 1.10), Vector2(0.55, 1.18), Vector2(0.95, 1.55), Vector2(1.0, 1.95), Vector2(0.8, 2.10)], 8)
	rig.on(torso, Rig.COLD)
	Tools.lathe(rig, Transform3D.IDENTITY, [Vector2(0.98, 2.06), Vector2(0.98, 2.40)], 12)
	# The fire in her, and what still covers it. Angle 0 is her right, 90 is above.
	var xs: Array[float] = [-1.9, -1.35, -0.75, -0.1, 0.55, 1.15, 1.6]
	var core: Array[PackedVector3Array] = []
	for x in xs:
		var ring := PackedVector3Array()
		for i in 10:
			ring.append(_on_back(bent, x, TAU * i / 10.0, -0.13))
		core.append(ring)
	rig.on(torso, Parts.HOT)
	rig.loft(core)
	for i in xs.size() - 1:
		var ends: Array = [[-70, 205], [-70, 150], [-70, 118], [-70, 96], [-70, 124], [-70, 190]][i]
		var count := ceili((ends[1] - ends[0]) / 42.0)
		rig.on(torso, Rig.STEEL if i % 2 == 0 else Rig.COLD)
		for k in count:
			var a := deg_to_rad(lerpf(ends[0], ends[1], k / float(count)))
			var b := deg_to_rad(lerpf(ends[0], ends[1], (k + 1.0) / count))
			var step := 0.03 + 0.05 * (i % 2)
			Tools.slab(rig, _on_back(bent, xs[i] - 0.04, a, step), _on_back(bent, xs[i + 1] + 0.04, a, step), _on_back(bent, xs[i + 1] + 0.04, b, step), _on_back(bent, xs[i] - 0.04, b, step), 0.10, 0.02)
	# Hoops hold the flank where the plates are gone. Each is bent in another way.
	for i in 6:
		var x := -1.45 + i * 0.52
		var hoop: Array[Vector3] = []
		for k in 8:
			hoop.append(_on_back(bent, x + 0.10 * sin(i * 2.1 + k * 0.9), deg_to_rad(80 + k * 24), 0.06 + 0.07 * sin(i * 1.7 + k)))
		rig.on(torso, Rig.BURNT if i % 2 == 0 else Rig.RUST)
		Tools.sweep(rig, hoop, [Vector2(0.10, 0.08), Vector2(0.11, 0.09), Vector2(0.08, 0.07)], 4, Vector3.RIGHT)
	# Metal ran out of the wound and froze.
	rig.on(torso, Rig.BURNT)
	var drops: Array[Vector3] = []
	for x: float in [-1.0, -0.62, -0.1, 0.32, 0.85]:
		drops.append(_on_back(bent, x, deg_to_rad(205), 0.04))
	rig.drips(drops, 0.62, 0.17)
	# The right shoulder is still a bell, with a piece out of its lip. The left one is an empty hinge.
	var cap := LowPoly.at(Vector3(0.74, 3.0, 1.46), Vector3(26, 0, -14))
	var bite: Array[Vector2] = [Vector2(0.5, 0.36), Vector2(0.55, 0.30), Vector2(0.45, 0.22), Vector2(0.52, 0.12), Vector2(0.5, 0.0)]
	rig.on(torso, Rig.TEAM)
	Parts.cast(rig, cap, 0.98, 1.20, 16, bite)
	rig.on(torso, Rig.BRASS)
	Parts.bead(rig, cap, 0.98, 1.20, 0.06, 0.055, 16, bite)
	rig.on(torso, Rig.HOLE)
	Tools.lathe(rig, cap, [Vector2(0.2, 0.25), Vector2(0.90, 0.05)], 12)
	rig.on(torso, Rig.STEEL)
	rig.joint(Vector3(0.95, 2.52, -1.42), 0.42, 0.50)
	rig.beam(Vector3(0.6, 2.5, -1.5), Vector3(1.15, 2.95, -1.72), Vector2(0.20, 0.60), Vector2(0.7, 0.4))


## Half of the mask is gone, and behind it there is only heat.
static func _mask(rig: Rig, torso: int) -> void:
	var head := rig.bone(torso, Vector3(1.50, 2.75, -0.1), { "idle": 0.06, "rate": 0.7, "cast": Vector4(-0.16, 0.18, 0.10, -0.24), "late": 0.10, "jolt": -0.06, "brace": 0.06, "rise": 0.22 })
	rig.on(head, Rig.COLD)
	Tools.sweep(rig, [Vector3(1.10, 2.68, -0.05), Vector3(1.60, 2.84, -0.12), Vector3(2.10, 2.74, -0.20), Vector3(2.48, 2.46, -0.24)], [Vector2(0.36, 0.46), Vector2(0.32, 0.38), Vector2(0.28, 0.32)], 7)
	rig.on(head, Rig.RUST)
	rig.ring(Vector3(1.60, 2.84, -0.12), Vector3(1.85, 2.81, -0.16), 0.5, 0.47, 0.13, 7)
	# The head has sunk to the side of the wound.
	var place := LowPoly.at(Vector3(2.72, 2.40, -0.26), Vector3(-16, -6, 4))
	rig.on(head, Parts.HOT)
	Parts.face(rig, place, [[-0.62, 0.12, 0.02, 0.18], [-0.20, 0.13, -0.06, 0.34], [0.46, 0.10, -0.10, 0.34]])
	rig.on(head, Rig.STEEL)
	Parts.face(rig, place, [[-0.90, 0.20, 0.10, 0.09], [-0.66, 0.27, 0.07, 0.25], [-0.22, 0.27, 0.00, 0.42], [-0.06, 0.24, -0.03, 0.45]], 0.30)
	Parts.face(rig, place, [[0.14, 0.36, 0.02, 0.48], [0.28, 0.38, 0.03, 0.49], [0.36, 0.24, -0.06, 0.45], [0.80, 0.02, -0.16, 0.12]], 0.46)
	rig.on(head, Rig.GLOW)
	rig.beam(place * Vector3(0.18, 0.045, 0.03), place * Vector3(0.0, 0.045, 0.43), Vector2(0.10, 0.08), Vector2(0.7, 0.8))
	# A strap and a chain keep the rest in its place.
	rig.on(head, Rig.RUST)
	Tools.sweep(rig, [place * Vector3(-0.30, -0.40, 0.50), place * Vector3(0.10, -0.40, 0.42), place * Vector3(0.32, -0.38, 0), place * Vector3(0.14, -0.28, -0.40), place * Vector3(-0.30, -0.20, -0.48)], [Vector2(0.04, 0.09)], 4, place.basis.y)
	rig.on(head, Rig.TEAM)
	rig.loft([
		PackedVector3Array([place * Vector3(0.16, -0.50, 0.56), place * Vector3(-0.62, -0.40, 0.54), place * Vector3(-0.62, -0.38, 0.46), place * Vector3(0.10, -0.46, 0.48)]),
		PackedVector3Array([place * Vector3(0.28, 0.34, 0.58), place * Vector3(-0.66, 0.34, 0.54), place * Vector3(-0.66, 0.34, 0.44), place * Vector3(0.22, 0.34, 0.50)]),
		PackedVector3Array([place * Vector3(0.38, 0.98, 0.04), place * Vector3(-0.66, 0.84, 0.0), place * Vector3(-0.66, 0.72, 0.0), place * Vector3(0.32, 0.86, 0.0)]),
		PackedVector3Array([place * Vector3(0.30, 0.66, -0.26), place * Vector3(-0.66, 0.66, -0.26), place * Vector3(-0.66, 0.58, -0.24), place * Vector3(0.24, 0.58, -0.22)]),
	])
	rig.on(head, Rig.STEEL)
	for p: Array in [[0.40, 0.55], [0.20, 0.80], [-0.02, 0.34]]:
		var root := place * Vector3(0.10, 0.90 - absf(p[0]) * 0.75, p[0])
		rig.beam(root, root + Vector3(0.02, p[1], p[0] * 0.5 + 0.06), Vector2(0.16, 0.16), Vector2.ZERO if p[1] > 0.5 else Vector2(0.7, 0.5))


## The whole load is on her right pier now. A cable to the stump of the other one holds it up.
static func _gallows(rig: Rig, torso: int) -> void:
	var pier := Tools.spline([
		Vector3(-0.80, 2.70, 1.15), Vector3(-1.62, 3.60, 1.86), Vector3(-2.02, 4.95, 2.02), Vector3(-1.62, 6.25, 1.66), Vector3(-0.78, 7.10, 1.00),
		HINGE + Vector3(0.02, 0.42, 0.06), HINGE + Vector3(0.80, 0.05, -0.50),
	], 4)
	rig.on(torso, Rig.COLD)
	Tools.sweep(rig, pier, [Vector2(0.50, 0.42), Vector2(0.52, 0.32), Vector2(0.46, 0.28), Vector2(0.42, 0.27), Vector2(0.38, 0.26), Vector2(0.28, 0.22), Vector2(0.03, 0.03)], 4)
	# It has begun to crack as well, and is clamped there.
	rig.on(torso, Rig.EMBER)
	Tools.sweep(rig, [pier[8] + Vector3(0.30, -0.30, 0.24), pier[9] + Vector3(0.05, 0.02, 0.29), pier[9] + Vector3(-0.22, 0.10, 0.29), pier[10] + Vector3(-0.34, 0.10, 0.20)], [Vector2(0.035, 0.035), Vector2(0.05, 0.04), Vector2(0.02, 0.02)], 4)
	rig.on(torso, Rig.RUST)
	for i: int in [7, 11]:
		rig.ring(pier[i], pier[i + 1], 0.3, 0.52, 0.20, 7)
		rig.box(LowPoly.at(pier[i] + Vector3(-0.50, 0.05, 0.05)), Vector3(0.24, 0.30, 0.30))
	rig.beam(pier[7] + Vector3(-0.46, 0, 0.2), pier[11] + Vector3(-0.42, 0.1, 0.2), Vector2(0.14, 0.20))
	rig.on(torso, Rig.STEEL)
	for p: Array in [[4, 1.0], [10, 0.4], [13, 0.85], [16, 0.7]]:
		var i: int = p[0]
		var along := (pier[i + 1] - pier[i - 1]).normalized()
		var up := Vector3(-along.y, along.x, 0).normalized()
		rig.beam(pier[i] + up * 0.20, pier[i] + up * (0.35 + p[1]) - along * 0.25, Vector2(0.28, 0.28), Vector2.ZERO if p[1] > 0.5 else Vector2(0.6, 0.7))
	# The left pier ends in the air. It was molten when it broke.
	var stump := Tools.spline([Vector3(-0.80, 2.40, -1.10), Vector3(-1.72, 3.10, -1.86), Vector3(-2.18, 4.00, -2.16), Vector3(-2.20, 4.66, -2.20)], 3)
	rig.on(torso, Rig.BURNT)
	Tools.sweep(rig, stump, [Vector2(0.48, 0.40), Vector2(0.48, 0.32), Vector2(0.42, 0.28), Vector2(0.34, 0.24)], 4)
	for p: Array in [[-0.26, 0.10, 0.75], [0.10, 0.16, 0.45], [0.28, -0.12, 0.95]]:
		rig.beam(stump[-1] + Vector3(p[0], -0.10, p[1]), stump[-1] + Vector3(p[0] * 1.5, p[2], p[1]), Vector2(0.24, 0.24), Vector2(0.1, 0.15), 20.0)
	rig.on(torso, Parts.HOT)
	rig.beam(stump[-1] - Vector3(0, 0.1, 0), stump[-1] + Vector3(0, 0.10, 0), Vector2(0.56, 0.38), Vector2(0.7, 0.7))
	rig.on(torso, Rig.STEEL)
	rig.chain(stump[7], pier[15], 0.34)
	rig.ring(stump[6], stump[7], 0.5, 0.50, 0.16, 7)


static func _bell(rig: Rig, torso: int) -> void:
	var bell := rig.bone(torso, HINGE, {
		"cast": Vector4(0.34, 0.66, -0.16, 0.80), "attack": 0.22, "walk": 0.10, "idle": 0.045, "rate": 0.8,
		"late": 0.12, "loose": 0.40, "jolt": 0.045, "brace": 0.18, "axis": Vector3(-0.15, 0, 1),
	})
	var place := LowPoly.at(HINGE, TURN) * LowPoly.at(Vector3(0, -HANGS, 0))
	rig.on(bell, Rig.CLOTH)
	Parts.cast(rig, place, LIP, HIGH, 30, TEAR)
	rig.on(bell, Rig.BRASS)
	for b: Vector2 in [Vector2(0.155, 0.045), Vector2(0.84, 0.05)]:
		Parts.bead(rig, place, LIP, HIGH, b.x, b.y, 30, TEAR)
	Parts.inside(rig, place, LIP, HIGH, Rig.COLD, Parts.HOT)
	# The broken edge shows how thick it is.
	rig.on(bell, Rig.BURNT)
	for way: float in [-1.0, 1.0]:
		for k in TEAR.size() - 1:
			var ends: Array[Vector3] = []
			for p: Vector2 in [Vector2(k, 1.005), Vector2(k + 1, 1.005), Vector2(k + 1, 0.86), Vector2(k, 0.86)]:
				var i := int(p.x)
				var angle := TEAR[i].x + way * TEAR[i].y
				var r := Toll.MOULD[i].y * LIP * p.y
				ends.append(place * Vector3(cos(angle) * r, Toll.MOULD[i].x * HIGH, sin(angle) * r))
			var middle := (ends[0] + ends[2]) * 0.5
			for from: float in [-1.0, 1.0]:
				Tools.quad(rig, ends[0], ends[1], ends[2], ends[3], middle + (ends[1] - ends[0]).cross(ends[3] - ends[0]).normalized() * from)
	# Three straps over the tear, with a bolt on each side.
	for s: Vector3 in [Vector3(0.23, 0.085, 4.0), Vector3(0.45, 0.075, -6.0), Vector3(0.70, 0.07, 3.0)]:
		var tilt := place * LowPoly.at(Vector3(0, s.x * HIGH, 0), Vector3(0, 0, s.z)) * LowPoly.at(Vector3(0, -s.x * HIGH, 0))
		rig.on(bell, Rig.RUST)
		Parts.band(rig, tilt, LIP * 1.01, HIGH, s.x, s.y, 0.07, 24)
		rig.on(bell, Rig.STEEL)
		for way: float in [-1.0, 1.0]:
			var gap := Parts._gap_at(TEAR, s.x)
			var turn := tilt * Transform3D(Basis(Vector3.UP, -(gap.x + way * (gap.y + 0.16))), Vector3.ZERO)
			rig.box(turn * LowPoly.at(Vector3(Toll._width_at(s.x) * LIP + 0.10, s.x * HIGH, 0)), Vector3(0.20, s.y * 2.6, 0.24), Vector2(0.9, 0.8))
	# A patch, nailed over another hole.
	var patch := place * Transform3D(Basis(Vector3.UP, -1.45), Vector3.ZERO) * LowPoly.at(Vector3(LIP * 0.70, HIGH * 0.33, 0), Vector3(8, 0, 22))
	rig.on(bell, Rig.RUST)
	rig.box(patch, Vector3(0.10, 0.62, 0.80), Vector2(1, 0.9))
	rig.on(bell, Rig.STEEL)
	for p: Vector2 in [Vector2(-0.24, -0.32), Vector2(-0.24, 0.32), Vector2(0.24, -0.28), Vector2(0.24, 0.28)]:
		rig.box(patch * LowPoly.at(Vector3(0.06, p.x, p.y)), Vector3(0.10, 0.11, 0.11))
	rig.on(bell, Rig.BRASS)
	Parts.crown(rig, place, HIGH, 1.0, 5)
	# It hangs on chains instead of its axle.
	rig.on(bell, Rig.STEEL)
	rig.tube(HINGE - Vector3(0, 0, 0.5), HINGE + Vector3(0, 0, 0.5), 0.15, -1.0, 6)
	for z: float in [-0.32, 0.32]:
		rig.chain(HINGE + Vector3(0, 0.40, z), place * Vector3(0.0, HIGH * 1.06, z * 1.1), 0.30)
	Parts.clapper(rig, bell, place, HIGH, 1.1, Parts.HOT)


## The mouth of the mortar has burst once. Hoops were driven over the barrel afterwards.
static func _mortar(rig: Rig, torso: int) -> void:
	var lip := 0.92
	var high := 3.05
	var burst: Array[Vector2] = [Vector2(-2.2, 0.34), Vector2(-2.15, 0.30), Vector2(-2.28, 0.26), Vector2(-2.16, 0.20), Vector2(-2.24, 0.17), Vector2(-2.14, 0.12), Vector2(-2.2, 0.08), Vector2(-2.2, 0.0)]
	var made := Parts.mortar(rig, torso, Vector3(0.0, 2.90, 1.0), Vector3(0.50, 3.20, 2.94), 1.85, lip, high, 20)
	var barrel: int = made[0]
	var place: Transform3D = made[1]
	rig.on(barrel, Rig.TEAM)
	Parts.cast(rig, place, lip, high, 20, burst)
	rig.on(barrel, Parts.HOT)
	Parts.ember(rig, place, lip, high, burst)
	rig.on(barrel, Rig.BRASS)
	Parts.bead(rig, place, lip, high, 0.055, 0.07, 20, burst)
	rig.on(barrel, Rig.RUST)
	for s: Vector2 in [Vector2(0.24, 0.10), Vector2(0.40, 0.08), Vector2(0.58, 0.13), Vector2(0.72, 0.09)]:
		Parts.band(rig, place, lip, high, s.x, s.y, 0.07, 14)
	rig.on(barrel, Rig.STEEL)
	rig.rivets(place * LowPoly.at(Vector3(0, high * 0.58, 0)), Toll._width_at(0.58) * lip + 0.07, 10, 0.10)
	rig.horn(place * Vector3(0, high * 0.97, 0), place * Vector3(0, high * 1.10, 0), place * Vector3(-0.10, high * 1.20, 0), 0.34)


## The rack has gone. Two shells hang on chains from the hinge of her lost shoulder.
static func _load(rig: Rig, torso: int) -> void:
	var sling := rig.bone(torso, Vector3(0.1, 2.95, -2.15), { "axis": Vector3(1, 0, 0.3), "walk": 0.10, "idle": 0.03, "rate": 1.1, "cast": Vector4(0.10, 0.16, -0.10, 0.18), "attack": 0.06, "late": 0.10, "loose": 0.4, "jolt": 0.03 })
	rig.on(torso, Rig.RUST)
	rig.beam(Vector3(0.1, 2.50, -0.9), Vector3(0.1, 2.98, -2.45), Vector2(0.24, 0.30), Vector2(0.8, 0.7))
	rig.beam(Vector3(-0.5, 2.96, -2.15), Vector3(0.75, 2.90, -2.15), Vector2(0.17, 0.20))
	for p: Array in [[Vector3(-0.28, 1.32, -2.34), Vector3(4, 0, 5), Rig.TEAM], [Vector3(0.42, 1.50, -2.40), Vector3(-5, 0, -7), Rig.STEEL]]:
		var place := LowPoly.at(p[0], p[1])
		Parts.shell(rig, sling, place, 0.27, 1.55, Rig.BRASS, p[2], 9)
		rig.on(sling, Rig.STEEL)
		rig.chain(place * Vector3(0, 1.48, 0), Vector3(p[0].x, 2.98, -2.18), 0.22)


## The piece that broke out of the bell lies on the ground behind her.
static func _shard(rig: Rig) -> void:
	var lies := LowPoly.at(Vector3(-3.55, 0.42, -0.55), Vector3(0, 24, 0)) * LowPoly.at(Vector3(0, 0, 0), Vector3(0, 0, 82)) * LowPoly.at(Vector3(-LIP * 0.84, -HIGH * 0.32, 0))
	for layer: Array in [[Rig.CLOTH, 1.0, 1.0], [Rig.COLD, 0.90, -1.0]]:
		rig.on(0, Rig.TEAM if layer[0] == Rig.CLOTH else layer[0])
		for k in 8:
			var rows: Array[PackedVector3Array] = []
			for i: int in [k, k + 1]:
				rows.append(Toll._row(lies, Toll.MOULD[i].y * LIP * layer[1], Toll.MOULD[i].x * HIGH, TEAR[i].x - TEAR[i].y * 0.92, TEAR[i].x + TEAR[i].y * 0.92, 5))
			Toll._skin(rig, rows[0], rows[1], lies * Vector3(0 if layer[2] > 0.0 else 9, Toll.MOULD[k].x * HIGH, 0))
	rig.on(0, Rig.RUST)
	rig.chain(lies * Vector3(LIP * 0.72, HIGH * 0.50, 0), Vector3(-2.45, 0.34, -0.35), 0.28)
	rig.chain(Vector3(-2.45, 0.34, -0.35), Vector3(-0.90, 1.62, -0.10), 0.28)
