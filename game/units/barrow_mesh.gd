class_name BarrowMesh
## The commander "Barrow, the Wreck Eater": a wide hopper on six short legs. Its maw is
## open to the sky: two drums grind, and what they have not devoured yet sticks out. The
## heap in it grows with its load. A hook on a chain on its right, a press on its left.


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	# It carries its load with care, and all that hangs on it follows late.
	rig.gait = Vector4(0.62, 0.66, 0.38, 0.09)
	rig.weight = Vector4(0.13, 0.04, 0.03, 0.10)
	rig.temper = Vector4(0.11, 3.2, 0.08, 0.42)
	var body := rig.bone(0, Vector3(0, 1.4, 0), {
		"cast": Vector4(-0.10, -0.22, -0.18, 0.30), "push": Vector4(0, -0.25, 0.1, 0.25), "attack": 0.03, "idle": 0.014, "pump": 0.03, "rate": 1.0, "jolt": -0.015,
	})
	var torso := rig.bone(body, Vector3(0, 1.7, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.07, "cast": Vector4(0.22, 0, 0, 0), "attack": 0.03, "late": 0.03, "loose": 0.05,
	})
	for side: float in [-1.0, 1.0]:
		for i in 3:
			_leg(rig, side, i)
	_belly(rig, body, torso)
	_maw(rig, torso)
	_heap(rig, torso)
	_mask(rig, torso)
	_hook(rig, torso)
	_press(rig, torso)
	return rig


## One after the other, like those of a beast under a load.
static func _leg(rig: Rig, side: float, i: int) -> void:
	var x := 1.05 - i * 1.05
	var hip := Vector3(x * 0.75, 1.35, side * 0.80)
	var knee := Vector3(x * 1.10, 1.38, side * 1.66)
	var foot := Vector3(x * 1.22, 0.22, side * 1.90)
	# It rears up before it tramples.
	var leg := rig.leg(hip, knee, foot, fposmod(i / 3.0 + (0.5 if side > 0.0 else 0.0), 1.0), 0.6 if i == 0 else 0.0, 2)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.tube(hip, knee, 0.27, 0.24, 6)
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM if i != 1 else Rig.RUST)
	rig.beam(hip + Vector3(0, 0.24, side * 0.15), knee + Vector3(0, 0.24, side * 0.02), Vector2(0.62, 0.18), Vector2(0.85, 1))
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.tube(knee, foot, 0.27, 0.36, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(knee + Vector3(0, 0.10, side * 0.16), foot + Vector3(0, 0.10, side * 0.26), Vector2(0.46, 0.14), Vector2(1.1, 1))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.prism(LowPoly.at(knee + Vector3(-0.0, 0, 0), Vector3(0, 0, 90)) * LowPoly.at(Vector3(0, -0.28, 0)), 6, 0.26, 0.26, 0.56)
	rig.on_leg(leg, Rig.FOOT, Rig.RUST)
	rig.prism(LowPoly.at(foot + Vector3(0, -0.22, 0)), 6, 0.50, 0.34, 0.30)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for turn: float in [-46.0, 0.0, 46.0]:
		var toe := Vector3(0, 0, side).rotated(Vector3.UP, deg_to_rad(turn))
		rig.beam(foot + toe * 0.30 + Vector3(0, -0.10, 0), foot + toe * 0.78 + Vector3(0, -0.22, 0), Vector2(0.22, 0.24), Vector2(0.1, 0.2))
	# A piston behind the shin, a tusk on the knee, and bolts.
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	rig.tube(knee + Vector3(-0.30, -0.10, 0), foot + Vector3(-0.34, 0.10, 0), 0.075, -1.0, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(knee + Vector3(0, 0.14, side * 0.18), knee + Vector3(0, 0.62, side * 0.46), Vector2(0.26, 0.24), Vector2.ZERO)
	for share: float in [0.22, 0.72]:
		for along: float in [-0.15, 0.15]:
			rig.box(LowPoly.at((knee + Vector3(along, 0.10, side * 0.24)).lerp(foot + Vector3(along, 0.10, side * 0.34), share)), Vector3(0.08, 0.08, 0.08))
	rig.on_leg(leg, Rig.THIGH, Rig.BRASS)
	rig.ring(hip, knee, 0.72, 0.31, 0.10, 6)


static func _belly(rig: Rig, body: int, torso: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 1.22, 0)), Vector3(2.0, 0.56, 1.5), Vector2(1.1, 1.1))
	rig.on(body, Rig.RUST)
	rig.box(LowPoly.at(Vector3(0, 1.50, 0)), Vector3(2.3, 0.16, 1.8))
	# Chains and scraps hang below it.
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.chain(Vector3(-0.8, 1.35, side * 0.95), Vector3(0.0, 0.95, side * 1.02), 0.30)
		rig.chain(Vector3(0.0, 0.95, side * 1.02), Vector3(0.8, 1.35, side * 0.95), 0.30)
	# What it counts hangs on hooks along its sides.
	for side: float in [-1.0, 1.0]:
		rig.on(body, Rig.BRASS)
		for i in 6:
			rig.box(LowPoly.at(Vector3(-0.95 + i * 0.38, 1.50, side * 0.93)), Vector3(0.11, 0.11, 0.09))
		rig.on(body, Rig.RUST)
		rig.gear(LowPoly.at(Vector3(0.0, 0.72, side * 1.00), Vector3(90, 0, 0)), 0.24, 0.09, 8)
		rig.on(body, Rig.STEEL)
		rig.chain(Vector3(0.52, 1.18, side * 0.99), Vector3(0.54, 0.74, side * 1.02), 0.16)
		rig.beam(Vector3(0.54, 0.78, side * 1.02), Vector3(0.54, 0.44, side * 1.02), Vector2(0.20, 0.24), Vector2(0.6, 0.2))
	# The hopper, wider above than below. The left side ran in the furnace.
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.1, 2.12, 0)), Vector3(2.1, 1.10, 1.80), Vector2(1.34, 1.38))
	rig.on(torso, Rig.TEAM)
	rig.beam(Vector3(0.96, 1.68, 0), Vector3(1.34, 2.60, 0), Vector2(0.16, 1.25), Vector2(1, 1.25))
	for side: float in [-1.0, 1.0]:
		rig.on(torso, Rig.TEAM if side > 0.0 else Rig.BURNT)
		for x: float in [-0.72, 0.42]:
			rig.beam(Vector3(x, 1.70, side * 0.93), Vector3(x * 1.2, 2.56, side * 1.24), Vector2(0.86, 0.14), Vector2(1.15, 1))
		rig.on(torso, Rig.BRASS)
		rig.beam(Vector3(-0.15, 1.60, side * 0.96), Vector3(-0.18, 2.70, side * 1.32), Vector2(0.17, 0.20))
	# Staves and bolts hold the hopper, and nails keep others away from the load.
	for side: float in [-1.0, 1.0]:
		rig.on(torso, Rig.STEEL)
		for x: float in [-0.72, 0.42]:
			rig.beam(Vector3(x - 0.24, 1.78, side * 1.02), Vector3(x * 1.2 - 0.28, 2.50, side * 1.30), Vector2(0.09, 0.07))
			rig.beam(Vector3(x + 0.24, 1.78, side * 1.02), Vector3(x * 1.2 + 0.28, 2.50, side * 1.30), Vector2(0.09, 0.07))
			rig.beam(Vector3(x * 1.1, 2.16, side * 1.14), Vector3(x * 1.2, 2.42, side * 1.64), Vector2(0.20, 0.20), Vector2.ZERO)
		rig.on(torso, Rig.BRASS)
		for z: float in [0.16, 0.46]:
			rig.box(LowPoly.at(Vector3(1.08, 1.80, side * z), Vector3(0, 0, -22)), Vector3(0.10, 0.10, 0.10))
	for z: float in [-0.30, 0.0, 0.30]:
		rig.on(torso, Rig.COLD)
		rig.beam(Vector3(-1.34, 1.68, z), Vector3(-1.54, 2.34, z), Vector2(0.08, 0.08))
	# A furnace door at the back lets the slag out.
	rig.on(torso, Rig.HOLE)
	rig.beam(Vector3(-1.18, 1.75, 0), Vector3(-1.42, 2.45, 0), Vector2(0.18, 0.95))
	rig.on(torso, Rig.MELT)
	rig.beam(Vector3(-1.24, 1.72, 0), Vector3(-1.38, 2.10, 0), Vector2(0.18, 0.70), Vector2(1, 0.7))


## Its relic, and its ember far down in it.
static func _maw(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(-0.1, 2.68, 0)), Vector3(2.60, 0.06, 2.30))
	rig.on(torso, Rig.EMBER)
	for x: float in [-1.08, -0.10, 0.88]:
		rig.box(LowPoly.at(Vector3(x, 2.72, 0)), Vector3(0.30, 0.05, 1.90))
	# Lips of thick plates, bent outward. One is torn off.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var x := -1.0 + i * 0.90
			rig.on(torso, Rig.BURNT if side < 0.0 and i == 1 else Rig.TEAM)
			rig.beam(Vector3(x, 2.60, side * 1.20), Vector3(x * 1.08, 3.16 - 0.10 * i, side * 1.56), Vector2(0.80, 0.20), Vector2(0.80, 1))
			rig.on(torso, Rig.STEEL)
			rig.beam(Vector3(x * 1.08, 3.12 - 0.10 * i, side * 1.53), Vector3(x * 1.10, 3.34 - 0.10 * i, side * 1.42), Vector2(0.64, 0.15), Vector2(0.55, 0.4))
			# Teeth that bend inward.
			for k: float in [-0.22, 0.22]:
				rig.beam(Vector3(x * 1.10 + k, 3.20 - 0.10 * i, side * 1.48), Vector3(x * 1.06 + k * 0.8, 3.56 - 0.10 * i, side * 1.16), Vector2(0.17, 0.15), Vector2.ZERO)
			rig.on(torso, Rig.BRASS)
			for k: float in [-0.26, 0.26]:
				rig.box(LowPoly.at(Vector3(x * 1.02 + k, 2.78, side * 1.42)), Vector3(0.10, 0.10, 0.10))
	for z: float in [-0.78, 0.0, 0.78]:
		rig.on(torso, Rig.TEAM)
		rig.beam(Vector3(-1.46, 2.60, z), Vector3(-1.86, 3.30, z * 1.1), Vector2(0.20, 0.70), Vector2(1, 0.8))
		rig.on(torso, Rig.STEEL)
		rig.beam(Vector3(-1.83, 3.26, z * 1.1), Vector3(-1.72, 3.52, z * 1.1), Vector2(0.15, 0.56), Vector2(0.4, 0.55))
		for k: float in [-0.18, 0.18]:
			rig.beam(Vector3(-1.80, 3.34, z * 1.1 + k), Vector3(-1.44, 3.76, z * 1.06 + k * 0.8), Vector2(0.16, 0.16), Vector2.ZERO)
		if z < 0.5:
			rig.on(torso, Rig.STEEL)
			rig.beam(Vector3(1.26, 2.62, z), Vector3(1.52, 2.88, z), Vector2(0.18, 0.66), Vector2(0.6, 0.7))
	# Two drums with blades turn against each other.
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(-0.1 + side * 0.50, 2.74, 0)
		var drum := rig.bone(torso, middle, { "axis": Vector3.BACK, "spin": -side * 1.1, "cast": Vector4(0, -side * 9.0, 0, -side * 7.0) })
		rig.on(drum, Rig.COLD)
		rig.tube(middle - Vector3(0, 0, 0.98), middle + Vector3(0, 0, 0.98), 0.30)
		rig.on(drum, Rig.STEEL)
		for i in 5:
			for k in 3:
				var out := Vector3(cos(k * TAU / 3.0 + i * 0.7), sin(k * TAU / 3.0 + i * 0.7), 0)
				var at := middle + Vector3(0, 0, (i - 2) * 0.42)
				rig.beam(at + out * 0.25, at + out * 0.50, Vector2(0.24, 0.13), Vector2(0.3, 1))


## Parts of those it devoured. More of them with every load.
static func _heap(rig: Rig, torso: int) -> void:
	var scraps: Array[Array] = [
		# where, turn, size, paint, from which load on
		[Vector3(-0.95, 3.02, -0.62), Vector3(20, 30, 35), Vector3(0.80, 0.62, 0.60), Rig.COLD, 0.0],
		[Vector3(-0.80, 3.05, 0.60), Vector3(-25, 10, 60), Vector3(0.95, 0.20, 0.26), Rig.RUST, 0.0],
		[Vector3(0.10, 3.10, -0.65), Vector3(40, 60, 20), Vector3(0.60, 0.44, 0.36), Rig.BURNT, 0.16],
		[Vector3(0.25, 3.16, 0.50), Vector3(10, -30, 50), Vector3(1.10, 0.17, 0.17), Rig.RUST, 0.28],
		[Vector3(-0.45, 3.30, 0.10), Vector3(30, 45, 12), Vector3(0.84, 0.60, 0.66), Rig.COLD, 0.40],
		[Vector3(-0.90, 3.48, 0.35), Vector3(-15, 70, 40), Vector3(0.70, 0.42, 0.40), Rig.RUST, 0.55],
		[Vector3(0.15, 3.48, -0.20), Vector3(50, 15, -30), Vector3(0.62, 0.50, 0.50), Rig.BURNT, 0.68],
		[Vector3(-0.50, 3.74, -0.35), Vector3(15, 25, 65), Vector3(1.25, 0.18, 0.20), Rig.STEEL, 0.80],
		[Vector3(-0.30, 3.86, 0.18), Vector3(35, 80, 20), Vector3(0.62, 0.48, 0.46), Rig.COLD, 0.92],
	]
	for scrap in scraps:
		rig.on(torso, scrap[3], scrap[4])
		rig.box(LowPoly.at(scrap[0], scrap[1]), scrap[2], Vector2(0.7, 0.75))
	# Among them are some that one knows: a wheel, a hood, a rocket, a barrel, a mask.
	rig.on(torso, Rig.RUST, 0.10)
	rig.gear(LowPoly.at(Vector3(0.55, 3.02, 0.46), Vector3(34, 10, 24)), 0.42, 0.12, 9)
	rig.on(torso, Rig.STEEL, 0.22)
	rig.tube(Vector3(-0.20, 2.95, 0.74), Vector3(0.78, 3.52, 0.66), 0.12, 0.10)
	rig.on(torso, Rig.BRASS, 0.34)
	rig.tube(Vector3(-0.62, 3.10, -0.20), Vector3(-0.96, 3.66, -0.10), 0.13, 0.12)
	rig.tube(Vector3(-0.95, 3.64, -0.10), Vector3(-1.10, 3.92, -0.06), 0.13, 0.0)
	rig.on(torso, Rig.BURNT, 0.48)
	rig.hoop(LowPoly.at(Vector3(0.10, 3.46, 0.50), Vector3(62, 20, 0)), 0.36, Vector2(0.10, 0.12), 10)
	rig.on(torso, Rig.BRASS, 0.62)
	UnitMeshes.mask(rig, 0.20, 3.98, 3.50, 0.20)
	rig.on(torso, Rig.STEEL, 0.74)
	rig.horn(Vector3(-0.60, 3.60, -0.50), Vector3(-0.70, 4.20, -0.90), Vector3(-0.30, 4.40, -1.00), 0.20)
	rig.on(torso, Rig.RUST, 0.86)
	rig.gear(LowPoly.at(Vector3(-0.72, 3.86, 0.06), Vector3(20, 0, 52)), 0.34, 0.11, 8)
	# Dead eyes, and an edge that still glows.
	for eye: Array in [[Vector3(-0.72, 3.14, -0.70), 0.0], [Vector3(-0.15, 3.60, 0.36), 0.40], [Vector3(0.34, 3.66, -0.26), 0.68]]:
		rig.on(torso, Rig.FIRE, eye[1])
		rig.box(LowPoly.at(eye[0], Vector3(20, 30, 35)), Vector3(0.22, 0.12, 0.26))


## Low between its shoulders, without a mouth: that is above.
static func _mask(rig: Rig, torso: int) -> void:
	# It bows to what it devours.
	var nod := rig.bone(torso, Vector3(1.2, 2.1, 0), { "cast": Vector4(0.1, -0.35, -0.25, 0.3), "late": 0.06, "jolt": -0.05 })
	var head := rig.bone(nod, Vector3(1.2, 2.0, 0), { "axis": Vector3.UP, "idle": 0.16, "rate": 0.7 })
	rig.on(head, Rig.COLD)
	rig.box(LowPoly.at(Vector3(1.36, 1.92, 0)), Vector3(0.50, 0.50, 0.70), Vector2(0.8, 0.8))
	rig.on(head, Rig.STEEL)
	rig.beam(Vector3(1.50, 2.24, 0), Vector3(1.80, 1.50, 0), Vector2(0.20, 0.74), Vector2(0.8, 0.45))
	rig.on(head, Rig.BRASS)
	rig.beam(Vector3(1.74, 2.12, 0), Vector3(1.30, 2.36, 0), Vector2(0.14, 0.86), Vector2(1, 0.8))
	rig.on(head, Rig.HOLE)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(1.665, 1.94, side * 0.19), Vector3(side * 14, 0, 0)), Vector3(0.12, 0.17, 0.26))
	rig.on(head, Rig.GLOW)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(1.69, 1.93, side * 0.19), Vector3(side * 14, 0, 0)), Vector3(0.11, 0.07, 0.17))
	# Tusks, and the nails of a crown that nobody gave to it.
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.horn(Vector3(1.58, 1.64, side * 0.26), Vector3(2.02, 1.28, side * 0.52), Vector3(2.16, 1.94, side * 0.48), 0.20)
	rig.on(head, Rig.BRASS)
	for z: float in [-0.32, 0.0, 0.32]:
		rig.beam(Vector3(1.52, 2.28, z), Vector3(1.50, 2.66 - absf(z) * 0.3, z * 1.25), Vector2(0.14, 0.17), Vector2.ZERO)
	rig.on(head, Rig.COLD)
	for z: float in [-0.10, 0.0, 0.10]:
		rig.beam(Vector3(1.80, 1.80, z), Vector3(1.88, 1.52, z * 0.8), Vector2(0.06, 0.05))


## A crane arm. It throws the hook, and the winch turns.
static func _hook(rig: Rig, torso: int) -> void:
	var z := 1.50
	var root := Vector3(-0.2, 2.45, z)
	var elbow := Vector3(0.35, 3.35, z)
	var arm := rig.bone(torso, root, { "cast": Vector4(-0.55, 0.30, 0.25, 0.55), "attack": 0.18, "walk": 0.05, "late": 0.02, "jolt": -0.02 })
	rig.on(arm, Rig.COLD)
	rig.beam(root, elbow, Vector2(0.36, 0.30), Vector2(0.8, 0.9))
	rig.on(arm, Rig.TEAM)
	rig.beam(root + Vector3(-0.16, 0.05, 0.12), elbow + Vector3(-0.14, 0.02, 0.10), Vector2(0.20, 0.32), Vector2(0.8, 0.9))
	rig.on(arm, Rig.POLISHED)
	rig.tube(root + Vector3(0.35, -0.10, 0), root.lerp(elbow, 0.75) + Vector3(0.16, 0, 0), 0.07, -1.0, 6)
	var tip := Vector3(1.75, 3.05, z)
	var fore := rig.bone(arm, elbow, { "cast": Vector4(0.45, -0.2, 0.2, 0.2), "attack": 0.15, "late": 0.05, "loose": 0.12, "jolt": -0.03 })
	rig.on(fore, Rig.COLD)
	rig.beam(elbow, tip, Vector2(0.30, 0.26), Vector2(0.7, 0.8))
	rig.on(fore, Rig.BRASS)
	rig.joint(elbow, 0.28, 0.46)
	rig.joint(tip, 0.20, 0.34)
	var hook := rig.bone(fore, tip, {
		"cast": Vector4(1.3, 0.3, 0.4, -0.5), "attack": -0.22, "idle": 0.09, "walk": 0.24, "rate": 1.3,
		"late": 0.10, "loose": 0.5, "jolt": 0.08, "brace": 0.45,
	})
	rig.on(hook, Rig.STEEL)
	rig.chain(tip, tip + Vector3(0.02, -0.72, 0), 0.26)
	var low := tip + Vector3(0.02, -0.70, 0)
	rig.beam(low, low + Vector3(0.10, -0.50, 0), Vector2(0.24, 0.22), Vector2(1.1, 1))
	rig.beam(low + Vector3(0.12, -0.44, 0), low + Vector3(-0.34, -0.80, 0), Vector2(0.28, 0.22), Vector2(0.9, 1))
	rig.beam(low + Vector3(-0.30, -0.80, 0), low + Vector3(-0.58, -0.28, 0), Vector2(0.24, 0.20), Vector2.ZERO)
	rig.beam(low + Vector3(0.16, -0.46, 0), low + Vector3(0.44, -0.66, 0), Vector2(0.20, 0.16), Vector2.ZERO)
	# The wheel that the chain runs over, and the cable that pulls it.
	rig.on(fore, Rig.RUST)
	rig.gear(LowPoly.at(tip - Vector3(0, 0, 0.24), Vector3(90, 0, 0)), 0.32, 0.10, 9)
	rig.gear(LowPoly.at(elbow - Vector3(0, 0, 0.32), Vector3(90, 0, 0)), 0.38, 0.10, 10)
	rig.on(fore, Rig.STEEL)
	rig.tube(elbow + Vector3(0, 0.34, -0.27), tip + Vector3(0, 0.28, -0.19), 0.035, -1.0, 5)
	for i in 3:
		var at := elbow.lerp(tip, 0.28 + i * 0.22) + Vector3(0, 0.12, 0)
		rig.beam(at, at + Vector3(-0.10, 0.30, 0.06), Vector2(0.14, 0.14), Vector2.ZERO)


## Two jaws like those of a scrap press.
static func _press(rig: Rig, torso: int) -> void:
	var z := -1.56
	var root := Vector3(0.1, 2.35, z)
	var wrist := Vector3(1.15, 1.72, z)
	var arm := rig.bone(torso, root, { "cast": Vector4(0.1, 0.85, 0.55, -0.55), "attack": 0.10, "walk": -0.10, "late": 0.03, "loose": 0.1, "jolt": -0.03 })
	rig.on(torso, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(0.05, 2.62, -1.50), Vector3(-14, 0, 0)), Vector3(1.10, 0.34, 0.86), Vector2(0.7, 0.7))
	rig.on(arm, Rig.COLD)
	rig.beam(root, wrist, Vector2(0.42, 0.40), Vector2(0.9, 0.9))
	rig.on(arm, Rig.RUST)
	rig.ring(root, wrist, 0.45, 0.31, 0.16, 6)
	rig.on(arm, Rig.BRASS)
	rig.joint(wrist, 0.32, 0.66)
	for side: float in [-1.0, 1.0]:
		var jaw := rig.bone(arm, wrist, { "cast": Vector4(0, 0.65, 0.2, 0.7) * side, "idle": side * 0.05, "attack": side * 0.2, "late": 0.07, "loose": 0.15 })
		rig.on(jaw, Rig.STEEL)
		rig.beam(wrist, wrist + Vector3(0.62, side * 0.44 - 0.12, 0), Vector2(0.30, 0.60), Vector2(1.1, 1.05))
		rig.beam(wrist + Vector3(0.58, side * 0.44 - 0.12, 0), wrist + Vector3(1.18, side * 0.10 - 0.16, 0), Vector2(0.32, 0.62), Vector2(0.3, 0.9))
		rig.on(jaw, Rig.BURNT)
		rig.beam(wrist + Vector3(0.2, side * 0.30 - 0.05, 0), wrist + Vector3(0.66, side * 0.62 - 0.12, 0), Vector2(0.20, 0.46))
		# They bite, before they press.
		rig.on(jaw, Rig.POLISHED)
		for z_: float in [-0.20, 0.0, 0.20]:
			for share: float in [0.35, 0.75]:
				var at := (wrist + Vector3(0.58, side * 0.34 - 0.12, z_)).lerp(wrist + Vector3(1.14, side * 0.06 - 0.16, z_), share)
				rig.beam(at, at + Vector3(0.04, -side * 0.20, 0), Vector2(0.13, 0.13), Vector2.ZERO)
		rig.tube(wrist + Vector3(-0.30, side * 0.22 + 0.10, 0.24), wrist + Vector3(0.46, side * 0.50 - 0.10, 0.24), 0.055, -1.0, 6)
