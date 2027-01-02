extends Rig
## Tools to sculpt Brood as an iron animal: bodies around a bent spine, and
## the plates, feathers and cloth that lie on them.
##
## Each corner also carries where it is on its plate, as CUSTOM0, so that the surface can follow
## the plate and not only the place in the model:
##   plate    along from 0 to 1, across from -1 to 1, 1 at the rim, 1 + a random share
##   feather  along from 0 to 1, across from -1 to 1, meters along, 2 + a random share
##   skin     meters along, around from 0 to 1, 0, 3
##   cloth    along from 0 to 1, across from -1 to 1, 0, 4
## All zeros for simple shapes.

## The paints of the game, and what they are on a beast.

const PLATE := STEEL

var dice := RandomNumberGenerator.new()


## A line through the middle of a body, with its width, and its height above and below.
class Spine:
	var points: PackedVector3Array
	var sizes: PackedVector3Array
	var ups: PackedVector3Array

	## `stations`: place, half width, height above, height below; and where up is, if it changes.
	func _init(stations: Array, up := Vector3.UP) -> void:
		for s: Array in stations:
			points.append(s[0])
			sizes.append(Vector3(s[1], s[2], s[3]))
			ups.append(s[4] if s.size() > 4 else up)

	func _mix(list: PackedVector3Array, t: float) -> Vector3:
		var last := list.size() - 1
		var x := clampf(t, 0.0, 1.0) * last
		var i := mini(int(x), last - 1)
		return list[i].cubic_interpolate(list[i + 1], list[maxi(i - 1, 0)], list[mini(i + 2, last)], x - i)

	## X along, Y up, Z to the right.
	func place(t: float) -> Transform3D:
		var along := (_mix(points, minf(t + 0.01, 1.0)) - _mix(points, maxf(t - 0.01, 0.0))).normalized()
		var side := along.cross(_mix(ups, t)).normalized()
		return Transform3D(Basis(along, side.cross(along), side), _mix(points, t))

	func size(t: float) -> Vector3:
		return _mix(sizes, t).max(Vector3.ZERO)

	## `angle` is 0 on top, a quarter turn at the right.
	func point(t: float, angle: float, lift := 0.0) -> Vector3:
		var s := size(t)
		var c := cos(angle)
		return place(t) * Vector3(0, c * ((s.y if c > 0.0 else s.z) + lift), sin(angle) * (s.x + lift))


func _init(scale := 1.0) -> void:
	super(scale)
	_tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	_tool.set_custom(0, Color(0, 0, 0, 0))
	dice.seed = 7


func _face(middle: Vector3, points: Array) -> void:
	_tool.set_custom(0, Color(0, 0, 0, 0))
	super(middle, points)


## A triangle that faces `out`, with its place on the plate for each corner.
func tri(out: Vector3, a: Vector3, b: Vector3, c: Vector3, da: Color, db: Color, dc: Color) -> void:
	a = frame * a
	b = frame * b
	c = frame * c
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	if normal.dot(out) > 0.0:
		var swap := b
		b = c
		c = swap
		var swap_data := db
		db = dc
		dc = swap_data
	else:
		normal = -normal
	_tool.set_normal(normal.normalized())
	_tool.set_uv(uv)
	_tool.set_color(color)
	for corner: Array in [[a, da], [b, db], [c, dc]]:
		_tool.set_uv2(_uv2_at(corner[0]))
		_tool.set_custom(0, corner[1])
		_tool.add_vertex(corner[0])


func quad(out: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3, da: Color, db: Color, dc: Color, dd: Color) -> void:
	tri(out, a, b, c, da, db, dc)
	tri(out, a, c, d, da, dc, dd)


## The skin of a spine from `t0` to `t1`.
func skin(s: Spine, rings := 12, sides := 10, t0 := 0.0, t1 := 1.0) -> void:
	var meters := 0.0
	var before := s.place(t0).origin
	var last: Array[Vector3] = []
	for r in rings + 1:
		var t := lerpf(t0, t1, r / float(rings))
		var middle := s.place(t).origin
		var step := middle.distance_to(before)
		var now: Array[Vector3] = []
		for i in sides:
			now.append(s.point(t, TAU * (i + 0.5) / sides))
		for i in sides:
			var j := (i + 1) % sides
			var va := i / float(sides)
			var vb := (i + 1) / float(sides)
			if r > 0:
				var out := (now[i] + now[j] + last[i] + last[j]) * 0.25 - (middle + before) * 0.5
				quad(out, last[i], last[j], now[j], now[i], Color(meters, va, 0, 3), Color(meters, vb, 0, 3), Color(meters + step, vb, 0, 3), Color(meters + step, va, 0, 3))
			if r == 0 or r == rings:
				var away := s.place(t).basis.x * (-1.0 if r == 0 else 1.0)
				var here := Color(meters, 0.5, 0, 3)
				tri(away, now[i], now[j], middle, here, here, here)
		meters += step
		before = middle
		last = now


## A bent limb, horn or root that is round. `up` must not point along it.
func limb(points: Array, radii: Array, sides := 7, rings := 8, up := Vector3.UP, flat := 1.0) -> Spine:
	var stations := []
	for i in points.size():
		stations.append([points[i], radii[i], radii[i] * flat, radii[i] * flat])
	var s := Spine.new(stations, up)
	skin(s, rings, sides)
	return s


## One plate: the corners of its root, its right side, its tip, its left side; then two points on
## its ridge. It faces `out`. Its back is left out where it lies on a body.
func leaf(p: Array, out: Vector3, thick: float, back := false) -> void:
	out = out.normalized()
	var seed_ := 1.0 + dice.randf() * 0.98
	var d := [Color(0, -1, 1, seed_), Color(0, 1, 1, seed_), Color(0.65, 1, 1, seed_), Color(1, 0, 1, seed_), Color(0.65, -1, 1, seed_), Color(0, 0, 0, seed_), Color(0.65, 0, 0, seed_)]
	quad(out, p[0], p[5], p[6], p[4], d[0], d[5], d[6], d[4])
	quad(out, p[5], p[1], p[2], p[6], d[5], d[1], d[2], d[6])
	tri(out, p[4], p[6], p[3], d[4], d[6], d[3])
	tri(out, p[6], p[2], p[3], d[6], d[2], d[3])
	if back:
		var low := -out * thick
		var inner := Color(0.45, 0, 0, seed_)
		quad(-out, p[0] + low, p[1] + low, p[2] + low, p[4] + low, inner, inner, inner, inner)
		tri(-out, p[4] + low, p[2] + low, p[3] + low, inner, inner, inner)
	var middle: Vector3 = (p[5] + p[6]) * 0.5
	for k in 4:
		var a: Vector3 = p[k + 1]
		var b: Vector3 = p[(k + 2) % 5]
		var away := (a + b) * 0.5 - middle
		quad(away - out * away.dot(out), a, b, b - out * thick, a - out * thick, d[k + 1], d[(k + 2) % 5], d[(k + 2) % 5], d[k + 1])


## A plate like a forged leaf, between a root and a tip. `face` is where it looks, `bow` how far
## its ridge stands out.
func shard(root: Vector3, tip: Vector3, width: float, face: Vector3, bow := 0.12, thick := 0.08, waist := 0.55) -> void:
	var along := tip - root
	var side := along.cross(face).normalized()
	var out := side.cross(along).normalized()
	var middle := root + along * waist
	leaf([root - side * width * 0.36, root + side * width * 0.36, middle + side * width * 0.5, tip, middle - side * width * 0.5, root + out * bow * 0.7, middle + out * bow], out, thick, true)


## A thick curved plate over a grid of points, rows from its root to its end. It faces away from
## `middle`. Its `back` is only there if one can see it.
func patch(rows: Array, middle: Vector3, thick: float, back := false) -> void:
	var seed_ := 1.0 + dice.randf() * 0.98
	var down := rows.size() - 1
	var wide: int = rows[0].size() - 1
	var mark := func(r: int, c: int) -> Color:
		return Color(r / float(down), c * 2.0 / wide - 1.0, 1.0 if r in [0, down] or c in [0, wide] else 0.0, seed_)
	for r in down:
		for c in wide:
			var a: Vector3 = rows[r][c]
			var b: Vector3 = rows[r][c + 1]
			var e: Vector3 = rows[r + 1][c + 1]
			var f: Vector3 = rows[r + 1][c]
			quad((a + b + e + f) * 0.25 - middle, a, b, e, f, mark.call(r, c), mark.call(r, c + 1), mark.call(r + 1, c + 1), mark.call(r + 1, c))
			if back:
				var low := (middle - (a + b + e + f) * 0.25).normalized() * thick
				var inner := Color(0.25, 0, 0, seed_)
				quad(low, a + low, b + low, e + low, f + low, inner, inner, inner, inner)
	var center: Vector3 = rows[down / 2][wide / 2]
	var rim: Array[Vector2i] = []
	for c in wide:
		rim.append(Vector2i(0, c))
	for r in down:
		rim.append(Vector2i(r, wide))
	for c in wide:
		rim.append(Vector2i(down, wide - c))
	for r in down:
		rim.append(Vector2i(down - r, 0))
	for i in rim.size():
		var a: Vector3 = rows[rim[i].x][rim[i].y]
		var j := rim[(i + 1) % rim.size()]
		var b: Vector3 = rows[j.x][j.y]
		var inner := (middle - a).normalized() * thick
		var data := Color(0.5, 1, 1, seed_)
		quad((a + b) * 0.5 - center, a, b, b + inner, a + inner, data, data, data, data)


## Cloth or web over a grid of points, seen from both sides.
func sheet(rows: Array) -> void:
	var down := rows.size() - 1
	var wide: int = rows[0].size() - 1
	for r in down:
		for c in wide:
			var ua := r / float(down)
			var ub := (r + 1) / float(down)
			var va := c * 2.0 / wide - 1.0
			var vb := (c + 1) * 2.0 / wide - 1.0
			var p: Array[Vector3] = [rows[r][c], rows[r][c + 1], rows[r + 1][c + 1], rows[r + 1][c]]
			var out := (p[1] - p[0]).cross(p[3] - p[0])
			for side: float in [-1.0, 1.0]:
				quad(out * side, p[0], p[1], p[2], p[3], Color(ua, va, 0, 4), Color(ua, vb, 0, 4), Color(ub, vb, 0, 4), Color(ub, va, 0, 4))


## A turned shape around the Y axis of `place`. `profile` has radius and height. With `inside`, its
## faces look at the axis.
func lathe(place: Transform3D, profile: Array, sides := 16, inside := false) -> void:
	var meters := 0.0
	for k in profile.size() - 1:
		var a: Vector2 = profile[k]
		var b: Vector2 = profile[k + 1]
		var next := meters + a.distance_to(b)
		for i in sides:
			var v0 := i / float(sides)
			var v1 := (i + 1) / float(sides)
			var d0 := Vector3(cos(v0 * TAU), 0, sin(v0 * TAU))
			var d1 := Vector3(cos(v1 * TAU), 0, sin(v1 * TAU))
			# Across the slope of the profile.
			var out := (d0 + d1) * 0.5 * (b.y - a.y) + Vector3.UP * (a.x - b.x)
			if inside:
				out = -out
			quad(place.basis * out, place * (d0 * a.x + Vector3(0, a.y, 0)), place * (d1 * a.x + Vector3(0, a.y, 0)), place * (d1 * b.x + Vector3(0, b.y, 0)), place * (d0 * b.x + Vector3(0, b.y, 0)),
				Color(meters, v0, 0, 3), Color(meters, v1, 0, 3), Color(next, v1, 0, 3), Color(next, v0, 0, 3))
		meters = next
