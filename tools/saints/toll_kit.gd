extends RefCounted
## Parts for Toll that can have any place and size, next to those of `toll_parts.gd`.

const Toll := preload("res://tools/saints/toll_parts.gd")
const Tools := preload("res://tools/saints/shapes.gd")

## The inside of a wall that the furnace has heated.
const HOT := 16.0


## Body and torso, with the slow and heavy way in which all of them move. How far it digs in
## comes from the charge.
static func skeleton(rig: Rig, hips := 2.1, sway := 1.0) -> Array[int]:
	rig.gait = Vector4(0.66, 0.70, 0.36, 0.10)
	rig.weight = Vector4(0.13 * sway, 0.040 * sway, 0.03, 0.03)
	rig.temper = Vector4(0.15, 3.0, 0.05, 0.50)
	var body := rig.bone(0, Vector3(0, 1.4, 0), {
		"rise": -0.42, "cast": Vector4(0.07, -0.06, -0.05, 0.09), "push": Vector4(-0.12, -0.05, 0, -0.14), "attack": 0.04, "jolt": -0.012,
	})
	var torso := rig.bone(body, Vector3(0, hips, 0), { "axis": Vector3.UP, "aims": true, "walk": 0.03, "cast": Vector4(-0.09, 0, 0, -0.11), "attack": -0.03, "late": 0.03 })
	return [body, torso]


## Where a crack is at a row of the mould, and half its width. Without a crack, all zero.
static func _gap(crack: Array[Vector2], k: int) -> Vector2:
	if crack.is_empty():
		return Vector2.ZERO
	return crack[k] if k < crack.size() else Vector2(crack[-1].x, 0.0)


static func _gap_at(crack: Array[Vector2], share: float) -> Vector2:
	for k in Toll.MOULD.size() - 1:
		if share <= Toll.MOULD[k + 1].x:
			return _gap(crack, k).lerp(_gap(crack, k + 1), inverse_lerp(Toll.MOULD[k].x, Toll.MOULD[k + 1].x, share))
	return Vector2.ZERO


static func cast(rig: Rig, place: Transform3D, lip: float, high: float, sides: int, crack: Array[Vector2] = []) -> void:
	for k in Toll.MOULD.size() - 1:
		var p := Toll.MOULD[k]
		var q := Toll.MOULD[k + 1]
		var a := _gap(crack, k)
		var b := _gap(crack, k + 1)
		Toll._skin(rig, Toll._row(place, p.y * lip, p.x * high, a.x + a.y, a.x - a.y + TAU, sides), Toll._row(place, q.y * lip, q.x * high, b.x + b.y, b.x - b.y + TAU, sides),
			place * Vector3(0, (p.x + q.x) * 0.5 * high - (0.25 * lip if k > 10 else 0.0), 0))


static func bead(rig: Rig, place: Transform3D, lip: float, high: float, share: float, size: float, sides: int, crack: Array[Vector2] = []) -> void:
	var gap := _gap_at(crack, share)
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(-1.0, -0.2), Vector2(-0.45, 1.0), Vector2(0.45, 1.0), Vector2(1.0, -0.2)]:
		var y := share * high + p.x * size
		rows.append(Toll._row(place, Toll._width_at(y / high) * lip + p.y * size, y, gap.x + gap.y, gap.x - gap.y + TAU, sides))
	for k in 3:
		Toll._skin(rig, rows[k], rows[k + 1], place * Vector3(0, share * high, 0))


## Light just behind a crack.
static func ember(rig: Rig, place: Transform3D, lip: float, high: float, crack: Array[Vector2]) -> void:
	for k in crack.size() - 1:
		var rows: Array[PackedVector3Array] = []
		for i: int in [k, k + 1]:
			rows.append(Toll._row(place, Toll.MOULD[i].y * lip * 0.985, Toll.MOULD[i].x * high, crack[i].x - crack[i].y - 0.01, crack[i].x + crack[i].y + 0.01, 2))
		Toll._skin(rig, rows[0], rows[1], place * Vector3(0, Toll.MOULD[k].x * high, 0))


## The inside of a bell: first its lip, which one sees from below, and then the wall.
static func inside(rig: Rig, place: Transform3D, lip: float, high: float, rim: float, wall: float) -> void:
	var bone_ := roundi(rig.uv.x)
	rig.on(bone_, rim)
	Tools.lathe(rig, place, [Vector2(lip * 0.80, high * 0.076), Vector2(lip * 0.86, high * 0.012), Vector2(lip * 0.955, 0.0)], 32)
	rig.on(bone_, wall)
	Tools.lathe(rig, place, [Vector2(0.0, high * 0.88), Vector2(lip * 0.48, high * 0.82), Vector2(lip * 0.52, high * 0.5), Vector2(lip * 0.64, high * 0.24), Vector2(lip * 0.80, high * 0.076)], 24)


## The loops on top of a bell.
static func crown(rig: Rig, place: Transform3D, high: float, size := 1.0, count := 6) -> void:
	for i in count:
		var turn := place * Transform3D(Basis(Vector3.UP, i * TAU / count), Vector3(0, high * 0.985, 0))
		Tools.sweep(rig, Tools.bow(turn * Vector3(0.42 * size, -0.06, 0), turn * Vector3(0.50 * size, 0.46 * size, 0), turn * Vector3(0.10 * size, 0.36 * size, 0), 4), [Vector2(0.065, 0.075) * size], 5, turn.basis.z)


## It hangs in the bell at `place`, and strikes later than the bell swings.
static func clapper(rig: Rig, bell: int, place: Transform3D, high: float, size: float, ball: float) -> void:
	var root := place * Vector3(0, high * 0.8, 0)
	var bone_ := rig.bone(bell, root, { "cast": Vector4(-0.50, -0.80, 0.36, -0.95), "attack": -0.30, "walk": -0.13, "late": 0.13, "loose": 0.35, "brace": 0.15 })
	rig.on(bone_, Rig.STEEL)
	rig.tube(root, place * Vector3(0, 0.2, 0), 0.09 * size, 0.13 * size, 6)
	rig.on(bone_, ball)
	var s := size
	Tools.lathe(rig, place * LowPoly.at(Vector3(0, -0.26, 0)), [Vector2(0.0, -0.02), Vector2(0.12, 0.0) * s, Vector2(0.14, 0.12) * s, Vector2(0.33, 0.24) * s, Vector2(0.37, 0.38) * s, Vector2(0.28, 0.54) * s, Vector2(0.12, 0.62) * s], 10)


## Adds a leg and its thigh. Returns its number, and a place on the foot: y along the shin, x away
## from the body.
static func leg(rig: Rig, side: float, along: float, joints: Array[Vector3], thigh: float) -> Array:
	# One at a time, as one moves a cupboard.
	var phase := fposmod((0.0 if along > 0.0 else 0.25) + (0.5 if side > 0.0 else 0.0), 1.0)
	var number := rig.leg(joints[0], joints[1], joints[2], phase, 0.4, 2)
	rig.on_leg(number, Rig.THIGH, Rig.COLD)
	Tools.sweep(rig, [joints[0] - Vector3(along, 0, side) * 0.1, joints[0].lerp(joints[1], 0.5) + Vector3(0, 0.10, 0), joints[1]], [Vector2(1.0, 1.05) * thigh, Vector2(0.9, 0.9) * thigh, Vector2(0.74, 0.8) * thigh], 8)
	var up := (joints[1] - joints[2]).normalized()
	var out := Vector3(along, 0, side)
	out = (out - up * out.dot(up)).normalized()
	return [number, Transform3D(Basis(out, up, out.cross(up)), joints[2])]


## A face around the z axis of `place`: each row has height, ridge, temple and half width.
## `left` is how much of its left half is still there.
static func face(rig: Rig, place: Transform3D, rows: Array, left := 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for s: Array in rows:
		rings.append(PackedVector3Array([
			place * Vector3(s[2] - 0.24, s[0], -s[3] * 0.9 * left), place * Vector3(s[2] if left > 0.9 else s[1] - 0.06, s[0], -s[3] * left), place * Vector3(s[1] - 0.07 * left, s[0], -s[3] * 0.38 * left), place * Vector3(s[1], s[0], 0),
			place * Vector3(s[1] - 0.07, s[0], s[3] * 0.38), place * Vector3(s[2], s[0], s[3]), place * Vector3(s[2] - 0.24, s[0], s[3] * 0.9),
		]))
	rig.loft(rings)


## The joints of the mortar: the mount that raises it, and the barrel that is thrown back.
## Returns the barrel, and its place: y points backwards, and 0 is the mouth.
static func mortar(rig: Rig, torso: int, shoulder: Vector3, root: Vector3, reach: float, lip: float, high: float, tilt := 20.0, size := 1.0) -> Array:
	rig.on(torso, Rig.COLD)
	Tools.sweep(rig, [shoulder, shoulder.lerp(root, 0.5) - Vector3(0, 0.12, 0), root - Vector3(0, 0.1, 0.48 * size)], [Vector2(0.38, 0.42) * size, Vector2(0.30, 0.32) * size, Vector2(0.26, 0.36) * size], 6, Vector3.RIGHT)
	rig.on(torso, Rig.BRASS)
	Tools.lathe(rig, LowPoly.at(root - Vector3(0, 0, lip * 0.73), Vector3(90, 0, 0)), [Vector2(0.0, 0.0), Vector2(0.38, 0.0) * size, Vector2(0.44, 0.06) * size, Vector2(0.44, 0.16) * size, Vector2(0.28, 0.22) * size, Vector2(0.28, 0.4) * size], 14)
	var mount := rig.bone(torso, root, { "charge": 0.20, "cast": Vector4(0.10, 0, 0, 0.25), "attack": 0.03, "late": 0.03, "jolt": -0.015 })
	rig.on(mount, Rig.COLD)
	var along := LowPoly.at(root, Vector3(0, 0, 90 + tilt))
	for side: float in [-1.0, 1.0]:
		Tools.sweep(rig, [along * Vector3(0.20, 1.15 * size, side * lip * 0.56), along * Vector3(0.24, 0.0, side * lip * 0.67), along * Vector3(0.22, -0.85 * size, side * lip * 0.73)], [Vector2(0.10, 0.17) * size, Vector2(0.13, 0.22) * size, Vector2(0.06, 0.10) * size], 4)
	Tools.sweep(rig, [along * Vector3(0.10, 0.35, -lip * 0.67), along * Vector3(lip * 0.69, 0.35, -lip * 0.4), along * Vector3(lip * 0.69, 0.35, lip * 0.4), along * Vector3(0.10, 0.35, lip * 0.67)], [Vector2(0.09, 0.17) * size], 4, along.basis.y)
	var barrel := rig.bone(mount, root, { "way": Vector3(cos(deg_to_rad(tilt)), sin(deg_to_rad(tilt)), 0), "pull": -0.45, "push": Vector4(-0.55, 0, 0, -0.66) })
	var place := along * LowPoly.at(Vector3(0, -reach, 0))
	rig.on(barrel, Rig.BRASS)
	Tools.lathe(rig, place, [Vector2(lip * 0.70, 0.24), Vector2(lip * 0.82, 0.05), Vector2(lip * 0.955, 0.0)], 20)
	rig.on(barrel, Rig.HOLE)
	Tools.lathe(rig, place, [Vector2(0.0, 1.80), Vector2(lip * 0.48, 1.75), Vector2(lip * 0.54, 0.60), Vector2(lip * 0.70, 0.24)], 20)
	rig.on(barrel, Rig.FIRE)
	Tools.lathe(rig, place, [Vector2(0.0, 1.72), Vector2(lip * 0.485, 1.68)], 16)
	return [barrel, place]


## A band of iron around a cast barrel or bell.
static func band(rig: Rig, place: Transform3D, lip: float, high: float, share: float, half: float, thick: float, sides := 20) -> void:
	var low := Toll._width_at(share - half / high) * lip
	var up := Toll._width_at(share + half / high) * lip
	var y := share * high
	Tools.lathe(rig, place, [Vector2(low - 0.02, y - half), Vector2(low + thick, y - half * 0.9), Vector2(up + thick, y + half * 0.9), Vector2(up - 0.02, y + half)], sides)


## A shell that stands on `place`.
static func shell(rig: Rig, bone_: int, place: Transform3D, radius: float, high: float, case_: float, tip: float, sides := 12) -> void:
	rig.on(bone_, case_)
	Tools.lathe(rig, place, [Vector2(radius, 0.0), Vector2(radius, high * 0.54)], sides)
	rig.on(bone_, Rig.COLD)
	Tools.lathe(rig, place, [Vector2(radius, high * 0.42), Vector2(radius * 1.12, high * 0.43), Vector2(radius * 1.12, high * 0.50), Vector2(radius, high * 0.51)], sides)
	rig.on(bone_, tip)
	Tools.lathe(rig, place, [Vector2(radius * 0.97, high * 0.53), Vector2(radius * 0.97, high * 0.63), Vector2(radius * 0.78, high * 0.80), Vector2(radius * 0.38, high * 0.95), Vector2(0.0, high)], sides)
