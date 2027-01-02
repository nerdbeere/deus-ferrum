extends "res://tools/saints/hide.gd"
## Parts for Brood, with the anatomy that `brood_parts.gd` describes: an
## abdomen of casting moulds on a bent spine, eight thin legs, a mask with one slit.

const Beast := preload("res://tools/saints/hide.gd")
const Front := preload("res://tools/saints/brood_front.gd")

const UP := Vector3.UP
const AHEAD := Vector3.RIGHT
const SIDES: Array[float] = [-1.0, 1.0]

var _base := Transform3D.IDENTITY
var _shift := Transform3D.IDENTITY


func _init(scale := 1.0) -> void:
	super(scale)
	_base = frame


## Everything that follows is built at another place, joints too. So a whole arm or head can move.
func put(shift := Transform3D.IDENTITY) -> void:
	_shift = shift
	frame = _base * shift


func bone(parent: int, pivot: Vector3, moves := {}) -> int:
	var turned := moves.duplicate()
	var turn := _shift.basis.orthonormalized()
	turned.axis = turn * (moves.get("axis", Vector3.BACK) as Vector3)
	turned.way = turn * (moves.get("way", Vector3.UP) as Vector3)
	return super(parent, _shift * pivot / _shift.basis.get_scale().x, turned)


func hang(from: float, to: float) -> void:
	var big := _shift.basis.get_scale().x
	super(from + _shift.origin.y / big, to + _shift.origin.y / big)


## `stations`: place, half width, height to the inside of the arch, height to its ridge.
static func arch(stations: Array, hub: Vector3) -> Beast.Spine:
	var list := []
	for s: Array in stations:
		list.append([s[0], s[1], s[2], s[3], (hub - s[0]).normalized()])
	return Beast.Spine.new(list)


## The joints of the moulds. All turn around the waist, the last one the most.
static func rings(b: Beast, body: int, waist: Vector3, count: int, bend := 1.0) -> Array[int]:
	var out: Array[int] = []
	for i in count:
		var far := (count - i) / float(count)
		out.append(b.bone(body, waist, {
			"axis": Vector3(0.1, 0.45, 1), "walk": 0.035 * far * bend, "idle": 0.018 * far * bend, "rate": 1.2, "attack": 0.05 * far * bend,
			"cast": Vector4(0.05, -0.20, -0.05, -0.10) * far * bend, "late": 0.10 * far, "loose": 0.15, "brace": 0.05 * far * bend, "jolt": 0.006 * far,
		}))
	return out


## How far a plate stands out between two flanges. The smaller `round_`, the harder its shoulders.
static func swell(share: float, high: float, round_ := 0.75) -> float:
	return high * pow(sin(clampf(share, 0.0, 1.0) * PI), round_)


## A curved plate around the spine from `t0` to `t1`, and from angle `a0` to `a1`. `look`: lift,
## swell, round, rows, columns, thick; hinge and turn if it is a lid.
static func shell(b: Beast, spine: Beast.Spine, t0: float, t1: float, a0: float, a1: float, look := {}) -> void:
	var down: int = look.get("rows", 4)
	var wide: int = look.get("columns", 6)
	var hinge: Vector3 = look.get("hinge", Vector3.ZERO)
	var turn: float = look.get("turn", 0.0)
	var middle := spine.place((t0 + t1) * 0.5)
	var open := Basis(middle.basis.x, turn)
	var rows := []
	for r in down + 1:
		var row := PackedVector3Array()
		for c in wide + 1:
			var p := spine.point(lerpf(t0, t1, r / float(down)), lerpf(a0, a1, c / float(wide)), look.get("lift", 0.0) + swell(r / float(down), look.get("swell", 0.27), look.get("round", 0.75)))
			row.append(hinge + open * (p - hinge))
		rows.append(row)
	b.patch(rows, hinge + open * (middle.origin - hinge), look.get("thick", 0.10), look.has("hinge"))


## What one sees in an open mould.
static func core(b: Beast, bone_: int, spine: Beast.Spine, t0: float, t1: float, share := 0.74) -> void:
	var inner := Beast.Spine.new([])
	inner.points = spine.points
	inner.ups = spine.ups
	for size in spine.sizes:
		inner.sizes.append(size * share)
	b.on(bone_, Beast.RUST)
	b.skin(inner, 3, 10, t0, t1)


## One lid at a side of a mould, with a joint if `opens` is not zero. `look`: from and to are its
## angles, paint, straps (only their ends if `strap` is 0), and all of `shell`. Returns its joint.
static func lid(b: Beast, ring_: int, spine: Beast.Spine, t0: float, t1: float, side: float, ajar: float, opens: Vector4, look := {}) -> int:
	var from: float = look.get("from", 0.70)
	var to: float = look.get("to", 2.62)
	var mid := (t0 + t1) * 0.5
	var along := spine.place(mid).basis.x
	var hinge := spine.point(mid, side * to, 0.10)
	var joint_ := ring_
	if opens != Vector4.ZERO:
		joint_ = b.bone(ring_, hinge, {
			"axis": along, "cast": opens * side, "idle": side * (0.05 if ajar > 0.0 else 0.0), "rate": 1.3, "charge": side * 0.16, "attack": side * 0.03,
			"late": 0.03, "loose": 0.25, "jolt": side * 0.03, "brace": side * 0.10,
		})
	b.on(joint_, look.get("paint", Beast.TEAM))
	var plate_ := look.duplicate()
	plate_.hinge = hinge
	plate_.turn = ajar * side
	plate_.lift = look.get("lift", 0.03)
	shell(b, spine, t0, t1, side * from, side * to, plate_)
	var turn := Basis(along, ajar * side)
	var half: float = look.get("strap", 0.07)
	var high: float = look.get("swell", 0.27)
	for share: float in look.get("straps", []):
		var t := lerpf(t0, t1, share)
		var band := []
		for k in 5:
			var row := PackedVector3Array()
			for edge: float in [-half, 0.0, half]:
				row.append(hinge + turn * (spine.point(t, side * lerpf(to, from, k / 4.0), 0.10 + swell(share, high, look.get("round", 0.75))) + along * edge - hinge))
			band.append(row)
		if half > 0.0:
			b.on(joint_, look.get("strap_paint", Beast.COLD))
			b.patch(band, hinge + turn * (spine.place(t).origin - hinge), 0.12)
		b.on(joint_, Beast.STEEL)
		var ear: Vector3 = band[4][1]
		var nail := turn * (spine.point(t, side * from, 1.0) - spine.point(t, side * from)).normalized()
		b.beam(ear - nail * 0.05, ear + nail * 0.34, Vector2(0.18, 0.18), Vector2(0.45, 0.45))
		b.on(ring_, Beast.STEEL)
		var knuckle := spine.point(t, side * (to + 0.02), 0.14)
		b.tube(knuckle - along * maxf(half * 2.2, 0.20), knuckle + along * maxf(half * 2.2, 0.20), 0.11, -1.0, 6)
	return joint_


## Where a child lies in its mould, its nose along the spine.
static func nest(spine: Beast.Spine, t: float, side: float, lift := -0.16) -> Transform3D:
	return Transform3D(spine.place(t).basis * Basis(AHEAD, side * 1.35), spine.point(t, side * 1.40, lift))


## A child that flies out with the abilities for which `goes` is not zero.
static func flier(b: Beast, parent: int, place: Transform3D, goes: Vector4, late := 0.0) -> int:
	return b.bone(parent, place.origin, { "way": place.basis.y + Vector3(0.5, 0.9, 0), "push": goes, "axis": place.basis.x, "late": late, "loose": 0.1 })


static func bed(b: Beast, bone_: int, place: Transform3D, size := 1.0) -> void:
	b.on(bone_, Beast.MELT)
	b.limb([place * Vector3(-0.50 * size, -0.14, 0), place * Vector3(0, -0.14, 0), place * Vector3(0.50 * size, -0.14, 0)], [0.06 * size, 0.24 * size, 0.06 * size], 7, 5, place.basis.y)


## The gutter on the ridge, with melt in it.
static func runner(b: Beast, bone_: int, spine: Beast.Spine, t0: float, t1: float, high: float, width := 0.07, round_ := 0.75) -> void:
	for side: float in [-1.0, 0.0, 1.0]:
		b.on(bone_, Beast.MELT if side == 0.0 else Beast.COLD)
		var wide := width if side == 0.0 else width * 1.3
		var path := []
		for k in 5:
			path.append(spine.point(lerpf(t0, t1, k * 0.25), PI - side * 0.16, 0.08 + swell(k * 0.25, high, round_)))
		b.limb(path, [wide, wide, wide, wide, wide], 4, 6, Vector3.BACK)


## Upper part of a leg and its joint. Returns the direction in which it reaches, without height.
static func thigh(b: Beast, leg_: int, hip: Vector3, knee: Vector3, look: Dictionary) -> Vector3:
	var out := Vector3(knee.x - hip.x, 0, knee.z - hip.z).normalized()
	var thick: float = look.get("thick", 0.20)
	b.on_leg(leg_, Beast.THIGH, Beast.COLD)
	b.limb([hip - out * 0.12, hip.lerp(knee, 0.22) + out * 0.16, hip.lerp(knee, 0.62) + out * 0.07, knee], [thick, thick, thick * 0.65, thick * 0.65], 6, 5, out.cross(UP))
	b.on_leg(leg_, Beast.THIGH, look.get("paint", Beast.IRON))
	b.shard(hip.lerp(knee, 0.10) + out * (thick + 0.08), hip.lerp(knee, look.get("reach", 0.80)) + out * thick, look.get("blade", 0.36), out + UP * 0.3, 0.14, 0.10, 0.40)
	b.on_leg(leg_, Beast.THIGH, look.get("nail_paint", Beast.STEEL))
	var nail: float = look.get("nail", 0.62)
	if nail > 0.0:
		b.beam(knee - UP * 0.1, knee + (knee - hip).normalized() * nail + out * 0.10, Vector2.ONE * thick, Vector2.ZERO)
	b.on_leg(leg_, Beast.SHIN, look.get("joint", Beast.STEEL))
	var pin := out.cross(UP)
	b.tube(knee - pin * thick * 0.95, knee + pin * thick * 0.95, thick * 0.85, -1.0, 8)
	return out


static func shin(b: Beast, leg_: int, knee: Vector3, foot: Vector3, out: Vector3, look: Dictionary) -> void:
	var thick: float = look.get("thick", 0.20)
	var pin := out.cross(UP)
	b.on_leg(leg_, Beast.SHIN, Beast.COLD)
	b.limb([knee, knee.lerp(foot, 0.25) + out * 0.20, knee.lerp(foot, 0.65) + out * 0.14, foot], [thick * 0.65, thick * 0.65, thick * 0.42, thick * 0.38], 6, 6, pin)
	b.on_leg(leg_, Beast.SHIN, look.get("paint", Beast.IRON))
	b.shard(knee + out * 0.14, knee.lerp(foot, look.get("shin_reach", 0.58)) + out * 0.24, look.get("shin_blade", 0.32), out, 0.14, 0.10, 0.30)
	b.on_leg(leg_, Beast.SHIN, Beast.STEEL)
	for share: float in look.get("thorns", []):
		var at := knee.lerp(foot, share) + out * 0.16
		b.beam(at, at + out * 0.32 - UP * 0.10, Vector2(0.09, 0.09), Vector2.ZERO)
	b.on_leg(leg_, Beast.FOOT, look.get("joint", Beast.STEEL))
	b.tube(foot + UP * 0.10, foot - UP * 0.06, thick * 0.6, -1.0, 7)
	b.on_leg(leg_, Beast.FOOT, Beast.POLISHED)
	var tip: float = look.get("tip", 0.09)
	b.limb([foot, foot - UP * foot.y * 0.5 + out * 0.07, Vector3(foot.x, 0, foot.z) + out * 0.03], [tip, tip * 0.9, 0.0], 6, 3, pin)


## The face of a mask: half widths from brow to chin, and its ridge in three points.
class Face:
	var wide: Array
	var ridge: Array
	## How far the cheeks go back.
	var deep := 0.55

	func _init(wide_: Array, ridge_: Array, deep_ := 0.55) -> void:
		wide = wide_
		ridge = ridge_
		deep = deep_

	func point(down: float, v: float, lift := 0.0) -> Vector3:
		var last := wide.size() - 1
		var x := clampf(down, 0.0, 1.0) * last
		var k := mini(int(x), last - 1)
		var half := lerpf(wide[k], wide[k + 1], x - k)
		var at: Vector3 = ridge[0].lerp(ridge[1], smoothstep(0.0, 1.0, down * 1.5)).lerp(ridge[2], pow(maxf(down, 0.0), 1.6))
		return at + Vector3(0.9, 0.35, 0).normalized() * lift + Vector3(-deep * absf(v) - 0.2 * v * v, -0.05 * absf(v), v * half)

	## Rows for `patch`. `slant` lifts the outer ends of the upper and of the lower edge.
	func plate(from: float, to: float, rows_: int, columns: int, lift: float, slant := Vector2.ZERO, v0 := -1.0, v1 := 1.0) -> Array:
		var rows := []
		for r in rows_ + 1:
			var share := r / float(rows_)
			var row := PackedVector3Array()
			for c in columns + 1:
				var v := lerpf(v0, v1, c / float(columns))
				row.append(point(lerpf(from, to, share) - lerpf(slant.x, slant.y, share) * absf(v), v, lift))
			rows.append(row)
		return rows


## Brow, slit and lower face. The slit is a real gap with the fire behind it.
static func mask(b: Beast, bone_: int, face: Face, middle: Vector3, thick := 0.13) -> void:
	b.on(bone_, Beast.GLOW)
	b.patch(face.plate(0.375, 0.46, 1, 6, -0.05, Vector2(0.08, 0.08)), middle, 0.05)
	b.on(bone_, Beast.COLD)
	b.patch(face.plate(0.0, 0.405, 4, 6, 0.10, Vector2(0.0, 0.08)), middle, thick)
	b.patch(face.plate(0.43, 1.0, 5, 6, 0.0, Vector2(0.08, 0.0)), middle, thick)


static func head_bone(b: Beast, chest: int, pivot: Vector3) -> int:
	return b.bone(chest, pivot, { "axis": Vector3(0, 0.3, 1), "idle": 0.04, "rate": 0.7, "attack": -0.08, "walk": 0.02, "cast": Vector4(0.10, -0.25, -0.15, 0.25), "late": 0.03, "loose": 0.15, "jolt": -0.01 })


static func chest_bone(b: Beast, body: int, pivot: Vector3) -> int:
	return b.bone(body, pivot, { "aims": true, "idle": 0.018, "rate": 0.9, "walk": 0.02, "attack": 0.06, "cast": Vector4(0.14, -0.22, -0.16, 0.20), "late": 0.02, "loose": 0.12, "brace": -0.05 })


static func body_bone(b: Beast, pivot: Vector3) -> int:
	return b.bone(0, pivot, { "cast": Vector4(0.06, -0.05, -0.06, 0.13), "push": Vector4(0.10, -0.30, -0.10, 0.30), "attack": 0.02, "idle": 0.008, "pump": 0.035, "rate": 1.2 })


## The tongs below her mask, from `root` at each side.
static func mandibles(b: Beast, head: int, root: Vector3, bend: Vector3, tip: Vector3, thick := 0.12) -> void:
	for side in SIDES:
		var s := Vector3(1, 1, side)
		var jaw := b.bone(head, root * s, { "axis": Vector3(0, 1, 0.3 * side), "idle": 0.05 * side, "rate": 1.5, "attack": 0.20 * side, "cast": Vector4(-0.3, 0.2, -0.45, -0.5) * side, "late": 0.04, "loose": 0.3 })
		b.on(jaw, Beast.STEEL)
		b.limb([root * s, root.lerp(bend, 0.6) * s + Vector3(0.05, 0.05, side * 0.06), bend * s, tip * s], [thick, thick, thick * 0.8, 0.02], 6, 7, AHEAD)


## She holds the child at her left, steeply, in a mould with its lid ajar. Its rim is dark iron,
## and nothing of it lies level below her mask, where it would look like a mouth.
static func cradle(b: Beast, chest: int) -> void:
	var arms := b.bone(chest, Vector3(1.5, 3.95, 0), { "idle": 0.03, "rate": 0.8, "walk": 0.02, "attack": -0.05, "cast": Vector4(0.18, 0.15, 0.25, 0.30), "late": 0.04, "loose": 0.15, "jolt": -0.012 })
	var up := Vector3(0.22, 1.0, -0.62).normalized()
	var ahead := Vector3(1, 0, 0.35)
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var place := Transform3D(Basis(up, ahead, up.cross(ahead)), Vector3(2.90, 2.50, -0.42))
	# The half that holds it, and the lid that stands ajar. Angles go around its length.
	for part: Array in [[Beast.IRON, -1.65, 1.65, 6, 0.0], [Beast.TEAM, 1.72, 2.75, 3, 0.05]]:
		var rows := []
		for r in 7:
			var x := r / 3.0 - 1.0
			var wide := pow(maxf(1.0 - 0.92 * x * x, 0.0), 0.5)
			var row := PackedVector3Array()
			for c: int in part[3] + 1:
				var angle := lerpf(part[1], part[2], c / float(part[3]))
				row.append(place * Vector3(x * 0.92, -cos(angle) * (0.42 + part[4]) * wide, sin(angle) * (0.42 + part[4]) * wide))
			rows.append(row)
		b.on(arms, part[0])
		b.patch(rows, place.origin, 0.07, true)
	b.on(arms, Beast.COLD)
	for x: float in [-0.42, 0.42]:
		for c in 4:
			var a := lerpf(-1.7, 2.7, c / 4.0)
			var e := lerpf(-1.7, 2.7, (c + 1) / 4.0)
			b.beam(place * Vector3(x, -cos(a) * 0.47, sin(a) * 0.47), place * Vector3(x, -cos(e) * 0.47, sin(e) * 0.47), Vector2(0.09, 0.13))
	b.on(arms, Beast.MELT)
	b.limb([place * Vector3(-0.60, -0.16, 0), place * Vector3(0, -0.20, 0), place * Vector3(0.60, -0.16, 0)], [0.05, 0.18, 0.05], 7, 5, place.basis.y)
	Front.child(b, arms, place * Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0.06, 0.02, 0)))
	# One hand carries it from below, the other lies on its side.
	for side in SIDES:
		var wrist := place * (Vector3(-0.72, -0.30, 0.20) if side > 0.0 else Vector3(0.30, -0.35, -0.42))
		var elbow := Vector3(2.05, 3.05, side * 1.12)
		b.on(arms, Beast.COLD)
		b.limb([Vector3(1.45, 3.98, side * 0.32), Vector3(1.80, 3.75, side * 0.85), elbow], [0.10, 0.13, 0.10], 6, 5)
		b.limb([elbow, elbow.lerp(wrist, 0.5) + Vector3(0.05, -0.05, 0), wrist], [0.10, 0.11, 0.07], 6, 4, AHEAD)
		b.on(arms, Beast.STEEL)
		b.joint(elbow, 0.12, 0.22)
		for x: float in [-0.13, 0.13]:
			var hold := place * (Vector3(-0.70 + x, 0.25, 0.42) if side > 0.0 else Vector3(0.28 + x, 0.20, -0.50))
			b.limb([wrist, (wrist + hold) * 0.5 + (hold - place.origin).normalized() * 0.14, hold], [0.07, 0.06, 0.02], 5, 5, AHEAD)
