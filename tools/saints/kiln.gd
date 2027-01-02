extends RefCounted
## KILN, as the furnace left him. The left side of his belly has burst, and his ladle is cracked and
## runs over him. He is bent over, and drags a block of slag on a girder, where his arm was.

const Kiln := preload("res://tools/saints/kiln_parts.gd")
const Vary := preload("res://tools/saints/kiln_kit.gd")

const Tools := Kiln.Tools
## All above his hips leans forward and to the left, around this point.
const WAIST := Vector3(0, 1.80, 0)
const LEAN := Vector3(-14, 0, -23)
const PINS := Vector3(-0.50, 4.46, 0.10)
const FUNNEL := Vector3(0.52, 3.18, 1.50)
## These do not lean with him.
const STUMP := Vector3(0.40, 3.40, -2.16)
const ELBOW := Vector3(0.55, 2.58, -2.56)
const FIST := Vector3(1.50, 0.74, -2.82)


static func rig() -> Rig:
	var rig := Vary.Placed.new()
	rig.gait = Vector4(0.80, 0.62, 0.34, 0.14)
	# He limps: his weight falls far to each side.
	rig.weight = Vector4(0.26, 0.09, 0.05, 0.10)
	rig.temper = Vector4(0.10, 2.8, 0.13, 0.36)
	var body := rig.bone(0, Vector3(0, 1.5, 0), {
		"cast": Vector4(0.12, 0.14, -0.18, 0.16), "push": Vector4(-0.05, 0.04, -0.36, 0.06), "attack": 0.05, "idle": 0.016, "jolt": -0.03, "rate": 1.0,
	})
	var torso := rig.bone(body, Vector3(0, 1.8, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.13, "pump": 0.03, "rate": 1.5, "cast": Vector4(-0.24, 0, -0.28, -0.18), "attack": -0.05, "late": 0.02,
	})
	Kiln._leg(rig, 1.0)
	_peg(rig)
	Kiln._hips(rig, body)
	var bent := Vary.carry(WAIST, WAIST, Vector3.ONE, LEAN)
	rig.move(bent)
	_belly(rig, torso)
	_breach(rig, torso)
	_stacks(rig, torso)
	_ladle(rig, torso)
	# The head hangs forward, turned away from the fire.
	rig.move(bent * Vary.carry(Vector3(0.95, 3.4, 0), Vector3(1.26, 3.30, 0.10), Vector3.ONE * 1.06, Vector3(8, -9, 4)))
	rig.plain = torso
	_head(rig, torso)
	rig.plain = -1
	# The cannon still aims level, whatever the rest of him does.
	rig.move(Vary.carry(Kiln.FUNNEL, bent * FUNNEL, Vector3.ONE, Vector3(-4, 0, -3)))
	Kiln._cannon(rig, torso)
	rig.move()
	_block(rig, torso)
	return rig


## Of his left leg only the hip is left. Three bars and a clamp carry him.
static func _peg(rig: Rig) -> void:
	var hip := Vector3(0.0, 1.56, -0.80)
	var knee := Vector3(0.30, 0.86, -1.02)
	var ankle := Vector3(0.05, Kiln.GROUND + 0.34, -1.10)
	var leg := rig.leg(hip, knee, ankle, 0.0, 0.3, 3)
	rig.on_leg(leg, Rig.THIGH, Kiln.CHAR)
	Tools.lathe(rig, Kiln._along(hip + Vector3(0, 0.16, 0), knee), [Vector2(0, -0.1), Vector2(0.46, -0.04), Vector2(0.50, 0.22), Vector2(0.38, 0.52), Vector2(0.20, 0.60), Vector2(0.20, 0.86), Vector2(0, 0.9)], 9)
	rig.on_leg(leg, Rig.THIGH, Rig.STEEL)
	rig.tube(knee - Vector3(0, 0, 0.36), knee + Vector3(0, 0, 0.36), 0.17, -1.0, 8)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	for bar: Vector3 in [Vector3(0.22, 0, 0.24), Vector3(0.10, 0, -0.30), Vector3(-0.28, 0, 0.02)]:
		rig.beam(knee + bar * 0.7 + Vector3(0, 0.12, 0), ankle + bar * 1.2 - Vector3(0, 0.12, 0), Vector2(0.17, 0.15), Vector2.ONE, bar.x * 60.0)
	rig.on_leg(leg, Rig.SHIN, Rig.IRON)
	rig.ring(knee, ankle, 0.38, 0.42, 0.17, 7)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(knee.lerp(ankle, 0.38) + Vector3(0.38, 0, 0), knee.lerp(ankle, 0.38) + Vector3(0.66, 0.02, 0), Vector2(0.12, 0.20), Vector2(0.8, 1))
	# A broken plate is his foot.
	var foot := Vector3(ankle.x, Kiln.GROUND, ankle.z)
	rig.on_leg(leg, Rig.FOOT, Rig.IRON)
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for corner: Vector2 in [Vector2(-0.72, -0.34), Vector2(-0.40, -0.60), Vector2(0.55, -0.52), Vector2(0.98, -0.16), Vector2(0.80, 0.34), Vector2(0.10, 0.56), Vector2(-0.62, 0.42)]:
		lower.append(foot + Vector3(corner.x, 0.0, corner.y))
		upper.append(foot + Vector3(corner.x * 0.90, 0.22, corner.y * 0.88))
	rig.loft([lower, upper])
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	rig.prism(LowPoly.at(foot + Vector3(0, 0.2, 0)), 7, 0.48, 0.38, 0.16)


## What is left of the furnace: the right side and the back.
static func _belly(rig: Rig, torso: int) -> void:
	var here := Transform3D.IDENTITY
	rig.on(torso, Rig.IRON)
	Tools.lathe(rig, here, [Vector2(0, 1.72), Vector2(1.06, 1.76), Vector2(1.16, 1.88), Vector2(1.10, 2.06), Vector2(0, 2.10)], 14)
	Tools.lathe(rig, here, [Vector2(0, 3.55), Vector2(1.0, 3.60), Vector2(1.12, 3.68), Vector2(1.10, 3.84), Vector2(0.86, 3.96), Vector2(0, 4.05)], 14)
	rig.on(torso, Kiln.SEAM)
	Tools.lathe(rig, here, [Vector2(0.98, 1.98), Vector2(1.36, 2.46), Vector2(1.45, 2.72), Vector2(1.34, 3.08), Vector2(0.98, 3.70)], 11, -0.06, 0.60)
	# No stave sits as it was cast.
	for i in 8:
		var angle := -12.0 + i * 30.5
		var slip := 0.10 * sin(i * 2.4)
		var tilted := Transform3D(Basis(Kiln._out(angle), deg_to_rad(5.0 * sin(i * 1.7))), Vector3.ZERO)
		rig.on(torso, Kiln.CLAY)
		if i > 1:
			Kiln._stave(rig, tilted, [Vector2(1.08, 2.10 - slip), Vector2(1.42, 2.50)], angle, 13.0, 0.08)
		if i == 5:
			# A sheet of iron covers a hole.
			rig.on(torso, Rig.STEEL)
			Kiln._stave(rig, tilted, [Vector2(1.56, 2.70), Vector2(1.36, 3.30), Vector2(1.20, 3.55)], angle + 4.0, 18.0, 0.06)
			for nail: Vector2 in [Vector2(-9, 2.84), Vector2(16, 2.86), Vector2(-7, 3.40), Vector2(15, 3.38)]:
				var out := Kiln._out(angle + nail.x)
				var r := lerpf(1.56, 1.24, (nail.y - 2.7) / 0.85)
				rig.beam(out * r + Vector3(0, nail.y, 0), out * (r + 0.24) + Vector3(0, nail.y + 0.04, 0), Vector2(0.12, 0.12), Vector2(0.4, 0.4))
			continue
		var upper: Array[Vector2] = [Vector2(1.44, 2.80 + slip), Vector2(1.25, 3.30), Vector2(1.01, 3.72)]
		if i < 2:
			upper = [Vector2(1.24, 3.32), Vector2(1.01, 3.72)]
		Kiln._stave(rig, tilted, upper, angle, 13.0, 0.09)
	rig.on(torso, Rig.IRON)
	Tools.lathe(rig, here, [Vector2(1.40, 2.48), Vector2(1.58, 2.52), Vector2(1.60, 2.74), Vector2(1.42, 2.80)], 15, 0.10, 0.62)
	Kiln._doors(rig, torso)
	# What is left of the blast pipe hangs down where it tore off.
	rig.on(torso, Kiln.COPPER)
	Kiln._arc(rig, 1.62, 2.16, 50, 215, 0.155, 12)
	rig.on(torso, Rig.IRON)
	for angle: float in [60.0, 105.0, 150.0, 195.0]:
		rig.tube(Kiln._out(angle - 3.5) * 1.62 + Vector3(0, 2.16, 0), Kiln._out(angle + 3.5) * 1.62 + Vector3(0, 2.16, 0), 0.205, -1.0, 8)
	# Chains hold him together. They go around him twice.
	rig.on(torso, Rig.STEEL)
	for turn: Array in [[3.16, 1.50, 58.0, 236.0, -0.35], [2.34, 1.66, 48.0, 232.0, 0.30]]:
		var path: Array[Vector3] = []
		for i in 9:
			var t := i / 8.0
			path.append(Kiln._out(lerpf(turn[2], turn[3], t)) * turn[1] + Vector3(0, turn[0] + turn[4] * t, 0))
		Vary.chains(rig, path, 0.32)


## The hole. Its edges are bent outward, and the hoops of the kettle are torn.
static func _breach(rig: Rig, torso: int) -> void:
	var here := Transform3D.IDENTITY
	rig.on(torso, Vary.BREACH)
	Tools.lathe(rig, here, [Vector2(0.80, 2.02), Vector2(1.16, 2.30), Vector2(1.22, 2.62), Vector2(1.02, 3.0), Vector2(1.06, 3.3), Vector2(0.92, 3.66)], 10, 0.58, 0.97)
	# The works inside: a grate, and pipes that are still red.
	rig.on(torso, Kiln.CHAR)
	for angle: float in [232.0, 262.0, 296.0, 326.0]:
		var out := Kiln._out(angle)
		Tools.sweep(rig, [out * 0.9 + Vector3(0, 2.0, 0), out * 1.32 + Vector3(0, 2.46, 0), out * 1.26 + Vector3(0, 2.95, 0), out * 1.06 + Vector3(0, 3.66, 0)] as Array[Vector3], [Vector2(0.06, 0.07)] as Array[Vector2], 5)
	rig.on(torso, Rig.IRON)
	for hoop: Array in [[2.66, 1.46, 221.0, 268.0, 0.30], [2.66, 1.46, 324.0, 292.0, 0.42], [3.34, 1.16, 222.0, 300.0, 0.1]]:
		var path: Array[Vector3] = []
		for i in 6:
			var t := i / 5.0
			path.append(Kiln._out(lerpf(hoop[2], hoop[3], t)) * (hoop[1] + hoop[4] * t * t) + Vector3(0, hoop[0] - hoop[4] * 0.5 * t * t, 0))
		Tools.sweep(rig, path, [Vector2(0.05, 0.13), Vector2(0.05, 0.11)] as Array[Vector2], 4, Vector3.UP)
	# Staves that the blast has peeled away.
	rig.on(torso, Kiln.CLAY)
	for leaf: Array in [[222.0, 0.66, 3.05], [244.0, 0.92, 2.60], [314.0, 0.34, 3.5]]:
		var out := Kiln._out(leaf[0])
		Tools.sweep(rig, [out * 1.0 + Vector3(0, 3.74, 0), out * 1.34 + Vector3(0, 3.48, 0), out * (1.40 + leaf[1] * 0.6) + Vector3(0, leaf[2] + 0.18, 0), out * (1.34 + leaf[1]) + Vector3(0, leaf[2] + 0.12, 0)] as Array[Vector3], [Vector2(0.06, 0.32), Vector2(0.07, 0.30), Vector2(0.03, 0.12)] as Array[Vector2], 4, Vector3.UP.cross(out))
	for leaf: Array in [[232.0, 0.50], [262.0, 0.72], [290.0, 0.60], [316.0, 0.46]]:
		var out := Kiln._out(leaf[0])
		Tools.sweep(rig, [out * 1.04 + Vector3(0, 2.02, 0), out * 1.38 + Vector3(0, 2.26, 0), out * (1.40 + leaf[1]) + Vector3(0, 2.36, 0), out * (1.52 + leaf[1]) + Vector3(0, 2.18, 0)] as Array[Vector3], [Vector2(0.06, 0.30), Vector2(0.07, 0.28), Vector2(0.03, 0.10)] as Array[Vector2], 4, Vector3.UP.cross(out))
	# The melt runs out of it.
	rig.on(torso, Rig.MELT)
	Vary.run_down(rig, here, 275.0, [Vector2(0.95, 2.40), Vector2(1.34, 2.20), Vector2(1.42, 1.90), Vector2(1.22, 1.20)], 0.17, 0.07)
	rig.on(torso, Kiln.SLAG)
	for run: Array in [[240.0, 1.20, 0.22], [258.0, 1.45, 0.30], [298.0, 1.05, 0.26]]:
		Vary.run_down(rig, here, run[0], [Vector2(0.95, 2.34), Vector2(1.30, 2.22), Vector2(1.36, 1.86), Vector2(1.18, run[1])], run[2], 0.11)


## The tall stack has snapped off. The other one has bent in the heat.
static func _stacks(rig: Rig, torso: int) -> void:
	rig.on(torso, Kiln.CHAR)
	var stump := Tools.spline([Vector3(-1.05, 2.20, -0.70), Vector3(-1.62, 2.58, -0.92), Vector3(-1.80, 3.30, -1.0), Vector3(-1.94, 4.10, -1.06)] as Array[Vector3], 3)
	Tools.sweep(rig, stump, [Vector2(0.38, 0.38), Vector2(0.35, 0.35)] as Array[Vector2], 10)
	var broken := Kiln._along(stump[-1], stump[-1] * 2.0 - stump[-2])
	for i in 7:
		var tall := 0.20 + 0.50 * absf(sin(i * 2.1))
		Kiln._stave(rig, broken, [Vector2(0.33, -0.12), Vector2(0.38, tall)], i * 51.4, 19.0, 0.05)
	rig.on(torso, Rig.FIRE)
	rig.prism(broken * LowPoly.at(Vector3(0, 0.02, 0)), 9, 0.28, 0.26, 0.05)
	# It buckled at one place, and a clamp holds both ends.
	var path: Array[Vector3] = [Vector3(-1.05, 2.20, 0.80), Vector3(-1.62, 2.54, 1.00), Vector3(-1.80, 3.10, 1.06), Vector3(-1.72, 4.78, 1.16), Vector3(-1.98, 5.06, 1.26), Vector3(-2.78, 5.42, 1.62)]
	rig.on(torso, Rig.IRON)
	Tools.sweep(rig, path.slice(0, 4), [Vector2(0.37, 0.37), Vector2(0.34, 0.34)] as Array[Vector2], 10)
	Tools.sweep(rig, [path[3], path[4]] as Array[Vector3], [Vector2(0.33, 0.33), Vector2(0.20, 0.38)] as Array[Vector2], 10)
	Tools.sweep(rig, [path[4], path[5]] as Array[Vector3], [Vector2(0.26, 0.36), Vector2(0.30, 0.30)] as Array[Vector2], 10)
	rig.on(torso, Kiln.COPPER)
	rig.ring(path[2], path[3], 0.30, 0.41, 0.16, 10)
	rig.on(torso, Rig.STEEL)
	rig.ring(path[2], path[3], 0.86, 0.43, 0.15, 7)
	rig.ring(path[4], path[5], 0.30, 0.41, 0.15, 7)
	rig.beam(path[2].lerp(path[3], 0.86) + Vector3(0.10, 0, 0.42), path[4].lerp(path[5], 0.30) + Vector3(0.10, 0, 0.42), Vector2(0.11, 0.09))
	var mouth := Kiln._along(path[-1], path[-1] * 2.0 - path[-2])
	rig.on(torso, Rig.IRON)
	Tools.lathe(rig, mouth, [Vector2(0.22, -0.16), Vector2(0.40, 0.08), Vector2(0.40, 0.18), Vector2(0.28, 0.18), Vector2(0.20, -0.04)], 10)
	rig.on(torso, Rig.STEEL)
	for i: int in [0, 1, 3]:
		var out := Kiln._out(i * 72.0 + 20.0)
		rig.beam(mouth * (out * 0.35 + Vector3(0, 0.10, 0)), mouth * (out * 0.46 + Vector3(0, 0.54, 0)), Vector2(0.13, 0.15), Vector2.ZERO)


## Cracked from the lip down, and out of its yoke on the left. Chains hold it there.
static func _ladle(rig: Rig, torso: int) -> void:
	var pot := rig.bone(torso, PINS, {
		"idle": 0.045, "walk": 0.09, "rate": 0.9, "cast": Vector4(-0.18, -0.14, 0.20, -0.36), "attack": -0.08, "late": 0.10, "loose": 0.55, "jolt": 0.04, "brace": -0.14,
	})
	var way := ((FUNNEL - PINS) * Vector3(1, 0, 1)).normalized()
	var degrees := rad_to_deg(atan2(way.z, way.x))
	# He leans by himself, so the ladle leans back a little to hold what is left.
	var place := Transform3D(Basis.from_euler(Vector3(deg_to_rad(5), 0, deg_to_rad(9))), PINS - Vector3(0, 0.70, 0))
	# The crack is where the directions begin and end.
	var crack := degrees - 142.0
	var turned := place * Transform3D(Basis(Vector3.UP, -deg_to_rad(crack)), Vector3.ZERO)
	rig.on(pot, Rig.IRON)
	Tools.lathe(rig, turned, [Vector2(0, -0.10), Vector2(0.50, -0.08), Vector2(0.84, 0.10), Vector2(1.02, 0.42), Vector2(1.14, 0.96), Vector2(1.20, 1.06)], 16, 0.05, 0.95)
	rig.on(pot, Vary.BREACH)
	Tools.lathe(rig, turned, [Vector2(0.60, 0.0), Vector2(0.88, 0.30), Vector2(1.04, 1.02)], 4, -0.07, 0.07)
	rig.on(pot, Kiln.PLATE)
	for i: int in [1, 2, 3, 5, 6, 8]:
		Kiln._stave(rig, turned, [Vector2(0.86, 0.10 + 0.05 * (i % 2)), Vector2(1.04, 0.42), Vector2(1.07, 0.56)], 12.0 + i * 38.0, 16.0, 0.07)
	# Two clamps bridge the crack, and neither sits straight.
	rig.on(pot, Rig.STEEL)
	for clamp: Vector2 in [Vector2(0.16, 0.62), Vector2(0.94, 0.52)]:
		var path: Array[Vector3] = []
		for k in 5:
			var t := k / 4.0
			var y := lerpf(clamp.x, clamp.y, t)
			path.append(turned * (Kiln._out(lerpf(-36.0, 36.0, t)) * (1.04 + y * 0.18 + 0.08 * sin(t * PI)) + Vector3(0, y, 0)))
		Tools.sweep(rig, path, [Vector2(0.05, 0.08)] as Array[Vector2], 4, Vector3.UP)
		for k: int in [0, 4]:
			var out := (path[k] - turned.origin).slide(Vector3.UP).normalized()
			rig.beam(path[k], path[k] + out * 0.24, Vector2(0.14, 0.14), Vector2(0.5, 0.5))
	Tools.lathe(rig, turned, [Vector2(1.06, 0.66), Vector2(1.20, 0.68), Vector2(1.22, 0.82), Vector2(1.10, 0.84)], 15, 0.11, 0.89)
	# The lip is gone at the crack. Elsewhere pieces have broken out.
	rig.on(pot, Kiln.COPPER)
	for part: Array in [[24.0, 74.0], [80.0, 128.0], [150.0, 222.0], [226.0, 262.0], [272.0, 330.0]]:
		Vary.shell(rig, turned, [Vector2(1.30, 1.00), Vector2(1.37, 1.14), Vector2(1.28, 1.27), Vector2(1.14, 1.24)], part[0], part[1], 0.14, maxi(int((part[1] - part[0]) / 18.0), 2))
	rig.on(pot, Kiln.MELT)
	rig.prism(place * LowPoly.at(Vector3(0, 1.02, 0)), 18, 1.10, 1.10, 0.06)
	rig.on(pot, Rig.STEEL)
	for claw: Array in [[96.0, 0.5], [158.0, 0.82], [190.0, 0.30], [246.0, 0.62]]:
		var out := Kiln._out(claw[0])
		rig.horn(turned * (out * 1.28 + Vector3(0, 1.14, 0)), turned * (out * 1.62 + Vector3(0, 1.20, 0)), turned * (out * 1.44 + Vector3(0, 1.20 + claw[1], 0)), 0.34)
	Vary.spout(rig, pot, place, degrees, 1.26, 1.06, FUNNEL + Vector3(0, 0.55, 0))
	# It runs out of the crack and over his shoulder.
	rig.on(pot, Rig.MELT)
	Vary.run_down(rig, turned, 0.0, [Vector2(1.0, 1.10), Vector2(1.18, 0.94), Vector2(1.14, 0.30), Vector2(1.06, -0.30), Vector2(1.10, -0.95)], 0.16, 0.06)
	rig.on(pot, Kiln.SLAG)
	for run: Array in [[-17.0, -0.75, 0.22], [15.0, -0.45, 0.26], [44.0, 0.10, 0.18], [-46.0, 0.0, 0.16]]:
		Vary.run_down(rig, turned, run[0], [Vector2(1.10, 1.22), Vector2(1.36, 1.22), Vector2(1.34, 0.95), Vector2(1.14, 0.40), Vector2(1.06, run[1])], run[2])
	# On the right the yoke still stands. On the left it broke, and a chain took its place.
	var pin := PINS + Vector3(0, 0, 1.44)
	rig.on(torso, Rig.IRON)
	Tools.sweep(rig, Tools.bow(Vector3(-0.35, 2.95, 1.10), Vector3(-0.66, 3.60, 2.0), pin, 6), [Vector2(0.34, 0.18), Vector2(0.24, 0.13), Vector2(0.20, 0.11)] as Array[Vector2], 6, Vector3.BACK)
	Tools.sweep(rig, [Vector3(-0.35, 2.95, -1.0), Vector3(-0.50, 3.34, -1.42), Vector3(-0.66, 3.74, -1.56)] as Array[Vector3], [Vector2(0.32, 0.17), Vector2(0.22, 0.12)] as Array[Vector2], 6, Vector3.BACK)
	rig.on(torso, Rig.STEEL)
	Tools.annulus(rig, LowPoly.at(pin, Kiln.AXLE), 0.13, 0.33, 0.26, 12)
	Vary.chains(rig, [Vector3(-1.90, 3.98, -1.06), PINS + Vector3(-0.50, 0.14, -1.24), Vector3(-0.64, 3.70, -1.56)] as Array[Vector3], 0.30)


static func _head(rig: Rig, torso: int) -> void:
	Kiln._head(rig, torso)
	# The left half of the mask has melted and frozen again. It moves with the body only a little
	# less than the head turns, so it stays on the collar.
	rig.on(torso, Kiln.SLAG)
	for run: Array in [[Vector3(1.10, 4.10, -0.56), Vector3(1.30, 3.80, -0.58), Vector3(1.34, 3.36, -0.66), 0.20], [Vector3(0.82, 4.06, -0.60), Vector3(0.94, 3.70, -0.72), Vector3(0.96, 3.20, -0.86), 0.24]]:
		Tools.sweep(rig, [run[0], run[1], run[2]] as Array[Vector3], [Vector2(0.08, run[3]), Vector2(0.10, run[3] * 0.8), Vector2(0.04, 0.05)] as Array[Vector2], 6)


## A girder in the stump of his arm, and at its end a block that fell out of the furnace.
static func _block(rig: Rig, torso: int) -> void:
	rig.on(torso, Kiln.CHAR)
	Tools.sweep(rig, [Vector3(0.05, 3.46, -1.0), Vector3(0.25, 3.60, -1.56), STUMP + Vector3(0, 0, 0.1)] as Array[Vector3], [Vector2(0.36, 0.40), Vector2(0.34, 0.38)] as Array[Vector2], 8, Vector3.UP)
	# Two torn plates of the shoulder.
	var dome := LowPoly.at(STUMP + Vector3(-0.05, 0.0, 0.10), Vector3(-30, 0, 0))
	rig.on(torso, Kiln.PLATE)
	Vary.shell(rig, dome, [Vector2(0.90, -0.10), Vector2(0.86, 0.24), Vector2(0.60, 0.50), Vector2(0.30, 0.60)], 120, 262, 0.10, 6)
	rig.on(torso, Rig.STEEL)
	Kiln._nail(rig, dome * Vector3(-0.50, 0.40, -0.35), dome * Vector3(-0.95, 1.15, -0.75), 0.28)
	rig.on(torso, Kiln.SLAG)
	Vary.run_down(rig, dome, 40.0, [Vector2(0.4, 0.55), Vector2(0.72, 0.34), Vector2(0.78, 0.0), Vector2(0.70, -0.55)], 0.24)
	var arm := rig.bone(torso, STUMP, {
		"cast": Vector4(-0.26, 0.46, 0.80, 0.90), "attack": 0.28, "walk": 0.17, "idle": 0.016, "late": 0.05, "loose": 0.16, "jolt": -0.01, "brace": 0.10,
	})
	var fore := rig.bone(arm, ELBOW, { "cast": Vector4(0.20, 0.40, -0.55, 0.40), "walk": -0.13, "attack": -0.24, "late": 0.06, "loose": 0.22, "brace": -0.07 })
	rig.on(arm, Kiln.CHAR)
	Tools.lathe(rig, Kiln._along(STUMP, ELBOW), [Vector2(0, -0.30), Vector2(0.40, -0.20), Vector2(0.42, 0.3), Vector2(0.26, 0.5), Vector2(0.24, 0.86), Vector2(0, 0.9)], 9)
	rig.on(arm, Rig.STEEL)
	rig.tube(ELBOW - Vector3(0, 0, 0.44), ELBOW + Vector3(0, 0, 0.44), 0.19, -1.0, 8)
	# A girder: two flanges and bars between them.
	var along := (FIST - ELBOW).normalized()
	var across := along.cross(Vector3.BACK).normalized()
	rig.on(fore, Rig.RUST)
	for side: float in [-1.0, 1.0]:
		rig.beam(ELBOW + across * side * 0.20 - along * 0.28, FIST + across * side * 0.26, Vector2(0.11, 0.42))
	for i in 5:
		var a := ELBOW.lerp(FIST, i * 0.16)
		rig.beam(a + across * 0.20 * (1 if i % 2 == 0 else -1), a + along * 0.32 - across * 0.20 * (1 if i % 2 == 0 else -1), Vector2(0.08, 0.14))
	# The block is uneven, and as hot inside as on the day it fell.
	var rings: Array[PackedVector3Array] = []
	for s: Array in [[-0.98, 0.46, 0.50, 0.14], [-0.66, 0.74, 0.76, 0.03], [0.30, 0.86, 0.82, 0.0], [0.84, 0.80, 0.90, 0.02], [1.14, 0.56, 0.62, 0.10]]:
		var ring := PackedVector3Array()
		for i in 7:
			var out := Vector2.from_angle(TAU * (i + 0.4) / 7.0) * (0.94 + 0.13 * sin(i * 2.7 + s[0] * 3.0))
			ring.append(FIST + Vector3(s[0], maxf(out.y * s[1] + s[3], -0.80), out.x * s[2]))
		rings.append(ring)
	rig.on(fore, Kiln.SLAG)
	rig.loft(rings)
	rig.on(fore, Vary.BREACH)
	rig.prism(LowPoly.at(FIST + Vector3(1.08, 0.10, 0.02), Rig.FORWARD), 6, 0.40, 0.26, 0.12)
	# Straps, wedges and a chain hold it on the girder.
	rig.on(fore, Rig.IRON)
	for x: float in [-0.44, 0.48]:
		Tools.annulus(rig, LowPoly.at(FIST + Vector3(x, 0.02, 0), Rig.FORWARD), 0.74, 0.95, 0.20, 8)
	rig.on(fore, Rig.STEEL)
	for spike: Array in [[Vector3(0.95, 0.42, 0.40), Vector3(1.62, 0.66, 0.60)], [Vector3(0.98, -0.28, 0.34), Vector3(1.66, -0.34, 0.50)], [Vector3(0.96, 0.10, -0.50), Vector3(1.60, 0.12, -0.78)], [Vector3(0.2, 0.7, -0.45), Vector3(0.35, 1.30, -0.82)]]:
		Kiln._nail(rig, FIST + spike[0], FIST + spike[1], 0.32)
	var wound: Array[Vector3] = []
	for i in 9:
		var t := i / 8.0
		var angle := t * TAU * 2.0
		wound.append(ELBOW.lerp(FIST, 0.18 + t * 0.40) + (across * cos(angle) * 0.36 + Vector3.BACK * sin(angle) * 0.36))
	Vary.chains(rig, wound, 0.26)
	# The rest of the chain hangs from the joint.
	rig.hang(2.4, 0.8)
	rig.chain(ELBOW + Vector3(-0.1, 0, -0.44), ELBOW + Vector3(-0.35, -1.35, -0.60), 0.26)
