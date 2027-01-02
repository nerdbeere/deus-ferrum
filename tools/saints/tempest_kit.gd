extends RefCounted
## Parts of TEMPEST that `tempest_parts.gd` does not have.

const T := preload("res://tools/saints/tempest_parts.gd")

const Form := T.Form


## A rig whose joints move with `frame`, so that a part can be built in another place, tilted or
## larger, without knowing of it.
class Placed extends Rig:
	func _init(scale: float, lift: float) -> void:
		super(scale)
		frame.origin.y = lift * scale

	func bone(parent: int, pivot: Vector3, moves := {}) -> int:
		var turned := moves.duplicate()
		var turn := frame.basis.orthonormalized()
		turned.axis = turn * moves.get("axis", Vector3.BACK)
		turned.way = turn * moves.get("way", Vector3.UP)
		return super(parent, frame * pivot / frame.basis.get_scale().x, turned)

	func hang(from: float, to: float) -> void:
		var size := frame.basis.get_scale().x
		super(from + frame.origin.y / size, to + frame.origin.y / size)


## The body, and on it what turns with the weapon. Returns the second one.
static func stand(rig: Rig, height: float) -> int:
	rig.gait = Vector4(1.1, 0.6, 0.0, 0.0)
	rig.hover = 0.17
	rig.weight = Vector4(0.14, 0.06, 0.20, 0.12)
	rig.temper = Vector4(0.06, 0.9, 0.22, 0.24)
	var body := rig.bone(0, Vector3(0, height, 0), { "cast": Vector4(0.14, 0.06, -0.34, 0.12), "push": Vector4(0, 0.25, 0.1, 0.55), "attack": 0.04, "idle": 0.035, "rate": 1.9 })
	return rig.bone(body, Vector3(0, height, 0), { "axis": Vector3(0.1, 1, 0), "aims": true, "cast": Vector4(-0.3, 0, 0, 0), "attack": -0.08, "idle": 0.03, "rate": 6.1, "late": 0.01, "loose": 0.1 })


static func scaled(size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), Vector3.ZERO)


## A place on a slope: its y axis leans outward by `lean` degrees in the direction `degrees`.
static func leaning(foot: Vector3, degrees: float, lean: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(T._out(degrees)).normalized(), deg_to_rad(lean)), foot)


## How the electrodes move: they plunge down and shoot up, as in the furnace.
static func plunge(way: Vector3) -> Dictionary:
	return { "way": way, "push": Vector4(-0.30, 0.20, -0.35, 0.45), "pull": -0.16, "rise": 0.22, "loose": 0.2 }


## One electrode with its socket. Returns its hot end.
static func electrode(rig: Rig, torso: int, place: Transform3D, size: Vector3, bells: int, turns: int, sides: int, rate: float) -> Vector3:
	var way := place.basis.y
	place = place * scaled(size)
	rig.on(torso, Rig.COLD)
	Form.lathe(rig, place, [Vector2(0.54, -0.20), Vector2(0.58, 0.20), Vector2(0.46, 0.34), Vector2(0.20, 0.34)], sides)
	var moves := plunge(way)
	moves.pump = 0.035
	moves.rate = rate
	var rod := rig.bone(torso, place.origin, moves)
	rig.on(rod, T.PALE)
	T._insulator(rig, place * LowPoly.at(Vector3(0, 0.20, 0)), 0.45, 0.60, bells, sides)
	rig.on(rod, Rig.BRASS)
	T._winding(rig, place * LowPoly.at(Vector3(0, 0.80, 0)), 0.48, 0.84, turns, sides)
	rig.on(rod, Rig.STEEL)
	Form.lathe(rig, place, [Vector2(0.30, 1.62), Vector2(0.39, 1.66), Vector2(0.39, 1.78), Vector2(0.24, 1.84)], sides)
	rig.on(rod, T.GRAPHITE)
	Form.lathe(rig, place, [Vector2(0.24, 1.80), Vector2(0.24, 2.22), Vector2(0.20, 2.28)], 8)
	rig.on(rod, T.HOT)
	Form.lathe(rig, place, [Vector2(0.20, 2.26), Vector2(0.24, 2.30), Vector2(0.20, 2.46), Vector2(0.07, 2.66), Vector2(0.0, 2.68)], 8)
	return place * Vector3(0, 2.50, 0)


## Her mask, in the space of `place`. `left` is how much of its left half is there, `rods` are
## the lightning rods of its crown: foot, bend and tip.
static func mask(rig: Rig, torso: int, pivot: Vector3, place: Transform3D, rods: Array, left := 1.0) -> int:
	var head := rig.bone(torso, pivot, { "axis": Vector3(0.3, 1, 0.2), "idle": 0.12, "rate": 6.7, "cast": Vector4(0.2, -0.3, 0.2, 0.5), "late": 0.03 })
	rig.on(head, Rig.COLD)
	Form.sweep(rig, Form.bow(pivot + Vector3(-0.3, -0.2, 0), pivot + Vector3(0.1, -0.2, 0), place * Vector3(-0.15, 0.2, 0), 3), [Vector2(0.26, 0.28), Vector2(0.20, 0.22)], 6)
	var before := rig.frame
	rig.frame = before * place
	# Height, half width, how far the ridge and the cheeks stand out.
	var level := func(y: float, half: float, ridge: float, cheek: float) -> PackedVector3Array:
		return PackedVector3Array([Vector3(-0.22, y, -half * 0.8 * left), Vector3(lerpf(ridge, cheek, left), y, -half * left), Vector3(ridge, y, 0), Vector3(cheek, y, half), Vector3(-0.22, y, half * 0.8)])
	rig.on(head, T.FACE)
	rig.loft([level.call(0.34, 0.47, 0.40, 0.08), level.call(0.62, 0.44, 0.34, 0.06), level.call(1.06, 0.20, 0.10, -0.06)])
	rig.loft([level.call(-1.30, 0.07, 0.10, 0.04), level.call(-0.62, 0.27, 0.27, 0.06), level.call(0.10, 0.42, 0.36, 0.06), level.call(0.17, 0.42, 0.30, 0.02)])
	rig.on(head, Rig.HOLE)
	rig.loft([level.call(0.14, 0.36, 0.22, -0.02), level.call(0.38, 0.36, 0.22, -0.02)])
	rig.on(head, T.HEART)
	rig.loft([level.call(0.205, 0.37, 0.285, 0.0), level.call(0.305, 0.37, 0.285, 0.0)])
	rig.on(head, Rig.HOLE)
	for side: float in ([-1.0, 1.0] if left == 1.0 else [1.0]):
		for k in 3:
			var z := side * (0.09 + k * 0.095)
			rig.beam(Vector3(0.325 - absf(z) * 0.72, -0.02, z), Vector3(0.255 - absf(z) * 0.66, -0.52 + k * 0.10, z * 0.85), Vector2(0.06, 0.04))
	for rod: Array in rods:
		rig.on(head, Rig.BRASS)
		rig.beam(rod[0], rod[1], Vector2(0.12, 0.12), Vector2(0.8, 0.8))
		rig.beam(rod[1], rod[2], Vector2(0.10, 0.10), Vector2.ZERO)
		rig.on(head, T.PALE)
		rig.ring(rod[0], rod[1], 0.55, 0.13, 0.11, 6)
	rig.frame = before
	return head


## Links along a path on the joint `bone`. They hang if `loose`.
static func links(rig: Rig, bone: int, path: Array[Vector3], count: int, width: float, thick: float, loose := true) -> void:
	var last := path[0]
	for k in count:
		var s := (k + 1.0) / count * (path.size() - 1)
		var i := mini(int(s), path.size() - 2)
		var next := path[i].lerp(path[i + 1], s - i)
		rig.on(bone, T.FACE)
		if loose:
			rig.hang(path[0].y + 0.2, path[-1].y)
		var along := (next - last).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.8 else Vector3.UP).normalized()
		T._link(rig, last.lerp(next, 0.5), along, side if k % 2 == 0 else side.cross(along), last.distance_to(next) * 0.66, width, thick)
		last = next


## A torn chain from `top` to `end`, and the open shackle on it.
static func chain(rig: Rig, parent: int, top: Vector3, end: Vector3, count: int, size: float, seed_: int, shackle := 0.34) -> void:
	var swing := rig.bone(parent, top, {
		"axis": Vector3(0.25 * (seed_ % 3 - 1), 0, 1), "cast": Vector4(-0.2, -0.45, -0.6, -0.5), "attack": -0.14, "walk": 0.10, "idle": 0.07, "rate": 1.3 + seed_ * 0.23,
		"late": 0.06 + seed_ * 0.012, "loose": 0.5, "brace": 0.3,
	})
	var over := Vector3(lerpf(top.x, end.x, 0.75), lerpf(top.y, end.y, 0.85), lerpf(top.z, end.z, 0.75))
	links(rig, swing, Form.bow(top, over, end, 8), count, size, size * 0.32)
	if shackle > 0.0:
		rig.on(swing, Rig.COLD)
		rig.hang(top.y + 0.2, end.y)
		var is_low := (rig.frame * end).y < 0.35
		T._band(rig, LowPoly.at(end, Vector3(15 * (seed_ % 3 - 1), 50 * seed_, 10 if is_low else 70)), shackle, 30, 290, Vector2(0.22, 0.42) * shackle)
