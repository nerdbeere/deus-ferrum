class_name ParagonMesh
## The commander "Paragon, the Standard Bearer": an upright, hollow suit of armor behind a
## shield like a furnace gate. Polished in front and burnt black behind. Its ember is the
## halo behind its helmet; its banner shows the whole furnace, still burning.


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	# It walks upright, as in a procession, and never hurries a gesture.
	rig.gait = Vector4(1.1, 0.51, 0.50, 0.17)
	rig.weight = Vector4(0.07, 0.015, 0.02, 0.05)
	rig.temper = Vector4(0.08, 1.5, 0.03, 0.50)
	var body := rig.bone(0, Vector3(0, 1.95, 0), { "cast": Vector4(-0.07, -0.10, -0.18, 0.10), "push": Vector4(0, -0.10, 0, 0.0), "attack": 0.02 })
	var torso := rig.bone(body, Vector3(0, 2.2, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.07, "pump": 0.02, "rate": 1.2, "cast": Vector4(0.24, -0.18, -0.25, 0), "attack": -0.05, "late": 0.02,
	})
	for side: float in [-1.0, 1.0]:
		_leg(rig, side)
	_skirt(rig, body)
	_trunk(rig, torso)
	_head(rig, torso)
	_halo(rig, torso)
	for side: float in [-1.0, 1.0]:
		_shoulder(rig, torso, side)
	_cape(rig, torso)
	_banner(rig, torso)
	_shield(rig, torso)
	_scepter(rig, torso)
	return rig


static func _leg(rig: Rig, side: float) -> void:
	var hip := Vector3(0.0, 1.95, side * 0.36)
	var knee := Vector3(0.20, 1.12, side * 0.42)
	var foot := Vector3(-0.04, 0.22, side * 0.46)
	var leg := rig.leg(hip, knee, foot, 0.0 if side < 0.0 else 0.5, 0.4 if side < 0.0 else 0.0, 1)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.tube(hip, knee, 0.25, 0.20)
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT)
	rig.tube(knee, foot, 0.21, 0.19)
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	rig.beam(foot + Vector3(0.17, 0.06, 0), knee + Vector3(0.18, 0.0, 0), Vector2(0.18, 0.36), Vector2(1.1, 1.2))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.beam(knee + Vector3(0.18, -0.20, 0), knee + Vector3(0.28, 0.34, 0), Vector2(0.24, 0.44), Vector2(0.4, 0.25))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	rig.box(LowPoly.at(foot + Vector3(0.04, -0.09, 0)), Vector3(0.66, 0.27, 0.44), Vector2(0.65, 0.8))
	rig.beam(foot + Vector3(0.28, -0.10, 0), foot + Vector3(0.86, -0.18, 0), Vector2(0.22, 0.42), Vector2(0.4, 0.1))
	for i in 2:
		rig.box(LowPoly.at(foot + Vector3(0.24 + i * 0.17, 0.02 - i * 0.05, 0), Vector3(0, 0, -14)), Vector3(0.20, 0.10, 0.44 - i * 0.08), Vector2(0.8, 0.8))
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.beam(foot + Vector3(0.28, 0.10, 0), knee + Vector3(0.29, -0.10, 0), Vector2(0.08, 0.10))
	rig.beam(knee + Vector3(0.26, 0.22, 0), knee + Vector3(0.48, 0.56, 0), Vector2(0.16, 0.16), Vector2.ZERO)
	rig.ring(knee, foot, 0.90, 0.25, 0.10)


static func _skirt(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 1.78, 0)), 8, 0.52, 0.44, 0.46)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 2.14, 0)), 8, 0.54, 0.54, 0.14)
	# Long plates that overlap like those of a gate.
	for i in 6:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, 30.0 + i * 60.0, 0))
		var behind := absf((place.basis * Vector3.RIGHT).x + 0.86) < 0.2
		rig.on(body, Rig.BURNT if behind else Rig.STEEL)
		rig.plank(place, Vector3(0.50, 2.18, 0), Vector3(0.80, 1.22, 0), Vector2(0.12, 0.56), Vector2(1, 1.25))
		rig.on(body, Rig.BRASS)
		rig.plank(place, Vector3(0.79, 1.28, 0), Vector3(0.83, 1.15, 0), Vector2(0.16, 0.72))
	# Shorter plates above them in the color of its army, and bolts in the belt.
	for i in 6:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, i * 60.0, 0))
		if i % 3 == 0:
			continue
		rig.on(body, Rig.TEAM)
		rig.plank(place, Vector3(0.60, 2.14, 0), Vector3(0.80, 1.56, 0), Vector2(0.10, 0.46), Vector2(1, 0.25))
	rig.on(body, Rig.POLISHED)
	rig.rivets(LowPoly.at(Vector3(0, 2.21, 0)), 0.55, 12, 0.09)
	# A lamp on a chain: a little of the fire that it believes in.
	rig.on(body, Rig.BRASS)
	rig.chain(Vector3(0.50, 2.12, 0.46), Vector3(0.66, 1.66, 0.66), 0.15)
	rig.prism(LowPoly.at(Vector3(0.67, 1.50, 0.67)), 6, 0.15, 0.04, 0.16)
	rig.prism(LowPoly.at(Vector3(0.67, 1.24, 0.67)), 6, 0.06, 0.14, 0.09)
	rig.on(body, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(0.67, 1.32, 0.67)), 6, 0.10, 0.10, 0.19)
	for i in 3:
		rig.on(body, Rig.CLOTH)
		rig.hang(2.3, 0.3)
		rig.beam(Vector3(0.72 + i * 0.05, 2.12 - i * 0.44, 0), Vector3(0.77 + i * 0.05, 1.68 - i * 0.44, 0), Vector2(0.08, 0.42), Vector2(1, 1.0 if i < 2 else 0.05))


static func _trunk(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 2.25, 0)), 8, 0.40, 0.54, 0.5)
	rig.on(torso, Rig.BURNT)
	rig.box(LowPoly.at(Vector3(-0.22, 3.05, 0)), Vector3(0.50, 0.95, 1.06), Vector2(1.05, 1.35))
	rig.on(torso, Rig.POLISHED)
	rig.box(LowPoly.at(Vector3(0.20, 3.04, 0)), Vector3(0.62, 0.90, 0.98), Vector2(1.05, 1.36), Vector2(0.05, 0))
	rig.on(torso, Rig.TEAM)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.50, 2.66, side * 0.20), Vector3(0.62, 3.42, side * 0.44), Vector2(0.10, 0.30), Vector2(1, 1.3))
	rig.box(LowPoly.at(Vector3(0.0, 3.58, 0)), Vector3(0.86, 0.22, 1.30), Vector2(0.6, 0.5))
	# The seam where the armor would open: there is nothing in it but light.
	rig.on(torso, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.52, 3.05, 0)), Vector3(0.10, 0.72, 0.17))
	rig.on(torso, Rig.FIRE)
	rig.box(LowPoly.at(Vector3(0.55, 3.05, 0)), Vector3(0.09, 0.66, 0.07))
	rig.on(torso, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0.02, 3.58, 0)), 8, 0.40, 0.34, 0.20)
	# Rays around the seam, as around the door of the furnace.
	for side: float in [-1.0, 1.0]:
		for i in 3:
			rig.beam(Vector3(0.56, 2.90 + i * 0.14, side * 0.10), Vector3(0.60 - i * 0.02, 2.70 + i * 0.40, side * 0.50), Vector2(0.07, 0.07), Vector2(1, 0.2))
		rig.beam(Vector3(0.30, 3.64, side * 0.26), Vector3(0.50, 3.98, side * 0.36), Vector2(0.13, 0.13), Vector2.ZERO)
		rig.beam(Vector3(-0.22, 3.64, side * 0.28), Vector3(-0.36, 4.0, side * 0.44), Vector2(0.13, 0.13), Vector2.ZERO)
	rig.on(torso, Rig.STEEL)
	for i in 3:
		rig.prism(LowPoly.at(Vector3(0, 2.30 + i * 0.15, 0)), 8, 0.47 + i * 0.045, 0.49 + i * 0.045, 0.07)


## A bucket helmet with a grate: no face.
static func _head(rig: Rig, torso: int) -> void:
	# It bows when it gives an order, and looks up for the miracle.
	var nod := rig.bone(torso, Vector3(0.08, 3.75, 0), { "cast": Vector4(-0.22, -0.30, -0.12, 0.30), "late": 0.06, "jolt": -0.03 })
	var head := rig.bone(nod, Vector3(0.08, 3.75, 0), { "axis": Vector3.UP, "idle": 0.09, "rate": 0.5 })
	rig.on(head, Rig.POLISHED)
	rig.prism(LowPoly.at(Vector3(0.10, 3.70, 0), Vector3(0, 22.5, 0)), 8, 0.32, 0.36, 0.66)
	rig.on(head, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(0.10, 4.36, 0), Vector3(0, 22.5, 0)), 8, 0.36, 0.12, 0.20)
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.38, 4.03, 0)), Vector3(0.10, 0.44, 0.40))
	rig.on(head, Rig.FIRE)
	for z: float in [-0.12, 0.0, 0.12]:
		rig.box(LowPoly.at(Vector3(0.425, 4.03, z)), Vector3(0.05, 0.36, 0.05))
	rig.on(head, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0.10, 4.27, 0), Vector3(0, 22.5, 0)), 8, 0.40, 0.40, 0.10)
	rig.beam(Vector3(0.49, 3.74, 0), Vector3(0.49, 4.40, 0), Vector2(0.07, 0.07))
	rig.box(LowPoly.at(Vector3(0.45, 3.84, 0)), Vector3(0.10, 0.09, 0.42))
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.16, 4.16, side * 0.36), Vector3(-0.16, 4.62, side * 0.52), Vector2(0.24, 0.07), Vector2(0.2, 1))
		rig.beam(Vector3(0.06, 4.04, side * 0.36), Vector3(-0.28, 4.34, side * 0.50), Vector2(0.20, 0.07), Vector2(0.2, 1))
	# A comb of blades in the color of the army.
	rig.on(head, Rig.TEAM)
	for i in 6:
		var angle := deg_to_rad(38.0 + i * 24.0)
		var way := Vector3(cos(angle), sin(angle), 0)
		rig.beam(Vector3(0.06, 4.36, 0) + way * 0.16, Vector3(0.0, 4.36, 0) + way * (0.56 + 0.05 * i), Vector2(0.15, 0.13), Vector2(1.9, 0.6))


## A wheel of thorns that turns slowly. For its miracle it rises and blazes.
static func _halo(rig: Rig, torso: int) -> void:
	var middle := Vector3(-0.50, 4.20, 0)
	var lift := rig.bone(torso, middle, { "push": Vector4(0.15, 0, 0, 0.75), "pump": 0.04, "rate": 0.9, "late": 0.07, "loose": 0.12, "brace": -0.08 })
	var halo := rig.bone(lift, middle, { "axis": Vector3.RIGHT, "spin": 0.25, "cast": Vector4(0.6, 0, 0, 3.0) })
	var place := LowPoly.at(middle, Vector3(0, 0, 90))
	rig.on(halo, Rig.BRASS)
	rig.hoop(place, 1.02, Vector2(0.15, 0.13), 16)
	rig.on(halo, Rig.EMBER)
	rig.hoop(place, 0.88, Vector2(0.08, 0.09), 16)
	rig.on(halo, Rig.COLD)
	rig.hoop(place, 1.15, Vector2(0.07, 0.17), 16)
	# Nails that point inward, at whoever wears it.
	rig.on(halo, Rig.STEEL)
	for i in 12:
		var turn := (i + 0.5) * TAU / 12.0
		var inward := Vector3(0, cos(turn), sin(turn))
		rig.beam(middle + inward * 0.84, middle + inward * 0.62, Vector2(0.07, 0.09), Vector2.ZERO)
	for i in 12:
		var out := Vector3(0, cos(i * TAU / 12.0), sin(i * TAU / 12.0))
		rig.on(halo, Rig.BRASS)
		rig.beam(middle + out * 1.04, middle + out * (1.75 if i % 3 == 0 else 1.38), Vector2(0.10, 0.20), Vector2.ZERO)


static func _shoulder(rig: Rig, torso: int, side: float) -> void:
	rig.on(torso, Rig.COLD)
	rig.tube(Vector3(0, 3.28, side * 0.5), Vector3(0, 3.24, side * 1.1), 0.22)
	for i in 3:
		var tilt := Vector3(side * (10 + i * 17), 0, 0)
		var place := Vector3(0, 3.60 - i * 0.22, side * (0.98 + i * 0.19))
		rig.on(torso, Rig.BRASS if i == 1 else Rig.TEAM)
		rig.plate(LowPoly.at(place, tilt), Vector3(1.04 - i * 0.12, 0.24, 0.70 - i * 0.06), 0.09, Vector2(0.92, 0.92))
		if i != 1:
			rig.on(torso, Rig.POLISHED)
			for x: float in [-0.34, 0.34]:
				rig.box(LowPoly.at(place, tilt) * LowPoly.at(Vector3(x * (1.0 - i * 0.12), 0.10, side * 0.22)), Vector3(0.10, 0.10, 0.10))
	rig.on(torso, Rig.STEEL)
	rig.beam(Vector3(-0.05, 3.66, side * 1.05), Vector3(-0.12, 4.12, side * 1.42), Vector2(0.24, 0.14), Vector2.ZERO)
	for x: float in [-0.36, 0.26]:
		rig.beam(Vector3(x, 3.66, side * 1.00), Vector3(x * 1.3, 3.98, side * 1.28), Vector2(0.17, 0.12), Vector2.ZERO)


## Heavy cloth in strips; its hem is burnt.
static func _cape(rig: Rig, torso: int) -> void:
	# A chain holds it at the shoulders.
	rig.on(torso, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.joint(Vector3(-0.46, 3.52, side * 0.62), 0.16, 0.12)
		rig.chain(Vector3(-0.56, 3.46, side * 0.58), Vector3(-0.64, 3.24, 0), 0.17)
	for i in 5:
		var across := i - 2.0
		var last := Vector3(-0.50, 3.45, across * 0.26)
		for k in 4:
			var next := Vector3(-0.62 - k * 0.17, 2.80 - k * 0.68 + absf(across) * 0.05 * k, across * (0.30 + k * 0.035))
			rig.on(torso, Rig.CLOTH if k < 3 else Rig.BURNT)
			rig.hang(3.5, 0.6)
			rig.beam(last, next, Vector2(0.07, 0.31 + k * 0.03), Vector2(1, 1.1 if k < 3 else 0.4))
			if k == 2:
				rig.on(torso, Rig.BRASS)
				rig.hang(3.5, 0.6)
				rig.beam(next + Vector3(0.02, 0.10, 0), next + Vector3(0, -0.04, 0), Vector2(0.10, 0.38))
			last = next


## Its relic. A furnace with its fire, sewn in brass.
static func _banner(rig: Rig, torso: int) -> void:
	var z := 0.98
	var pole := rig.bone(torso, Vector3(-0.72, 2.8, z), {
		"cast": Vector4(-0.12, 0.08, -0.26, 0.10), "attack": 0.02, "walk": 0.03, "idle": 0.015, "late": 0.08, "loose": 0.3, "jolt": 0.03, "brace": -0.09,
	})
	rig.on(torso, Rig.COLD)
	rig.beam(Vector3(-0.4, 3.0, 0.4), Vector3(-0.72, 3.0, z), Vector2(0.2, 0.2))
	rig.on(pole, Rig.COLD)
	rig.tube(Vector3(-0.70, 2.2, z), Vector3(-0.86, 7.0, z), 0.075, 0.06, 6)
	rig.on(pole, Rig.BRASS)
	rig.beam(Vector3(-0.84, 6.55, z - 0.86), Vector3(-0.84, 6.55, z + 0.86), Vector2(0.13, 0.13))
	rig.beam(Vector3(-0.86, 6.9, z), Vector3(-0.89, 7.6, z), Vector2(0.16, 0.34), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.84, 6.45, z + side * 0.84), Vector3(-0.84, 6.95, z + side * 0.92), Vector2(0.12, 0.16), Vector2.ZERO)
	var last := Vector3(-0.90, 6.50, z)
	for k in 5:
		var next := Vector3(-0.92 - k * 0.03, 6.05 - k * 0.44, z)
		rig.on(pole, Rig.CLOTH)
		rig.hang(6.55, 4.0)
		if k < 4:
			rig.beam(last, next, Vector2(0.06, 1.42))
		else:
			for side: float in [-1.0, 1.0]:
				rig.beam(last + Vector3(0, 0, side * 0.36), next + Vector3(0, -0.25, side * 0.46), Vector2(0.06, 0.70), Vector2(1, 0.1))
		last = next
	# Burnt fringes at the sides, and chains with weights.
	for side: float in [-1.0, 1.0]:
		for k in 4:
			rig.on(pole, Rig.CLOTH)
			rig.hang(6.55, 4.0)
			var root := Vector3(-0.92 - k * 0.03, 6.10 - k * 0.44, z + side * 0.68)
			rig.beam(root, root + Vector3(0, -0.34, side * 0.22), Vector2(0.05, 0.16), Vector2(1, 0.1))
		rig.on(pole, Rig.STEEL)
		rig.chain(Vector3(-0.84, 6.50, z + side * 0.88), Vector3(-0.84, 5.92, z + side * 0.92), 0.16)
		rig.beam(Vector3(-0.84, 5.98, z + side * 0.92), Vector3(-0.84, 5.66, z + side * 0.92), Vector2(0.15, 0.15), Vector2.ZERO)
	rig.on(pole, Rig.BRASS)
	for y: float in [2.6, 3.9, 6.72]:
		rig.tube(Vector3(-0.70 - (y - 2.2) * 0.033, y, z), Vector3(-0.70 - (y - 2.08) * 0.033, y + 0.12, z), 0.13, -1.0, 6)
	# Stack, belly and door of the furnace. Readable from both sides.
	for x: float in [0.045, -0.045]:
		rig.on(pole, Rig.BRASS)
		rig.hang(6.55, 4.0)
		rig.beam(Vector3(-0.93 + x, 5.10, z), Vector3(-0.92 + x, 5.72, z), Vector2(0.03, 0.86), Vector2(1, 0.45))
		rig.beam(Vector3(-0.92 + x, 5.70, z), Vector3(-0.91 + x, 6.20, z), Vector2(0.03, 0.26))
		rig.on(pole, Rig.EMBER)
		rig.hang(6.55, 4.0)
		rig.beam(Vector3(-0.93 + x * 1.7, 5.18, z), Vector3(-0.92 + x * 1.7, 5.58, z), Vector2(0.03, 0.34), Vector2(1, 0.2))


## For its shield wall it goes down like a gate.
static func _shield(rig: Rig, torso: int) -> void:
	var elbow := Vector3(-0.15, 2.5, -1.22)
	var arm := rig.bone(torso, Vector3(0, 3.25, -1.12), { "axis": Vector3.UP, "cast": Vector4(0.12, -0.55, 0.0, 0.35), "walk": 0.06, "late": 0.02 })
	rig.on(arm, Rig.COLD)
	rig.tube(Vector3(0, 3.25, -1.12), elbow, 0.18)
	rig.tube(elbow, Vector3(0.7, 2.4, -1.25), 0.17)
	var gate := rig.bone(arm, Vector3(0.8, 2.3, -1.3), { "push": Vector4(0.1, -0.22, 0.25, 0.3), "attack": 0.02, "jolt": -0.02 })
	var whole := rig.frame
	rig.frame = whole * LowPoly.at(Vector3(0.86, 2.2, -1.32), Vector3(0, 14, 0))
	rig.on(gate, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(0, -0.10, 0)), Vector3(0.16, 2.9, 1.62), Vector2(1, 0.92))
	rig.beam(Vector3(0, 1.34, 0), Vector3(0, 1.78, 0), Vector2(0.16, 1.48), Vector2(1, 0.3))
	rig.on(gate, Rig.TEAM)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(0.10, -0.12, side * 0.38)), Vector3(0.12, 2.56, 0.64), Vector2(1, 0.94))
	rig.on(gate, Rig.BRASS)
	for y: float in [-1.38, 0.95]:
		rig.box(LowPoly.at(Vector3(0.11, y, 0)), Vector3(0.16, 0.18, 1.60))
	rig.hoop(LowPoly.at(Vector3(0.19, 0.05, 0), Vector3(0, 0, 90)), 0.44, Vector2(0.11, 0.11), 12)
	for i in 8:
		var out := Vector3(0, cos(i * TAU / 8.0), sin(i * TAU / 8.0))
		rig.beam(Vector3(0.19, 0.05, 0) + out * 0.46, Vector3(0.18, 0.05, 0) + out * 0.72, Vector2(0.08, 0.13), Vector2.ZERO)
	rig.on(gate, Rig.HOLE)
	rig.prism(LowPoly.at(Vector3(0.14, 0.05, 0), Rig.FORWARD), 12, 0.40, 0.40, 0.05)
	rig.on(gate, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(0.17, 0.05, 0), Rig.FORWARD), 8, 0.20, 0.14, 0.06)
	# Bolts along its edges, a pointed arch above the sun, and spikes for the walls of an enemy.
	rig.on(gate, Rig.POLISHED)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			rig.box(LowPoly.at(Vector3(0.11, -1.06 + i * 0.44, side * 0.755)), Vector3(0.11, 0.11, 0.11))
	rig.on(gate, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.18, 0.36, side * 0.68), Vector3(0.18, 0.88, side * 0.02), Vector2(0.09, 0.09))
		rig.beam(Vector3(0.18, -1.26, side * 0.66), Vector3(0.18, -0.52, side * 0.03), Vector2(0.09, 0.09))
		rig.beam(Vector3(0.0, 1.42, side * 0.62), Vector3(0.0, 1.98, side * 0.72), Vector2(0.17, 0.20), Vector2.ZERO)
	rig.beam(Vector3(0.0, 1.70, 0), Vector3(0.0, 2.28, 0), Vector2(0.18, 0.28), Vector2.ZERO)
	rig.on(gate, Rig.STEEL)
	for side: float in [-0.5, 0.0, 0.5]:
		rig.beam(Vector3(0.0, -1.48, side), Vector3(0.0, -1.80, side), Vector2(0.16, 0.26), Vector2(0.2, 0.1))
	rig.frame = whole


## A torch that fires. It raises it for the decree and for the miracle.
static func _scepter(rig: Rig, torso: int) -> void:
	var z := 1.34
	var elbow := Vector3(-0.3, 2.5, z)
	var arm := rig.bone(torso, Vector3(0, 3.25, 1.14), { "cast": Vector4(1.35, 0.1, 0.45, 1.7), "walk": -0.10, "attack": 0.06, "late": 0.02 })
	rig.on(arm, Rig.COLD)
	rig.tube(Vector3(0, 3.25, 1.14), elbow, 0.18)
	rig.tube(elbow, Vector3(0.45, 2.38, z), 0.17)
	rig.on(arm, Rig.POLISHED)
	rig.beam(elbow + Vector3(-0.05, 0.10, 0.06), Vector3(0.35, 2.5, z + 0.05), Vector2(0.3, 0.4), Vector2(0.8, 0.8))
	var staff := rig.bone(arm, Vector3(0.45, 2.36, z), { "way": Vector3.RIGHT, "pull": -0.35, "cast": Vector4(-0.3, 0, 0, -0.4), "late": 0.05, "loose": 0.15 })
	rig.on(staff, Rig.STEEL)
	rig.tube(Vector3(-0.9, 2.3, z), Vector3(1.9, 2.42, z), 0.075, -1.0, 6)
	rig.on(staff, Rig.BRASS)
	rig.beam(Vector3(-0.8, 2.3, z), Vector3(-1.25, 2.28, z), Vector2(0.22, 0.22), Vector2.ZERO)
	rig.tube(Vector3(1.5, 2.40, z), Vector3(1.85, 2.42, z), 0.12, 0.27)
	for i in 5:
		var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, i * TAU / 5.0)
		var bend := Vector3(2.2, 2.43, z) + around * 0.36
		rig.beam(Vector3(1.8, 2.42, z) + around * 0.24, bend, Vector2(0.09, 0.12))
		rig.beam(bend, Vector3(2.75, 2.45, z) + around * 0.22, Vector2(0.09, 0.12), Vector2.ZERO)
	for x: float in [-0.55, 0.85, 1.25]:
		rig.tube(Vector3(x, 2.315 + x * 0.04, z), Vector3(x + 0.10, 2.32 + x * 0.04, z), 0.13, -1.0, 6)
	rig.on(staff, Rig.STEEL)
	for i in 5:
		var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, (i + 0.5) * TAU / 5.0)
		rig.beam(Vector3(1.84, 2.42, z) + around * 0.24, Vector3(1.62, 2.41, z) + around * 0.52, Vector2(0.10, 0.10), Vector2.ZERO)
	rig.on(staff, Rig.GLOW)
	rig.tube(Vector3(1.86, 2.42, z), Vector3(2.15, 2.43, z), 0.14, 0.20, 6)
	rig.tube(Vector3(2.15, 2.43, z), Vector3(2.62, 2.44, z), 0.20, 0.0, 6)
