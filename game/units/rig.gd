class_name Rig
extends LowPoly
## A model with joints, for saints and buildings. `rig.gdshader` moves it.
## Models face +X, and +Z is their right.

const IRON := 0.0
const TEAM := 1.0
## In the color of the team, and it shines.
const GLOW := 2.0
const STEEL := 3.0
const BRASS := 4.0
const FIRE := 5.0
## Iron that does not glow when the charge rises.
const COLD := 6.0
## Half melted, from the furnace. It still glows in its folds.
const BURNT := 7.0
const MELT := 8.0
const EMBER := 9.0
const HOLE := 10.0
const POLISHED := 11.0
const CLOTH := 12.0
const RUST := 13.0

const BODY := 1
const THIGH := 0
const SHIN := 1
const FOOT := 2

const BONES := 32
const LEGS := 8
const FORWARD := Vector3(0, 0, -90)

## Half a step, share of the time on the ground, height of a step, bobbing.
var gait := Vector4(1.1, 0.6, 0.5, 0.1)
## Over the foot that carries it, roll to that side, lean into a walk, shift at rest.
var weight := Vector4.ZERO
## Seconds until a blow lands, wind-up before it, swing beyond it, seconds until it goes back.
var temper := Vector4.ZERO
var hover := 0.0

var _hangs := Vector2.ZERO
var _arrays := {}
var _hips: Array[Vector4] = []
var _knees: Array[Vector4] = []
var _feet: Array[Vector4] = []


func _init(scale := 1.0) -> void:
	super()
	frame = Transform3D(Basis.from_scale(Vector3.ONE * scale), Vector3.ZERO)
	for array: String in ["pivot", "axis", "cast", "turn", "way", "push", "slide", "feel"]:
		_arrays[array] = []
		_put(array, 0, Vector4.ZERO)
	_arrays.axis[0] = Vector4(0, 1, 0, 0)


## Adds a joint and returns its number; the first one is the body. `moves`:
##   axis, spin (radians per second), cast (radians for each of the four abilities),
##   attack, charge, idle, walk (radians)
##   way, push (meters for each ability), pull (attack), rise (charge), pump (idle)
##   rate (speed at rest), aims (turns with the weapon)
##   late (seconds behind the body), loose (swings that much further after a blow)
##   jolt (radians with each foot that lands), brace (swings so far when a walk starts or ends;
##   positive for what hangs, negative for what stands)
func bone(parent: int, pivot: Vector3, moves := {}) -> int:
	var i: int = _arrays.pivot.size()
	var scale := frame.basis.get_scale().x
	var at := pivot * scale
	var axis: Vector3 = moves.get("axis", Vector3.BACK).normalized()
	var way: Vector3 = moves.get("way", Vector3.UP).normalized() * scale
	_put("pivot", i, Vector4(at.x, at.y, at.z, parent))
	_put("axis", i, Vector4(axis.x, axis.y, axis.z, moves.get("spin", 0.0)))
	_put("cast", i, moves.get("cast", Vector4.ZERO))
	_put("turn", i, Vector4(moves.get("attack", 0.0), moves.get("charge", 0.0), moves.get("idle", 0.0), moves.get("walk", 0.0)))
	_put("way", i, Vector4(way.x, way.y, way.z, moves.get("rate", 1.6)))
	_put("push", i, moves.get("push", Vector4.ZERO))
	_put("slide", i, Vector4(moves.get("pull", 0.0), moves.get("rise", 0.0), moves.get("pump", 0.0), 1.0 if moves.get("aims", false) else 0.0))
	_put("feel", i, Vector4(moves.get("late", 0.0), moves.get("loose", 0.0), moves.get("jolt", 0.0), moves.get("brace", 0.0)))
	return i


## `phase` is its place in the walk cycle, from 0 to 1. It stamps from this height when it uses
## the ability `slot`.
func leg(hip: Vector3, knee: Vector3, foot: Vector3, phase: float, stamp := 0.0, slot := 0) -> int:
	var scale := frame.basis.get_scale().x
	for joint_: Array in [[_hips, hip, phase], [_knees, knee, stamp], [_feet, foot, slot]]:
		var at: Vector3 = joint_[1] * scale
		joint_[0].append(Vector4(at.x, at.y, at.z, joint_[2]))
	return _hips.size() - 1


## Everything that is added from now on belongs to this joint.
func on(bone_: int, paint_: float, level := 0.0) -> void:
	uv = Vector2(bone_, paint_)
	uv2 = Vector2(0.0, level)
	_hangs = Vector2.ZERO


func on_leg(leg_: int, segment: int, paint_: float) -> void:
	uv = Vector2(100 + leg_ * 3 + segment, paint_)
	uv2 = Vector2.ZERO
	_hangs = Vector2.ZERO


## For cloth and chains: what follows hangs from this height down to that one.
func hang(from: float, to: float) -> void:
	_hangs = Vector2(from, to) * frame.basis.get_scale().x


func _uv2_at(point: Vector3) -> Vector2:
	if _hangs == Vector2.ZERO:
		return uv2
	return Vector2(clampf(inverse_lerp(_hangs.x, _hangs.y, point.y), 0.0, 1.0), uv2.y)


func _put(array: String, index: int, value: Vector4) -> void:
	var list: Array = _arrays[array]
	while list.size() <= index:
		list.append(Vector4.ZERO)
	list[index] = value


func dress(material: ShaderMaterial) -> void:
	for array: String in _arrays:
		material.set_shader_parameter("bone_" + array, _filled(_arrays[array], BONES))
	material.set_shader_parameter("leg_hip", _filled(_hips, LEGS))
	material.set_shader_parameter("leg_knee", _filled(_knees, LEGS))
	material.set_shader_parameter("leg_foot", _filled(_feet, LEGS))
	material.set_shader_parameter("gait", gait)
	material.set_shader_parameter("weight", weight)
	material.set_shader_parameter("temper", temper)
	material.set_shader_parameter("hover", hover)


static func _filled(list: Array, count: int) -> PackedVector4Array:
	assert(list.size() <= count)
	var out := PackedVector4Array(list)
	out.resize(count)
	return out


# ------------------------------------------------------------------------ shapes


## A round pipe between two points.
func tube(from: Vector3, to: Vector3, radius: float, end := -1.0, sides := 8) -> void:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.7 else Vector3.RIGHT).normalized()
	prism(Transform3D(Basis(x, y, x.cross(y)), from), sides, radius, radius if end < 0.0 else end, from.distance_to(to))


## A plank whose ends lie in the x-y plane of `place`, `size` is its thickness and its width
## along z. Unlike `beam`, it stays flat whatever the direction of `place`.
func plank(place: Transform3D, from: Vector3, to: Vector3, size: Vector2, tip := Vector2.ONE) -> void:
	var y := (to - from).normalized()
	box(place * Transform3D(Basis(Vector3(y.y, -y.x, 0), y, Vector3.BACK), (from + to) * 0.5), Vector3(size.x, from.distance_to(to), size.y), tip)


## A collar around a pipe.
func ring(from: Vector3, to: Vector3, share: float, radius: float, width: float, sides := 8) -> void:
	var middle := from.lerp(to, share)
	var half := (to - from).normalized() * width * 0.5
	tube(middle - half, middle + half, radius, -1.0, sides)


## Links between two points, every other one turned.
func chain(from: Vector3, to: Vector3, size: float) -> void:
	var count := maxi(int(from.distance_to(to) / size), 1)
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.8 else Vector3.RIGHT).normalized()
	for i in count:
		var a := from.lerp(to, (i + 0.0) / count) - along * size * 0.12
		var b := from.lerp(to, (i + 1.0) / count) + along * size * 0.12
		var across := (side if i % 2 == 0 else side.cross(along)) * size * 0.28
		var thick := Vector2.ONE * size * 0.2
		beam(a + across, b + across, thick)
		beam(a - across, b - across, thick)
		beam(a - across, a + across, thick)


## Bolts in a circle around the y axis of `place`.
func rivets(place: Transform3D, radius: float, count: int, size: float) -> void:
	for i in count:
		var angle := TAU * i / count
		box(place * at(Vector3(cos(angle), 0, sin(angle)) * radius, Vector3(0, -rad_to_deg(angle), 0)), Vector3.ONE * size)


## A gear around the y axis of `place`.
func gear(place: Transform3D, radius: float, thick: float, teeth: int) -> void:
	prism(place, teeth, radius * 0.86, radius * 0.86, thick)
	for i in teeth:
		var angle := TAU * i / teeth
		box(place * at(Vector3(cos(angle) * radius * 0.94, thick * 0.5, sin(angle) * radius * 0.94), Vector3(0, -rad_to_deg(angle), 0)), Vector3(radius * 0.24, thick, radius * 1.5 / teeth))


## Metal that ran down and froze.
func drips(points: Array[Vector3], length: float, width: float) -> void:
	for i in points.size():
		var long := length * (0.6 + 0.55 * fposmod(i * 0.618, 1.0))
		beam(points[i], points[i] + Vector3(0, -long, 0), Vector2(width, width), Vector2(0.15, 0.15), i * 37.0)
