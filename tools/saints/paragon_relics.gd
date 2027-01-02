extends RefCounted
## More parts of Paragon: postures, legs, cloth, banner, gate and torch.

const Base := preload("res://tools/saints/paragon_parts.gd")

const Tools := Base.Tools


## A rig that can build and move a part in another posture: bent, or stretched upwards.
class Posed extends Rig:
	var pose := Transform3D.IDENTITY
	var _whole := Transform3D.IDENTITY


	func _init(scale := 1.0) -> void:
		super(scale)
		_whole = frame


	## What follows is built in this posture.
	func stand(new_pose := Transform3D.IDENTITY) -> void:
		pose = new_pose
		frame = _whole * pose


	func bone(parent: int, pivot: Vector3, moves := {}) -> int:
		var turned := moves.duplicate()
		var turn := pose.basis.orthonormalized()
		turned.axis = turn * moves.get("axis", Vector3.BACK)
		turned.way = turn * moves.get("way", Vector3.UP)
		return super(parent, pose * pivot, turned)


	func leg(hip: Vector3, knee: Vector3, foot: Vector3, phase: float, stamp := 0.0, slot := 0) -> int:
		return super(pose * hip, pose * knee, pose * foot, phase, stamp, slot)


	func hang(from: float, to: float) -> void:
		super(from * pose.basis.y.y + pose.origin.y, to * pose.basis.y.y + pose.origin.y)


## The part of an outline on the side of a line to which `normal` points.
static func clip(outline: Array[Vector2], point: Vector2, normal: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var da := (a - point).dot(normal)
		var db := (b - point).dot(normal)
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## A leg in few smooth plates. `big` is how heavy they are.
static func leg(rig: Rig, side: float, hip: Vector3, knee: Vector3, foot: Vector3, big: float, thigh := Rig.TEAM) -> void:
	var it := rig.leg(hip, knee, foot, 0.0 if side < 0.0 else 0.5, 0.4 if side < 0.0 else 0.0, 1)
	rig.on_leg(it, Rig.THIGH, Rig.COLD)
	Tools.sweep(rig, [hip + Vector3(0, 0.1, 0), knee], [Vector2(0.27, 0.25) * big, Vector2(0.19, 0.18) * big], 8)
	rig.on_leg(it, Rig.THIGH, thigh)
	Tools.sweep(rig, [hip.lerp(knee, 0.15) + Vector3(0.12, 0, 0), hip.lerp(knee, 0.5) + Vector3(0.15, 0, 0), hip.lerp(knee, 0.88) + Vector3(0.10, 0, 0)], [Vector2(0.20, 0.25) * big, Vector2(0.22, 0.28) * big, Vector2(0.16, 0.22) * big], 10)
	rig.on_leg(it, Rig.SHIN, Rig.COLD)
	rig.tube(knee, foot, 0.19 * big, 0.17 * big)
	rig.on_leg(it, Rig.SHIN, Rig.TEAM)
	Tools.sweep(rig, [knee + Vector3(0.08, -0.10, 0), knee.lerp(foot, 0.35) + Vector3(0.08, 0, 0), knee.lerp(foot, 0.78) + Vector3(0.08, 0, 0), foot + Vector3(0.08, 0.05, 0)], [Vector2(0.20, 0.22) * big, Vector2(0.27, 0.29) * big, Vector2(0.22, 0.24) * big, Vector2(0.33, 0.35) * big], 10)
	rig.on_leg(it, Rig.SHIN, Rig.BRASS)
	# The ankle stands in a ring, and one pointed block covers the knee.
	rig.ring(knee, foot, 0.90, 0.37 * big, 0.12, 10)
	Tools.sweep(rig, [knee + Vector3(0.14, -0.34, 0), knee + Vector3(0.22, -0.02, 0), knee + Vector3(0.30, 0.66, 0)], [Vector2(0.07, 0.09) * big, Vector2(0.20, 0.31) * big, Vector2(0.015, 0.02)], 4)
	rig.on_leg(it, Rig.FOOT, Rig.COLD)
	Tools.sweep(rig, [foot + Vector3(-0.42, -0.10, 0), foot + Vector3(0.05, -0.04, 0), foot + Vector3(0.55, -0.12, 0), foot + Vector3(1.10, -0.22, 0)], [Vector2(0.14, 0.24) * big, Vector2(0.20, 0.34) * big, Vector2(0.13, 0.28) * big, Vector2(0.04, 0.04)], 6)


## A piece of cloth. Its outside looks back, or up.
static func weave(rig: Rig, bone: int, p: Vector3, q: Vector3, r: Vector3, s: Vector3, outer: float, inner: float, hang: Vector2) -> void:
	var n := (r - p).cross(s - q).normalized()
	if n.x > 0.0 or (absf(n.x) < 0.4 and n.y < 0.0):
		n = -n
	for way: float in [1.0, -1.0]:
		rig.on(bone, outer if way > 0.0 else inner)
		rig.hang(hang.x, hang.y)
		Tools.quad(rig, p, q, r, s, (p + q + r + s) * 0.25 - n * way)


## The cloth of a banner between two heights. Its upper end fills a pointed arch. `ends` say how
## much lower or higher each corner of its hem hangs. Returns nothing where `gone` says so.
static func banner(rig: Rig, bone: int, place: Transform3D, half: float, spring: float, top: float, low: float, ends: Array, hang: Vector2, gone: Array = []) -> void:
	var columns := ends.size() - 1
	var heights: Array[float] = []
	for share: float in [0.97, 0.72, 0.38, 0.0]:
		heights.append(lerpf(spring, top, share))
	for i in 5:
		heights.append(lerpf(spring, low, (i + 1) / 5.0))
	var grid: Array[Array] = []
	for k in heights.size():
		var y := heights[k]
		var w := half
		if y > spring:
			w = 0.0
			for p in Base._arch(half, spring - 1.0, spring, top, 24):
				if p.x >= 0.0 and p.y >= y:
					w = p.x
					break
		var row: Array[Vector3] = []
		for i in columns + 1:
			var u := i * 2.0 / columns - 1.0
			row.append(place * Vector3(0.05 * cos(u * PI * 2.0) * (k / 8.0), y - (ends[i] if k == heights.size() - 1 else 0.0), u * w))
		grid.append(row)
	for k in heights.size() - 1:
		for i in columns:
			if Vector2i(k, i) in gone:
				# It tore slantwise from what is left above it.
				if Vector2i(k - 1, i) not in gone:
					weave(rig, bone, grid[k][i], grid[k][i + 1], grid[k][i + 1].lerp(grid[k + 1][i + 1], 0.15), grid[k + 1][i], Base.BANNER, Base.BANNER, hang)
				continue
			weave(rig, bone, grid[k][i], grid[k][i + 1], grid[k + 1][i + 1], grid[k + 1][i], Base.BANNER, Base.BANNER, hang)


## The furnace on a banner: a belly, a throat, a door with its fire, and rays. `place` says how
## large it is. With `torn`, only its lower part is left.
static func furnace(rig: Rig, bone: int, place: Transform3D, hang: Vector2, torn := false, metal := Base.GILT) -> void:
	var parts: Array = [
		[Vector2(0.50, 0.0), Vector2(0.50, 0.12)], [Vector2(0.36, 0.12), Vector2(0.48, 0.62)], [Vector2(0.48, 0.62), Vector2(0.20, 1.38)],
		[Vector2(0.20, 1.38), Vector2(0.17, 1.62)], [Vector2(0.28, 1.62), Vector2(0.30, 1.72)],
	]
	for side: float in [1.0, -1.0]:
		for layer: Array in [[Base.CHAR, 0.05, 0.07], [metal, 0.0, 0.085]]:
			rig.on(bone, layer[0])
			rig.hang(hang.x, hang.y)
			var grow: float = layer[1]
			var dx: float = layer[2] * side
			for part: Array in parts.slice(0, 3 if torn else 5):
				var a: Vector2 = part[0] + Vector2(grow, -grow)
				var b: Vector2 = part[1] + Vector2(grow, grow)
				Tools.quad(rig, place * Vector3(dx, a.y, -a.x), place * Vector3(dx, a.y, a.x), place * Vector3(dx, b.y, b.x), place * Vector3(dx, b.y, -b.x), place * Vector3(-side, a.y, 0))
			if grow == 0.0 and not torn:
				for i in 5:
					var ray := Vector2.DOWN.rotated((i - 2) * 0.40)
					var wide := ray.orthogonal() * 0.03
					var tip := Vector2(0, 1.62) + ray * (PackedFloat32Array([0.44, 0.66, 1.0, 0.66, 0.44])[i])
					Base._sign(rig, place, [Vector2(0, 1.62) + ray * 0.22 - wide, tip, Vector2(0, 1.62) + ray * 0.22 + wide], dx)
		rig.on(bone, Base.CHAR)
		rig.hang(hang.x, hang.y)
		Base._sign(rig, place, Base._arch(0.25, 0.18, 0.44, 0.94, 4), 0.10 * side)
		rig.on(bone, Rig.EMBER)
		rig.hang(hang.x, hang.y)
		Base._sign(rig, place, Base._arch(0.15, 0.20, 0.42, 0.78, 4), 0.115 * side)


## The round door in a gate, through which one sees the fire.
static func port(rig: Rig, bone: int, eye: Transform3D, thorns: int, long: float) -> void:
	rig.on(bone, Rig.COLD)
	Base._disc(rig, eye, 0.52, -0.02, 0.05)
	rig.on(bone, Rig.HOLE)
	Base._disc(rig, eye, 0.34, 0.04, 0.056)
	rig.on(bone, Rig.FIRE)
	Base._disc(rig, eye, 0.235, 0.05, 0.075)
	rig.on(bone, Base.GILT)
	Tools.annulus(rig, eye * LowPoly.at(Vector3(0.07, 0, 0), Vector3(0, 0, 90)), 0.34, 0.47, 0.14, 20)
	for i in thorns:
		var turn := TAU * (i + 0.5) / thorns
		var out := Vector3(0, cos(turn), sin(turn))
		rig.beam(eye * (out * 0.44 + Vector3(0.05, 0, 0)), eye * (out * (0.5 + long) + Vector3(0.03, 0, 0)), Vector2(0.10, 0.09), Vector2.ZERO)
	rig.on(bone, Rig.COLD)
	for z: float in [-0.14, 0.0, 0.14]:
		rig.beam(eye * Vector3(0.10, -0.34, z), eye * Vector3(0.10, 0.34, z), Vector2(0.055, 0.055))


## The torch, along the x axis of `place`. `prongs` are the sides of its cage that are left.
static func torch(rig: Rig, staff: int, place: Transform3D, big: float, prongs: Array, of: int, flame: float) -> void:
	var whole := rig.frame
	rig.frame = whole * place
	rig.on(staff, Rig.COLD)
	rig.tube(Vector3(-1.4, 0, 0), Vector3(1.9, 0, 0), 0.07 * big, -1.0, 8)
	rig.on(staff, Base.GILT)
	rig.beam(Vector3(-1.35, 0, 0), Vector3(-1.95, 0, 0), Vector2(0.22, 0.22) * big, Vector2.ZERO)
	rig.ring(Vector3(0.9, 0, 0), Vector3(1.1, 0, 0), 0.5, 0.13 * big, 0.14, 8)
	var head := LowPoly.at(Vector3(1.60, 0, 0), Rig.FORWARD)
	Tools.lathe(rig, head, [Vector2(0.06, 0.0), Vector2(0.10, 0.08), Vector2(0.27, 0.30), Vector2(0.31, 0.40), Vector2(0.23, 0.42), Vector2(0.0, 0.30)] as Array[Vector2], 10)
	for i: int in prongs:
		var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, i * TAU / of)
		Tools.sweep(rig, Tools.bow(Vector3(1.95, 0, 0) + around * 0.26, Vector3(2.45, 0, 0) + around * 0.56, Vector3(3.15, 0, 0) + around * 0.06, 6), [Vector2(0.05, 0.09) * big, Vector2(0.045, 0.08) * big, Vector2(0.012, 0.012)], 4, around.cross(Vector3.RIGHT))
	rig.on(staff, Rig.GLOW)
	Tools.lathe(rig, head, [Vector2(0.12, 0.36), Vector2(0.18 * flame, 0.60), Vector2(0.11 * flame, 0.60 + 0.35 * flame), Vector2(0.0, 0.50 + 0.85 * flame)] as Array[Vector2], 8)
	rig.frame = whole
