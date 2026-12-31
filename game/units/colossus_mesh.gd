class_name ColossusMesh
## The giant of the waves: a cathedral that walks. Its legs have knees, the fire burns behind
## tall windows, and two long guns stand out in front. It has no relic, because it is no saint.


static func build() -> Rig:
	var rig := Rig.new()
	rig.gait = Vector4(1.2, 0.56, 0.75, 0.14)
	rig.weight = Vector4(0.18, 0.05, 0.03, 0.06)
	var body := rig.bone(0, Vector3(0, 2.5, 0), { "attack": 0.03, "jolt": -0.02 })
	var torso := rig.bone(body, Vector3(0, 2.7, 0), { "axis": Vector3.UP, "aims": true, "walk": 0.07, "late": 0.03 })
	for side: float in [-1.0, 1.0]:
		_leg(rig, side)
	_hips(rig, body)
	_nave(rig, torso)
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
	rig.beam(foot + Vector3(0.36, 0.05, 0), knee + Vector3(0.34, 0.62, 0), Vector2(0.26, 0.70), Vector2(0.5, 0.2))
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	rig.box(LowPoly.at(foot + Vector3(0.05, -0.20, 0)), Vector3(1.30, 0.32, 0.98), Vector2(0.7, 0.75))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for z: float in [-0.30, 0.0, 0.30]:
		rig.beam(foot + Vector3(0.50, -0.16, z), foot + Vector3(1.12, -0.32, z * 1.25), Vector2(0.24, 0.22), Vector2(0.2, 0.4))


static func _hips(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.05, 2.45, 0)), Vector3(0.95, 0.66, 1.70), Vector2(1.05, 0.85))
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 2.76, 0)), 1.02, 0.12, 16)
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
	# Chimneys on the back.
	for side: float in [-1.0, 1.0]:
		rig.on(torso, Rig.BURNT)
		rig.tube(Vector3(-1.10, 3.30, side * 0.62), Vector3(-1.34, 5.05, side * 0.70), 0.22, 0.17, 6)
		rig.on(torso, Rig.FIRE)
		rig.prism(LowPoly.at(Vector3(-1.34, 5.04, side * 0.70)), 6, 0.13, 0.13, 0.03)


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
	rig.prism(LowPoly.at(Vector3(-0.22, 4.66, z)), 4, 0.46, 0.0, 1.42)
	rig.on(torso, Rig.STEEL)
	for x: float in [-0.62, 0.18]:
		rig.beam(Vector3(x, 4.58, side * 1.90), Vector3(x, 5.12, side * 1.98), Vector2(0.13, 0.13), Vector2.ZERO)


static func _gun(rig: Rig, torso: int, side: float) -> void:
	var z := side * 1.80
	var gun := rig.bone(torso, Vector3(0.2, 3.5, z), { "way": Vector3.RIGHT, "pull": -0.55 })
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0.0, 3.42, z)), Vector3(1.05, 0.70, 0.66), Vector2(0.9, 0.8))
	rig.on(gun, Rig.COLD)
	rig.tube(Vector3(0.45, 3.44, z), Vector3(2.55, 3.44, z), 0.23, 0.17, 6)
	rig.on(gun, Rig.BRASS)
	for x: float in [0.72, 1.32]:
		rig.tube(Vector3(x, 3.44, z), Vector3(x + 0.13, 3.44, z), 0.32, -1.0, 6)
	# Three claws hold the light in front of the muzzle.
	rig.on(gun, Rig.STEEL)
	for i in 3:
		var turn := Vector3(0, cos(TAU * i / 3.0), sin(TAU * i / 3.0))
		rig.beam(Vector3(1.75, 3.44, z) + turn * 0.24, Vector3(2.95, 3.44, z) + turn * 0.30, Vector2(0.12, 0.16), Vector2(0.5, 0.4))
	rig.on(gun, Rig.GLOW)
	rig.prism(LowPoly.at(Vector3(2.50, 3.44, z), Rig.FORWARD), 6, 0.15, 0.10, 0.26)
