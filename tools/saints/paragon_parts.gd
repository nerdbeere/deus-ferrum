extends RefCounted
## Paragon, the Standard Bearer, from the gilding hall: the one that was cast for ceremonies. An
## upright, hollow suit of armor, enameled in front and burnt black behind. All of it stands like
## the gate of a great foundry: long plates, a narrow waist, shoulders like piers, pointed arches.

const Tools := preload("res://tools/saints/shapes.gd")

# Own paints, see `game/shaders/saints/paragon.gdshaderinc`.
## Gold that never tarnishes. All other gold is black on his back.
const GILT := 14.0
const CAPE := 15.0
const LINING := 16.0
const BANNER := 17.0
const CHAR := 18.0
const HIP := 3.35
const SHOULDER := Vector3(0, 4.75, 1.14)
## The tallest of all saints.
const SCALE := Rig.SAINT * 1.08


## The outline of a pointed arch, as z and y: up on the right, over the tip, down on the left.
static func _arch(half: float, low: float, spring: float, top: float, steps := 5) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(half, low)]
	for i in steps + 1:
		var angle := PI / 3.0 * i / steps
		out.append(Vector2(half * (2.0 * cos(angle) - 1.0), lerpf(spring, top, sin(angle) / sin(PI / 3.0))))
	for i in range(out.size() - 2, -1, -1):
		out.append(out[i] * Vector2(-1, 1))
	return out


## A plate with this outline, in the y-z plane of `place`. Its front is smaller by `cut`.
static func _cast(rig: Rig, place: Transform3D, outline: Array[Vector2], back: float, front: float, cut := 0.0) -> void:
	var middle := Vector2.ZERO
	for p in outline:
		middle += p / outline.size()
	var rings: Array[PackedVector3Array] = []
	for x: float in [back, front]:
		var ring := PackedVector3Array()
		for p in outline:
			var q := p.move_toward(middle, cut) if x == front else p
			ring.append(place * Vector3(x, q.y, q.x))
		rings.append(ring)
	rig.loft(rings)


## A bar that follows an outline. `size` is half its width and half its depth.
static func _frame(rig: Rig, place: Transform3D, outline: Array[Vector2], x: float, size: Vector2) -> void:
	var path: Array[Vector3] = []
	for p in outline:
		path.append(place * Vector3(x, p.y, p.x))
	Tools.sweep(rig, path, [size], 4, place.basis.x)


## A long plate with a ridge in its middle. `rows` are its middle line and half width, from one
## end to the other. Lines of gold lie in it, and follow its edges.
static func _leaf(rig: Rig, bone: int, paint: float, rows: Array, across: Vector3, out: Vector3, ridge: float, thick := 0.07, inset := 0.10, line := 0.040) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: Array in rows:
		var c: Vector3 = row[0]
		var h: float = row[1]
		var r := ridge * minf(h * 3.0, 1.0)
		rings.append(PackedVector3Array([c - across * h, c + out * r, c + across * h, c + across * h - out * thick, c - across * h - out * thick]))
	rig.on(bone, paint)
	rig.loft(rings)
	if inset <= 0.0:
		return
	rig.on(bone, Rig.BRASS)
	var on := func(row: Array, z: float) -> Vector3:
		var h: float = row[1]
		var r := ridge * minf(h * 3.0, 1.0)
		return row[0] + across * z + out * (r * (1.0 - absf(z) / maxf(h, 0.001)) + 0.014)
	for k in rows.size() - 1:
		var a: float = maxf(rows[k][1] - inset, 0.0)
		var b: float = maxf(rows[k + 1][1] - inset, 0.0)
		if a == 0.0 and b == 0.0:
			continue
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = on.call(rows[k], side * a)
			var q: Vector3 = on.call(rows[k + 1], side * b)
			var r: Vector3 = on.call(rows[k + 1], side * maxf(b - line, 0.0))
			var s: Vector3 = on.call(rows[k], side * maxf(a - line, 0.0))
			Tools.quad(rig, p, q, r, s, (p + r) * 0.5 - out)


## Heavy plates on the hips, at the sides and behind. In front there is none.
static func _skirt(rig: Rig, body: int, side: float) -> void:
	# Angle from the front, half width as a share of the distance, how far it swings, its paint,
	# how far it stands off the others, and its height above the ground.
	for plate: Array in [[152.0, 0.56, 0.10, Rig.TEAM, 0.0, 0.34], [104.0, 0.50, 0.08, Rig.COLD, 0.0, 1.05], [64.0, 0.50, 0.15, Rig.TEAM, 0.10, 2.05]]:
		var turn := deg_to_rad(plate[0]) * side
		var out := Vector3(cos(turn), 0, sin(turn))
		var across := Vector3(-out.z, 0, out.x)
		var hinge := rig.bone(body, Vector3(0, 3.7, 0) + out * 0.3, {
			# A quarter of a step late, and backwards: that is where the leg is.
			"walk": plate[2] * side, "late": 0.13, "loose": 0.06, "idle": 0.006, "cast": Vector4(0.03, 0.05, 0.05, -0.04),
		})
		var rows := []
		var low: float = plate[5]
		for share: float in [0.0, 0.17, 0.42, 0.66, 0.84]:
			var y := lerpf(3.78, low, share)
			var far := lerpf(0.36, 0.62, minf((3.78 - y) / 0.6, 1.0)) + maxf(3.18 - y, 0.0) * 0.18 + float(plate[4]) * minf(share * 6.0, 1.0)
			rows.append([out * far + Vector3(0, y, 0), far * float(plate[1])])
		rows.append([rows[4][0] + out * 0.08 + Vector3(0, (low - 3.78) * 0.16, 0), 0.03])
		var face := (out + Vector3(0, 0.22, 0)).normalized()
		_leaf(rig, hinge, plate[3], rows, across, face, 0.10, 0.10, 0.09, 0.045)
		# Bands with rivets hold each plate, as they hold a gate.
		for k: int in [2, 4]:
			var c: Vector3 = rows[k][0]
			var h: float = rows[k][1]
			rig.on(hinge, Rig.BRASS if plate[3] == Rig.COLD else Rig.COLD)
			Tools.sweep(rig, [c - across * (h + 0.03) + face * 0.01, c + face * 0.13 - Vector3(0, 0.12, 0), c + across * (h + 0.03) + face * 0.01], [Vector2(0.085, 0.035)], 4, face)
			for z: float in [-0.66, 0.66]:
				rig.beam(c + across * h * z + face * 0.02 - Vector3(0, 0.04, 0), c + across * h * z + face * 0.13 - Vector3(0, 0.04, 0), Vector2(0.09, 0.09), Vector2(0.6, 0.6))
		# The ridge ends in a nail of gold.
		rig.on(hinge, Rig.BRASS)
		var ridge: Array[Vector3] = []
		for row: Array in rows:
			ridge.append(row[0] + out * (0.10 if row[1] > 0.1 else 0.02))
		ridge.append(ridge[-1] + out * 0.04 - Vector3(0, 0.20, 0))
		Tools.sweep(rig, ridge, [Vector2(0.018, 0.02), Vector2(0.03, 0.035), Vector2(0.045, 0.05), Vector2(0.01, 0.01)], 4, across)


## A closed ring of the breastplate: half depth, half width.
static func _chest(y: float, x: float, z: float, keel := 0.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 14:
		var turn := TAU * i / 14.0
		ring.append(Vector3(cos(turn) * x + (keel if i == 0 else 0.0), y, sin(turn) * z))
	return ring


## A small bucket helmet with a grate, high above the rest: no face.
static func _head(rig: Rig, torso: int) -> void:
	# It bows when it gives an order, and looks up for the miracle.
	var nod := rig.bone(torso, Vector3(0.04, 5.25, 0), { "cast": Vector4(-0.20, -0.28, -0.12, 0.30), "late": 0.06, "jolt": -0.02 })
	var head := rig.bone(nod, Vector3(0.04, 5.25, 0), { "axis": Vector3.UP, "idle": 0.09, "rate": 0.5 })
	rig.on(head, Rig.COLD)
	rig.tube(Vector3(0.02, 5.0, 0), Vector3(0.04, 5.35, 0), 0.17)
	# It grows towards its flat lid, which falls off behind. Nothing of it is round or soft.
	var rings: Array[PackedVector3Array] = []
	for s: Array in [[5.20, 0.22, 0.19, 0.0], [5.62, 0.29, 0.25, 0.0], [5.94, 0.31, 0.28, 0.06], [6.05, 0.22, 0.20, 0.10]]:
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(1.12, 0), Vector2(0.80, 0.80), Vector2(0.0, 1.0), Vector2(-0.80, 0.72), Vector2(-0.80, -0.72), Vector2(0.0, -1.0), Vector2(0.80, -0.80)]:
			ring.append(Vector3(0.05 + p.x * s[1], s[0] + p.x * s[3], p.y * s[2]))
		rings.append(ring)
	rig.on(head, Rig.TEAM)
	rig.loft(rings)
	# A mask of black iron with one slit, like the door of a furnace.
	for side: float in [-1.0, 1.0]:
		rig.on(head, Rig.COLD)
		Tools.slab(rig, Vector3(0.345, 5.14, 0), Vector3(0.425, 5.98, 0), Vector3(0.315, 5.90, side * 0.23), Vector3(0.25, 5.26, side * 0.17), 0.07, 0.01)
		rig.on(head, Rig.FIRE)
		rig.beam(Vector3(0.392, 5.42, side * 0.072), Vector3(0.425, 5.82, side * 0.082), Vector2(0.035, 0.040), Vector2(1, 1.3))
		rig.on(head, Rig.BRASS)
		Tools.sweep(rig, [Vector3(0.44, 6.06, 0), Vector3(0.325, 5.92, side * 0.25), Vector3(0.04, 5.88, side * 0.30), Vector3(-0.20, 5.84, side * 0.22)], [Vector2(0.045, 0.035)], 4, Vector3.UP)
		# The mask is bolted on.
		for k in 3:
			rig.beam(Vector3(0.28 + k * 0.022, 5.36 + k * 0.20, side * (0.155 + k * 0.014)), Vector3(0.345 + k * 0.022, 5.36 + k * 0.20, side * (0.165 + k * 0.014)), Vector2(0.045, 0.045))
	rig.on(head, Rig.COLD)
	Tools.sweep(rig, [Vector3(0.38, 5.06, 0), Vector3(0.455, 5.98, 0)], [Vector2(0.03, 0.022), Vector2(0.04, 0.028)], 4)
	# A comb of blades that lean back, as if a storm blew against him.
	for i in 5:
		var root := Vector3(0.28 - i * 0.115, 6.04 - i * 0.03, 0)
		rig.on(head, Rig.COLD)
		rig.beam(root, root + Vector3(-0.05 - i * 0.07, 0.56 - i * 0.05, 0), Vector2(0.17, 0.07), Vector2(0.1, 0.4))


## The shoulders stand up like the piers of a gate, with a pointed roof. The arms hang below them.
static func _pier(rig: Rig, torso: int, side: float) -> void:
	var to := Vector3(1, 1, side)
	rig.on(torso, Rig.COLD)
	rig.tube(Vector3(0, 4.80, side * 0.5), SHOULDER * to, 0.20)
	# The whole shoulder stands out as far as the arm.
	var whole := rig.frame
	rig.frame = whole * Transform3D(Basis.from_scale(Vector3(1.10, 1.06, 1.10)), Vector3(0, -0.26, side * 0.08))
	# Plates that hang over the arm.
	for i in 2:
		rig.on(torso, Rig.COLD)
		var rings: Array[PackedVector3Array] = []
		var low := 4.10 + i * 0.20
		for k in 2:
			var far := 1.52 - i * 0.03 - k * 0.14
			var half := 0.44 + i * 0.05 - k * 0.04
			var y := low + k * 0.34
			rings.append(PackedVector3Array([Vector3(-half, y, side * 0.80), Vector3(-half * 0.75, y - 0.05, side * (far - 0.12)), Vector3(0, y - 0.13 + k * 0.1, side * far), Vector3(half * 0.75, y - 0.05, side * (far - 0.12)), Vector3(half, y, side * 0.80)]))
		rig.loft(rings)
	var rings: Array[PackedVector3Array] = []
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	var keel: Array[Vector3] = []
	var inner: Array[Vector3] = []
	# Height, half depth, where it begins and how far it goes out.
	for s: Array in [[4.46, 0.60, 0.64, 1.60], [4.72, 0.62, 0.66, 1.54], [5.06, 0.55, 0.70, 1.45], [5.42, 0.39, 0.76, 1.32], [5.70, 0.20, 0.84, 1.17], [5.94, 0.02, 0.95, 1.02]]:
		var a: float = s[1]
		var out: float = s[3]
		var corner: float = lerpf(s[2], out, 0.72)
		rings.append(PackedVector3Array([Vector3(-a, s[0], side * s[2]), Vector3(-a * 0.86, s[0], side * corner), Vector3(0, s[0] - 0.05, side * out), Vector3(a * 0.86, s[0], side * corner), Vector3(a, s[0], side * s[2])]))
		front.append(Vector3(a * 0.86, s[0], side * corner))
		back.append(Vector3(-a * 0.86, s[0], side * corner))
		keel.append(Vector3(0.0, s[0] - 0.05, side * (out + 0.01)))
		inner.append(Vector3(a, s[0], side * s[2]))
	rig.on(torso, Rig.TEAM)
	rig.loft(rings)
	rig.on(torso, Rig.BRASS)
	for edge: Array[Vector3] in [front, back, keel, inner]:
		Tools.sweep(rig, edge, [Vector2(0.035, 0.035), Vector2(0.03, 0.03)], 4)
	Tools.sweep(rig, [inner[0], front[0], keel[0], back[0], back[0] * Vector3(1, 1, 0) + Vector3(0, 0, side * 0.64)], [Vector2(0.05, 0.045)], 4, Vector3.UP)
	# The roof ends in a long nail.
	rig.beam(Vector3(0, 5.84, side * 0.99), Vector3(0, 6.36, side * 1.03), Vector2(0.11, 0.11), Vector2.ZERO)
	# A frame of gold in each of its faces, and nails at the corners below.
	for face: Array in [[front, keel, Vector3(0.012, 0, side * 0.016)], [back, keel, Vector3(-0.012, 0, side * 0.016)], [inner, front, Vector3(0.018, 0, 0)]]:
		var edge: Array[Vector3] = face[0]
		var other: Array[Vector3] = face[1]
		var inlay: Array[Vector3] = []
		for share: float in [0.31, 0.69]:
			for k in 4:
				var level := k if share < 0.5 else 3 - k
				var on_face: Vector3 = face[2] + Vector3(0, 0.10 if level == 0 else 0.0, 0)
				inlay.append(edge[level].lerp(other[level], share) + on_face)
		# A dark niche in its frame, as in the piers of a portal.
		rig.on(torso, Rig.COLD)
		for level in 3:
			Tools.quad(rig, inlay[level], inlay[level + 1], inlay[6 - level], inlay[7 - level], Vector3(0, inlay[level].y, 0))
		inlay.append(inlay[0])
		rig.on(torso, Rig.BRASS)
		Tools.sweep(rig, inlay, [Vector2(0.018, 0.018)], 4)
		if other == front:
			continue
		rig.on(torso, Rig.COLD)
		rig.horn(edge[0], edge[0] + Vector3(signf(edge[0].x) * 0.16, 0.0, side * 0.16), edge[0] + Vector3(signf(edge[0].x) * 0.20, 0.34, side * 0.26), 0.15)
	rig.frame = whole


## A flat sign with this outline on cloth.
static func _sign(rig: Rig, place: Transform3D, outline: Array[Vector2], x: float) -> void:
	for i in range(1, outline.size() - 1):
		var a := place * Vector3(x, outline[0].y, outline[0].x)
		var b := place * Vector3(x, outline[i].y, outline[i].x)
		var c := place * Vector3(x, outline[i + 1].y, outline[i + 1].x)
		rig._face(rig.frame * (a - Vector3(x, 0, 0) * 4.0), [rig.frame * a, rig.frame * b, rig.frame * c])


static func _arm(rig: Rig, arm: int, elbow: Vector3, hand: Vector3, side: float) -> void:
	var shoulder := SHOULDER * Vector3(1, 1, side)
	rig.on(arm, Rig.COLD)
	rig.tube(shoulder, elbow, 0.20, 0.17)
	rig.tube(elbow, hand, 0.13, 0.11)
	rig.boulder(LowPoly.at(hand), 0.17, RandomNumberGenerator.new())
	rig.on(arm, Rig.TEAM)
	Tools.sweep(rig, [elbow.lerp(hand, 0.05), elbow.lerp(hand, 0.3), elbow.lerp(hand, 0.86)], [Vector2(0.30, 0.27), Vector2(0.24, 0.23), Vector2(0.17, 0.17)], 8)
	rig.on(arm, Rig.BRASS)
	rig.ring(elbow, hand, 0.86, 0.20, 0.08)
	# A thorn at the elbow.
	rig.horn(elbow + Vector3(0.05, 0.02, 0), elbow + Vector3(-0.25, 0.02, side * 0.06), elbow + Vector3(-0.62, 0.30, side * 0.10), 0.24)


static func _disc(rig: Rig, place: Transform3D, radius: float, back: float, front: float) -> void:
	rig.prism(place * LowPoly.at(Vector3(back, 0, 0), Rig.FORWARD), 16, radius, radius, front - back)
