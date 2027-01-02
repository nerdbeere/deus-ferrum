extends RefCounted
## Parts of BARROW, the Wreck Eater, from the scrap yard of the foundry: plates, girders, legs, belly,
## bucket and hook.

const T := preload("res://tools/saints/shapes.gd")
const Maw := preload("res://tools/saints/barrow_hopper.gd")

# Own paints, see `game/shaders/saints/barrow.gdshaderinc`.
const EMBER := 14.0
const YOUNG := 15.0
const OLD := 16.0
const EDGE := 17.0
const INSIDE := 18.0
const GROUND := 19.0
const HOOK := 21.0
const BUCKET := 22.0
const AXLE := Vector3(90, 0, 0)


## An armor plate whose cut edges are scraped to the iron. `inner` is a point behind it.
static func plate(rig: Rig, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Vector3, thick := 0.12, cut := 0.05) -> void:
	var paint := rig.uv.y
	var middle := (a + b + c + d) * 0.25
	var out := (c - a).cross(d - b).normalized() * thick
	if out.dot(middle - inner) < 0.0:
		out = -out
	var low: Array[Vector3] = [a, b, c, d]
	var high: Array[Vector3] = []
	for p in low:
		high.append(p.move_toward(middle, cut) + out)
	rig.uv.y = EDGE
	for i in 4:
		var j := (i + 1) % 4
		T.quad(rig, low[i], low[j], high[j], high[i], middle)
	T.quad(rig, low[0], low[1], low[2], low[3], middle + out)
	rig.uv.y = paint
	T.quad(rig, high[0], high[1], high[2], high[3], middle)


## A girder of four rails with struts between them.
static func truss(rig: Rig, from: Vector3, to: Vector3, half_from: float, half_to: float, bays: int, rail: float) -> void:
	var along := (to - from).normalized()
	var side := (Vector3.BACK - along * along.z).normalized()
	var up := side.cross(along)
	var corner := func(share: float, k: int) -> Vector3:
		var half := lerpf(half_from, half_to, share)
		return from.lerp(to, share) + side * half * (1.0 if k in [0, 3] else -1.0) + up * half * (1.0 if k < 2 else -1.0)
	for k in 4:
		rig.beam(corner.call(0.0, k), corner.call(1.0, k), Vector2(rail, rail))
		for i in bays:
			var flip := (i + k) % 2
			rig.beam(corner.call(i / float(bays), (k + flip) % 4), corner.call((i + 1.0) / bays, (k + 1 - flip) % 4), Vector2(rail, rail) * 0.55, Vector2.ONE, 0.0, false)
		rig.beam(corner.call(0.0, k), corner.call(0.0, (k + 1) % 4), Vector2(rail, rail))
		rig.beam(corner.call(1.0, k), corner.call(1.0, (k + 1) % 4), Vector2(rail, rail))


## A wheel for a rope, upright, with a groove.
static func sheave(rig: Rig, center: Vector3, radius: float, width: float, turn := 0.0) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn), center) * LowPoly.at(Vector3.ZERO, AXLE)
	var w := width * 0.5
	T.lathe(rig, place, [Vector2(0, -w), Vector2(radius, -w), Vector2(radius * 0.84, -w * 0.3), Vector2(radius * 0.84, w * 0.3), Vector2(radius, w), Vector2(0, w)], 12)


## One after the other, like those of a beast under a load.
static func _leg(rig: Rig, side: float, i: int) -> void:
	var hip := Vector3(0.50 - i * 1.10, 1.45, side * 0.72)
	var knee := Vector3(0.66 - i * 1.34, 1.66, side * 1.84)
	var foot := Vector3(0.74 - i * 1.44, 0.26, side * 2.16)
	# It rears up before it tramples.
	var leg := rig.leg(hip, knee, foot, fposmod(i / 3.0 + (0.5 if side > 0.0 else 0.0), 1.0), 0.6 if i == 0 else 0.0, 2)
	var burnt := side < 0.0 and i == 0
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	T.sweep(rig, [hip, hip.lerp(knee, 0.5) + Vector3(0, 0.06, 0), knee], [Vector2(0.30, 0.34), Vector2(0.27, 0.30), Vector2(0.32, 0.34)], 6, Vector3.RIGHT)
	rig.ring(hip, knee, 0.45, 0.37, 0.12, 8)
	# A roof over the thigh, bent down over the knee.
	rig.on_leg(leg, Rig.THIGH, [Rig.TEAM, OLD, YOUNG][i] if side > 0.0 else [Rig.BURNT, YOUNG, Rig.TEAM][i])
	var ridge := [hip + Vector3(0, 0.34, side * 0.10), knee + Vector3(0, 0.40, side * 0.02), knee + Vector3(0.0, 0.10, side * 0.46)]
	for half: float in [-1.0, 1.0]:
		var wide := [0.40, 0.54, 0.44]
		for k in 2:
			var p: Vector3 = ridge[k]
			var q: Vector3 = ridge[k + 1]
			plate(rig, p, q, q + Vector3(half * wide[k + 1], -0.16, 0), p + Vector3(half * wide[k], -0.16, 0), (hip + knee) * 0.5 - Vector3(0, 0.3, 0), 0.10, 0.03)
	rig.on_leg(leg, Rig.THIGH, Rig.STEEL)
	rig.beam(ridge[0] + Vector3(0, 0.06, 0), ridge[1] + Vector3(0, 0.08, 0), Vector2(0.10, 0.12))
	rig.horn(ridge[1] + Vector3(0, 0.0, 0), ridge[1] + Vector3(0, 0.34, side * 0.06), ridge[1] + Vector3(-0.06, 0.52, side * 0.34), 0.30)
	# The shin is a pillar that swells to the ground.
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	T.sweep(rig, [knee, knee.lerp(foot, 0.45), foot], [Vector2(0.34, 0.33), Vector2(0.23, 0.26), Vector2(0.34, 0.38)], 8, Vector3.RIGHT)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.prism(LowPoly.at(knee + Vector3(-0.44, 0, 0), Vector3(0, 0, -90)), 8, 0.25, 0.25, 0.88)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.prism(LowPoly.at(knee + Vector3(-0.50, 0, 0), Vector3(0, 0, -90)), 6, 0.12, 0.12, 1.00)
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT if burnt else [Rig.TEAM, OLD, Rig.TEAM][i])
	var high := knee + Vector3(0, -0.16, side * 0.34)
	var low := foot + Vector3(0, 0.20, side * 0.34)
	plate(rig, high + Vector3(-0.27, 0, 0), high + Vector3(0.27, 0, 0), low + Vector3(0.36, 0, 0), low + Vector3(-0.36, 0, 0), knee.lerp(foot, 0.5), 0.12, 0.06)
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	rig.tube(knee + Vector3(-0.40, -0.10, 0), foot + Vector3(-0.38, 0.20, 0), 0.075, -1.0, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.tube(knee.lerp(foot, 0.5) + Vector3(-0.39, 0, 0), foot + Vector3(-0.38, 0.14, 0), 0.12, -1.0, 6)
	# Broad feet, because the crust is thin.
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	T.lathe(rig, LowPoly.at(foot - Vector3(0, 0.26, 0)), [Vector2(0.60, 0), Vector2(0.56, 0.16), Vector2(0.38, 0.32), Vector2(0, 0.40)], 8)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for turn: float in [-52.0, 0.0, 52.0]:
		var toe := Vector3(0, 0, side).rotated(Vector3.UP, deg_to_rad(turn))
		rig.horn(foot + toe * 0.34 + Vector3(0, -0.04, 0), foot + toe * 0.74 + Vector3(0, 0.08, 0), foot + toe * 0.98 + Vector3(0, -0.26, 0), 0.36)


static func _belly(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	T.hull(rig, [
		[-2.5, 1.30, 0.40, 1.50, 0.60, 1.70, 0.50], [-1.9, 0.96, 0.50, 1.30, 0.90, 1.74, 0.80], [0.3, 0.90, 0.50, 1.26, 0.92, 1.74, 0.80], [1.15, 1.12, 0.36, 1.36, 0.66, 1.68, 0.60],
	])
	rig.on(body, Rig.RUST)
	for i in 3:
		var x := 0.15 - i * 1.20
		T.sweep(rig, [Vector3(x, 1.60, -1.0), Vector3(x, 1.12, -0.86), Vector3(x, 0.84, 0), Vector3(x, 1.12, 0.86), Vector3(x, 1.60, 1.0)], [Vector2(0.07, 0.13)], 4, Vector3.RIGHT)
	# The plate on which the hopper turns.
	rig.on(body, Rig.STEEL)
	T.lathe(rig, LowPoly.at(Vector3(-0.3, 1.66, 0)), [Vector2(1.06, 0), Vector2(1.06, 0.12), Vector2(0, 0.14)], 16)


## A scoop that is open to where it turns, with a lip of claws. One has lost a claw.
static func _bucket(rig: Rig, wheel: int, i: int, step: float) -> void:
	var out := Vector3.RIGHT.rotated(Vector3.BACK, i * step)
	var on := Vector3.BACK.cross(out)
	var at := func(far: float, ahead: float, z: float) -> Vector3: return out * far + on * ahead + Vector3(0, 0, z)
	var wide := 0.47
	var middle: Vector3 = at.call(1.38, 0.0, 0.0)
	rig.on(wheel, BUCKET)
	# Back, round heel and outer side.
	plate(rig, at.call(1.14, -0.24, -wide), at.call(1.14, -0.24, wide), at.call(1.42, -0.32, wide), at.call(1.42, -0.32, -wide), middle, 0.06, 0.02)
	plate(rig, at.call(1.42, -0.32, -wide), at.call(1.42, -0.32, wide), at.call(1.60, -0.10, wide), at.call(1.60, -0.10, -wide), middle, 0.06, 0.02)
	plate(rig, at.call(1.60, -0.10, -wide), at.call(1.60, -0.10, wide), at.call(1.68, 0.36, wide), at.call(1.68, 0.36, -wide), middle, 0.06, 0.02)
	for side: float in [-1.0, 1.0]:
		var z := wide * side
		rig.on(wheel, BUCKET)
		var cheek: Array[Vector3] = [at.call(1.14, -0.24, z), at.call(1.42, -0.32, z), at.call(1.60, -0.10, z), at.call(1.68, 0.36, z), at.call(1.22, 0.22, z)]
		for k in [1, 2, 3]:
			for face: float in [-1.0, 1.0]:
				rig.uv.y = BUCKET if face == side else INSIDE
				T.quad(rig, cheek[0], cheek[k], cheek[k + 1], cheek[0], middle * 0.0 + cheek[0] - Vector3(0, 0, face))
		rig.on(wheel, Rig.STEEL)
		rig.beam(cheek[4], cheek[3], Vector2(0.09, 0.10))
	rig.on(wheel, Rig.STEEL)
	rig.beam(at.call(1.69, 0.32, -wide - 0.05), at.call(1.69, 0.32, wide + 0.05), Vector2(0.15, 0.13))
	rig.on(wheel, GROUND)
	for k in 4:
		if i == 5 and k == 2:
			continue
		var z := lerpf(-0.40, 0.40, k / 3.0)
		rig.horn(at.call(1.66, 0.24, z), at.call(1.86, 0.52, z), at.call(1.80, 0.94, z), 0.25)


static func _hook(rig: Rig, jib: int, from: Vector3) -> void:
	var hook := rig.bone(jib, from, {
		"cast": Vector4(1.5, 0.3, 0.4, -0.5), "attack": -0.20, "idle": 0.07, "walk": 0.16, "rate": 1.1, "late": 0.10, "loose": 0.45, "jolt": 0.06, "brace": 0.40,
	})
	rig.on(hook, Rig.STEEL)
	rig.chain(from, from + Vector3(0, -1.05, 0), 0.30)
	# The block: a wheel between two cheeks.
	var block := from + Vector3(0, -1.22, 0)
	var face := Vector3(0.35, 0, 0.937)
	var side := Vector3(-0.937, 0, 0.35)
	rig.on(hook, Rig.BRASS)
	for s: float in [-1.0, 1.0]:
		T.slab(rig, block + side * s * 0.15 + Vector3(0, 0.32, 0), block + side * s * 0.15 + face * 0.30, block + side * s * 0.15 - Vector3(0, 0.40, 0), block + side * s * 0.15 - face * 0.30, 0.08)
	rig.on(hook, Rig.RUST)
	sheave(rig, block, 0.27, 0.18, atan2(-face.z, face.x))
	# It is longer than a tank is high, and it was sharpened often.
	var low := block - Vector3(0, 0.26, 0)
	var path: Array[Vector3] = []
	for p: Vector2 in [Vector2(0, 0), Vector2(0.10, -0.40), Vector2(0.22, -0.84), Vector2(0.04, -1.28), Vector2(-0.42, -1.44), Vector2(-0.84, -1.18), Vector2(-0.98, -0.62)]:
		path.append(low + face * p.x * 1.36 + Vector3(0, p.y * 1.30, 0))
	rig.on(hook, HOOK)
	T.sweep(rig, T.spline(path, 3), [Vector2(0.13, 0.13), Vector2(0.18, 0.17), Vector2(0.30, 0.21), Vector2(0.32, 0.20), Vector2(0.23, 0.14), Vector2(0.0, 0.0)], 6, side)
	# A barb, so that nobody gets away, and a spur at the back.
	rig.horn(low + face * -1.17 + Vector3(0, -1.36, 0), low + face * -0.82 + Vector3(0, -1.12, 0), low + face * -0.60 + Vector3(0, -1.38, 0), 0.30)
	rig.horn(low + face * 0.26 + Vector3(0, -0.94, 0), low + face * 0.62 + Vector3(0, -1.04, 0), low + face * 0.80 + Vector3(0, -1.52, 0), 0.30)
	rig.on(hook, Rig.COLD)
	rig.ring(path[0], path[1], 0.45, 0.19, 0.16)
