extends RefCounted
## Shrike, the Impaler, as the tapping lance of the foundry: the rod that pierces the wall of the
## furnace. Needles and blades only. A torn cloak of lacquered blades falls from her bent back, and
## her thorns stand above it like a fan. She faces +X, and the lance is on her right.
## Her weapons are in `shrike.gd`.

const Shape := preload("res://tools/saints/shapes.gd")

## Ground bare, along everything that cuts. It draws her outline on dark ground.
const EDGE := Rig.BRASS
const DARK_STEEL := Rig.STEEL
## The metal of her victims.
const LOOT := Rig.RUST
const GILT := 14.0
## The cloak from the neck to the hem: height, middle, half its width, and how far it stands
## behind the middle.
const CLOAK: Array[Array] = [
	[5.52, 0.52, 0.28, 0.22], [5.58, 0.18, 0.72, 0.50], [5.28, -0.12, 1.12, 0.82], [4.55, -0.30, 1.26, 1.02],
	[3.60, -0.44, 1.34, 1.14], [2.40, -0.66, 1.62, 1.40], [0.90, -1.02, 1.95, 1.72],
]


## A blade along a path, with a ridge in its middle and edges of ground steel. `half` is spread
## over its length. From `edge` of its width on it is steel. If it hangs, `hangs` is from where to
## where.
static func leaf(rig: Rig, part: int, paint: float, path: Array[Vector3], half: Array[float], facing: Vector3, thick: float, edge := 0.80, hangs := Vector2.ZERO, rim := EDGE) -> void:
	var middle: Array[PackedVector3Array] = []
	var sides: Array = [[] as Array[PackedVector3Array], [] as Array[PackedVector3Array]]
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := along.cross(facing).normalized()
		var out := across.cross(along)
		var share := i / float(path.size() - 1) * (half.size() - 1)
		var k := mini(int(share), half.size() - 2)
		var wide := across * lerpf(half[k], half[k + 1], share - k)
		var at := path[i]
		var low := out * thick * 0.35
		middle.append(PackedVector3Array([at - wide * edge + low, at + out * thick, at + wide * edge + low, at + wide * edge - low, at - out * thick, at - wide * edge - low]))
		for side: int in [0, 1]:
			var way := wide * (side * 2.0 - 1.0)
			sides[side].append(PackedVector3Array([at + way * edge + low, at + way, at + way * edge - low]))
	rig.on(part, paint)
	if hangs != Vector2.ZERO:
		rig.hang(hangs.x, hangs.y)
	rig.loft(middle)
	if edge >= 1.0:
		return
	rig.on(part, rim)
	if hangs != Vector2.ZERO:
		rig.hang(hangs.x, hangs.y)
	for side: Array[PackedVector3Array] in sides:
		rig.loft(side, false)


static func needle(rig: Rig, part: int, paint: float, from: Vector3, to: Vector3, width: float) -> void:
	rig.on(part, paint)
	rig.beam(from, to, Vector2(width, width), Vector2.ZERO)


## A point of the cloak: `u` goes around from her left at -1 to her right at 1, `v` goes down.
static func _cloak_at(u: float, v: float, lift: float) -> Vector3:
	var share := clampf(v, 0.0, 1.0) * (CLOAK.size() - 1)
	var k := mini(int(share), CLOAK.size() - 2)
	var t := share - k
	var p: Array[float] = []
	for j in 4:
		p.append(lerpf(CLOAK[k][j], CLOAK[k + 1][j], t))
	# It closes around the neck. Further down it is open, so that one sees the legs.
	var angle := deg_to_rad(u * lerpf(112.0, 62.0, smoothstep(0.1, 0.8, v)) - 24.0 * v)
	return Vector3(p[1] - cos(angle) * (p[3] + lift), p[0] + lift * 0.7, sin(angle) * (p[2] + lift))


## The blade of a guillotine: a straight back from `a` to `b`, and a slanted edge from `d` to `c`.
static func chopper(rig: Rig, part: int, paint: float, a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick: float) -> void:
	var m := a.lerp(d, 0.82)
	var n := b.lerp(c, 0.84)
	rig.on(part, paint)
	Shape.slab(rig, a, b, n, m, thick)
	var out := (c - a).cross(d - b).normalized() * thick * 0.5
	# The heavy back that lets it fall, and two holes for its rope.
	rig.on(part, DARK_STEEL)
	rig.beam(a, b, Vector2(0.10, thick * 1.9), Vector2(1.0, 0.8))
	rig.on(part, Rig.HOLE)
	for share: float in [0.45, 0.68]:
		var at := a.lerp(b, share).lerp(m.lerp(n, share), 0.42)
		var turn := Basis(Quaternion(Vector3.UP, out.normalized()))
		rig.prism(Transform3D(turn, at - out * 1.06), 6, 0.055, 0.055, out.length() * 2.12)
	rig.on(part, EDGE)
	rig.loft([PackedVector3Array([m + out, d, m - out]), PackedVector3Array([n + out, c, n - out])])


## What she took from each of them. In `place`, y runs along the thorn.
static func _trophy(rig: Rig, thorn: int, i: int, place: Transform3D) -> void:
	rig.on(thorn, LOOT)
	match i:
		0:
			# The face of a tank, run through between the eyes. It still looks forward.
			var tilt := place * LowPoly.at(Vector3(0.06, 0, 0), Vector3(0, 0, 26))
			for side: float in [-1.0, 1.0]:
				rig.on(thorn, LOOT)
				Shape.slab(rig, tilt * Vector3(0.14, 0.46, 0), tilt * Vector3(-0.04, 0.58, side * 0.46), tilt * Vector3(-0.10, -0.02, side * 0.54), tilt * Vector3(0.16, -0.10, 0), 0.09)
				Shape.slab(rig, tilt * Vector3(0.16, -0.10, 0), tilt * Vector3(-0.10, -0.02, side * 0.54), tilt * Vector3(-0.02, -0.58, side * 0.20), tilt * Vector3(0.12, -0.70, 0), 0.09)
				rig.on(thorn, Rig.HOLE)
				Shape.slab(rig, tilt * Vector3(0.155, 0.10, side * 0.10), tilt * Vector3(0.055, 0.24, side * 0.38), tilt * Vector3(0.03, 0.13, side * 0.40), tilt * Vector3(0.145, 0.02, side * 0.12), 0.06)
		1:
			# A wheel.
			rig.gear(place * LowPoly.at(Vector3(0.05, -0.06, 0), Vector3(14, 0, 20)), 0.52, 0.13, 10)
			rig.on(thorn, DARK_STEEL)
			rig.hoop(place * LowPoly.at(Vector3(0.05, 0.08, 0), Vector3(14, 0, 20)), 0.28, Vector2(0.07, 0.07), 8)
		2:
			# A crown, broken open.
			rig.on(thorn, GILT)
			var tilt := place * LowPoly.at(Vector3(0.16, 0, 0), Vector3(0, 0, 24))
			for k in 8:
				var a := Vector3(cos(k * TAU / 10.0), 0, sin(k * TAU / 10.0)) * 0.34
				var b := Vector3(cos((k + 1) * TAU / 10.0), 0, sin((k + 1) * TAU / 10.0)) * 0.34
				rig.beam(tilt * a, tilt * b, Vector2(0.07, 0.15))
				rig.beam(tilt * a, tilt * (a * 1.18 + Vector3(0, 0.34 + 0.12 * (k % 2), 0)), Vector2(0.09, 0.09), Vector2.ZERO)
		3:
			# A plate torn off a wall, and the chain that held it.
			var tilt := place * LowPoly.at(Vector3(0.10, 0, 0), Vector3(16, 0, 28))
			Shape.slab(rig, tilt * Vector3(-0.50, 0, -0.34), tilt * Vector3(0.46, 0.04, -0.40), tilt * Vector3(0.34, 0, 0.30), tilt * Vector3(-0.30, 0, 0.44), 0.09, 0.05)
			Shape.slab(rig, tilt * Vector3(0.46, 0.04, -0.40), tilt * Vector3(0.82, 0.30, -0.22), tilt * Vector3(0.62, 0.22, 0.02), tilt * Vector3(0.34, 0, 0.30), 0.07)
			rig.on(thorn, DARK_STEEL)
			rig.chain(place * Vector3(0.36, 0.05, 0), place * Vector3(0.36, 0.05, 0) - Vector3(0, 1.15, 0), 0.19)
		4:
			# Links of a track, hung over the thorn like a ribbon.
			for k in 6:
				var turn := -60.0 + k * 34.0
				var bow := Vector3(sin(deg_to_rad(turn)) * 0.42, cos(deg_to_rad(turn)) * 0.34 - 0.30, 0)
				var link := place * LowPoly.at(bow, Vector3(0, 0, -turn))
				rig.on(thorn, LOOT)
				rig.box(link, Vector3(0.19, 0.08, 0.50))
				rig.on(thorn, DARK_STEEL)
				rig.beam(link * Vector3(0, 0.03, 0), link * Vector3(0, 0.20, 0), Vector2(0.13, 0.09), Vector2(0.3, 1.0))
		5:
			# The rim of a wheel, broken, that swings on its chain.
			rig.on(thorn, DARK_STEEL)
			var end := place.origin - Vector3(0, 0.62, 0)
			rig.chain(place.origin, end, 0.17)
			rig.on(thorn, LOOT)
			Shape.lathe(rig, LowPoly.at(end - Vector3(0, 0.34, 0), Vector3(0, 30, 90)), [Vector2(0.32, -0.08), Vector2(0.46, -0.08), Vector2(0.46, 0.08), Vector2(0.32, 0.08), Vector2(0.32, -0.08)] as Array[Vector2], 10, -0.06, 0.78)
