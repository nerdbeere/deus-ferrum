class_name CoreMesh
## The Core: a foundry as large as a cathedral, and all of it works to keep one small ember
## alive. Eight claws hold it above the furnace. Bellows breathe, gears turn, chains pull,
## and four stacks with spires in the color of the team stand around it. The camera looks
## from the south, which is +Z. As it takes damage, claws and parts of the halo break off.
## The furnace has marked it: one stack broke and is strapped, and the foundation is split.

const EMBER := Vector3(0, 10.0, 0)
## The stack that broke stands in the north, where all of it can be seen.
const BROKEN := 2


static func build() -> Rig:
	var rig := Rig.new()
	var body := rig.bone(0, Vector3.ZERO)
	# The camera never sees a face that looks down. Parts that tumble clear this.
	rig.hidden = [Vector3.DOWN]
	_plinth(rig, body)
	_split(rig, body)
	_furnace(rig, body)
	_claws(rig, body)
	for i in 4:
		_tower(rig, body, 45.0 + i * 90.0, i == BROKEN)
	for side: float in [-1.0, 1.0]:
		_bellows(rig, body, side)
	_gears(rig, body)
	return rig


static func _around(degrees: float, radius: float, height: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


static func _turned(degrees: float) -> Transform3D:
	return LowPoly.at(Vector3.ZERO, Vector3(0, -degrees, 0))


static func _plinth(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, -0.6, 0)), 16, 8.0, 7.6, 1.1)
	rig.prism(LowPoly.at(Vector3(0, 0.5, 0)), 16, 7.0, 6.5, 0.9)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 0.46, 0)), 16, 7.62, 7.55, 0.12)
	rig.on(body, Rig.STEEL)
	rig.rivets(LowPoly.at(Vector3(0, 0.62, 0)), 7.3, 16, 0.24)
	# Runners in which the last of the melt comes down from the tap holes.
	for i in 4:
		var place := _turned(i * 90.0)
		rig.on(body, Rig.RUST)
		rig.plank(place, Vector3(3.9, 2.35, 0), Vector3(7.7, 0.55, 0), Vector2(0.5, 2.3))
		rig.on(body, Rig.COLD)
		for z: float in [-1.0, 1.0]:
			rig.plank(place * LowPoly.at(Vector3(0, 0, z)), Vector3(3.9, 2.7, 0), Vector3(7.8, 0.85, 0), Vector2(0.5, 0.42))
		rig.on(body, Rig.MELT)
		rig.plank(place, Vector3(3.9, 2.62, 0), Vector3(7.9, 0.74, 0), Vector2(0.12, 1.5), Vector2(1, 1.1))
		rig.box(place * LowPoly.at(Vector3(4.6, 2.75, 0)), Vector3(0.5, 1.2, 1.5), Vector2(0.8, 0.7))
		rig.on(body, Rig.COLD)
		rig.box(place * LowPoly.at(Vector3(4.55, 3.55, 0)), Vector3(1.0, 0.5, 2.5), Vector2(0.7, 0.85))


## The foundation burst in the south, melt stands in the split, and two clamps hold it.
static func _split(rig: Rig, body: int) -> void:
	var points: Array[Vector3] = [
		_around(71.0, 4.6, 1.42), _around(62.0, 5.5, 1.42), _around(70.0, 6.38, 1.42),
		_around(64.0, 6.9, 0.60), _around(70.0, 7.5, 0.60), _around(68.0, 7.9, -0.05),
	]
	var widths: Array[float] = [1.25, 1.1, 0.9, 0.75, 0.5]
	for i in widths.size():
		rig.on(body, Rig.HOLE)
		_strip(rig, points[i], points[i + 1], widths[i], 0.10)
		rig.on(body, Rig.MELT)
		_strip(rig, points[i] + Vector3(0, 0.07, 0), points[i + 1] + Vector3(0, 0.07, 0), widths[i] * 0.42, 0.04)
	# One lip of it has heaved up.
	rig.on(body, Rig.BURNT)
	rig.box(LowPoly.at(_around(73.0, 5.6, 1.45), Vector3(0, -70, 20)), Vector3(1.5, 0.24, 0.8), Vector2(0.6, 0.6))
	rig.on(body, Rig.STEEL)
	for clamp: Vector2 in [Vector2(5.15, 1.55), Vector2(6.05, 1.55)]:
		_strip(rig, _around(56.0, clamp.x, clamp.y), _around(77.0, clamp.x + 0.1, clamp.y), 0.24, 0.16)


## A flat bar from `a` to `b`, its ends open.
static func _strip(rig: Rig, a: Vector3, b: Vector3, width: float, thick: float) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	rig.box(Transform3D(Basis(side, along, side.cross(along)), (a + b) * 0.5), Vector3(width, a.distance_to(b), thick), Vector2.ONE, Vector2.ZERO, false)


## A shaft furnace, held together by ribs.
static func _furnace(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 1.3, 0)), 16, 4.5, 5.0, 1.6)
	rig.prism(LowPoly.at(Vector3(0, 2.9, 0)), 16, 5.0, 3.1, 4.0, false)
	rig.on(body, Rig.RUST)
	for y: float in [3.9, 5.2]:
		var radius := lerpf(5.0, 3.1, (y - 2.9) / 4.0) + 0.09
		rig.prism(LowPoly.at(Vector3(0, y, 0)), 16, radius, radius - 0.12, 0.26, false)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 2.72, 0)), 16, 5.16, 5.16, 0.30)
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 6.8, 0)), 16, 3.2, 3.75, 0.55)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 7.3, 0)), 16, 3.8, 3.8, 0.16)
	for i in 8:
		var place := _turned(22.5 + i * 45.0)
		# Shields in the color of the army, and iron ribs between them.
		rig.on(body, Rig.TEAM)
		rig.plank(place, Vector3(4.95, 3.15, 0), Vector3(3.55, 6.3, 0), Vector2(0.22, 1.7), Vector2(1, 0.62))
		rig.on(body, Rig.BRASS)
		rig.plank(place, Vector3(5.05, 3.3, 0), Vector3(3.68, 6.1, 0), Vector2(0.18, 0.26), Vector2(1, 0.6))
		rig.on(body, Rig.COLD)
		var rib := _turned(i * 45.0)
		rig.plank(rib, Vector3(5.7, 1.2, 0), Vector3(5.1, 3.1, 0), Vector2(1.0, 0.6), Vector2(0.9, 0.9))
		rig.plank(rib, Vector3(5.15, 3.0, 0), Vector3(3.4, 7.1, 0), Vector2(0.8, 0.5), Vector2(0.7, 0.8))
	# Grates low down, where one can look into the fire.
	for i in 8:
		var place := _turned(22.5 + i * 45.0)
		rig.on(body, Rig.HOLE)
		rig.box(place * LowPoly.at(Vector3(4.65, 2.05, 0)), Vector3(0.7, 1.15, 1.9), Vector2(1, 0.75))
		rig.on(body, Rig.FIRE)
		rig.box(place * LowPoly.at(Vector3(4.80, 1.85, 0)), Vector3(0.5, 0.55, 1.6), Vector2(1, 0.75))
		rig.on(body, Rig.COLD)
		for z: float in [-0.5, 0.0, 0.5]:
			rig.box(place * LowPoly.at(Vector3(5.07, 2.05, z)), Vector3(0.12, 1.1, 0.16), Vector2.ONE, Vector2.ZERO, false)
	# Its open throat, wide and almost empty.
	rig.on(body, Rig.HOLE)
	rig.prism(LowPoly.at(Vector3(0, 7.44, 0)), 16, 3.3, 3.3, 0.06)
	rig.on(body, Rig.BURNT)
	rig.prism(LowPoly.at(Vector3(0, 7.48, 0)), 14, 2.9, 2.2, 0.10)
	rig.on(body, Rig.MELT)
	rig.prism(LowPoly.at(Vector3(0, 7.56, 0)), 10, 1.15, 1.05, 0.05)


## They hold the ember and never quite touch it. The halo of thorns turns around it.
static func _claws(rig: Rig, body: int) -> void:
	for i in 8:
		var place := _turned(22.5 + i * 45.0)
		var claw := rig.bone(body, place * Vector3(3.6, 7.2, 0), {
			"axis": place.basis * Vector3.BACK, "idle": 0.03, "rate": 1.15,
		}) if i % 2 == 0 else body
		# Broken off as the Core takes damage.
		var level: float = [0.0, 0.62, 0.0, 0.34, 0.8, 0.0, 0.48, 0.2][i]
		# The camera looks from the south: there they are lower, and the ember stays in sight.
		var high := 1.0 if (place * Vector3.RIGHT).z < 0.3 else 0.55
		rig.on(claw, Rig.COLD, level)
		rig.plank(place, Vector3(3.5, 7.0, 0), Vector3(4.5, 7.2 + 2.1 * high, 0), Vector2(0.95, 0.75), Vector2(0.8, 0.8))
		rig.plank(place, Vector3(4.5, 7.05 + 2.1 * high, 0), Vector3(3.7, 7.2 + 4.3 * high, 0), Vector2(0.78, 0.6), Vector2(0.7, 0.75))
		rig.on(claw, Rig.STEEL, level)
		rig.plank(place, Vector3(3.78, 7.05 + 4.2 * high, 0), Vector3(1.75, 7.2 + 5.2 * high, 0), Vector2(0.55, 0.45), Vector2.ZERO)
		rig.on(claw, Rig.BRASS, level)
		rig.box(place * LowPoly.at(Vector3(4.48, 7.15 + 2.1 * high, 0)), Vector3(0.95, 0.6, 0.92))
	var halo := rig.bone(body, EMBER, { "axis": Vector3(0.16, 1, 0.1), "spin": 0.22, "way": Vector3.UP, "pump": 0.12, "rate": 0.9 })
	# The halo and the ember turn around leaning axes: their undersides come up.
	rig.hidden = []
	rig.on(halo, Rig.BRASS)
	for i in 20:
		if i in [6, 7]:
			continue
		var level := 0.7 if i in [13, 14, 15] else 0.0
		rig.on(halo, Rig.BRASS, level)
		var a := _around(i * 18.0, 2.3, EMBER.y)
		var b := _around((i + 1) * 18.0, 2.3, EMBER.y)
		# Open ends only where another segment meets them.
		rig.beam(a, b, Vector2(0.27, 0.27), Vector2.ONE, 0.0, i in [5, 8, 12, 15])
		rig.beam(a, _around(i * 18.0 + 5.0, 3.35 if i % 2 == 0 else 2.85, EMBER.y + (0.25 if i % 4 == 0 else -0.12)), Vector2(0.20, 0.20), Vector2.ZERO)
	var ember := rig.bone(body, EMBER, { "axis": Vector3(0.3, 1, 0.2), "spin": -0.7, "way": Vector3.UP, "pump": 0.14, "rate": 1.7 })
	rig.on(ember, Rig.EMBER)
	rig.prism(LowPoly.at(EMBER), 6, 0.62, 0.0, 1.05)
	rig.prism(LowPoly.at(EMBER, Vector3(180, 0, 0)), 6, 0.62, 0.0, 0.85)
	rig.on(ember, Rig.GLOW)
	for i in 3:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 3.0), EMBER)
		rig.beam(turn * Vector3(0.95, -0.35, 0), turn * Vector3(0.8, 0.55, 0.2), Vector2(0.20, 0.14), Vector2.ZERO)
	rig.hidden = [Vector3.DOWN]


## A smokestack between four tall blades in the color of the army, chained to the furnace.
static func _tower(rig: Rig, body: int, degrees: float, broken: bool) -> void:
	var place := LowPoly.at(_around(degrees, 6.5, 0), Vector3(0, -degrees, 0))
	# Those in the south are lower, or they would hide the ember.
	var is_south := place.origin.z > 0.0
	var high := 5.8 if is_south else 10.2
	rig.on(body, Rig.COLD)
	rig.box(place * LowPoly.at(Vector3(0, 1.0, 0)), Vector3(2.9, 2.2, 2.9), Vector2(0.84, 0.84))
	rig.on(body, Rig.BRASS)
	rig.box(place * LowPoly.at(Vector3(0, 2.12, 0)), Vector3(2.55, 0.2, 2.55))
	if broken:
		_broken_stack(rig, body, place, high)
	else:
		rig.on(body, Rig.COLD)
		rig.prism(place * LowPoly.at(Vector3(0, 2.0, 0)), 10, 1.18, 0.88, high - 2.0, false)
		rig.prism(place * LowPoly.at(Vector3(0, high, 0)), 10, 0.90, 1.32, 0.62, false)
		rig.on(body, Rig.BRASS)
		rig.prism(place * LowPoly.at(Vector3(0, high + 0.58, 0)), 10, 1.38, 1.38, 0.15)
		rig.on(body, Rig.HOLE)
		rig.prism(place * LowPoly.at(Vector3(0, high + 0.74, 0)), 10, 1.18, 1.18, 0.02)
		rig.on(body, Rig.GLOW)
		rig.prism(place * LowPoly.at(Vector3(0, high + 0.75, 0)), 8, 0.46, 0.38, 0.05)
	rig.on(body, Rig.RUST)
	for y: float in [0.42, 0.58, 0.74, 0.9]:
		if not broken or y < 0.6:
			rig.prism(place * LowPoly.at(Vector3(0, high * y, 0)), 10, 1.20 - y * 0.24, 1.18 - y * 0.24, 0.17, false)
	for i in 4:
		var turn := place * _turned(45.0 + i * 90.0)
		# The blades lean away and end in points above the mouth.
		rig.on(body, Rig.COLD)
		rig.plank(turn, Vector3(1.85, 1.2, 0), Vector3(1.22, high * 0.62, 0), Vector2(0.55, 0.30), Vector2(0.7, 1))
		rig.on(body, Rig.TEAM)
		if broken and i == 1:
			# Snapped, with a burnt splinter left standing.
			rig.plank(turn, Vector3(1.25, high * 0.52, 0), Vector3(1.60, high * 0.86, 0), Vector2(0.62, 0.24), Vector2(1.05, 1))
			rig.on(body, Rig.BURNT)
			rig.plank(turn, Vector3(1.60, high * 0.85, 0), Vector3(1.50, high * 1.04, 0.0), Vector2(0.5, 0.22), Vector2.ZERO)
			continue
		rig.plank(turn, Vector3(1.25, high * 0.52, 0), Vector3(1.72, high + 0.55, 0), Vector2(0.62, 0.24), Vector2(1.1, 1))
		rig.plank(turn, Vector3(1.70, high + 0.5, 0), Vector3(1.55, high + (2.2 if is_south else 3.3), 0), Vector2(0.66, 0.24), Vector2.ZERO)
		rig.on(body, Rig.BRASS)
		rig.plank(turn, Vector3(0.95, high * 0.80, 0), Vector3(1.6, high * 0.80, 0), Vector2(0.26, 0.34))
	if is_south:
		# A long banner of the army.
		for i in 4:
			rig.on(body, Rig.CLOTH)
			rig.hang(5.0, -4.6)
			var x := place.origin.x
			var z := place.origin.z + 1.75
			rig.beam(Vector3(x, 5.0 - i * 0.8, z), Vector3(x, 4.2 - i * 0.8, z), Vector2(1.15, 0.07), Vector2(0.97 if i < 3 else 0.1, 1))
		rig.on(body, Rig.BRASS)
		rig.beam(Vector3(place.origin.x - 0.8, 5.05, place.origin.z + 1.72), Vector3(place.origin.x + 0.8, 5.05, place.origin.z + 1.72), Vector2(0.18, 0.18))
	rig.on(body, Rig.STEEL)
	rig.chain(place * Vector3(-0.9, high * (0.58 if broken else 0.86), 0), _around(degrees, 3.8, 7.3), 1.15)


## The stack broke in the middle. Its head was set back askew and strapped over the gap,
## through which the fire shows.
static func _broken_stack(rig: Rig, body: int, place: Transform3D, high: float) -> void:
	var at := high * 0.68
	var head := place * LowPoly.at(Vector3(0.1, at + 0.95, 0.75), Vector3(24, 0, -6))
	var length := high - at - 0.6
	rig.on(body, Rig.COLD)
	rig.prism(place * LowPoly.at(Vector3(0, 2.0, 0)), 10, 1.18, 1.02, at - 2.0, false)
	rig.prism(head, 10, 1.02, 0.88, length, false)
	rig.prism(head * LowPoly.at(Vector3(0, length, 0)), 10, 0.90, 1.32, 0.62, false)
	rig.on(body, Rig.BRASS)
	rig.prism(head * LowPoly.at(Vector3(0, length + 0.58, 0)), 10, 1.38, 1.38, 0.15)
	rig.on(body, Rig.HOLE)
	rig.prism(head * LowPoly.at(Vector3(0, length + 0.74, 0)), 10, 1.18, 1.18, 0.02)
	rig.prism(place * LowPoly.at(Vector3(0, at, 0)), 10, 1.02, 1.02, 0.02)
	rig.on(body, Rig.FIRE)
	rig.prism(place * LowPoly.at(Vector3(0, at + 0.03, 0)), 8, 0.78, 0.4, 0.4)
	rig.on(body, Rig.BURNT)
	for angle: float in [20.0, 105.0, 190.0, 300.0]:
		rig.beam(place * _around(angle, 0.94, at - 0.1), place * _around(angle + 12.0, 1.08, at + (0.85 if angle < 100.0 else 0.5)), Vector2(0.30, 0.62), Vector2.ZERO)
		rig.beam(head * _around(angle + 50.0, 0.92, 0.15), head * _around(angle + 40.0, 1.0, -0.45), Vector2(0.28, 0.5), Vector2.ZERO)
	rig.on(body, Rig.STEEL)
	for angle: float in [60.0, 150.0, 280.0]:
		rig.beam(place * _around(angle, 1.16, at - 0.8), head * _around(angle, 1.08, 1.0), Vector2(0.34, 0.46))
	rig.prism(place * LowPoly.at(Vector3(0, at - 0.75, 0)), 10, 1.20, 1.18, 0.30, false)
	rig.prism(head * LowPoly.at(Vector3(0, 0.75, 0)), 10, 1.10, 1.08, 0.28, false)


## Lungs of leather and iron on both sides.
static func _bellows(rig: Rig, body: int, side: float) -> void:
	var z := 0.0
	var x := side * 7.0
	rig.on(body, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(x, 1.0, z)), Vector3(2.5, 0.35, 2.9), Vector2(0.95, 0.95))
	rig.tube(Vector3(side * 6.0, 2.6, 0), Vector3(side * 4.4, 3.2, 0), 0.55, 0.42)
	for i in 5:
		var share := (i + 1) / 5.0
		var fold := rig.bone(body, Vector3(x, 1.1, z), { "way": Vector3.UP, "pump": 0.42 * share, "rate": 1.25 }) if i in [1, 3, 4] else body
		var y := 1.25 + i * 0.42
		if i < 4:
			rig.on(fold, Rig.RUST)
			rig.box(LowPoly.at(Vector3(x, y, z)), Vector3(2.0, 0.26, 2.4), Vector2(1.14, 1.12))
			rig.box(LowPoly.at(Vector3(x, y + 0.24, z), Vector3(180, 0, 0)), Vector3(2.0, 0.26, 2.4), Vector2(1.14, 1.12))
		else:
			rig.on(fold, Rig.COLD)
			rig.box(LowPoly.at(Vector3(x, y + 0.05, z)), Vector3(2.5, 0.3, 2.9), Vector2(0.86, 0.86))
			rig.on(fold, Rig.TEAM)
			rig.box(LowPoly.at(Vector3(x, y + 0.27, z)), Vector3(1.5, 0.18, 1.9), Vector2(0.8, 0.8))
			rig.on(fold, Rig.BRASS)
			rig.beam(Vector3(x, y + 0.3, z), Vector3(x, y + 0.95, z), Vector2(0.3, 0.3))


static func _gears(rig: Rig, body: int) -> void:
	# They turn, so every side of a tooth comes round.
	rig.hidden = []
	for wheel: Array in [[Vector3(-2.2, 3.7, 4.95), 1.55, 0.5, 14], [Vector3(2.0, 4.3, 4.65), 1.2, -0.67, 10], [Vector3(2.9, 2.7, 5.2), 0.8, 1.0, 8]]:
		var at: Vector3 = wheel[0]
		var turning := rig.bone(body, at, { "axis": Vector3(0, 0.33, 1), "spin": wheel[2] })
		var place := LowPoly.at(at, Vector3(72, 0, 0))
		rig.on(turning, Rig.BRASS if wheel[2] > 0.0 else Rig.STEEL)
		rig.gear(place, wheel[1], 0.28, wheel[3])
		rig.on(turning, Rig.COLD)
		rig.prism(place * LowPoly.at(Vector3(0, 0.02, 0)), 8, wheel[1] * 0.62, wheel[1] * 0.62, 0.30)
		rig.on(turning, Rig.BRASS)
		for k in 3:
			rig.box(place * LowPoly.at(Vector3(0, 0.30, 0), Vector3(0, k * 60.0, 0)), Vector3(wheel[1] * 1.4, 0.12, 0.16))
