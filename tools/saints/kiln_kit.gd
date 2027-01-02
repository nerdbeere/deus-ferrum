extends RefCounted
## A rig on which the parts of `kiln_parts.gd` can be put elsewhere, in another size or bent, and
## parts that take their places as arguments.

const Kiln := preload("res://tools/saints/kiln_parts.gd")

const Tools := Kiln.Tools
## The inside of the furnace, where it has burst.
const BREACH := 22.0


## A rig with a movable place. What is added after `move` stands in this place, and so do its
## joints. Heights start `Kiln.LIFT` above the ground, as in `kiln_parts.gd`.
class Placed extends Rig:
	var _ground: Transform3D
	var _place := Transform3D.IDENTITY
	## On this joint, copper becomes iron. So the collar below the mask is no bright curve.
	var plain := -1

	func on(bone_: int, paint_: float, level := 0.0) -> void:
		super(bone_, Rig.IRON if bone_ == plain and paint_ == Kiln.COPPER else paint_, level)

	func _init() -> void:
		super(Rig.SAINT)
		_ground = frame.translated(Vector3(0, Kiln.LIFT * Rig.SAINT, 0))
		frame = _ground

	func move(place := Transform3D.IDENTITY) -> void:
		_place = place
		frame = _ground * place

	func bone(parent: int, pivot: Vector3, moves := {}) -> int:
		var moved := moves.duplicate()
		var larger := _place.basis.get_scale().x
		moved.axis = _place.basis * moves.get("axis", Vector3.BACK)
		moved.way = _place.basis * moves.get("way", Vector3.UP)
		for slide: String in ["push", "pull", "rise", "pump"]:
			if slide in moved:
				moved[slide] *= larger
		var made := 0
		frame = Transform3D(_ground.basis, Vector3.ZERO)
		made = super(parent, _from_ground(pivot), moved)
		frame = _ground * _place
		return made

	func leg(hip: Vector3, knee: Vector3, foot: Vector3, phase: float, stamp := 0.0, slot := 0) -> int:
		frame = Transform3D(_ground.basis, Vector3.ZERO)
		var made := super(_from_ground(hip), _from_ground(knee), _from_ground(foot), phase, stamp, slot)
		frame = _ground * _place
		return made

	func hang(from: float, to: float) -> void:
		frame = Transform3D(_ground.basis, Vector3.ZERO)
		super(_from_ground(Vector3(0, from, 0)).y, _from_ground(Vector3(0, to, 0)).y)
		frame = _ground * _place

	func _from_ground(point: Vector3) -> Vector3:
		return _place * point + Vector3(0, Kiln.LIFT, 0)


## The place that brings `from` to `to`, larger and turned around it.
static func carry(from: Vector3, to: Vector3, size := Vector3.ONE, degrees := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(degrees * PI / 180.0) * Basis.from_scale(size), to).translated_local(-from)


## A bent plate with thick edges. It follows the profile (radius and height, from below) between
## two directions in degrees.
static func shell(rig: Rig, place: Transform3D, profile: Array[Vector2], from: float, to: float, thick: float, steps: int) -> void:
	var skin: Array[Vector2] = [Vector2(profile[0].x - thick, profile[0].y)]
	skin.append_array(profile)
	skin.append(Vector2(profile[-1].x - thick, profile[-1].y))
	Tools.lathe(rig, place, skin, steps, from / 360.0, to / 360.0)
	for end: float in [from, to]:
		var out := Kiln._out(end)
		var behind := Kiln._out(end + (4.0 if end == from else -4.0))
		for k in profile.size() - 1:
			var p := profile[k]
			var q := profile[k + 1]
			var middle := place * (behind * (p.x + q.x - thick) * 0.5 + Vector3(0, (p.y + q.y) * 0.5, 0))
			Tools.quad(rig, place * (out * (p.x - thick) + Vector3(0, p.y, 0)), place * (out * p.x + Vector3(0, p.y, 0)),
				place * (out * q.x + Vector3(0, q.y, 0)), place * (out * (q.x - thick) + Vector3(0, q.y, 0)), middle)


## The open end of a ladle and the melt that falls out of it, down to `target`. `place` is that of
## the ladle, `height` that of the melt in it, `radius` that of the lip.
static func spout(rig: Rig, pot: int, place: Transform3D, degrees: float, radius: float, height: float, target: Vector3, size := 1.0) -> void:
	var out := Kiln._out(degrees)
	var across := Vector3.UP.cross(out)
	var at := func(r: float, side: float, high: float) -> Vector3: return place * (out * r + across * side * size + Vector3(0, height + high * size, 0))
	var end := radius + 0.50 * size
	rig.on(pot, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		Tools.sweep(rig, [at.call(radius - 0.2, side * 0.42, 0.06), at.call(radius + 0.14, side * 0.28, 0.08), at.call(end, side * 0.20, -0.02)] as Array[Vector3], [Vector2(0.20, 0.10) * size, Vector2(0.13, 0.07) * size] as Array[Vector2], 6, across)
	rig.beam(at.call(radius - 0.26, 0.0, -0.10), at.call(end - 0.02, 0.0, -0.14), Vector2(0.16, 0.66) * size, Vector2(0.8, 0.6))
	rig.on(pot, Rig.MELT)
	rig.beam(at.call(radius - 0.28, 0.0, 0.04), at.call(end + 0.02, 0.0, -0.03), Vector2(0.06, 0.40) * size, Vector2(1, 0.6))
	var lip: Vector3 = at.call(end, 0.0, -0.04)
	Tools.sweep(rig, Tools.bow(lip, lip + (target - lip) * Vector3(0.9, 0.0, 0.9), target, 5), [Vector2(0.05, 0.13) * size, Vector2(0.06, 0.07) * size] as Array[Vector2], 6, across)


## A run of slag down a round wall: points of radius and height in one direction.
static func run_down(rig: Rig, place: Transform3D, degrees: float, points: Array[Vector2], width: float, thick := 0.09) -> void:
	var out := Kiln._out(degrees)
	var path: Array[Vector3] = []
	for p in points:
		path.append(place * (out * p.x + Vector3(0, p.y, 0)))
	Tools.sweep(rig, path, [Vector2(thick * 0.8, width), Vector2(thick, width * 0.85), Vector2(thick * 0.8, width * 0.55), Vector2(0.03, 0.04)] as Array[Vector2], 6, Vector3.UP.cross(out))


## Links along a path.
static func chains(rig: Rig, path: Array[Vector3], size: float) -> void:
	for i in path.size() - 1:
		rig.chain(path[i], path[i + 1], size)
