extends RefCounted
## Toll, the Siege Bell. A giant on four pillars, bowed under the cracked bell on her back. Two
## iron piers grow out of her like a yoke, bend over forward with the load, and carry it. Her mortar is a smaller bell from the same mould, and the shells on her left keep
## the balance. When she digs in, spades come down between her feet.

const Tools := preload("res://tools/saints/shapes.gd")

## The mould: share of the height, share of the width of the lip.
const MOULD: Array[Vector2] = [
	Vector2(0.0, 0.955), Vector2(0.025, 0.995), Vector2(0.065, 1.0), Vector2(0.105, 0.955), Vector2(0.15, 0.885), Vector2(0.21, 0.805),
	Vector2(0.29, 0.735), Vector2(0.39, 0.672), Vector2(0.51, 0.625), Vector2(0.63, 0.592), Vector2(0.75, 0.570), Vector2(0.85, 0.548),
	Vector2(0.905, 0.505), Vector2(0.945, 0.43), Vector2(0.975, 0.31), Vector2(0.99, 0.17), Vector2(1.0, 0.0),
]


## A gothic buttress that leans on the x axis of `place`: each stage is x from the middle, upper
## and lower height; above each stage, the next one stands further back on a slope.
static func _buttress(rig: Rig, place: Transform3D, foot: float, stages: Array[Vector2], width: float, back := 0.1) -> void:
	var low := foot
	for i in stages.size():
		var stage := stages[i]
		var next := stages[i + 1].x if i + 1 < stages.size() else back + 0.02
		var w := width * (1.0 - 0.12 * i) * 0.5
		var rings: Array[PackedVector3Array] = []
		for p: Vector2 in [Vector2(low, stage.x + 0.03), Vector2(stage.y, stage.x), Vector2(stage.y + (stage.x - next) * 1.15, next)]:
			rings.append(PackedVector3Array([place * Vector3(back, p.x, -w), place * Vector3(p.y, p.x, -w), place * Vector3(p.y, p.x, w), place * Vector3(back, p.x, w)]))
		rig.loft(rings)
		low = stage.y


## A row of a cast bell, from one angle to the other around.
static func _row(place: Transform3D, radius: float, y: float, from: float, to: float, sides: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in sides + 1:
		var angle := lerpf(from, to, i / float(sides))
		out.append(place * Vector3(cos(angle) * radius, y, sin(angle) * radius))
	return out


## The skin between two rows. `middle` is inside.
static func _skin(rig: Rig, low: PackedVector3Array, high: PackedVector3Array, middle: Vector3) -> void:
	for i in low.size() - 1:
		Tools.quad(rig, low[i], low[i + 1], high[i + 1], high[i], middle)


static func _width_at(share: float) -> float:
	for k in MOULD.size() - 1:
		if share <= MOULD[k + 1].x:
			return lerpf(MOULD[k].y, MOULD[k + 1].y, inverse_lerp(MOULD[k].x, MOULD[k + 1].x, share))
	return 0.0


## They come down when she digs in.
static func _spade(rig: Rig, body: int, degrees: float) -> void:
	var place := LowPoly.at(Vector3.ZERO, Vector3(0, degrees, 0))
	rig.on(body, Rig.COLD)
	rig.box(place * LowPoly.at(Vector3(1.05, 1.80, 0)), Vector3(0.80, 0.34, 0.54), Vector2(0.9, 0.8))
	rig.box(place * LowPoly.at(Vector3(1.42, 1.78, 0)), Vector3(0.34, 0.50, 0.44), Vector2(0.8, 0.8))
	var spade := rig.bone(body, place * Vector3(1.4, 1.8, 0), { "rise": -0.86 })
	rig.on(spade, Rig.POLISHED)
	rig.beam(place * Vector3(1.42, 2.10, 0), place * Vector3(1.42, 1.30, 0), Vector2(0.18, 0.22))
	# A blade like a pointed window, hollow in front.
	rig.on(spade, Rig.STEEL)
	var rings: Array[PackedVector3Array] = []
	for p: Vector3 in [Vector3(1.44, 0.34, 0.10), Vector3(1.30, 0.50, 0.11), Vector3(0.95, 0.46, 0.09), Vector3(0.68, 0.24, 0.06), Vector3(0.50, 0.02, 0.02)]:
		rings.append(PackedVector3Array([
			place * Vector3(1.50, p.x, -p.y), place * Vector3(1.42 - p.z, p.x, 0), place * Vector3(1.50, p.x, p.y),
			place * Vector3(1.50 + p.z, p.x, p.y * 0.9), place * Vector3(1.42 + p.z, p.x, 0), place * Vector3(1.50 + p.z, p.x, -p.y * 0.9),
		]))
	rig.loft(rings)
	rig.on(spade, Rig.BRASS)
	rig.box(place * LowPoly.at(Vector3(1.45, 1.38, 0)), Vector3(0.26, 0.11, 0.86), Vector2(0.9, 0.9))
