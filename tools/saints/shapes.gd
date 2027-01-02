extends RefCounted
## Tools to sculpt the saints: skins, rings, curves and plates.


static func quad(rig: Rig, a: Vector3, b: Vector3, c: Vector3, d: Vector3, behind: Vector3) -> void:
	var f := rig.frame
	rig._face(f * behind, [f * a, f * b, f * c])
	rig._face(f * behind, [f * a, f * c, f * d])


## A skin around the y axis of `place`, through points of radius and height. The outside is to the
## right of the way, so a profile that goes up, over an edge and down again makes a bowl.
static func lathe(rig: Rig, place: Transform3D, profile: Array[Vector2], sides := 12, from := 0.0, to := 1.0) -> void:
	for k in profile.size() - 1:
		var p := profile[k]
		var q := profile[k + 1]
		var out := Vector2(q.y - p.y, p.x - q.x).normalized() * 0.2
		for i in sides:
			var a := TAU * lerpf(from, to, (i + 0.5) / sides - (0.5 / sides if to - from < 1.0 else 0.0))
			var b := TAU * lerpf(from, to, (i + 1.5) / sides - (0.5 / sides if to - from < 1.0 else 0.0))
			var u := Vector3(cos(a), 0, sin(a))
			var v := Vector3(cos(b), 0, sin(b))
			var high := Vector3.UP
			var middle := (u + v) * 0.25 * (p.x + q.x) + high * (p.y + q.y) * 0.5
			quad(rig, place * (u * p.x + high * p.y), place * (v * p.x + high * p.y), place * (v * q.x + high * q.y), place * (u * q.x + high * q.y),
				place * (middle - (u + v).normalized() * out.x - high * out.y))


## A flat ring around the y axis of `place`.
static func annulus(rig: Rig, place: Transform3D, inner: float, outer: float, width: float, sides := 20) -> void:
	var h := width * 0.5
	lathe(rig, place, [Vector2(inner, -h), Vector2(outer, -h), Vector2(outer, h), Vector2(inner, h), Vector2(inner, -h)], sides)


## Points on a curve that `over` pulls at.
static func bow(from: Vector3, over: Vector3, to: Vector3, steps := 6) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in steps + 1:
		var t := i / float(steps)
		out.append(from.lerp(over, t).lerp(over.lerp(to, t), t))
	return out


## A smooth curve through all points.
static func spline(points: Array[Vector3], steps := 4) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in points.size() - 1:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, points.size() - 1)]
		for k in steps:
			out.append(points[i].cubic_interpolate(points[i + 1], before, after, k / float(steps)))
	out.append(points[-1])
	return out


## A skin along a curve. `sizes` are half widths across and along `side`, spread over the length.
static func sweep(rig: Rig, path: Array[Vector3], sizes: Array[Vector2], sides := 6, side := Vector3.BACK, closed := true) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var b := (side - along * side.dot(along)).normalized()
		var a := along.cross(b)
		var share := i / float(path.size() - 1) * (sizes.size() - 1)
		var k := mini(int(share), sizes.size() - 2)
		var size := sizes[k].lerp(sizes[k + 1], share - k) if sizes.size() > 1 else sizes[0]
		size *= sqrt(2.0) if sides == 4 else 1.0
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * (j + 0.5) / sides
			ring.append(path[i] + a * cos(angle) * size.x + b * sin(angle) * size.y)
		rings.append(ring)
	rig.loft(rings, closed)


## A plate with four free corners.
static func slab(rig: Rig, a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick: float, inset := 0.0) -> void:
	var n := (c - a).cross(d - b).normalized() * thick * 0.5
	var m := (a + b + c + d) * 0.25
	var lower := PackedVector3Array([a - n, b - n, c - n, d - n])
	var upper := PackedVector3Array()
	for p: Vector3 in [a, b, c, d]:
		upper.append(p.move_toward(m, inset) + n)
	rig.loft([lower, upper])


## The body of a ship. Each station has x, keel, half keel, bilge, half bilge, deck, half deck.
static func hull(rig: Rig, stations: Array, z := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for s: Array in stations:
		rings.append(PackedVector3Array([
			Vector3(s[0], s[1], z - s[2]), Vector3(s[0], s[3], z - s[4]), Vector3(s[0], s[5], z - s[6]),
			Vector3(s[0], s[5], z + s[6]), Vector3(s[0], s[3], z + s[4]), Vector3(s[0], s[1], z + s[2]),
		]))
	rig.loft(rings)
