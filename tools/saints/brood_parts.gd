extends RefCounted
## Brood, the Machine Mother, as the mould shop of the foundry. At first sight she is a spider
## wasp of iron; at second sight her abdomen is a row of casting moulds that arches over her back.
## Each segment is a flask in two halves: a lid at each side, hinged at the back, held by clamps.
## In some of them a child cools. A runner along the ridge feeds them all, and the spout at the
## end lays what is done.
##
## Her arms are in `brood_front.gd`, the tools in `hide.gd`.

const Beast := preload("res://tools/saints/hide.gd")

const SIDES: Array[float] = [-1.0, 1.0]
## Where one mould ends and the next begins, from the spout to the waist.
const CUTS: Array[float] = [0.13, 0.285, 0.435, 0.58, 0.725, 0.87]


## A band around the abdomen, from `low` below its surface to `high` above it.
static func _collar(b: Beast, spine: Beast.Spine, t: float, width: float, low: float, high: float, sides := 16) -> void:
	var place := spine.place(t)
	var along := place.basis.x * width * 0.5
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var p := spine.point(t, a0, high)
		var q := spine.point(t, a1, high)
		var r := spine.point(t, a1, low)
		var s := spine.point(t, a0, low)
		var out := (p + q) * 0.5 - place.origin
		var none := Color(0, 0, 0, 0)
		b.quad(out, p - along, q - along, q + along, p + along, none, none, none, none)
		b.quad(along, p + along, q + along, r + along, s + along, none, none, none, none)
		b.quad(-along, p - along, q - along, r - along, s - along, none, none, none, none)


## Here the melt is poured in.
static func _cup(b: Beast, ring: int, spine: Beast.Spine, t: float, size: float) -> void:
	var place := spine.place(t)
	var out := -place.basis.y
	var root := spine.point(t, PI, 0.12)
	var stand := Transform3D(Basis(place.basis.x, out, place.basis.x.cross(out)), root)
	b.on(ring, Beast.COLD)
	b.lathe(stand, [Vector2(size * 0.75, 0), Vector2(size * 0.55, size * 0.7), Vector2(size * 1.05, size * 2.0)], 8)
	b.on(ring, Beast.BRASS)
	b.lathe(stand, [Vector2(size * 1.05, size * 1.9), Vector2(size * 1.16, size * 2.0), Vector2(size * 1.10, size * 2.25), Vector2(size * 0.85, size * 2.25), Vector2(size * 0.7, size * 1.9)], 8)
	b.on(ring, Beast.MELT)
	b.lathe(stand, [Vector2(size * 0.80, size * 1.98), Vector2(0, size * 1.90)], 8)


## She lays through this: a tap hole with hot metal in it, between two hooks that guide the thread.
static func _spout(b: Beast, ring: int, spine: Beast.Spine) -> void:
	b.on(ring, Beast.COLD)
	b.skin(spine, 4, 10, 0.02, CUTS[0] + 0.01)
	var start := spine.place(0.05).origin
	var along := (spine.place(0.0).origin - start).normalized()
	along = (along + Vector3(0.25, -0.35, 0)).normalized()
	var place := Transform3D(Basis(along.cross(Vector3.BACK), along, Vector3.BACK), start)
	b.lathe(place, [Vector2(0.28, 0), Vector2(0.30, 0.25), Vector2(0.19, 0.50), Vector2(0.17, 0.80)], 10)
	b.on(ring, Beast.BRASS)
	for at: Vector2 in [Vector2(0.33, 0.14), Vector2(0.22, 0.74)]:
		b.lathe(place, [Vector2(at.x - 0.06, at.y), Vector2(at.x, at.y), Vector2(at.x, at.y + 0.10), Vector2(at.x - 0.08, at.y + 0.10)], 10)
	b.on(ring, Beast.EMBER)
	b.lathe(place, [Vector2(0.14, 0.78), Vector2(0.11, 0.95), Vector2(0.0, 1.25)], 7)
	for side in SIDES:
		b.on(ring, Beast.COLD)
		b.limb([place * Vector3(0, 0.10, side * 0.26), place * Vector3(-0.10, 0.60, side * 0.50), place * Vector3(0.0, 1.10, side * 0.44), place * Vector3(0.10, 1.50, side * 0.16)], [0.12, 0.10, 0.07, 0.0], 5, 7, Vector3.BACK)


## The low frame that all eight legs are bolted to, under a shield of two halves.
static func _thorax(b: Beast, body: int) -> void:
	var spine := trunk()
	b.on(body, Beast.COLD)
	b.skin(spine, 6, 8, 0.0, 0.56)
	for k in 3:
		var from: float = [0.40, 0.27, 0.15][k]
		for side in SIDES:
			var rows := []
			for r in 4:
				var row := PackedVector3Array()
				for c in 4:
					var v := c / 3.0
					row.append(spine.point(from - r / 3.0 * 0.15 + 0.05 * v * r / 3.0, side * lerpf(0.07, 1.25, v), 0.05 + 0.045 * r + 0.05 * sin(v * PI)))
				rows.append(row)
			b.on(body, Beast.BURNT if side < 0.0 and k == 1 else Beast.TEAM)
			b.patch(rows, spine.place(from - 0.08).origin, 0.08)
		b.on(body, Beast.STEEL)
		var nail := spine.point(from - 0.11, 0.0, 0.10)
		b.beam(nail, nail + Vector3(-0.22, 0.48, 0), Vector2(0.15, 0.13), Vector2.ZERO)
	# Chains with hooks, for the moulds that are still to come.
	b.on(body, Beast.STEEL)
	for side in SIDES:
		for x: float in [-0.1 + side * 0.3]:
			b.hang(2.2, 1.0)
			b.chain(Vector3(x, 2.20, side * 0.42), Vector3(x, 1.45, side * 0.42), 0.17)
			b.beam(Vector3(x, 1.50, side * 0.42), Vector3(x + 0.04, 1.18, side * 0.42), Vector2(0.11, 0.11))
			b.beam(Vector3(x + 0.04, 1.20, side * 0.42), Vector3(x - 0.20, 1.34, side * 0.42), Vector2(0.10, 0.10), Vector2.ZERO)


## From the waist through the body and up into the neck.
static func trunk() -> Beast.Spine:
	return Beast.Spine.new([
		[Vector3(-0.95, 2.56, 0), 0.24, 0.20, 0.22], [Vector3(-0.45, 2.56, 0), 0.58, 0.36, 0.42], [Vector3(0.20, 2.60, 0), 0.72, 0.42, 0.46], [Vector3(0.80, 2.80, 0), 0.52, 0.36, 0.40, Vector3(-0.5, 1, 0)],
		[Vector3(1.12, 3.35, 0), 0.34, 0.28, 0.28, Vector3(-1, 0.3, 0)], [Vector3(1.18, 4.05, 0), 0.34, 0.28, 0.26, Vector3(-1, 0.1, 0)], [Vector3(1.45, 4.70, 0), 0.24, 0.22, 0.22, Vector3(-1, 0.5, 0)], [Vector3(1.80, 5.05, 0), 0.20, 0.20, 0.20, Vector3(-0.7, 1, 0)],
	])
