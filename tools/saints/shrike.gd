extends RefCounted
## Shrike, and what the furnace did to her: the side of the lance is melted, one leg is a broken
## lance that somebody tied on, and the hook hangs on a chain instead of an arm. Of her cloak only
## the frame is left, and her thorns stand no more: they are a sheaf, held together with wire.

const Shape := preload("res://tools/saints/shapes.gd")
const Body := preload("res://tools/saints/shrike_parts.gd")
const Kit := preload("res://tools/saints/shrike_kit.gd")

const LACQUER := Rig.TEAM
const EDGE := Rig.BRASS
const BLUED := Rig.COLD
const DARK_STEEL := Rig.STEEL
const HOT := 15.0
const CABLE := 16.0


static func rig() -> Rig:
	var rig := Rig.new(Rig.SAINT)
	# She limps: short steps, and the whole body falls onto the stilt.
	rig.gait = Vector4(1.0, 0.55, 0.45, 0.20)
	rig.weight = Vector4(0.16, 0.09, 0.05, 0.03)
	rig.temper = Vector4(0.08, 1.3, 0.05, 0.46)
	var body := rig.bone(0, Vector3(0, 2.8, 0), {
		"cast": Vector4(-0.14, -0.08, -0.30, 0.16), "push": Vector4(-0.20, -0.35, -0.35, 0.10), "attack": -0.05, "idle": 0.012, "rate": 1.1,
	})
	var torso := rig.bone(body, Vector3(0, 3.0, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.14, "cast": Vector4(0.24, 0, 0, -0.10), "attack": 0.08, "late": 0.01,
	})
	Kit.leg(rig, Vector3(-0.05, 2.86, -0.36), Vector3(-1.05, 1.72, -0.66), Vector3(0.42, 0.14, -0.92), 0.0, 1.05, Rig.CLOTH)
	_stilt(rig)
	_hips(rig, body)
	# All of her upper body hangs forward and to the side of the stilt.
	var bent := Transform3D(Basis.from_euler(Vector3(deg_to_rad(11), 0, deg_to_rad(-34))), Vector3(-0.08, 2.98, 0)) * LowPoly.at(Vector3(0, -3.44, 0))
	Kit.placed(rig, bent, func() -> void:
		_chest(rig, torso)
		_frame(rig, torso)
		_sheaf(rig, torso))
	_head(rig, torso)
	_lance(rig, torso)
	_hook(rig, torso)
	return rig


## Where her right shin was, a piece of a lance stands, point down.
static func _stilt(rig: Rig) -> void:
	var hip := Vector3(0.0, 2.74, 0.40)
	var knee := Vector3(-0.42, 1.62, 0.66)
	var foot := Vector3(-0.30, 0.06, 0.92)
	var thigh := 100 + rig.leg(hip, knee, foot, 0.5) * 3
	var shin := thigh + 1
	rig.on(thigh, Rig.BURNT)
	Shape.sweep(rig, [hip + Vector3(0, 0.1, 0), hip.lerp(knee, 0.5), knee + Vector3(0, -0.12, 0)], [Vector2(0.17, 0.17), Vector2(0.24, 0.20), Vector2(0.13, 0.13)], 6)
	var up := (knee - foot).normalized()
	# It was too long, so it stands out behind the hip, where it broke.
	var top := knee + up * 1.15 + Vector3(-0.16, 0, 0.10)
	rig.on(shin, BLUED)
	rig.tube(foot + up * 0.55, top, 0.085, 0.10, 6)
	rig.on(shin, Rig.EMBER)
	rig.beam(top, top + up * 0.16 + Vector3(0.05, 0, 0), Vector2(0.13, 0.10), Vector2(0.2, 0.5))
	Body.leaf(rig, shin, DARK_STEEL, [foot + up * 0.75, foot + up * 0.52, foot], [0.05, 0.16, 0.02], Vector3.BACK, 0.07, 0.5)
	# Wire and two clamps hold it at the knee.
	rig.on(shin, CABLE)
	for i in 6:
		var at := knee + up * (-0.22 + i * 0.075)
		rig.tube(at, at + up * 0.045 + Vector3(0.02, 0, 0), 0.19 - 0.01 * (i % 2), -1.0, 7)
	rig.on(shin, EDGE)
	for share: float in [-0.30, 0.30]:
		rig.tube(knee + up * share, knee + up * (share + 0.07), 0.21, -1.0, 6)
		rig.box(LowPoly.at(knee + up * (share + 0.035) + Vector3(0.22, 0, 0)), Vector3(0.12, 0.10, 0.10))


static func _hips(rig: Rig, body: int) -> void:
	rig.on(body, BLUED)
	Shape.sweep(rig, [Vector3(0.0, 2.56, 0.02), Vector3(-0.02, 2.80, 0.02), Vector3(-0.06, 3.06, 0)], [Vector2(0.10, 0.16), Vector2(0.20, 0.34), Vector2(0.13, 0.15)], 7)
	rig.on(body, EDGE)
	rig.beam(Vector3(-0.03, 2.88, -0.50), Vector3(-0.02, 2.72, 0.54), Vector2(0.17, 0.17))
	# Two blades of her belt are left, and a chain holds up the rest.
	for p: Array in [[-70.0, 1.15, LACQUER], [-20.0, 0.75, Rig.CLOTH], [35.0, 0.40, Rig.BURNT]]:
		var way := Vector3(cos(deg_to_rad(p[0])), 0, sin(deg_to_rad(p[0])))
		var root := Vector3(-0.02, 3.02, 0) + way * Vector3(0.18, 0, 0.24)
		Body.leaf(rig, body, p[2], [root, root + way * 0.26 + Vector3(0, -p[1] * 0.35, 0), root + way * 0.34 + Vector3(0.05, -p[1], 0)], [0.07, 0.16, 0.0], way + Vector3(0, 0.3, 0), 0.04)
	rig.on(body, DARK_STEEL)
	rig.chain(Vector3(0.20, 2.95, -0.28), Vector3(0.28, 2.62, 0.10), 0.13)
	rig.chain(Vector3(0.28, 2.62, 0.10), Vector3(0.10, 2.86, 0.46), 0.13)


## Open from the breastbone to the side of the lance. What burns in her shows.
static func _chest(rig: Rig, torso: int) -> void:
	var spine := Shape.spline([Vector3(-0.02, 3.40, 0), Vector3(-0.12, 3.90, 0), Vector3(-0.24, 4.50, 0), Vector3(-0.10, 5.08, 0), Vector3(0.36, 5.42, 0)] as Array[Vector3], 3)
	rig.on(torso, BLUED)
	Shape.sweep(rig, spine, [Vector2(0.10, 0.10), Vector2(0.12, 0.12), Vector2(0.16, 0.18), Vector2(0.22, 0.24), Vector2(0.15, 0.15)], 6)
	rig.on(torso, EDGE)
	for i: int in [0, 1, 3]:
		rig.ring(spine[i], spine[i + 1], 0.5, 0.18 + 0.02 * i, 0.09, 7)
	for i in 6:
		var t := i / 5.0
		var back := spine[4].lerp(spine[9], t)
		var front := Vector3(0.34 + 0.46 * t, 4.02 + 1.02 * t, 0)
		var wide := 0.38 + 0.36 * sin(0.5 + t * 1.5)
		rig.on(torso, DARK_STEEL)
		Shape.sweep(rig, Shape.spline([back, back.lerp(front, 0.34) + Vector3(0, 0.06, -wide), back.lerp(front, 0.78) + Vector3(0, -0.05, -wide * 0.86), front] as Array[Vector3], 3), [Vector2(0.05, 0.045), Vector2(0.035, 0.035)], 4)
		# On this side they are torn out and bent away, and their ends are still hot.
		var away := back + Vector3(0.10 + 0.05 * (i % 3), 0.18 - 0.07 * (i % 2), wide * (1.25 + 0.22 * (i % 3)))
		var end := away + Vector3(0.20 + 0.10 * (i % 2), 0.10 + 0.12 * (i % 3), 0.16)
		rig.on(torso, Rig.BURNT)
		Shape.sweep(rig, Shape.bow(back, back.lerp(away, 0.6) + Vector3(0.14, 0.05, 0), away, 4), [Vector2(0.055, 0.05), Vector2(0.045, 0.04)], 4)
		rig.on(torso, Rig.MELT)
		rig.beam(away, end, Vector2(0.085, 0.085), Vector2.ZERO)
	rig.on(torso, Rig.FIRE)
	Shape.sweep(rig, Shape.spline([Vector3(0.02, 3.86, 0.02), Vector3(0.16, 4.28, 0.06), Vector3(0.34, 4.76, 0.08), Vector3(0.40, 5.20, 0.02)] as Array[Vector3], 2), [Vector2(0.0, 0.0), Vector2(0.24, 0.24), Vector2(0.30, 0.32), Vector2(0.0, 0.0)], 7)
	# It ran out of her, over her side.
	rig.on(torso, Rig.MELT)
	for p: Array in [[Vector3(0.22, 4.34, 0.22), 0.95], [Vector3(0.40, 4.70, 0.28), 1.25], [Vector3(0.06, 4.10, 0.18), 0.7]]:
		var from: Vector3 = p[0]
		# Down, as seen in this bent space.
		rig.beam(from, from + Vector3(0.56, -0.82, 0.10) * float(p[1]), Vector2(0.13, 0.13), Vector2(0.15, 0.15))
	# One plate of the breast is nailed on again, and a hoop goes around all of it.
	Body.leaf(rig, torso, LACQUER, [Vector3(0.56, 4.20, -0.16), Vector3(0.84, 4.74, -0.40), Vector3(0.70, 5.18, -0.66), Vector3(0.38, 5.46, -0.76)], [0.0, 0.24, 0.26, 0.10], Vector3(1, 0.35, -0.9), 0.05)
	rig.on(torso, EDGE)
	for at: Vector3 in [Vector3(0.80, 4.62, -0.36), Vector3(0.78, 4.94, -0.52), Vector3(0.60, 5.24, -0.68)]:
		rig.box(LowPoly.at(at + Vector3(0.05, 0.03, -0.04), Vector3(0, 40, 30)), Vector3(0.10, 0.10, 0.10))
	Shape.annulus(rig, LowPoly.at(Vector3(0.10, 4.34, 0.02), Vector3(4, 0, 24)), 0.50, 0.57, 0.12, 12)


## What is left of the cloak: the wires that carried it, and some blades on the far side.
static func _frame(rig: Rig, torso: int) -> void:
	var ends: Array[float] = [0.94, 0.72, 1.0, 0.80, 0.90, 0.52, 0.70, 0.34]
	var point := func(i: int, v: float) -> Vector3:
		return Body._cloak_at(i * 2.0 / 7.0 - 1.0, v, 0.02)
	for i in 8:
		var path: Array[Vector3] = []
		for k in 8:
			path.append(point.call(i, lerpf(0.04, ends[i], k / 7.0)))
		rig.on(torso, EDGE if i < 5 else Rig.BURNT)
		rig.hang(3.9, 0.2)
		Shape.sweep(rig, path, [Vector2(0.055, 0.055), Vector2(0.045, 0.045), Vector2(0.03, 0.03)], 4)
		rig.on(torso, Rig.MELT if i > 2 else DARK_STEEL)
		rig.hang(3.9, 0.2)
		rig.beam(path[7], path[7] + (path[7] - path[6]).normalized() * 0.34, Vector2(0.085, 0.085), Vector2.ZERO)
	for v: float in [0.22, 0.42, 0.62]:
		var last := 7 if v < 0.3 else 5 if v < 0.5 else 4
		var path: Array[Vector3] = []
		for i in last:
			path.append(point.call(i, v + 0.015 * (i % 2)))
		rig.on(torso, DARK_STEEL)
		rig.hang(3.9, 0.2)
		Shape.sweep(rig, path, [Vector2(0.045, 0.045)], 4, Vector3.UP)
	# Torn blades, more of them where the furnace was not. Their lower ends glow.
	for p: Array in [[-0.96, 0.05, 0.50, 0.24], [-0.70, 0.03, 0.66, 0.25], [-0.44, 0.04, 0.44, 0.25], [-0.16, 0.06, 0.58, 0.23], [0.12, 0.03, 0.34, 0.24], [0.42, 0.05, 0.26, 0.20], [-0.82, 0.46, 0.84, 0.20], [-0.34, 0.56, 0.88, 0.17]]:
		var path: Array[Vector3] = []
		for k in 5:
			path.append(Body._cloak_at(p[0], lerpf(p[1], p[2], k / 4.0), 0.12))
		var middle := Body._cloak_at(p[0], lerpf(p[1], p[2], 0.5), 0.12)
		var out := middle - Body._cloak_at(p[0], lerpf(p[1], p[2], 0.5), -0.2)
		var wide: float = p[3]
		Body.leaf(rig, torso, LACQUER if p[0] < 0.0 else Rig.BURNT, path, [wide * 0.6, wide, wide * 1.05, wide * 0.7, wide * 0.25], out, 0.04, 0.88, Vector2(3.9, 0.2), DARK_STEEL)
		rig.on(torso, Rig.MELT)
		rig.hang(3.9, 0.2)
		var along := (path[4] - path[3]).normalized()
		rig.beam(path[4] - along * 0.05, path[4] + along * 0.13, Vector2(0.07, wide * 0.50), Vector2(0.5, 0.2))


## Broken thorns, tied into one sheaf that leans away from the burnt side.
static func _sheaf(rig: Rig, torso: int) -> void:
	var root := Vector3(-0.42, 5.10, -0.05)
	var sheaf := rig.bone(torso, root, {
		"axis": Vector3.BACK, "cast": Vector4(0.10, 0.30, 0.26, -0.20), "attack": -0.05, "late": 0.05, "loose": 0.25, "jolt": 0.06, "brace": -0.10, "idle": 0.01,
	})
	# In this bent space, straight up is a little backwards.
	var way := Vector3(-0.62, 0.80, -0.66).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var high := side.cross(way)
	var shafts: Array[Array] = [[5.3, 0.05, 0.0, false], [3.7, 0.34, 0.10, true], [4.5, -0.34, 0.12, false], [2.7, 0.16, -0.30, true], [3.2, -0.52, -0.14, true], [3.9, 0.62, 0.22, false]]
	for i in shafts.size():
		var s: Array = shafts[i]
		var from := root + side * float(s[1]) * 0.5 + high * float(s[2]) * 0.5
		var spread := way + side * float(s[1]) * 0.80 + high * float(s[2]) * 0.60
		var to := from + spread * float(s[0])
		var path := Shape.bow(from, from + way * minf(float(s[0]) * 0.55, 2.3), to, 5)
		rig.on(sheaf, BLUED)
		Shape.sweep(rig, path.slice(0, 4), [Vector2(0.135, 0.135), Vector2(0.095, 0.095)], 5)
		rig.on(sheaf, EDGE)
		if s[3]:
			# Snapped off: a slanted end that never went cold.
			Shape.sweep(rig, path.slice(3), [Vector2(0.095, 0.095), Vector2(0.085, 0.085)], 5)
			rig.on(sheaf, Rig.EMBER)
			rig.beam(to, to + spread.normalized() * 0.22 + side * 0.05, Vector2(0.15, 0.12), Vector2(0.15, 0.5))
		else:
			Shape.sweep(rig, path.slice(3), [Vector2(0.095, 0.095), Vector2(0.06, 0.06), Vector2(0.0, 0.0)], 5)
		for k: int in [2, 4]:
			var across := side * (1.0 if (i + k) % 3 == 0 else -1.0)
			Body.needle(rig, sheaf, EDGE, path[k], path[k] + across * 0.34 - way * 0.14, 0.10)
	# Wire, in two places, and a clamp.
	for p: Array in [[0.60, 0.36], [1.55, 0.42]]:
		for k in 5:
			var at := root + way * (float(p[0]) + k * 0.085) - high * 0.06
			rig.on(sheaf, CABLE if k != 2 else EDGE)
			rig.tube(at, at + (way + side * 0.12 * (1 if k % 2 == 0 else -1)).normalized() * 0.075, float(p[1]) + 0.02 * (k % 2), -1.0, 8)
	var face := root + way * 2.75 + high * 0.22
	Kit.trophy(rig, sheaf, 0, Transform3D(Basis(high, way, high.cross(way)), face), 1.0)
	rig.on(sheaf, DARK_STEEL)
	var low := root + way * 3.3 + side * 0.5
	rig.chain(root + way * 3.3, low + Vector3(0.5, -0.9, 0), 0.18)
	# One thorn broke off and hangs by its wire. It swings when she moves.
	var knot := root + Vector3(-0.10, -0.05, 0.42)
	var loose := rig.bone(torso, knot, { "axis": Vector3.BACK, "walk": 0.20, "late": 0.10, "loose": 0.5, "brace": 0.25, "cast": Vector4(0.3, 0.3, 0.5, 0.2), "idle": 0.04 })
	rig.on(loose, CABLE)
	var hung := knot + Vector3(-0.50, 0.10, 0.30)
	Shape.sweep(rig, Shape.bow(knot, knot + Vector3(-0.30, 0.22, 0.20), hung, 3), [Vector2(0.03, 0.03)], 4)
	rig.on(loose, BLUED)
	rig.beam(hung, hung + Vector3(0.28, -0.60, 0.16), Vector2(0.17, 0.17), Vector2(1.1, 1.1))
	rig.on(loose, EDGE)
	rig.beam(hung + Vector3(0.28, -0.60, 0.16), hung + Vector3(1.10, -2.20, 0.34), Vector2(0.19, 0.19), Vector2.ZERO)
	rig.on(loose, Rig.EMBER)
	rig.beam(hung, hung + Vector3(-0.07, 0.14, 0), Vector2(0.16, 0.14), Vector2(0.3, 0.3))
	rig.on(torso, Rig.FIRE)
	Shape.sweep(rig, [Vector3(-0.14, 5.46, 0), Vector3(-0.42, 5.34, 0), Vector3(-0.80, 4.92, 0)], [Vector2(0.03, 0.12), Vector2(0.14, 0.40), Vector2(0.03, 0.12)], 6)


## The mask broke in two. What is behind it shows in the crack, and staples hold the halves.
static func _head(rig: Rig, torso: int) -> void:
	var base := Vector3(1.22, 4.42, 0.28)
	var place := Vector3(2.12, 4.14, 0.34)
	var head := rig.bone(torso, base, { "axis": Vector3(0.3, 1, 0), "idle": 0.07, "rate": 0.5, "jolt": 0.05, "cast": Vector4(-0.10, 0.4, 0, 0.10), "loose": 0.1 })
	var neck := Shape.spline([base + Vector3(-0.15, 0.0, -0.04), base + Vector3(0.36, 0.16, 0), place + Vector3(-0.25, 0.05, 0)] as Array[Vector3], 3)
	rig.on(head, Rig.BURNT)
	Shape.sweep(rig, neck, [Vector2(0.17, 0.15), Vector2(0.12, 0.11), Vector2(0.15, 0.13)], 6)
	rig.on(head, CABLE)
	for i in 4:
		rig.ring(neck[i + 1], neck[i + 2], 0.5, 0.165, 0.06, 6)
	var before := rig.frame
	rig.frame = before * Transform3D(Basis.from_euler(Vector3(deg_to_rad(13), 0, deg_to_rad(-12))), place) * Transform3D(Basis.from_scale(Vector3.ONE * 1.12), Vector3.ZERO)
	var crack := 0.035
	rig.on(head, BLUED)
	Kit.half_hull(rig, Kit.BROW, -1.0, crack)
	rig.on(head, EDGE)
	Kit.half_hull(rig, Kit.FACE, -1.0, crack)
	# The half on the side of the lance slipped, and it is burnt.
	var whole := rig.frame
	rig.frame = whole * LowPoly.at(Vector3(-0.06, -0.07, 0.045), Vector3(7, -6, 5))
	rig.on(head, Rig.BURNT)
	Kit.half_hull(rig, Kit.BROW, 1.0, crack)
	Kit.half_hull(rig, Kit.FACE.slice(0, 4), 1.0, crack)
	rig.frame = whole
	Kit.slit(rig, head)
	# The light in the crack, only below the slit.
	rig.on(head, Rig.FIRE)
	Shape.slab(rig, Vector3(-0.14, -0.04, 0.01), Vector3(0.47, -0.10, 0.01), Vector3(0.58, -0.84, 0.01), Vector3(-0.10, -0.50, 0.01), 0.05)
	# A strap closes the crack in the brow, so that the slit stays one straight line.
	rig.on(head, DARK_STEEL)
	Shape.sweep(rig, [Vector3(0.53, 0.07, 0.01), Vector3(0.47, 0.21, 0.01), Vector3(0.22, 0.40, 0.01), Vector3(-0.16, 0.51, 0.01), Vector3(-0.54, 0.28, 0.01)], [Vector2(0.03, 0.085), Vector2(0.03, 0.10)], 4)
	rig.on(head, CABLE)
	for p: Vector2 in [Vector2(0.20, 0.45), Vector2(0.55, -0.30), Vector2(0.64, -0.60)]:
		rig.beam(Vector3(p.x, p.y, -0.13), Vector3(p.x + 0.02, p.y + 0.02, 0.17), Vector2(0.06, 0.06))
	# Two nails of her crown, and the stumps of the others.
	for i in 5:
		var angle := deg_to_rad(-58.0 + i * 29.0)
		var way := Vector3(-0.35, cos(angle), sin(angle) * 0.9).normalized()
		var long: float = ([0.80, 1.15, 0.50, 0.42, 0.66] as Array[float])[i]
		rig.on(head, EDGE)
		rig.beam(Vector3(-0.16, 0.20, 0) + way * 0.12, Vector3(-0.16, 0.20, 0) + way * long, Vector2(0.11, 0.11), Vector2.ZERO if i < 2 else Vector2(0.7, 0.7))
	# Her veil is left on one side.
	for i in 3:
		var root := Vector3(-0.30 + 0.05 * i, 0.30 - 0.14 * i, -0.08 - 0.05 * i)
		var tip: Vector3 = ([Vector3(-1.36, 0.10, -0.24), Vector3(-1.20, -0.50, -0.50), Vector3(-0.70, -1.10, -0.56)] as Array[Vector3])[i]
		Body.leaf(rig, head, LACQUER if i != 1 else Rig.CLOTH, Shape.bow(root, root.lerp(tip, 0.45) + Vector3(-0.08, 0.14, -0.16), tip, 3), [0.10, 0.17, 0.15, 0.0], Vector3(-0.35, 1.0 - 0.35 * i, -0.35 - 0.35 * i), 0.035, 0.86)
	rig.frame = before


## Her lance broke once. Two rails and a clamp hold it, and it is no longer straight.
static func _lance(rig: Rig, torso: int) -> void:
	var shoulder := Vector3(0.82, 4.02, 1.10)
	var elbow := Vector3(-0.28, 3.10, 1.60)
	var grip := Vector3(0.84, 2.66, 1.58)
	var drop := -3.0
	var arm := rig.bone(torso, shoulder, { "walk": -0.06, "cast": Vector4(0.06, 0.22, 0.20, 0.0), "late": 0.01 })
	Kit.arm(rig, arm, shoulder, elbow, grip + Vector3(-0.15, 0.08, 0), 1.0, Rig.BURNT)
	# Slag over the shoulder, where the arm melted to her.
	rig.on(arm, Rig.BURNT)
	Shape.sweep(rig, [shoulder + Vector3(0.20, 0.16, -0.35), shoulder + Vector3(0.0, 0.20, 0.0), shoulder + Vector3(-0.34, -0.20, 0.26)], [Vector2(0.10, 0.10), Vector2(0.27, 0.27), Vector2(0.05, 0.05)], 6)
	rig.on(arm, Rig.MELT)
	rig.drips([shoulder + Vector3(-0.05, 0.0, 0.24), shoulder + Vector3(0.14, 0.0, 0.16)], 0.62, 0.09)
	rig.on(torso, Rig.BURNT)
	rig.tube(Vector3(0.84, 4.18, 0.20), shoulder, 0.13, 0.13, 6)
	rig.on(torso, BLUED)
	rig.tube(Vector3(0.84, 4.24, -0.10), Vector3(0.66, 4.40, -1.02), 0.12, 0.13, 6)
	var ring := Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(drop - 90.0))), grip)
	rig.on(arm, EDGE)
	Shape.annulus(rig, ring, 0.20, 0.36, 0.22, 9)
	var along := Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(drop))
	var rod := rig.bone(arm, grip, { "way": along, "pull": 0.85, "cast": Vector4(0.07, -0.08, 0.02, 0.06), "push": Vector4(1.55, -0.8, 0.7, -1.0) })
	var before := rig.frame
	rig.frame = before * LowPoly.at(grip, Vector3(0, 0, drop))
	rig.on(rod, EDGE)
	rig.tube(Vector3(-2.7, 0.04, 0), Vector3(1.9, 0, 0), 0.10, 0.12, 6)
	rig.on(rod, CABLE)
	for i in 9:
		rig.tube(Vector3(-0.42 + i * 0.08, 0, 0), Vector3(-0.37 + i * 0.08, 0.01, 0), 0.15 + 0.012 * (i % 2), -1.0, 7)
	# The cable tore. Its end drags over the ground.
	rig.hang(2.9, 0.1)
	Shape.sweep(rig, Shape.spline([Vector3(-0.45, -0.12, 0.05), Vector3(-1.0, -1.1, 0.25), Vector3(-1.5, -2.2, 0.30), Vector3(-2.5, -2.72, 0.5), Vector3(-3.2, -2.76, 0.2)] as Array[Vector3], 3), [Vector2(0.05, 0.05)], 5)
	rig.on(rod, Rig.EMBER)
	rig.beam(Vector3(-2.7, 0.04, 0), Vector3(-2.92, 0.07, 0), Vector2(0.17, 0.13), Vector2(0.3, 0.5))
	var joint := rig.frame
	rig.frame = joint * LowPoly.at(Vector3(1.9, 0, 0), Vector3(0, 5, 11))
	# From here on, x runs along the front part.
	rig.on(rod, HOT)
	rig.tube(Vector3(-0.25, 0, 0), Vector3(2.9, 0, 0), 0.13, 0.10, 6)
	for side: float in [-1.0, 1.0]:
		rig.on(rod, DARK_STEEL)
		rig.beam(Vector3(-0.85, side * 0.17 - 0.08 * side, 0.05), Vector3(0.9, side * 0.16, -0.03), Vector2(0.07, 0.15))
	for x: float in [-0.55, 0.10, 0.62]:
		rig.on(rod, EDGE)
		rig.tube(Vector3(x, 0, 0), Vector3(x + 0.13, 0.01, 0), 0.25, -1.0, 6)
		rig.box(LowPoly.at(Vector3(x + 0.065, 0.28, 0)), Vector3(0.11, 0.16, 0.13))
	for i in 3:
		var x := 1.55 + i * 0.50
		rig.on(rod, HOT)
		rig.beam(Vector3(x, 0.05, 0), Vector3(x - 0.48, 0.46 - 0.05 * i, 0.04 * i), Vector2(0.14, 0.09), Vector2.ZERO)
		if i != 1:
			rig.beam(Vector3(x, -0.05, 0), Vector3(x - 0.50, -0.42, 0), Vector2(0.14, 0.09), Vector2.ZERO)
	# The point lost one of its edges.
	Body.leaf(rig, rod, HOT, [Vector3(2.55, 0, 0), Vector3(2.95, 0, 0), Vector3(3.5, -0.02, 0), Vector3(4.65, -0.10, 0)], [0.07, 0.17, 0.13, 0.0], Vector3.BACK, 0.08, 0.99, Vector2.ZERO, HOT)
	Body.leaf(rig, rod, HOT, [Vector3(2.65, 0.02, 0), Vector3(3.0, 0.14, 0), Vector3(3.55, 0.22, 0)], [0.06, 0.16, 0.0], Vector3.BACK, 0.07, 0.99, Vector2.ZERO, HOT)
	rig.frame = before


## The arm ends at the elbow. The hook hangs there on the chain with which she drags it.
static func _hook(rig: Rig, torso: int) -> void:
	var shoulder := Vector3(0.66, 4.40, -1.06)
	var elbow := Vector3(0.52, 3.46, -1.52)
	var arm := rig.bone(torso, shoulder, { "walk": 0.16, "cast": Vector4(-0.5, 0.35, -0.8, -0.4), "attack": 0.10, "late": 0.05, "loose": 0.2, "brace": 0.15 })
	rig.on(arm, BLUED)
	Shape.sweep(rig, [shoulder, shoulder.lerp(elbow, 0.5), elbow], [Vector2(0.11, 0.11), Vector2(0.13, 0.12), Vector2(0.11, 0.11)], 6)
	rig.on(arm, EDGE)
	rig.joint(shoulder, 0.15, 0.32)
	rig.tube(elbow + Vector3(0.0, 0.16, -0.06), elbow + Vector3(0, -0.06, 0.02), 0.19, -1.0, 7)
	Body.chopper(rig, torso, LACQUER, Vector3(1.18, 4.18, -0.92), Vector3(0.24, 4.86, -0.96), Vector3(-0.46, 5.72, -1.66), Vector3(1.04, 4.62, -1.26), 0.09)
	var chain := rig.bone(arm, elbow, { "walk": 0.22, "late": 0.12, "loose": 0.5, "brace": 0.35, "attack": 0.12, "idle": 0.03, "rate": 1.3, "cast": Vector4(0.5, 0.35, 0.9, 0.5) })
	var wrist := elbow + Vector3(0.10, -1.15, 0)
	rig.on(chain, DARK_STEEL)
	rig.chain(elbow, wrist, 0.30)
	var size := 0.92
	var bend := Shape.spline([Vector3(0, 0.10, 0), Vector3(0.30, -0.30, 0), Vector3(0.92, -0.62, 0), Vector3(0.96, -1.28, 0), Vector3(0.36, -1.62, 0), Vector3(-0.22, -1.36, 0), Vector3(-0.34, -0.84, 0)] as Array[Vector3], 3)
	for i in bend.size():
		bend[i] = wrist + bend[i] * size
	Body.leaf(rig, chain, BLUED, bend, [0.10, 0.14, 0.22, 0.27, 0.29, 0.20, 0.0], Vector3.BACK, 0.10, 0.50)
	rig.on(chain, EDGE)
	rig.beam(wrist + Vector3(0.55, -0.42, 0), wrist + Vector3(1.05, 0.05, 0), Vector2(0.18, 0.11), Vector2.ZERO)
