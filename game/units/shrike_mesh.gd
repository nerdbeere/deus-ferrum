class_name ShrikeMesh
## The commander "Shrike, the Impaler": lean, narrow and bent forward, with a lance longer
## than itself. Its victims hang on the thorns on its back; between them burns its ember.
## It stands completely still, and then it strikes once.


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	# At rest only its head moves. It runs low, and nothing about it swings for long.
	rig.gait = Vector4(1.1, 0.5, 0.74, 0.12)
	rig.weight = Vector4(0.05, 0.02, 0.15, 0.0)
	rig.temper = Vector4(0.07, 1.2, 0.04, 0.46)
	var body := rig.bone(0, Vector3(0, 2.2, 0), {
		"cast": Vector4(-0.20, -0.10, -0.42, -0.20), "push": Vector4(-0.16, -0.50, -0.35, -0.25), "attack": 0.05,
	})
	var torso := rig.bone(body, Vector3(0, 2.4, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.10, "cast": Vector4(0.22, 0, 0, -0.12), "attack": -0.09, "late": 0.01,
	})
	for side: float in [-1.0, 1.0]:
		_leg(rig, side)
	_trunk(rig, body, torso)
	_head(rig, torso)
	for side: float in [-1.0, 1.0]:
		_shoulder(rig, torso, side)
	_thorns(rig, torso)
	_lance(rig, torso)
	_hook(rig, torso)
	return rig


## Long and thin, with a blade on each knee.
static func _leg(rig: Rig, side: float) -> void:
	var hip := Vector3(-0.05, 2.2, side * 0.36)
	var knee := Vector3(0.50, 1.32, side * 0.52)
	var foot := Vector3(-0.12, 0.16, side * 0.60)
	var leg := rig.leg(hip, knee, foot, 0.0 if side < 0.0 else 0.5)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.tube(hip, knee, 0.24, 0.15, 6)
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.beam(hip + Vector3(0.16, 0.10, side * 0.08), knee + Vector3(0.14, 0.12, side * 0.05), Vector2(0.20, 0.42), Vector2(0.6, 0.6))
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.tube(knee, foot, 0.16, 0.10, 6)
	rig.on_leg(leg, Rig.SHIN, Rig.STEEL)
	rig.beam(foot + Vector3(0.14, 0.12, 0), knee + Vector3(0.16, -0.05, 0), Vector2(0.14, 0.26), Vector2(1.4, 1.3))
	rig.beam(knee + Vector3(0.14, -0.10, 0), knee + Vector3(0.42, 0.62, side * 0.05), Vector2(0.24, 0.24), Vector2.ZERO)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.joint(knee, 0.17, 0.36)
	rig.on_leg(leg, Rig.FOOT, Rig.COLD)
	rig.beam(foot + Vector3(-0.22, 0.02, 0), foot + Vector3(0.36, -0.03, 0), Vector2(0.24, 0.30), Vector2(0.7, 0.8))
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for z: float in [-0.10, 0.10]:
		rig.beam(foot + Vector3(0.28, 0, z), foot + Vector3(0.82, -0.14, z * 1.8), Vector2(0.17, 0.14), Vector2.ZERO)
	rig.beam(foot + Vector3(-0.15, 0, 0), foot + Vector3(-0.55, -0.12, 0), Vector2(0.17, 0.15), Vector2.ZERO)


static func _trunk(rig: Rig, body: int, torso: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.05, 2.18, 0)), Vector3(0.46, 0.42, 0.70), Vector2(0.8, 0.7))
	# Torn strips of a cloak.
	for strip: Array in [[-0.28, 0.24], [-0.34, 0.0], [-0.28, -0.24]]:
		for i in 3:
			rig.on(body, Rig.CLOTH)
			rig.hang(2.3, 0.8)
			var x: float = strip[0]
			rig.beam(Vector3(x - i * 0.10, 2.20 - i * 0.42, strip[1]), Vector3(x - 0.10 - i * 0.10, 1.78 - i * 0.42, strip[1]), Vector2(0.05, 0.25), Vector2(1, 0.9 if i < 2 else 0.2))
	# A spine of rings, and a chest like the keel of a ship.
	rig.on(torso, Rig.STEEL)
	for i in 3:
		rig.prism(LowPoly.at(Vector3(-0.02 + i * 0.03, 2.36 + i * 0.17, 0), Vector3(0, 0, -8)), 6, 0.22, 0.17, 0.13)
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0.14, 3.20, 0), Vector3(0, 0, -20)), Vector3(0.56, 0.86, 0.66), Vector2(1.3, 1.55))
	rig.on(torso, Rig.POLISHED)
	rig.beam(Vector3(0.34, 2.74, 0), Vector3(0.82, 3.52, 0), Vector2(0.20, 0.12), Vector2(1.3, 1.2))
	rig.on(torso, Rig.TEAM)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.36, 2.86, side * 0.17), Vector3(0.68, 3.56, side * 0.36), Vector2(0.18, 0.28), Vector2(1.2, 1.5))
	rig.on(torso, Rig.BURNT)
	rig.beam(Vector3(-0.26, 2.70, 0), Vector3(-0.16, 3.62, 0), Vector2(0.24, 0.54), Vector2(1.2, 1.4))
	# Its ember, in a cage between the thorns.
	rig.on(torso, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(-0.22, 3.70, 0)), Vector3(0.56, 0.22, 0.64), Vector2(0.85, 0.85))
	rig.on(torso, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(-0.22, 3.78, 0)), 6, 0.23, 0.10, 0.18)


## A closed helmet that ends in a point, with one narrow slit.
static func _head(rig: Rig, torso: int) -> void:
	# It turns before anything else moves.
	var head := rig.bone(torso, Vector3(0.52, 3.72, 0), { "axis": Vector3.UP, "idle": 0.10, "rate": 0.45, "cast": Vector4(-0.10, 0.6, 0, 0) })
	rig.on(head, Rig.COLD)
	rig.beam(Vector3(0.42, 3.55, 0), Vector3(0.66, 3.92, 0), Vector2(0.26, 0.26), Vector2(0.8, 0.8))
	rig.box(LowPoly.at(Vector3(0.80, 4.06, 0), Vector3(0, 0, -100)), Vector3(0.40, 0.80, 0.40), Vector2(0.5, 0.45))
	rig.on(head, Rig.STEEL)
	rig.beam(Vector3(0.62, 4.20, 0), Vector3(1.58, 3.88, 0), Vector2(0.26, 0.34), Vector2(0.15, 0.12))
	rig.beam(Vector3(0.70, 4.22, 0), Vector3(-0.30, 4.66, 0), Vector2(0.28, 0.16), Vector2.ZERO)
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.00, 4.07, 0), Vector3(0, 0, -18)), Vector3(0.36, 0.10, 0.36))
	rig.on(head, Rig.GLOW)
	rig.box(LowPoly.at(Vector3(1.05, 4.06, 0), Vector3(0, 0, -18)), Vector3(0.34, 0.055, 0.33))


static func _shoulder(rig: Rig, torso: int, side: float) -> void:
	rig.on(torso, Rig.COLD)
	rig.tube(Vector3(0.12, 3.46, side * 0.4), Vector3(0.05, 3.42, side * 1.02), 0.17, -1.0, 6)
	rig.on(torso, Rig.TEAM)
	rig.beam(Vector3(0.12, 3.68, side * 0.56), Vector3(-0.06, 3.58, side * 1.22), Vector2(0.78, 0.22), Vector2(0.7, 0.9))
	rig.on(torso, Rig.BRASS)
	rig.beam(Vector3(0.12, 3.55, side * 0.58), Vector3(-0.06, 3.45, side * 1.26), Vector2(0.86, 0.08), Vector2(0.7, 1))
	rig.on(torso, Rig.STEEL)
	rig.beam(Vector3(-0.04, 3.62, side * 1.14), Vector3(-0.38, 4.12, side * 1.60), Vector2(0.34, 0.18), Vector2.ZERO)


## Its relic: each thorn carries a piece of someone it hunted.
static func _thorns(rig: Rig, torso: int) -> void:
	var tips: Array[Vector3] = [
		Vector3(-1.05, 6.0, 0.38), Vector3(-1.75, 5.35, -0.50), Vector3(-1.85, 4.85, 1.10), Vector3(-1.25, 5.45, -1.30), Vector3(-2.25, 4.1, -1.25), Vector3(-2.2, 3.85, 0.55),
	]
	var trophies: Array[float] = [Rig.POLISHED, Rig.RUST, Rig.STEEL, Rig.BRASS, Rig.BURNT, Rig.RUST]
	for i in tips.size():
		var root := Vector3(-0.38, 3.55 - 0.16 * (i / 2), signf(tips[i].z) * (0.10 + 0.05 * i))
		var tip := tips[i]
		var out := Vector3(0, tip.z, 0) if absf(tip.z) > 0.6 else Vector3.BACK
		# They fold down for the hunt and rise for the verdict.
		var thorn := rig.bone(torso, root, {
			"axis": Vector3.BACK, "cast": Vector4(0.14, 0.55, 0.42, -0.34), "attack": 0.05,
			"late": 0.03 + 0.012 * i, "loose": 0.25, "jolt": 0.05, "brace": -0.10,
		})
		var bend := root.lerp(tip, 0.5) + Vector3(-0.26, -0.04, out.z * 0.02)
		rig.on(thorn, Rig.COLD)
		rig.beam(root, bend, Vector2(0.24, 0.24), Vector2(0.72, 0.72))
		rig.beam(bend.lerp(root, 0.05), tip, Vector2(0.18, 0.18), Vector2.ZERO)
		# A torn plate, run through off its middle.
		var along := (tip - bend).normalized()
		var at := bend.lerp(tip, 0.30)
		var across := along.cross(Vector3.BACK).normalized()
		rig.on(thorn, trophies[i])
		var size: float = [0.62, 0.54, 0.60, 0.44, 0.56, 0.46][i]
		rig.box(Transform3D(Basis(across, along, across.cross(along)), at + across * 0.10), Vector3(size, 0.09, size * 0.85), Vector2(0.75, 0.6))
		if i % 2 == 0:
			rig.on(thorn, Rig.COLD)
			rig.drips([at + across * size * 0.45], 0.42, 0.08)


## Twice as long as it is tall.
static func _lance(rig: Rig, torso: int) -> void:
	var z := 1.12
	var elbow := Vector3(-0.42, 2.80, z)
	# Drawn back for the thrust; for the verdict it holds the lance level and still.
	var arm := rig.bone(torso, Vector3(0, 3.42, z), { "walk": -0.05, "cast": Vector4(0.06, 0.35, 0.34, 0.10), "late": 0.01 })
	rig.on(arm, Rig.COLD)
	rig.tube(Vector3(0.0, 3.42, z), elbow, 0.16, 0.13, 6)
	rig.tube(elbow, Vector3(0.22, 2.62, z), 0.13, 0.15, 6)
	rig.on(arm, Rig.BRASS)
	rig.joint(elbow, 0.17, 0.32)
	var lance := rig.bone(arm, Vector3(0.2, 2.6, z), { "way": Vector3.RIGHT, "pull": -0.75, "push": Vector4(1.1, -0.9, 0.7, -0.9) })
	rig.on(lance, Rig.COLD)
	rig.tube(Vector3(-1.75, 2.52, z), Vector3(1.0, 2.62, z), 0.10, 0.13, 6)
	rig.box(LowPoly.at(Vector3(0.30, 2.60, z)), Vector3(0.95, 0.36, 0.30), Vector2(0.8, 0.8))
	rig.on(lance, Rig.TEAM)
	rig.beam(Vector3(-0.35, 2.74, z + 0.12), Vector3(1.0, 2.72, z + 0.10), Vector2(0.30, 0.16), Vector2(0.4, 1))
	# A guard of thorns, and two rails that run into one point.
	rig.on(lance, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0.92, 2.62, z), Rig.FORWARD), 6, 0.30, 0.20, 0.16)
	rig.on(lance, Rig.STEEL)
	for i in 3:
		var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, i * TAU / 3.0)
		rig.beam(Vector3(1.0, 2.62, z) + around * 0.16, Vector3(0.62, 2.62, z) + around * 0.62, Vector2(0.14, 0.14), Vector2.ZERO)
	rig.on(lance, Rig.POLISHED)
	rig.beam(Vector3(1.0, 2.73, z), Vector3(3.75, 2.66, z), Vector2(0.13, 0.17), Vector2(0.7, 0.5))
	rig.beam(Vector3(1.0, 2.51, z), Vector3(3.35, 2.58, z), Vector2(0.13, 0.17), Vector2(0.7, 0.5))
	rig.beam(Vector3(3.30, 2.63, z), Vector3(4.25, 2.64, z), Vector2(0.24, 0.13), Vector2.ZERO)
	rig.on(lance, Rig.GLOW)
	rig.beam(Vector3(1.0, 2.62, z), Vector3(3.4, 2.62, z), Vector2(0.09, 0.07))


## A long meat hook for a hand.
static func _hook(rig: Rig, torso: int) -> void:
	var z := -1.12
	var elbow := Vector3(-0.38, 2.75, z)
	var wrist := Vector3(0.30, 2.42, z)
	var arm := rig.bone(torso, Vector3(0, 3.42, z), { "walk": 0.26, "cast": Vector4(-0.6, 0.45, -0.9, -0.5), "attack": -0.12, "late": 0.05, "loose": 0.2, "brace": 0.15 })
	rig.on(arm, Rig.COLD)
	rig.tube(Vector3(0.0, 3.42, z), elbow, 0.16, 0.13, 6)
	rig.tube(elbow, wrist, 0.14, 0.17, 6)
	rig.on(arm, Rig.BRASS)
	rig.joint(elbow, 0.17, 0.32)
	rig.on(arm, Rig.BURNT)
	rig.beam(elbow + Vector3(-0.14, 0.18, -0.10), wrist + Vector3(0.02, 0.15, -0.08), Vector2(0.18, 0.36), Vector2(0.8, 0.8))
	rig.on(arm, Rig.STEEL)
	rig.beam(wrist, Vector3(1.15, 2.20, z), Vector2(0.24, 0.11), Vector2(1.1, 1))
	rig.beam(Vector3(1.10, 2.24, z), Vector3(1.50, 1.70, z), Vector2(0.27, 0.11), Vector2(0.75, 1))
	rig.beam(Vector3(1.49, 1.74, z), Vector3(1.02, 1.34, z), Vector2(0.21, 0.10), Vector2.ZERO)
