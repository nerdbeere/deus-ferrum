extends RefCounted
## Parts of BARROW that `barrow_parts.gd` does not have.

const T := preload("res://tools/saints/shapes.gd")
const F := preload("res://tools/saints/barrow_parts.gd")
const Placed := preload("res://tools/saints/barrow_rig.gd")

const AXLE := Vector3(90, 0, 0)


## Scale, gait and temper of the saint, and its two first joints. Returns body and torso.
static func start(rig: Rig, height := 1.4, lean := Vector4(-0.08, -0.18, -0.10, 0.22)) -> Array[int]:
	rig.gait = Vector4(0.62, 0.66, 0.38, 0.09)
	rig.weight = Vector4(0.12, 0.035, 0.015, 0.09)
	rig.temper = Vector4(0.11, 3.2, 0.08, 0.42)
	var body := rig.bone(0, Vector3(0, height, 0), {
		"cast": lean, "push": Vector4(0, -0.25, 0.1, 0.25), "attack": 0.03, "idle": 0.012, "pump": 0.03, "rate": 1.0, "jolt": -0.015,
	})
	var torso := rig.bone(body, Vector3(-0.3, height + 0.3, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.05, "cast": Vector4(0.22, 0, 0, 0), "attack": 0.03, "late": 0.03, "loose": 0.05,
	})
	return [body, torso]


## The place of the leg `i` of one side in the walk cycle.
static func phase(side: float, i: int) -> float:
	return fposmod(i / 3.0 + (0.5 if side > 0.0 else 0.0), 1.0)


## A scoop with claws on a wheel, `size` times as large as `_bucket` in `barrow_parts.gd`. Call it in
## the frame of the wheel, whose rim has this radius.
static func bucket(rig: Rig, wheel: int, angle: float, radius: float, size: float, wide := 1.0) -> void:
	var before := rig.frame
	rig.frame = before * Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO) * Transform3D(Basis.from_scale(Vector3(size, size, size * wide)), Vector3(radius - 1.16 * size, 0, 0))
	F._bucket(rig, wheel, 0, 1.0)
	rig.frame = before
