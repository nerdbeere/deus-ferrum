extends RefCounted
## TEMPEST, the Caged Storm, as the electric arc furnace: a broken lantern of iron that hangs in
## the air. Three electrodes stand on its roof, a storm burns in its torn cage, and a wound ring
## lies around it. Its forearms hang on lightning alone.

const Form := preload("res://tools/saints/shapes.gd")

const ENAMEL := 14.0
const PALE := 15.0
const BOLT := 16.0
const HEART := 17.0
const GRAPHITE := 18.0
const HOT := 19.0
const FACE := 20.0
## The middle of the storm, and of the ring around the lantern.
const MIDDLE := Vector3(0, 4.15, 0)
const RING := Vector3(-0.1, 5.35, 0)
## The cage from bottom to top, as radius and height.
const CAGE: Array[Vector2] = [Vector2(0.72, 2.80), Vector2(1.16, 3.40), Vector2(1.28, 4.15), Vector2(1.14, 4.90), Vector2(0.88, 5.40)]
## Where each arm is fixed: by nothing. Lightning jumps from the roof to this height.
const ARM := Vector3(0, 3.15, 2.38)


## A direction on the ground, in degrees from the front to the right.
static func _out(degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(cos(a), 0, sin(a))


## A bent plate. `rows` are its outer points; its inner side lies `thick` closer to `heart`, a
## line along `along` through that point.
static func _plate(rig: Rig, rows: Array[PackedVector3Array], thick: float, heart: Vector3, along := Vector3.UP) -> void:
	var inner: Array[PackedVector3Array] = []
	var middle := Vector3.ZERO
	for row in rows:
		var line := PackedVector3Array()
		for p in row:
			line.append(p.move_toward(heart + along * (p - heart).dot(along), thick))
			middle += p / (rows.size() * row.size())
		inner.append(line)
	var columns := rows[0].size()
	for i in rows.size() - 1:
		for k in columns - 1:
			var a := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			var b := [inner[i][k], inner[i][k + 1], inner[i + 1][k + 1], inner[i + 1][k]]
			Form.quad(rig, a[0], a[1], a[2], a[3], (b[0] + b[2]) * 0.5)
			Form.quad(rig, b[0], b[1], b[2], b[3], (a[0] + a[2]) * 0.5)
		for k: int in [0, columns - 1]:
			Form.quad(rig, rows[i][k], rows[i + 1][k], inner[i + 1][k], inner[i][k], middle)
	for i: int in [0, rows.size() - 1]:
		for k in columns - 1:
			Form.quad(rig, rows[i][k], rows[i][k + 1], inner[i][k + 1], inner[i][k], middle)


## Thick wire, wound around the y axis of `place`.
static func _winding(rig: Rig, place: Transform3D, radius: float, height: float, turns: int, sides := 12) -> void:
	var one := height / turns
	var paint_ := rig.uv
	for i in turns:
		var y := one * i
		Form.lathe(rig, place, [Vector2(radius * 0.90, y + one * 0.14), Vector2(radius, y + one * 0.36), Vector2(radius, y + one * 0.68), Vector2(radius * 0.90, y + one * 0.90)], sides)
		# Between the turns it is dark.
		rig.uv.y = Rig.HOLE
		Form.lathe(rig, place, [Vector2(radius * 0.90, y - one * 0.10), Vector2(radius * 0.90, y + one * 0.14)], sides)
		rig.uv = paint_


## A stack of bells that keeps the current off the iron.
static func _insulator(rig: Rig, place: Transform3D, radius: float, height: float, bells: int, sides := 10) -> void:
	var profile: Array[Vector2] = []
	var one := height / bells
	for i in bells:
		profile.append(Vector2(radius * 0.58, one * i))
		profile.append(Vector2(radius, one * (i + 0.22)))
		profile.append(Vector2(radius * 0.94, one * (i + 0.42)))
		profile.append(Vector2(radius * 0.58, one * (i + 0.80)))
	profile.append(Vector2(radius * 0.58, height))
	profile.append(Vector2(0.01, height))
	Form.lathe(rig, place, profile, sides)


## Lightning between two points. It is on a joint whose axis is the line between them, so that it
## jumps around and both ends stay where they are.
static func _lightning(rig: Rig, parent: int, from: Vector3, to: Vector3, wild: float, width: float, steps: int, seed_: int, moves := {}) -> int:
	moves.axis = to - from
	moves.spin = moves.get("spin", 9.0 + seed_ % 5)
	var bolt := rig.bone(parent, from, moves)
	rig.on(bolt, BOLT)
	var along := (to - from).normalized()
	var x := along.cross(Vector3.UP if absf(along.y) < 0.8 else Vector3.RIGHT).normalized()
	var z := x.cross(along)
	var last := from
	for i in range(1, steps + 1):
		var share := i / float(steps)
		var angle := (i * 2.4 + seed_ * 1.3)
		var bend := wild * sin(share * PI) * (0.6 + 0.4 * fposmod(i * 0.618 + seed_ * 0.37, 1.0))
		var next := from.lerp(to, share) + (x * cos(angle) + z * sin(angle)) * bend
		rig.beam(last, next, Vector2.ONE * width * (1.0 - 0.35 * share))
		if i % 2 == 1 and i < steps and wild > 0.2:
			# A branch that finds nothing.
			var off := next + (next - last) * 0.55 + (x * cos(angle + 0.8) + z * sin(angle + 0.8)) * wild * 0.9
			rig.beam(next, off, Vector2.ONE * width * 0.65, Vector2.ZERO)
		last = next
	return bolt


## A piece of a ring around the y axis of `place`, from and to in degrees.
static func _band(rig: Rig, place: Transform3D, radius: float, from: float, to: float, size: Vector2, sides := 4) -> void:
	var path: Array[Vector3] = []
	var count := maxi(ceili(absf(to - from) / 14.0), 2)
	for i in count + 1:
		path.append(place * (_out(lerpf(from, to, i / float(count))) * radius))
	Form.sweep(rig, path, [size], sides, place.basis.y)


## Wire around such a piece.
static func _wound_band(rig: Rig, bone: int, place: Transform3D, radius: float, from: float, to: float, turns: int) -> void:
	rig.on(bone, Rig.HOLE)
	_band(rig, place, radius, from, to, Vector2(0.19, 0.26), 6)
	rig.on(bone, Rig.BRASS)
	for i in turns:
		var p := place * (_out(lerpf(from, to, (i + 0.08) / turns)) * radius)
		var q := place * (_out(lerpf(from, to, (i + 0.92) / turns)) * radius)
		Form.sweep(rig, [p, p.lerp(q, 0.5), q], [Vector2(0.21, 0.28), Vector2(0.25, 0.32), Vector2(0.21, 0.28)], 6, place.basis.y)


static func _storm(rig: Rig, torso: int) -> void:
	# A tall splinter of the ember, and smaller ones that grew out of it.
	var storm := rig.bone(torso, MIDDLE, { "axis": Vector3(0.12, 1, 0.06), "spin": 2.6, "pump": 0.07, "rate": 7.0, "cast": Vector4(2, 5, 2, 9) })
	rig.on(storm, HEART)
	# It burns through the hole in the roof, so that one sees it from above too.
	rig.prism(LowPoly.at(MIDDLE), 5, 0.70, 0.52, 1.00)
	rig.prism(LowPoly.at(MIDDLE + Vector3(0, 0.99, 0)), 5, 0.52, 0.0, 1.55)
	rig.prism(LowPoly.at(MIDDLE - Vector3(0, 1.15, 0)), 5, 0.0, 0.68, 1.15)
	for i in 6:
		var y := 0.75 - i * 0.30
		var out := (_out(i * 137.5) * 0.8 + Vector3(0, y, 0)).normalized()
		out = (out + Vector3(0, signf(y) * 0.9, 0)).normalized()
		rig.beam(MIDDLE + out * 0.25, MIDDLE + out * (0.95 + 0.14 * (i % 3)), Vector2(0.30, 0.30), Vector2.ZERO, i * 50.0)
	for i in 4:
		var out := _out(i * 90.0 + 30.0)
		rig.beam(MIDDLE + out * 0.34 + Vector3(0, 0.9, 0), MIDDLE + out * 0.56 + Vector3(0, 1.75 + 0.25 * (i % 2), 0), Vector2(0.20, 0.20), Vector2.ZERO)
	# Bolts that jump to the bars, turning the other way.
	var bolts := rig.bone(torso, MIDDLE, { "axis": Vector3.UP, "spin": -4.3, "idle": 0.8, "rate": 9.0 })
	rig.on(bolts, BOLT)
	for i in 4:
		var turn := Basis(Vector3.UP, i * TAU / 4.0)
		var high := (i % 3 - 1) * 0.60
		var last := MIDDLE + turn * Vector3(0.35, high * 0.4, 0)
		for p: Vector3 in [Vector3(0.70, high * 0.7 + 0.25, 0.20), Vector3(0.80, high - 0.10, -0.14), Vector3(1.14, high + 0.12, 0.08)]:
			var next := MIDDLE + turn * p
			rig.beam(last, next, Vector2(0.075, 0.075))
			last = next
	# And those that got out where the cage is torn.
	_lightning(rig, torso, MIDDLE + Vector3(0.2, 0.25, -0.2), MIDDLE + Vector3(1.75, 0.35, -2.05), 0.30, 0.12, 6, 1)


static func _bar(rig: Rig, torso: int, degrees: float, points: Array[Vector2], sizes: Array[Vector2], paint_: float, twist := 0.0) -> void:
	var path: Array[Vector3] = []
	for i in points.size():
		path.append(_out(degrees + twist * i) * points[i].x + Vector3(0, points[i].y, 0))
	rig.on(torso, paint_)
	Form.sweep(rig, Form.spline(path, 3), sizes, 4, _out(degrees + 90.0))


## The upper arms are gone. What is left is as large as its chest, and lightning carries it.
static func _arm(rig: Rig, torso: int, side: float) -> void:
	var gun := side > 0.0
	var c := ARM * Vector3(1, 1, side)
	var arm := rig.bone(torso, c + Vector3(-0.1, 1.15, 0), {
		"cast": Vector4(0.25, 0.9, -0.5, 1.45) if gun else Vector4(1.1, 0.9, -0.7, 1.45), "attack": 0.12, "idle": 0.06, "pump": 0.08, "rate": 2.9 + side * 0.7,
		"late": 0.02 if gun else 0.05, "loose": 0.2, "brace": 0.15, "rise": 0.10,
	})
	# Along the arm, y of this place points forward.
	var place := Transform3D(Basis(Vector3.BACK, -PI / 2), c)
	rig.on(arm, Rig.COLD)
	Form.lathe(rig, place, [Vector2(0.01, -1.25), Vector2(0.34, -1.22), Vector2(0.44, -0.95), Vector2(0.40, -0.3), Vector2(0.40, 0.60), Vector2(0.46, 0.72), Vector2(0.44, 1.02), Vector2(0.30, 1.12), Vector2(0.01, 1.12)], 10)
	rig.on(arm, Rig.BRASS)
	_winding(rig, place * LowPoly.at(Vector3(0, -0.22, 0)), 0.56, 0.92, 7, 10)
	# A shell over the elbow and one over the wrist, open towards the body.
	for shell: Array in [[[-1.42, -0.95, -0.28], [0.60, 0.80, 0.66], 1.0], [[0.66, 0.90, 1.16], [0.64, 0.66, 0.50], 0.9]]:
		rig.on(arm, ENAMEL)
		var rows: Array[PackedVector3Array] = []
		for k in 3:
			var row := PackedVector3Array()
			for j in 7:
				# From under the outer side over the top, with a ridge above.
				var angle := deg_to_rad(lerpf(-62.0, 142.0, j / 6.0)) * side
				var r: float = shell[1][k] + (0.10 if j == 3 else 0.0)
				var x: float = shell[0][k] + (-0.22 if k == 0 and j == 3 else 0.0)
				row.append(c + Vector3(x, cos(angle) * r, sin(angle) * r))
			rows.append(row)
		_plate(rig, rows, 0.09, c, Vector3.RIGHT)
	rig.on(arm, Rig.STEEL)
	for x: float in [-0.36, 0.72]:
		for degrees: float in [-45.0, -5.0, 40.0, 85.0, 125.0]:
			var angle := deg_to_rad(degrees) * side
			rig.box(LowPoly.at(c + Vector3(x, cos(angle) * 0.71, sin(angle) * 0.71), Vector3(rad_to_deg(angle), 0, 0)), Vector3(0.10, 0.10, 0.10))
	# Where the elbow was, the iron is split.
	rig.on(arm, Rig.BURNT)
	for k in 5:
		var around := Vector3.UP.rotated(Vector3.RIGHT, k * TAU / 5.0 + 0.3)
		rig.horn(c + Vector3(-1.0, 0, 0) + around * 0.28, c + Vector3(-1.5, 0, 0) + around * 0.34, c + Vector3(-1.75 - 0.22 * (k % 3), 0, 0) + around * (0.50 + 0.10 * (k % 2)), 0.28)
	# The pole that catches the lightning from the roof.
	var pole := LowPoly.at(c + Vector3(-0.62, 0.66, -side * 0.10), Vector3(-side * 14.0, 0, 8))
	rig.on(arm, PALE)
	_insulator(rig, pole, 0.25, 0.46, 3, 8)
	rig.on(arm, HOT)
	rig.prism(pole * LowPoly.at(Vector3(0, 0.44, 0)), 6, 0.11, 0.03, 0.22)
	_lightning(rig, arm, pole * Vector3(0, 0.60, 0), Vector3(-0.1, 4.95, side * 1.80), 0.26, 0.14, 5, 7 if gun else 9)
	if gun:
		_fork(rig, arm, c)
	else:
		_claw(rig, arm, c)


static func _fork(rig: Rig, arm: int, c: Vector3) -> void:
	for k: float in [-1.0, 1.0]:
		var path := Form.spline([c + Vector3(0.95, 0, k * 0.16), c + Vector3(1.35, 0.02, k * 0.50), c + Vector3(2.10, 0.03, k * 0.47), c + Vector3(3.15, 0, k * 0.20)], 4)
		rig.on(arm, Rig.STEEL)
		Form.sweep(rig, path, [Vector2(0.20, 0.15), Vector2(0.19, 0.13), Vector2(0.16, 0.10), Vector2(0.02, 0.02)], 4, Vector3.UP.cross(Vector3.RIGHT))
		rig.on(arm, PALE)
		for x: float in [1.52, 1.72]:
			rig.ring(c + Vector3(1.3, 0.02, k * 0.50), c + Vector3(2.1, 0.03, k * 0.47), (x - 1.3) / 0.8, 0.27, 0.10, 8)
		rig.on(arm, Rig.BRASS)
		rig.ring(c + Vector3(1.3, 0.02, k * 0.50), c + Vector3(2.1, 0.03, k * 0.47), 0.80, 0.22, 0.20, 8)
		rig.on(arm, Rig.STEEL)
		rig.beam(c + Vector3(1.40, 0, k * 0.55), c + Vector3(1.18, 0.05, k * 1.02), Vector2(0.18, 0.18), Vector2.ZERO)
	_lightning(rig, arm, c + Vector3(1.10, 0, 0), c + Vector3(3.05, 0, 0), 0.24, 0.13, 6, 8, { "cast": Vector4(4, 6, 2, 8) })


## A claw around a spark that wants to grow into a ball.
static func _claw(rig: Rig, arm: int, c: Vector3) -> void:
	for i in 4:
		var around := Vector3.UP.rotated(Vector3.RIGHT, PI / 4.0 + i * PI / 2.0)
		rig.on(arm, Rig.STEEL)
		var path := Form.spline([c + Vector3(0.95, 0, 0) + around * 0.26, c + Vector3(1.35, 0, 0) + around * 0.72, c + Vector3(1.95, 0, 0) + around * 0.74, c + Vector3(2.55, 0, 0) + around * 0.22], 3)
		Form.sweep(rig, path, [Vector2(0.15, 0.13), Vector2(0.14, 0.11), Vector2(0.10, 0.08), Vector2(0.01, 0.01)], 4, Vector3.RIGHT.cross(around))
		rig.on(arm, Rig.BRASS)
		rig.ring(path[2], path[4], 0.6, 0.19, 0.16, 6)
	var spark := rig.bone(arm, c + Vector3(1.72, 0, 0), { "axis": Vector3(1, 0.4, 0.3), "spin": 5.0, "pump": 0.05, "rate": 9.0, "cast": Vector4(9, 4, 2, 9) })
	rig.on(spark, HEART)
	var at := c + Vector3(1.72, 0, 0)
	rig.prism(LowPoly.at(at), 6, 0.34, 0.0, 0.42)
	rig.prism(LowPoly.at(at - Vector3(0, 0.42, 0)), 6, 0.0, 0.34, 0.42)


## A link of round iron, with its long side along `along`.
static func _link(rig: Rig, at: Vector3, along: Vector3, across: Vector3, length: float, width: float, thick: float) -> void:
	var path: Array[Vector3] = []
	for p: Vector2 in [Vector2(0, 1), Vector2(0.72, 0.62), Vector2(0.72, -0.62), Vector2(0, -1), Vector2(-0.72, -0.62), Vector2(-0.72, 0.62), Vector2(0, 1)]:
		path.append(at + across * p.x * width + along * p.y * length)
	Form.sweep(rig, path, [Vector2(thick, thick)], 4, along.cross(across).normalized(), false)
