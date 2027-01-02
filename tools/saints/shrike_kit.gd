extends RefCounted
## Parts of Shrike's body that can stand in another way than in `shrike_parts.gd`, and large curved
## plates.

const Shape := preload("res://tools/saints/shapes.gd")
const Body := preload("res://tools/saints/shrike_parts.gd")

const LACQUER := Rig.TEAM
const EDGE := Rig.BRASS
const BLUED := Rig.COLD
const DARK_STEEL := Rig.STEEL


## Calls `make` in the space of `at`. `Rig.bone` only knows the scale of the frame, so the new
## joints are moved afterwards.
static func placed(rig: Rig, at: Transform3D, make: Callable) -> void:
	var before := rig.frame
	rig.frame = before * at
	var arrays: Dictionary = rig._arrays
	var first: int = arrays.pivot.size()
	make.call()
	var size := rig.frame.basis.get_scale().x
	var turn := rig.frame.basis.orthonormalized()
	for i in range(first, arrays.pivot.size()):
		var pivot: Vector4 = arrays.pivot[i]
		var point := rig.frame * (Vector3(pivot.x, pivot.y, pivot.z) / size)
		arrays.pivot[i] = Vector4(point.x, point.y, point.z, pivot.w)
		for key: String in ["axis", "way"]:
			var old: Vector4 = arrays[key][i]
			var new := turn * Vector3(old.x, old.y, old.z)
			arrays[key][i] = Vector4(new.x, new.y, new.z, old.w)
	rig.frame = before


## A leg with a knee that points backwards, for any place of its joints. `plate` is the paint of
## the blade over the thigh.
static func leg(rig: Rig, hip: Vector3, knee: Vector3, foot: Vector3, phase: float, girth: float, plate := LACQUER) -> void:
	var out := Vector3(0, 0, signf(hip.z))
	var thigh := 100 + rig.leg(hip, knee, foot, phase) * 3
	var shin := thigh + 1
	var toe := thigh + 2
	var down := (knee - hip).normalized()
	var front := Vector3(-down.y, down.x, 0).normalized()
	rig.on(thigh, BLUED)
	Shape.sweep(rig, [hip - down * 0.10, hip.lerp(knee, 0.3), hip.lerp(knee, 0.7), knee], [Vector2(0.17, 0.15) * girth, Vector2(0.26, 0.19) * girth, Vector2(0.17, 0.14) * girth, Vector2(0.13, 0.13) * girth], 7)
	Body.leaf(rig, thigh, plate, Shape.spline([hip + Vector3(0.16, 0.22, out.z * 0.17 * girth), hip.lerp(knee, 0.38) + (out * 0.22 + front * 0.08) * girth, hip.lerp(knee, 0.8) + (out * 0.17 + front * 0.04) * girth, knee + down * 0.62 + out * 0.06 + Vector3(0, 0.20, 0)] as Array[Vector3], 2), [0.18 * girth, 0.34 * girth, 0.22 * girth, 0.0], out, 0.06 * girth, 0.84)
	rig.on(shin, BLUED)
	rig.joint(knee, 0.20 * girth, 0.34 * girth)
	rig.on(shin, EDGE)
	rig.joint(knee, 0.10 * girth, 0.42 * girth)
	rig.on(shin, BLUED)
	var fall := (foot - knee).normalized()
	var fore := Vector3(-fall.y, fall.x, 0).normalized()
	Shape.sweep(rig, [knee, knee.lerp(foot, 0.3), foot], [Vector2(0.13, 0.12) * girth, Vector2(0.13, 0.09) * girth, Vector2(0.05, 0.05) * girth], 6)
	Body.leaf(rig, shin, DARK_STEEL, [knee - fall * 0.36 + fore * 0.12, knee.lerp(foot, 0.25) + fore * 0.20 * girth, knee.lerp(foot, 0.7) + fore * 0.12, foot + fore * 0.03], [0.02, 0.22 * girth, 0.15 * girth, 0.03], out, 0.06 * girth, 0.62)
	rig.on(toe, BLUED)
	rig.joint(foot, 0.10 * girth, 0.18 * girth)
	Body.leaf(rig, toe, DARK_STEEL, [foot + Vector3(-0.10, 0.06, 0), foot + Vector3(0.25, 0.02, 0), foot + Vector3(0.92, -0.13, 0)], [0.09 * girth, 0.14 * girth, 0.0], Vector3.UP, 0.07, 0.6)
	Body.needle(rig, toe, EDGE, foot, foot + Vector3(-0.44, -0.13, 0), 0.12)


static func arm(rig: Rig, bone: int, shoulder: Vector3, elbow: Vector3, hand: Vector3, girth: float, paint := BLUED) -> void:
	rig.on(bone, paint)
	Shape.sweep(rig, [shoulder, shoulder.lerp(elbow, 0.5), elbow], [Vector2(0.11, 0.11) * girth, Vector2(0.13, 0.12) * girth, Vector2(0.09, 0.09) * girth], 6)
	Shape.sweep(rig, [elbow, elbow.lerp(hand, 0.4), hand], [Vector2(0.10, 0.10) * girth, Vector2(0.15, 0.13) * girth, Vector2(0.10, 0.10) * girth], 6)
	rig.on(bone, EDGE)
	rig.joint(shoulder, 0.15 * girth, 0.30 * girth)
	rig.joint(elbow, 0.13 * girth, 0.30 * girth)


## One half of her mask or of its brow, from stations as in `Shape.hull`. `gap` is how far it
## stands from the middle.
static func half_hull(rig: Rig, stations: Array, side: float, gap := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for s: Array in stations:
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(s[1], 0), Vector2(s[1], s[2]), Vector2(s[3], s[4]), Vector2(s[5], s[6]), Vector2(s[5], 0)]:
			ring.append(Vector3(s[0], p.x, side * (gap + p.y)))
		rings.append(ring)
	rig.loft(rings)


const BROW: Array = [
	[-0.52, 0.02, 0.13, 0.14, 0.18, 0.30, 0.05], [-0.14, 0.045, 0.225, 0.20, 0.215, 0.50, 0.035], [0.24, 0.055, 0.195, 0.18, 0.165, 0.38, 0.025],
	[0.50, 0.055, 0.085, 0.12, 0.07, 0.20, 0.012],
]
const FACE: Array = [
	[-0.42, -0.34, 0.07, -0.20, 0.18, -0.03, 0.17], [-0.02, -0.60, 0.07, -0.30, 0.215, -0.03, 0.255], [0.34, -0.84, 0.045, -0.44, 0.145, -0.03, 0.21],
	[0.58, -1.00, 0.030, -0.62, 0.075, -0.045, 0.10], [0.76, -1.14, 0.020, -0.90, 0.034, -0.56, 0.028], [1.02, -1.44, 0.002, -1.42, 0.003, -1.38, 0.002],
]


## The light behind her slit, in the space of the head.
static func slit(rig: Rig, head: int) -> void:
	rig.on(head, Rig.GLOW)
	Shape.hull(rig, [[-0.20, -0.05, 0.20, 0.0, 0.235, 0.07, 0.19], [0.32, -0.05, 0.17, 0.0, 0.20, 0.07, 0.15], [0.60, -0.06, 0.06, -0.01, 0.085, 0.05, 0.03]])


## A piece of a victim, `size` times as large, on a thorn that points along the y axis of `place`.
static func trophy(rig: Rig, thorn: int, i: int, place: Transform3D, size: float) -> void:
	var before := rig.frame
	rig.frame = before * place * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	Body._trophy(rig, thorn, i, Transform3D.IDENTITY)
	rig.frame = before
