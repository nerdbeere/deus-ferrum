extends RefCounted
## Parts of KILN, the Walking Foundry: a blast furnace on two pillars, with its legs, apron, door,
## mask and the casting cannon on its right. All of it is round: kettles, barrels, rings.

const Tools := preload("res://tools/saints/shapes.gd")

# Own paints, see `game/shaders/saints/kiln.gdshaderinc`.
const CLAY := 14.0
const PLATE := 15.0
const COPPER := 16.0
const APRON := 17.0
const SEAM := 18.0
const SLAG := 19.0
const MELT := 20.0
const CHAR := 21.0
## All heights in this file start this far above the ground, so that one can change how high the
## furnace stands. The same number is `LIFT` in `game/shaders/saints/kiln.gdshaderinc`.
const LIFT := 0.28
const GROUND := -LIFT
## An axle that points to the right.
const AXLE := Vector3(90, 0, 0)
const FUNNEL := Vector3(0.42, 3.20, 1.52)


static func _out(degrees: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(cos(angle), 0, sin(angle))


## A place whose y axis goes from one point to another.
static func _along(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.7 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


## One stave of a barrel. It follows the profile (radius and height) and covers `half` degrees to
## both sides.
static func _stave(rig: Rig, place: Transform3D, profile: Array[Vector2], degrees: float, half: float, thick: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var a := _out(degrees - half)
	var b := _out(degrees + half)
	for p in profile:
		var high := Vector3(0, p.y, 0)
		rings.append(PackedVector3Array([place * (a * (p.x - 0.05) + high), place * (a * (p.x + thick) + high), place * (b * (p.x + thick) + high), place * (b * (p.x - 0.05) + high)]))
	rig.loft(rings)


## A nail with a head, as they hold all saints together.
static func _nail(rig: Rig, from: Vector3, to: Vector3, width: float) -> void:
	rig.tube(from, from.lerp(to, 0.16), width * 0.78, width * 0.62, 6)
	rig.tube(from, to, width * 0.5, 0.0, 5)


## A pipe that bends around the body, at this height.
static func _arc(rig: Rig, radius: float, y: float, from: float, to: float, thick: float, steps: int, sides := 8) -> void:
	var path: Array[Vector3] = []
	for i in steps + 1:
		path.append(_out(lerpf(from, to, i / float(steps))) * radius + Vector3(0, y, 0))
	Tools.sweep(rig, path, [Vector2(thick, thick)], sides, Vector3.UP)


## Piers that stand in ingot moulds.
static func _leg(rig: Rig, side: float) -> void:
	var hip := Vector3(0.0, 1.56, side * 0.80)
	var knee := Vector3(0.32, 0.88, side * 0.98)
	var ankle := Vector3(0.0, GROUND + 0.42, side * 1.06)
	var leg := rig.leg(hip, knee, ankle, 0.0 if side < 0.0 else 0.5, 0.5 if side < 0.0 else 0.0, 3)
	var burnt := side < 0.0
	rig.on_leg(leg, Rig.THIGH, Rig.IRON)
	var thigh := _along(hip + Vector3(0, 0.16, 0), knee)
	Tools.lathe(rig, thigh, [Vector2(0, -0.1), Vector2(0.44, -0.04), Vector2(0.52, 0.20), Vector2(0.44, 0.52), Vector2(0.36, 0.80), Vector2(0, 0.84)], 10)
	rig.on_leg(leg, Rig.THIGH, PLATE)
	for i in 3:
		_stave(rig, thigh, [Vector2(0.50, 0.02), Vector2(0.56, 0.22), Vector2(0.47, 0.54)], 180.0 - side * 30.0 + (i - 1) * 44.0, 19.0, 0.07)
	rig.on_leg(leg, Rig.THIGH, COPPER)
	Tools.lathe(rig, LowPoly.at(knee - Vector3(0, 0, 0.42), AXLE), [Vector2(0, 0), Vector2(0.26, 0), Vector2(0.34, 0.08), Vector2(0.34, 0.76), Vector2(0.26, 0.84), Vector2(0, 0.84)], 10)
	# The shin is a small stack, wider below.
	var shin := _along(ankle + Vector3(0, -0.06, 0), knee)
	rig.on_leg(leg, Rig.SHIN, Rig.IRON)
	Tools.lathe(rig, shin, [Vector2(0, -0.08), Vector2(0.60, -0.08), Vector2(0.60, 0.06), Vector2(0.50, 0.10), Vector2(0.42, 0.60), Vector2(0.32, 0.78), Vector2(0, 0.80)], 10)
	rig.on_leg(leg, Rig.SHIN, CHAR if burnt else PLATE)
	for i in 3:
		_stave(rig, shin, [Vector2(0.54, 0.09), Vector2(0.50, 0.40), Vector2(0.46, 0.76 - absf(i - 1) * 0.14)], (i - 1) * 46.0, 20.0, 0.08)
	rig.on_leg(leg, Rig.SHIN, COPPER)
	Tools.annulus(rig, shin * LowPoly.at(Vector3(0, 0.0, 0)), 0.5, 0.65, 0.10, 10)
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	rig.tube(knee + Vector3(-0.34, -0.06, 0), ankle + Vector3(-0.50, 0.0, 0), 0.08, -1.0, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	_nail(rig, knee + Vector3(0.26, 0.10, 0), knee + Vector3(0.66, 0.34, side * 0.06), 0.24)
	# The foot: a heavy sole, and two moulds in front of it with iron that cools.
	var foot := Vector3(ankle.x, GROUND, ankle.z + side * 0.04)
	rig.on_leg(leg, Rig.FOOT, Rig.IRON)
	rig.plate(LowPoly.at(foot + Vector3(-0.10, 0.17, 0)), Vector3(1.50, 0.34, 1.22), 0.10, Vector2(0.84, 0.86))
	rig.prism(LowPoly.at(foot + Vector3(0, 0.30, 0)), 10, 0.66, 0.56, 0.16)
	for z: float in [-0.31, 0.31]:
		var mould := foot + Vector3(0.82, 0.02, z)
		rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
		var place := Transform3D(Basis.from_scale(Vector3(0.50, 1, 0.285) * sqrt(2.0)), mould)
		Tools.lathe(rig, place, [Vector2(0.78, 0), Vector2(1.0, 0.34), Vector2(0.80, 0.34), Vector2(0.72, 0.22)], 4)
		rig.on_leg(leg, Rig.FOOT, SEAM)
		rig.box(LowPoly.at(mould + Vector3(0, 0.18, 0)), Vector3(0.76, 0.20, 0.42))
		rig.on_leg(leg, Rig.FOOT, Rig.IRON)
		for x: float in [-0.20, 0.22]:
			rig.box(LowPoly.at(mould + Vector3(x, 0.18, 0)), Vector3(0.11, 0.38, 0.64), Vector2(1, 1.02))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	rig.rivets(LowPoly.at(foot + Vector3(0, 0.37, 0)), 0.62, 8, 0.09)


static func _hips(rig: Rig, body: int) -> void:
	rig.on(body, Rig.IRON)
	Tools.lathe(rig, LowPoly.at(Vector3.ZERO), [Vector2(0, 1.06), Vector2(0.42, 1.10), Vector2(0.72, 1.34), Vector2(0.90, 1.62), Vector2(0.96, 1.86), Vector2(0, 1.86)], 12)
	# Drums in which the legs turn.
	for side: float in [-1.0, 1.0]:
		rig.on(body, Rig.IRON)
		rig.tube(Vector3(0, 1.62, side * 0.4), Vector3(0, 1.62, side * 1.30), 0.44, 0.40, 10)
		rig.on(body, COPPER)
		rig.tube(Vector3(0, 1.62, side * 1.26), Vector3(0, 1.62, side * 1.40), 0.34, 0.26, 10)
	# The apron of a smith, in overlapping strips of iron. It hangs between the legs.
	for front: float in [1.0, -1.0]:
		var wide := 0.50 if front > 0.0 else 0.58
		var end := 0.28 if front > 0.0 else 0.40
		for strip in 3:
			var z := (strip - 1) * wide * 0.66
			var y := 1.90
			var drop := (1.90 - end - absf(strip - 1) * 0.16 - (0.14 if strip == 0 else 0.0)) / 4.0
			rig.on(body, APRON)
			rig.hang(1.75, 0.15)
			for k in 4:
				var near := front * (1.00 + k * 0.045 + (0.05 if strip == 1 else 0.0))
				var half := wide * 0.36 * (1.0 + k * 0.05)
				Tools.slab(rig, Vector3(near, y, z - half), Vector3(near, y, z + half), Vector3(near + front * 0.09, y - drop * 1.12, z + half * (0.72 if k == 3 else 1.06)), Vector3(near + front * 0.09, y - drop * 1.12, z - half * (0.72 if k == 3 else 1.06)), 0.06)
				y -= drop
	rig.on(body, COPPER)
	rig.beam(Vector3(1.02, 1.90, -0.58), Vector3(1.02, 1.90, 0.58), Vector2(0.16, 0.17))
	rig.on(body, Rig.STEEL)
	for z: float in [-0.44, 0.0, 0.44]:
		rig.box(LowPoly.at(Vector3(1.12, 1.90, z)), Vector3(0.10, 0.12, 0.12))
	# The chain with which it was tied to the furnace. It broke.
	rig.chain(Vector3(0.70, 1.78, 0.86), Vector3(0.30, 1.30, 1.50), 0.22)
	rig.chain(Vector3(0.30, 1.30, 1.50), Vector3(-0.50, 1.72, 1.16), 0.22)


## Two leaves below a round arch, with the fire behind them.
static func _doors(rig: Rig, torso: int) -> void:
	var arch := func(x: float, wide: float, low: float, spring: float, steps: int) -> PackedVector3Array:
		var ring := PackedVector3Array([Vector3(x, low, -wide)])
		for i in steps + 1:
			var angle := PI * i / steps
			ring.append(Vector3(x, spring + sin(angle) * wide, -cos(angle) * wide))
		ring.append(Vector3(x, low, wide))
		return ring
	rig.on(torso, Rig.IRON)
	rig.loft([arch.call(0.8, 0.84, 1.98, 2.50, 10), arch.call(1.46, 0.84, 1.98, 2.50, 10), arch.call(1.54, 0.76, 2.04, 2.50, 10)] as Array[PackedVector3Array])
	rig.on(torso, Rig.FIRE)
	rig.loft([arch.call(1.50, 0.58, 2.14, 2.50, 8), arch.call(1.555, 0.58, 2.14, 2.50, 8)] as Array[PackedVector3Array])
	# A copper hoop around the mouth.
	rig.on(torso, COPPER)
	var hoop: Array[Vector3] = [Vector3(1.55, 2.06, -0.70)]
	for i in 11:
		hoop.append(Vector3(1.55, 2.50 + sin(PI * i / 10.0) * 0.70, -cos(PI * i / 10.0) * 0.70))
	hoop.append(Vector3(1.55, 2.06, 0.70))
	Tools.sweep(rig, hoop, [Vector2(0.085, 0.10)], 6, Vector3.RIGHT)
	rig.on(torso, Rig.IRON)
	rig.box(LowPoly.at(Vector3(1.56, 2.03, 0)), Vector3(0.34, 0.14, 1.56), Vector2(0.8, 0.96))
	for z: float in [-0.29, 0.0, 0.29]:
		rig.box(LowPoly.at(Vector3(1.58, 2.56, z)), Vector3(0.07, 1.06 if z == 0.0 else 0.94, 0.08))
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(1.68, 2.5, side * 0.64)
		var leaf := rig.bone(torso, hinge, {
			"axis": Vector3.UP, "charge": side * -1.9, "cast": Vector4(0.5, 1.7, 0.3, 1.8) * -side, "attack": side * -0.22, "late": 0.04, "loose": 0.2,
		})
		var half := func(x: float, inset: float) -> PackedVector3Array:
			var ring := PackedVector3Array([Vector3(x, 2.11 + inset, side * (0.018 + inset)), Vector3(x, 2.11 + inset, side * (0.63 - inset))])
			for i in 6:
				var angle := PI * 0.5 * i / 5.0
				ring.append(Vector3(x, 2.5 + sin(angle) * (0.63 - inset), side * maxf(cos(angle) * (0.63 - inset), 0.018 + inset)))
			return ring
		rig.on(leaf, Rig.IRON)
		rig.loft([half.call(1.63, 0.0), half.call(1.70, 0.0), half.call(1.74, 0.04)] as Array[PackedVector3Array])
		# A dished plate, as on a boiler, with slots to look into the fire.
		rig.on(leaf, Rig.STEEL)
		rig.loft([half.call(1.72, 0.07), half.call(1.80, 0.12), half.call(1.83, 0.20)] as Array[PackedVector3Array])
		rig.on(leaf, SEAM)
		for y: float in [2.42, 2.55, 2.68]:
			rig.box(LowPoly.at(Vector3(1.83, y, side * 0.27)), Vector3(0.04, 0.055, 0.26 if y < 2.6 else 0.20))
		rig.on(leaf, PLATE)
		for y: float in [2.24, 2.82]:
			rig.beam(Vector3(1.78, y, side * 0.70), Vector3(1.81, y, side * 0.16), Vector2(0.15, 0.10), Vector2(0.7, 0.5))
		rig.on(leaf, Rig.STEEL)
		rig.tube(Vector3(1.69, 2.14, side * 0.68), Vector3(1.69, 2.84, side * 0.68), 0.075, -1.0, 6)
		rig.box(LowPoly.at(Vector3(1.84, 2.28, side * 0.09)), Vector3(0.14, 0.16, 0.12))


## Sunk between the shoulders: a smith's mask, bent from one sheet, with one slit.
static func _head(rig: Rig, torso: int) -> void:
	# The collar stays with the body.
	rig.on(torso, Rig.IRON)
	Tools.lathe(rig, LowPoly.at(Vector3(0.90, 3.30, 0), Vector3(0, 0, -14)), [Vector2(0.50, -0.3), Vector2(0.74, 0.0), Vector2(0.80, 0.26), Vector2(0.70, 0.30), Vector2(0.50, 0.06)], 14)
	rig.on(torso, COPPER)
	Tools.annulus(rig, LowPoly.at(Vector3(0.90, 3.30, 0), Vector3(0, 0, -14)) * LowPoly.at(Vector3(0, 0.20, 0)), 0.70, 0.84, 0.09, 14)
	var head := rig.bone(torso, Vector3(0.95, 3.5, 0), { "axis": Vector3.UP, "idle": 0.12, "rate": 0.6, "cast": Vector4(0.1, 0, 0.25, 0.12), "late": 0.05 })
	# A bent sheet: each station has height, half width and front.
	var sheet := func(stations: Array, back: float) -> Array[PackedVector3Array]:
		var rings: Array[PackedVector3Array] = []
		for s: Array in stations:
			var w: float = s[1]
			var f: float = s[2]
			rings.append(PackedVector3Array([
				Vector3(back, s[0], -w * 0.8), Vector3(f - 0.42, s[0], -w), Vector3(f - 0.13, s[0], -w * 0.62), Vector3(f, s[0], 0),
				Vector3(f - 0.13, s[0], w * 0.62), Vector3(f - 0.42, s[0], w), Vector3(back, s[0], w * 0.8),
			]))
		return rings
	rig.on(head, Rig.STEEL)
	rig.loft(sheet.call([[3.26, 0.26, 1.66], [3.42, 0.36, 1.74], [3.66, 0.44, 1.72], [3.88, 0.49, 1.62]], 0.72))
	rig.loft(sheet.call([[4.03, 0.49, 1.60], [4.20, 0.48, 1.52]], 0.72))
	rig.on(head, Rig.HOLE)
	rig.loft(sheet.call([[3.84, 0.40, 1.53], [4.06, 0.40, 1.51]], 0.8))
	rig.on(head, Rig.FIRE)
	Tools.sweep(rig, [Vector3(1.20, 3.955, -0.445), Vector3(1.475, 3.955, -0.27), Vector3(1.60, 3.955, 0), Vector3(1.475, 3.955, 0.27), Vector3(1.20, 3.955, 0.445)] as Array[Vector3], [Vector2(0.045, 0.045)] as Array[Vector2], 4, Vector3.UP)
	# A flat cap of iron, a brow of clay over the slit, and a copper ridge that divides both.
	rig.on(head, Rig.IRON)
	rig.loft(sheet.call([[4.18, 0.50, 1.50], [4.34, 0.44, 1.38], [4.46, 0.26, 1.14]], 0.60))
	rig.on(head, PLATE)
	rig.loft(sheet.call([[4.05, 0.55, 1.70], [4.13, 0.57, 1.70], [4.26, 0.52, 1.54]], 0.62))
	rig.on(head, COPPER)
	Tools.sweep(rig, [Vector3(1.74, 4.06, 0), Vector3(1.60, 4.26, 0), Vector3(1.24, 4.46, 0), Vector3(0.68, 4.50, 0)] as Array[Vector3], [Vector2(0.06, 0.06), Vector2(0.08, 0.05)] as Array[Vector2], 4)
	rig.on(head, Rig.HOLE)
	for z: float in [-0.14, 0.0, 0.14]:
		rig.box(LowPoly.at(Vector3(1.72 - absf(z) * 0.22, 3.58, z)), Vector3(0.07, 0.24, 0.055))
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.horn(Vector3(1.22, 4.34, side * 0.38), Vector3(1.20, 4.66, side * 0.60), Vector3(0.94, 5.02, side * 0.66), 0.19)
		rig.horn(Vector3(0.86, 4.44, side * 0.34), Vector3(0.78, 4.76, side * 0.52), Vector3(0.48, 4.98, side * 0.56), 0.16)
		rig.joint(Vector3(1.10, 3.96, side * 0.50), 0.15, 0.10)
	for z: float in [-0.12, 0.12]:
		rig.beam(Vector3(1.56, 3.30, z), Vector3(1.70, 3.02, z * 1.3), Vector2(0.14, 0.13), Vector2.ZERO)
	rig.on(head, SLAG)
	Tools.sweep(rig, [Vector3(1.44, 3.92, -0.32), Vector3(1.50, 3.70, -0.30), Vector3(1.50, 3.40, -0.24)] as Array[Vector3], [Vector2(0.05, 0.09), Vector2(0.02, 0.03)] as Array[Vector2], 5)


## The right shoulder is a kettle with a funnel. It catches the melt and feeds the cannon.
static func _cannon(rig: Rig, torso: int) -> void:
	var place := LowPoly.at(FUNNEL)
	rig.on(torso, Rig.IRON)
	rig.tube(Vector3(0.1, 3.10, 0.7), FUNNEL + Vector3(0, -0.05, 0), 0.42, 0.46, 10)
	Tools.lathe(rig, place, [Vector2(0.34, -0.42), Vector2(0.62, -0.30), Vector2(0.78, -0.02), Vector2(0.74, 0.22), Vector2(0.44, 0.40), Vector2(0.46, 0.50)], 14)
	rig.on(torso, COPPER)
	Tools.annulus(rig, place * LowPoly.at(Vector3(0, -0.34, 0)), 0.50, 0.70, 0.10, 14)
	# Two rows of armor on the side away from the body, and nails where the plates meet.
	for i in 4:
		var angle := -28.0 + i * 46.0
		rig.on(torso, PLATE)
		_stave(rig, place, [Vector2(0.96, -0.50), Vector2(1.00, -0.26), Vector2(0.86, -0.02)], angle + 8.0, 20.5, 0.09)
		_stave(rig, place, [Vector2(0.92, -0.16), Vector2(0.88, 0.14), Vector2(0.56, 0.40)], angle, 21.0, 0.11)
		rig.on(torso, Rig.STEEL)
		if i > 0:
			var out := _out(angle - 23.0)
			_nail(rig, place * (out * 0.80 + Vector3(0, 0.20, 0)), place * (out * 1.16 + Vector3(0, 0.74 + 0.12 * (i % 2), 0)), 0.25)
	# The funnel is a heavy ring of iron with a copper throat.
	rig.on(torso, Rig.STEEL)
	Tools.lathe(rig, place, [Vector2(0.40, 0.36), Vector2(0.50, 0.50), Vector2(0.72, 0.64), Vector2(0.74, 0.84), Vector2(0.64, 0.90)], 12)
	rig.on(torso, COPPER)
	Tools.lathe(rig, place, [Vector2(0.66, 0.895), Vector2(0.56, 0.86), Vector2(0.34, 0.52)], 12)
	rig.on(torso, Rig.MELT)
	rig.prism(place * LowPoly.at(Vector3(0, 0.60, 0)), 12, 0.40, 0.42, 0.04)
	var z := 2.06
	var y := 2.28
	var arm := rig.bone(torso, FUNNEL + Vector3(0, -0.2, 0.1), { "cast": Vector4(0.20, 0.25, -0.30, 0.30), "walk": -0.08, "attack": 0.09, "late": 0.03, "loose": 0.15 })
	rig.on(arm, Rig.IRON)
	Tools.sweep(rig, Tools.bow(FUNNEL + Vector3(0, -0.15, 0.06), FUNNEL + Vector3(-0.10, -0.50, 0.46), Vector3(0.10, y + 0.2, z), 5), [Vector2(0.40, 0.40), Vector2(0.34, 0.34)] as Array[Vector2], 10)
	# A kettle that spits: a round breech, a thick neck and a wide lip.
	var barrel := rig.bone(arm, Vector3(0, y, z), { "way": Vector3.RIGHT, "pull": -0.36, "push": Vector4(-0.62, 0, 0, 0) })
	var axis := LowPoly.at(Vector3(0, y, z), Rig.FORWARD)
	rig.on(barrel, Rig.IRON)
	Tools.lathe(rig, axis, [Vector2(0, -0.98), Vector2(0.32, -0.94), Vector2(0.58, -0.66), Vector2(0.69, -0.20), Vector2(0.64, 0.22), Vector2(0.50, 0.46), Vector2(0.47, 1.20)], 14)
	rig.on(barrel, PLATE)
	Tools.lathe(rig, axis, [Vector2(0.66, -0.34), Vector2(0.77, -0.30), Vector2(0.77, 0.14), Vector2(0.66, 0.20)], 14)
	rig.on(barrel, COPPER)
	Tools.lathe(rig, axis, [Vector2(0.52, 0.36), Vector2(0.66, 0.40), Vector2(0.66, 0.54), Vector2(0.50, 0.58)], 14)
	Tools.lathe(rig, axis, [Vector2(0.46, 0.98), Vector2(0.56, 1.02), Vector2(0.56, 1.12), Vector2(0.46, 1.16)], 14)
	rig.on(barrel, Rig.STEEL)
	Tools.lathe(rig, axis, [Vector2(0.46, 1.18), Vector2(0.52, 1.44), Vector2(0.67, 1.76), Vector2(0.67, 1.92), Vector2(0.50, 1.94), Vector2(0.40, 1.62)], 14)
	for i in 7:
		var out := _out(i * 360.0 / 7.0)
		rig.beam(axis * (out * 0.60 + Vector3(0, 1.80, 0)), axis * (out * 0.74 + Vector3(0, 2.20, 0)), Vector2(0.17, 0.19), Vector2.ZERO)
	rig.on(barrel, Rig.FIRE)
	rig.prism(axis * LowPoly.at(Vector3(0, 1.34, 0)), 12, 0.27, 0.27, 0.04)
	rig.on(barrel, Rig.HOLE)
	Tools.lathe(rig, axis, [Vector2(0.44, 1.66), Vector2(0.26, 1.34)], 14)
	rig.on(barrel, Rig.STEEL)
	rig.rivets(axis * LowPoly.at(Vector3(0, 0.47, 0)), 0.68, 10, 0.09)
