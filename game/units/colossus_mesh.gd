class_name ColossusMesh
## The giant of the waves: a cathedral that walks. Its legs have knees, the fire burns behind
## tall windows, and two long guns stand out in front. It has no relic, because it is no saint.
## It walked through the fire: on its right a spire is broken, the roof torn and a shin splinted.


static func build() -> Rig:
	var rig := Rig.new()
	# The camera never looks from below, and the triangles go into the wounds.
	rig.hidden = [Vector3.DOWN]
	rig.gait = Vector4(1.2, 0.56, 0.75, 0.14)
	rig.weight = Vector4(0.18, 0.05, 0.03, 0.06)
	var body := rig.bone(0, Vector3(0, 2.5, 0), { "attack": 0.03, "jolt": -0.02 })
	var torso := rig.bone(body, Vector3(0, 2.7, 0), { "axis": Vector3.UP, "aims": true, "walk": 0.07, "late": 0.03 })
	for side: float in [-1.0, 1.0]:
		_leg(rig, side)
	_hips(rig, body)
	_nave(rig, torso)
	_choir(rig, torso)
	_mask(rig, torso)
	for side: float in [-1.0, 1.0]:
		_tower(rig, torso, side)
		_gun(rig, torso, side)
	return rig


static func _leg(rig: Rig, side: float) -> void:
	var hip := Vector3(-0.05, 2.40, side * 0.95)
	var knee := Vector3(0.52, 1.40, side * 1.10)
	var foot := Vector3(-0.10, 0.36, side * 1.10)
	var leg := rig.leg(hip, knee, foot, 0.0 if side < 0.0 else 0.5)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.beam(hip + Vector3(0, 0.22, 0), knee, Vector2(0.72, 0.66), Vector2(0.8, 0.85))
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.beam(hip + Vector3(0.30, 0.18, side * 0.12), knee + Vector3(0.34, 0.22, side * 0.05), Vector2(0.24, 0.80), Vector2(0.8, 0.7))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.joint(knee, 0.36, 0.86)
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.beam(knee, foot, Vector2(0.52, 0.54), Vector2(0.85, 0.9))
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	# A shin like a buttress, with a point above the knee.
	if side < 0.0:
		rig.beam(foot + Vector3(0.36, 0.05, 0), knee + Vector3(0.34, 0.62, 0), Vector2(0.26, 0.70), Vector2(0.5, 0.2))
	else:
		_splint(rig, knee, foot)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	rig.box(LowPoly.at(foot + Vector3(0.05, -0.20, 0)), Vector3(1.30, 0.32, 0.98), Vector2(0.7, 0.75))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for z: float in [-0.30, 0.0, 0.30]:
		rig.beam(foot + Vector3(0.50, -0.16, z), foot + Vector3(1.12, -0.32, z * 1.25), Vector2(0.24, 0.22), Vector2(0.2, 0.4))
	rig.beam(foot + Vector3(-0.40, -0.16, 0), foot + Vector3(-0.98, -0.32, 0), Vector2(0.24, 0.28), Vector2(0.2, 0.3))
	rig.on_leg(leg, Rig.FOOT, Rig.BRASS)
	rig.prism(LowPoly.at(foot + Vector3(0, -0.08, 0)), 8, 0.44, 0.38, 0.12)
	# Pistons beside the shin, and a mask on the knee.
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	for z: float in [-0.22, 0.22]:
		rig.tube(knee + Vector3(-0.36, -0.06, z), foot + Vector3(-0.30, 0.10, z), 0.07, -1.0, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.beam(knee + Vector3(0.40, 0.34, 0), knee + Vector3(0.52, -0.34, 0), Vector2(0.16, 0.46), Vector2(0.5, 0.2))
	rig.on_leg(leg, Rig.SHIN, Rig.HOLE)
	for z: float in [-0.09, 0.09]:
		rig.box(LowPoly.at(knee + Vector3(0.53, 0.10, z), Vector3(signf(z) * 18, 0, 10)), Vector3(0.06, 0.06, 0.12))


## The lost buttress of a shin, replaced by two girders of unequal length and two clamps.
static func _splint(rig: Rig, knee: Vector3, foot: Vector3) -> void:
	var low := foot + Vector3(0.40, 0.05, 0)
	var high := knee + Vector3(0.40, 0.62, 0)
	rig.beam(low + Vector3(0, 0, 0.24), high + Vector3(-0.06, 0, 0.30), Vector2(0.14, 0.14))
	rig.beam(low + Vector3(0, 0, -0.20), low.lerp(high, 0.62) + Vector3(0.08, 0, -0.34), Vector2(0.14, 0.14))
	for share: float in [0.22, 0.55]:
		rig.box(LowPoly.at(foot.lerp(knee, share) + Vector3(0.14, 0, 0), Vector3(0, 0, -25)), Vector3(0.70, 0.14, 0.78))


## A tear in a plate that lies in the x-z plane of `place`: the dark inside, the fire deep in it,
## and ribs that still cross it.
static func gash(rig: Rig, bone: int, place: Transform3D, size: Vector2) -> void:
	var outline: Array[Vector2] = [Vector2(-0.50, -0.08), Vector2(-0.20, -0.52), Vector2(0.06, -0.30), Vector2(0.52, -0.40), Vector2(0.30, 0.10), Vector2(0.46, 0.50), Vector2(-0.24, 0.34)]
	for layer: Array in [[Rig.HOLE, 1.0, 0.030], [Rig.FIRE, 0.44, 0.045]]:
		var rings: Array[PackedVector3Array] = []
		for y: float in [-0.02, layer[2]]:
			var ring := PackedVector3Array()
			for point in outline:
				ring.append(place * Vector3(point.x * size.x * layer[1], y, point.y * size.y * layer[1]))
			rings.append(ring)
		rig.on(bone, layer[0])
		rig.loft(rings)
	rig.on(bone, Rig.BURNT)
	for x: float in [-0.14, 0.18]:
		rig.beam(place * Vector3((x - 0.05) * size.x, 0.07, -0.46 * size.y), place * Vector3((x + 0.07) * size.x, 0.07, 0.40 * size.y), Vector2(0.06, 0.07))
	# The torn edge stands up.
	for i: int in [1, 3, 5]:
		var root := place * Vector3(outline[i].x * size.x * 0.85, 0.02, outline[i].y * size.y * 0.85)
		var tip := place * Vector3(outline[i].x * size.x * 1.15, 0.24, outline[i].y * size.y * 1.15)
		rig.beam(root, tip, Vector2(0.16, 0.10), Vector2.ZERO)


## What is left of a four sided spire: its walls, torn off at unequal `heights`, and the fire
## that it held. `turn` is the turn of its square around the way up.
static func stump(rig: Rig, bone: int, base: Vector3, radius: float, heights: Array[float], turn := 0.0) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var least := heights[0]
	for i in 4:
		var angle := TAU * (i + 0.5) / 4.0 + deg_to_rad(turn)
		var out := Vector3(cos(angle), 0, sin(angle)) * radius
		low.append(base + out)
		high.append(base + out * (1.0 - heights[i] * 0.4) + Vector3(0, heights[i], 0))
		least = minf(least, heights[i])
	rig.on(bone, Rig.TEAM)
	rig.loft([low, high], false)
	rig.on(bone, Rig.HOLE)
	rig.prism(LowPoly.at(base, Vector3(0, -turn, 0)), 4, radius * 0.9, radius * 0.75, least * 0.9)
	rig.on(bone, Rig.FIRE)
	rig.prism(LowPoly.at(base + Vector3(0, least * 0.9, 0)), 5, radius * 0.45, 0.0, radius * 0.9)


static func _hips(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.05, 2.45, 0)), Vector3(0.95, 0.66, 1.70), Vector2(1.05, 0.85))
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 2.76, 0)), 1.02, 0.12, 12)
	# Torn banners hang beside the aprons, and chains between the legs.
	rig.on(body, Rig.CLOTH)
	for side: float in [-1.0, 1.0]:
		rig.hang(2.66, 1.0)
		rig.beam(Vector3(0.56, 2.66, side * 0.58), Vector3(0.66, 1.30, side * 0.62), Vector2(0.05, 0.30), Vector2(1, 0.5))
		rig.beam(Vector3(-0.60, 2.66, side * 0.55), Vector3(-0.70, 1.05, side * 0.60), Vector2(0.05, 0.42), Vector2(1, 0.4))
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.chain(Vector3(0.52, 2.50, side * 0.84), Vector3(0.62, 2.08, side * 0.42), 0.15)
		rig.chain(Vector3(0.62, 2.08, side * 0.42), Vector3(0.60, 2.46, side * 0.10), 0.15)
	rig.on(body, Rig.TEAM)
	# Aprons between the legs.
	rig.beam(Vector3(0.46, 2.68, 0), Vector3(0.62, 1.55, 0), Vector2(0.10, 0.78), Vector2(1, 0.35))
	rig.beam(Vector3(-0.56, 2.68, 0), Vector3(-0.66, 1.70, 0), Vector2(0.10, 0.78), Vector2(1, 0.35))


static func _nave(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.10, 3.45, 0)), Vector3(1.90, 1.24, 2.05), Vector2(1.0, 0.92))
	# The roof, steep and long.
	rig.on(torso, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(-0.12, 4.40, 0)), Vector3(2.10, 0.72, 2.02), Vector2(0.86, 0.06))
	rig.on(torso, Rig.BRASS)
	rig.beam(Vector3(0.82, 4.80, 0), Vector3(-1.05, 4.80, 0), Vector2(0.10, 0.10))
	for x: float in [0.60, 0.05, -0.50, -1.0]:
		rig.beam(Vector3(x, 4.78, 0), Vector3(x - 0.12, 5.14, 0), Vector2(0.09, 0.09), Vector2.ZERO)
	# Tall windows in the chest and in the back, with the fire behind.
	for face: float in [0.0, 180.0]:
		var place := LowPoly.at(Vector3(-0.10, 0, 0), Vector3(0, face, 0))
		for z: float in [-0.44, 0.0, 0.44]:
			var high := 0.92 if z == 0.0 else 0.70
			rig.on(torso, Rig.HOLE)
			rig.box(place * LowPoly.at(Vector3(0.94, 3.02 + high * 0.5, z)), Vector3(0.08, high, 0.34), Vector2(1, 0.45))
			rig.on(torso, Rig.FIRE)
			rig.box(place * LowPoly.at(Vector3(0.96, 3.02 + high * 0.46, z)), Vector3(0.09, high * 0.78, 0.20), Vector2(1, 0.4))
		rig.on(torso, Rig.STEEL)
		for z: float in [-0.22, 0.22, -0.68, 0.68]:
			rig.beam(place * Vector3(1.06, 2.86, z), place * Vector3(0.98, 4.12, z), Vector2(0.16, 0.12), Vector2(0.5, 0.8))
	# Chimneys on the back. The right one is snapped off, and its fire comes out low.
	for side: float in [-1.0, 1.0]:
		var low := Vector3(-1.10, 3.30, side * 0.62)
		var top := Vector3(-1.34, 5.05, side * 0.70) if side < 0.0 else Vector3(-1.23, 4.28, 0.66)
		rig.on(torso, Rig.BURNT)
		rig.tube(low, top, 0.22, 0.17 if side < 0.0 else 0.20, 6)
		rig.on(torso, Rig.FIRE)
		rig.prism(LowPoly.at(top - Vector3(0, 0.01, 0)), 6, 0.13, 0.13, 0.03)
		if side > 0.0:
			rig.on(torso, Rig.BURNT)
			rig.beam(top + Vector3(-0.14, -0.05, 0), top + Vector3(-0.24, 0.36, 0.04), Vector2(0.09, 0.18), Vector2.ZERO)


## What stands around the nave: arches that hold it, a round window above the doors, and rivets.
static func _choir(rig: Rig, torso: int) -> void:
	for side: float in [-1.0, 1.0]:
		for x: float in [-0.92, -0.34]:
			# An arch from the wall to a pillar that ends in a spire.
			rig.on(torso, Rig.STEEL)
			rig.beam(Vector3(x - 0.20, 4.30, side * 0.92), Vector3(x - 0.34, 3.86, side * 1.34), Vector2(0.14, 0.12))
			rig.beam(Vector3(x - 0.34, 3.90, side * 1.32), Vector3(x - 0.38, 3.20, side * 1.44), Vector2(0.16, 0.14))
	rig.on(torso, Rig.COLD)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-1.02, 2.80, side * 0.94), Vector3(-1.06, 4.40, side * 0.94), Vector2(0.30, 0.30), Vector2(0.8, 0.8))
	rig.on(torso, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-1.06, 4.38, side * 0.94), Vector3(-1.12, 5.06, side * 0.96), Vector2(0.26, 0.26), Vector2.ZERO)
		# The edge of the roof.
		rig.beam(Vector3(0.94, 4.05, side * 1.01), Vector3(-1.18, 4.05, side * 1.01), Vector2(0.09, 0.11))
	# The gable in front and its window, behind the mask.
	for face: float in [0.0, 180.0]:
		var place := LowPoly.at(Vector3(-0.12, 0, 0), Vector3(0, face, 0))
		for side: float in [-1.0, 1.0]:
			rig.plank(place * LowPoly.at(Vector3(1.02, 0, 0), Vector3(0, 90, 0)), Vector3(side * 0.98, 4.10, 0), Vector3(side * 0.02, 4.80, 0), Vector2(0.11, 0.12))
		var rose := place * LowPoly.at(Vector3(0.98, 4.34, 0), Rig.FORWARD)
		rig.on(torso, Rig.BRASS)
		rig.hoop(rose, 0.21, Vector2(0.06, 0.12), 8)
		rig.on(torso, Rig.FIRE)
		rig.prism(rose, 8, 0.19, 0.19, 0.04)
		rig.on(torso, Rig.COLD)
		for k in 2:
			rig.box(rose * LowPoly.at(Vector3(0, 0.05, 0), Vector3(0, 45 + k * 90, 0)), Vector3(0.40, 0.04, 0.035))
		rig.on(torso, Rig.BRASS)
	# Tiles of iron across the roof.
	rig.on(torso, Rig.COLD)
	for side: float in [-1.0, 1.0]:
		for x: float in [0.44, -0.12, -0.68]:
			if side < 0.0 or x != -0.12:
				rig.beam(Vector3(x, 4.07, side * 1.00), Vector3(x - 0.01, 4.79, side * 0.07), Vector2(0.07, 0.06), Vector2.ONE, 0.0, false)
	# The roof is torn open on the right, and a plate of it is bent up.
	var slope := LowPoly.at(Vector3(-0.30, 4.40, 0.54), Vector3(37.2, 0, 0))
	gash(rig, torso, slope, Vector2(1.36, 1.10))
	rig.on(torso, Rig.TEAM)
	rig.box(slope * LowPoly.at(Vector3(-0.66, 0.24, 0.10), Vector3(0, 14, -48)), Vector3(0.46, 0.07, 0.62), Vector2(0.6, 0.7))


static func _mask(rig: Rig, torso: int) -> void:
	var head := rig.bone(torso, Vector3(0.75, 4.35, 0), { "idle": 0.05, "rate": 0.6, "late": 0.06, "jolt": -0.05 })
	rig.on(head, Rig.STEEL)
	rig.beam(Vector3(0.86, 4.98, 0), Vector3(1.30, 3.92, 0), Vector2(0.42, 0.72), Vector2(0.55, 0.35))
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.20, 4.52, 0), Vector3(0, 0, 22)), Vector3(0.16, 0.17, 0.56))
	rig.on(head, Rig.GLOW)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(1.25, 4.52, side * 0.15), Vector3(side * 12, 0, 22)), Vector3(0.12, 0.09, 0.19))
	rig.on(head, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.88, 4.85, side * 0.28), Vector3(0.62, 5.62, side * 0.62), Vector2(0.18, 0.15), Vector2.ZERO)


## A tower on each shoulder, with a spire.
static func _tower(rig: Rig, torso: int, side: float) -> void:
	var z := side * 1.52
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.18, 3.98, z)), Vector3(1.08, 1.10, 0.94), Vector2(0.86, 0.86))
	rig.on(torso, Rig.TEAM)
	rig.beam(Vector3(0.10, 4.62, side * 1.30), Vector3(-0.05, 3.80, side * 2.16), Vector2(1.36, 0.14), Vector2(0.75, 1))
	rig.on(torso, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(-0.22, 4.52, z)), 4, 0.60, 0.52, 0.16)
	rig.on(torso, Rig.TEAM)
	if side < 0.0:
		rig.prism(LowPoly.at(Vector3(-0.22, 4.66, z)), 4, 0.46, 0.0, 1.42)
	else:
		# The right spire broke off. Its point lies where it fell, on the shoulder.
		stump(rig, torso, Vector3(-0.22, 4.66, z), 0.46, [0.80, 0.24, 0.50, 0.16])
		rig.on(torso, Rig.TEAM)
		rig.beam(Vector3(0.20, 4.50, side * 2.02), Vector3(-0.72, 4.28, side * 2.36), Vector2(0.34, 0.34), Vector2.ZERO)
	rig.on(torso, Rig.STEEL)
	for x: float in [-0.62, 0.18]:
		rig.beam(Vector3(x, 4.58, side * 1.90), Vector3(x, 5.12, side * 1.98), Vector2(0.13, 0.13), Vector2.ZERO)
	for x: float in [-0.62, 0.18]:
		rig.beam(Vector3(x, 4.58, side * 1.14), Vector3(x, 5.00, side * 1.10), Vector2(0.12, 0.12), Vector2.ZERO)
	# A nail on the spire that still stands, and narrow windows below it.
	rig.on(torso, Rig.BRASS)
	if side < 0.0:
		rig.beam(Vector3(-0.22, 5.98, z), Vector3(-0.22, 6.40, z), Vector2(0.09, 0.09), Vector2.ZERO)
		rig.prism(LowPoly.at(Vector3(-0.22, 5.90, z)), 6, 0.11, 0.07, 0.10)
	for y: float in [3.92, 3.72]:
		rig.box(LowPoly.at(Vector3(0.05 + (3.92 - y) * 0.1, y + 0.42, side * (1.60 + (3.92 - y) * 1.1)), Vector3(side * 43, 0, 0)), Vector3(1.10, 0.06, 0.05))
	for x: float in [-0.36, 0.0]:
		rig.on(torso, Rig.HOLE)
		rig.box(LowPoly.at(Vector3(0.345, 4.06, z + x + 0.18)), Vector3(0.05, 0.50, 0.17), Vector2(1, 0.3))
		rig.on(torso, Rig.FIRE)
		rig.box(LowPoly.at(Vector3(0.355, 4.03, z + x + 0.18)), Vector3(0.05, 0.38, 0.09), Vector2(1, 0.3))


static func _gun(rig: Rig, torso: int, side: float) -> void:
	var z := side * 1.80
	var gun := rig.bone(torso, Vector3(0.2, 3.5, z), { "way": Vector3.RIGHT, "pull": -0.55 })
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0.0, 3.42, z)), Vector3(1.05, 0.70, 0.66), Vector2(0.9, 0.8))
	rig.on(gun, Rig.COLD)
	rig.tube(Vector3(0.45, 3.44, z), Vector3(2.55, 3.44, z), 0.23, 0.17, 6)
	rig.on(gun, Rig.BRASS)
	for x: float in [0.72, 1.32]:
		rig.tube(Vector3(x, 3.44, z), Vector3(x + 0.13, 3.44, z), 0.32, -1.0, 8)
	rig.on(gun, Rig.STEEL)
	rig.tube(Vector3(0.88, 3.44, z), Vector3(1.30, 3.44, z), 0.27, 0.25, 8)
	rig.tube(Vector3(1.48, 3.44, z), Vector3(1.72, 3.44, z), 0.23, 0.29, 8)
	rig.on(gun, Rig.POLISHED)
	rig.tube(Vector3(0.50, 3.68, z), Vector3(1.34, 3.68, z), 0.06, -1.0, 6)
	# Three claws hold the light in front of the muzzle.
	rig.on(gun, Rig.STEEL)
	for i in 3:
		var turn := Vector3(0, cos(TAU * i / 3.0), sin(TAU * i / 3.0))
		rig.beam(Vector3(1.75, 3.44, z) + turn * 0.24, Vector3(2.95, 3.44, z) + turn * 0.30, Vector2(0.12, 0.16), Vector2(0.5, 0.4))
	rig.on(gun, Rig.GLOW)
	rig.prism(LowPoly.at(Vector3(2.50, 3.44, z), Rig.FORWARD), 6, 0.15, 0.10, 0.26)
