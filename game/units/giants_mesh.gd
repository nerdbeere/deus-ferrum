class_name GiantsMesh
## The two experimentals that are not the Colossus. Both are made in a hurry, from what the
## works had: the Breaker is a ram on wheels, the Warden a shrine that walks.


static func breaker() -> Rig:
	var rig := Rig.new(1.25)
	var body := rig.bone(0, Vector3(0, 1.0, 0), { "attack": 0.06, "jolt": -0.04, "idle": 0.01, "rate": 9.0 })
	# Six wheels with teeth.
	for side: float in [-1.0, 1.0]:
		for x: float in [-1.15, 0.0, 1.15]:
			var hub := Vector3(x, 0.55, side * 1.02)
			rig.on(body, Rig.COLD)
			rig.gear(LowPoly.at(hub - Vector3(0, 0, 0.16), Vector3(90, 0, 0)), 0.56, 0.32, 10)
			rig.on(body, Rig.BRASS)
			rig.tube(hub + Vector3(0, 0, side * 0.12), hub + Vector3(0, 0, side * 0.24), 0.20, -1.0, 6)
	# The hull is a furnace that lies on its side.
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.15, 0.95, 0)), Vector3(3.0, 0.62, 1.70), Vector2(0.94, 0.92))
	rig.on(body, Rig.BURNT)
	rig.tube(Vector3(-1.55, 1.62, 0), Vector3(1.05, 1.62, 0), 0.74, 0.66, 8)
	rig.on(body, Rig.BRASS)
	for x: float in [-1.30, -0.45, 0.40]:
		rig.tube(Vector3(x, 1.62, 0), Vector3(x + 0.14, 1.62, 0), 0.82, -1.0, 8)
	rig.on(body, Rig.FIRE)
	rig.tube(Vector3(-1.62, 1.62, 0), Vector3(-1.54, 1.62, 0), 0.50, -1.0, 8)
	rig.on(body, Rig.TEAM)
	rig.beam(Vector3(-1.25, 2.42, 0), Vector3(0.75, 2.32, 0), Vector2(0.14, 1.15), Vector2(1, 0.6))
	# Chimneys that lean back with the speed.
	for side: float in [-1.0, 1.0]:
		rig.on(body, Rig.COLD)
		rig.tube(Vector3(-0.95, 2.1, side * 0.55), Vector3(-1.55, 3.25, side * 0.62), 0.19, 0.15, 6)
		rig.on(body, Rig.FIRE)
		rig.prism(LowPoly.at(Vector3(-1.55, 3.24, side * 0.62)), 6, 0.11, 0.11, 0.03)
	# The ram strikes forward: a fist of iron with a horn on each side.
	var ram := rig.bone(body, Vector3(1.2, 1.45, 0), { "way": Vector3.RIGHT, "pull": 1.1 })
	rig.on(ram, Rig.POLISHED)
	rig.tube(Vector3(0.9, 1.45, 0), Vector3(2.0, 1.45, 0), 0.26, -1.0, 6)
	rig.on(ram, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(2.15, 1.45, 0)), Vector3(0.75, 1.15, 1.45), Vector2(0.8, 0.85))
	rig.on(ram, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(2.12, 2.06, 0)), Vector3(0.62, 0.14, 1.20), Vector2(0.8, 0.9))
	rig.on(ram, Rig.STEEL)
	rig.beam(Vector3(2.45, 1.45, 0), Vector3(3.20, 1.40, 0), Vector2(0.72, 0.84), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		rig.on(ram, Rig.BRASS)
		rig.beam(Vector3(2.1, 1.65, side * 0.66), Vector3(2.95, 2.15, side * 1.15), Vector2(0.26, 0.26), Vector2.ZERO)
		rig.on(ram, Rig.GLOW)
		rig.box(LowPoly.at(Vector3(2.52, 1.72, side * 0.28)), Vector3(0.10, 0.10, 0.22))
	return rig


static func warden() -> Rig:
	var rig := Rig.new(1.15)
	rig.gait = Vector4(0.9, 0.62, 0.45, 0.08)
	rig.weight = Vector4(0.10, 0.04, 0.02, 0.05)
	var body := rig.bone(0, Vector3(0, 2.0, 0), { "attack": 0.02 })
	# Four legs carry it with care.
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var hip := Vector3(end * 0.72, 1.95, side * 0.72)
			var knee := Vector3(end * 1.35, 1.55, side * 1.18)
			var foot := Vector3(end * 1.30, 0.20, side * 1.28)
			var leg := rig.leg(hip, knee, foot, 0.0 if side * end > 0.0 else 0.5)
			rig.on_leg(leg, Rig.THIGH, Rig.COLD)
			rig.beam(hip, knee, Vector2(0.42, 0.40), Vector2(0.8, 0.8))
			rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
			rig.joint(knee, 0.24, 0.52)
			rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
			rig.beam(knee, foot, Vector2(0.36, 0.34), Vector2(0.6, 0.6))
			rig.on_leg(leg, Rig.FOOT, Rig.COLD)
			rig.box(LowPoly.at(foot + Vector3(end * 0.06, -0.10, 0)), Vector3(0.66, 0.22, 0.58), Vector2(0.7, 0.7))
	# The floor of the shrine, its four pillars and the roof.
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 2.05, 0)), Vector3(2.0, 0.50, 2.0), Vector2(0.9, 0.9))
	rig.on(body, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(0, 2.34, 0)), Vector3(1.9, 0.10, 1.9))
	rig.on(body, Rig.STEEL)
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.76, 0.76]:
			rig.beam(Vector3(x, 2.35, z), Vector3(x * 0.92, 3.85, z * 0.92), Vector2(0.22, 0.22), Vector2(0.8, 0.8))
	rig.on(body, Rig.TEAM)
	rig.prism(LowPoly.at(Vector3(0, 3.85, 0), Vector3(0, 45, 0)), 4, 1.55, 0.42, 0.85)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 4.68, 0), Vector3(0, 45, 0)), 4, 0.40, 0.0, 0.85)
	# The fire that it carries, and cloths between the pillars.
	rig.on(body, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(0, 2.38, 0)), 8, 0.36, 0.56, 0.42)
	var flame := rig.bone(body, Vector3(0, 2.8, 0), { "way": Vector3.UP, "pump": 0.07, "rate": 3.0 })
	rig.on(flame, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(0, 2.78, 0)), 6, 0.44, 0.06, 0.95)
	rig.on(body, Rig.TEAM)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(0, 1.62, side * 1.02)), Vector3(0.95, 0.85, 0.07), Vector2(1, 1))
	# Two rings turn around it. They are the ward.
	for i in 2:
		var middle := Vector3(0, 3.1, 0)
		var ring := rig.bone(body, middle, { "axis": Vector3(0.25 - 0.5 * i, 1, 0.15), "spin": 0.9 - 1.6 * i })
		var radius := 1.75 + 0.35 * i
		for k in 12:
			if k % 6 == 5:
				continue
			var a := TAU * k / 12.0
			var b := TAU * (k + 1) / 12.0
			rig.on(ring, Rig.GLOW if k % 3 == 1 else Rig.BRASS)
			rig.beam(middle + Vector3(cos(a), 0, sin(a)) * radius, middle + Vector3(cos(b), 0, sin(b)) * radius, Vector2(0.10, 0.16))
	return rig
