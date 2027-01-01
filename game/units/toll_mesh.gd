class_name TollMesh
## The commander "Toll, the Siege Bell": a tower on four pillars, and high in it the great
## cracked bell. Its gun was cast in the same mould and has the same width. When it digs
## in, it goes down with one blow, and then the bell swings.

const BELL := Vector3(-0.15, 5.15, 0)


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	# Slow to begin and slow to end. The tower rocks, and the bell answers late.
	rig.gait = Vector4(0.66, 0.68, 0.40, 0.09)
	rig.weight = Vector4(0.11, 0.035, 0.02, 0.03)
	rig.temper = Vector4(0.12, 3.4, 0.05, 0.46)
	# The charge says how far it is dug in.
	var body := rig.bone(0, Vector3(0, 1.4, 0), {
		"rise": -0.42, "cast": Vector4(0.09, -0.07, -0.05, 0.11), "push": Vector4(-0.12, 0, 0, -0.12), "attack": 0.05, "jolt": -0.012,
	})
	var torso := rig.bone(body, Vector3(0, 1.8, 0), { "axis": Vector3.UP, "aims": true, "walk": 0.03, "cast": Vector4(-0.09, 0, 0, -0.11), "attack": -0.03, "late": 0.02 })
	for side: float in [-1.0, 1.0]:
		for along: float in [-1.0, 1.0]:
			_leg(rig, side, along)
			_spade(rig, body, side, along)
	_hull(rig, body, torso)
	_mask(rig, torso)
	_belfry(rig, torso)
	_bell(rig, torso)
	_gun(rig, torso)
	_counterweight(rig, torso)
	return rig


static func _leg(rig: Rig, side: float, along: float) -> void:
	var hip := Vector3(along * 0.62, 1.55, side * 0.62)
	var knee := Vector3(along * 1.22, 1.50, side * 1.22)
	var foot := Vector3(along * 1.32, 0.30, side * 1.32)
	# One at a time, as one moves a cupboard.
	var phase := fposmod((0.0 if along > 0.0 else 0.25) + (0.5 if side > 0.0 else 0.0), 1.0)
	var leg := rig.leg(hip, knee, foot, phase, 0.4, 2)
	var turn := Vector3(0, -45 * side * along, 0)
	rig.on_leg(leg, Rig.THIGH, Rig.COLD)
	rig.beam(hip, knee, Vector2(0.52, 0.52), Vector2(0.9, 0.9))
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.box(LowPoly.at(knee + Vector3(along * 0.02, 0.26, side * 0.02), turn), Vector3(0.86, 0.34, 0.80), Vector2(0.55, 0.6))
	rig.on_leg(leg, Rig.SHIN, Rig.COLD)
	rig.tube(knee + Vector3(0, 0.10, 0), foot, 0.33, 0.42)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.ring(knee, foot, 0.35, 0.40, 0.14)
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT if along < 0.0 else Rig.STEEL)
	rig.box(LowPoly.at(knee.lerp(foot, 0.55) + Vector3(along * 0.24, 0, side * 0.24), turn), Vector3(0.18, 0.85, 0.56), Vector2(1, 1.2))
	rig.on_leg(leg, Rig.FOOT, Rig.RUST)
	rig.prism(LowPoly.at(foot + Vector3(0, -0.30, 0)), 8, 0.64, 0.44, 0.34)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	var out := Vector3(along, 0, side).normalized()
	for degrees: float in [-50.0, 0.0, 50.0]:
		var toe := out.rotated(Vector3.UP, deg_to_rad(degrees))
		rig.beam(foot + toe * 0.44 + Vector3(0, -0.14, 0), foot + toe * 0.96 + Vector3(0, -0.29, 0), Vector2(0.24, 0.26), Vector2(0.1, 0.2))
	rig.rivets(LowPoly.at(foot + Vector3(0, 0.02, 0)), 0.47, 8, 0.09)
	# A nail on each knee.
	rig.on_leg(leg, Rig.THIGH, Rig.STEEL)
	rig.beam(knee + Vector3(0, 0.36, 0), knee + out * 0.26 + Vector3(0, 0.96, 0), Vector2(0.28, 0.28), Vector2.ZERO)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	rig.ring(knee, foot, 0.82, 0.44, 0.10)


## They come down when it digs in.
static func _spade(rig: Rig, body: int, side: float, along: float) -> void:
	var at := Vector3(along * 1.35 if side * along > 0.0 else 0.0, 0, side * 1.35 if side * along < 0.0 else 0.0)
	if at.length() < 0.1:
		at = Vector3(along, 0, 0)
	var spade := rig.bone(body, at + Vector3(0, 1.8, 0), { "rise": -0.85, "cast": Vector4.ZERO })
	var place := Transform3D(Basis(Vector3.UP, -atan2(at.z, at.x)), Vector3.ZERO)
	rig.on(body, Rig.COLD)
	rig.box(place * LowPoly.at(Vector3(1.20, 1.52, 0)), Vector3(0.52, 0.46, 0.64))
	rig.on(spade, Rig.POLISHED)
	rig.beam(place * Vector3(1.35, 2.35, 0), place * Vector3(1.35, 1.30, 0), Vector2(0.18, 0.18))
	rig.on(spade, Rig.STEEL)
	rig.plank(place, Vector3(1.35, 1.36, 0), Vector3(1.42, 0.62, 0), Vector2(0.22, 0.92), Vector2(0.3, 0.35))
	for z: float in [-0.30, 0.0, 0.30]:
		rig.beam(place * Vector3(1.40, 0.92 - absf(z) * 0.5, z), place * Vector3(1.46, 0.48 + absf(z) * 0.4, z * 0.8), Vector2(0.16, 0.18), Vector2.ZERO)
	rig.on(spade, Rig.BRASS)
	rig.box(place * LowPoly.at(Vector3(1.36, 1.34, 0)), Vector3(0.30, 0.13, 0.96))


static func _hull(rig: Rig, body: int, torso: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 1.12, 0), Vector3(0, 22.5, 0)), 8, 0.62, 1.04, 0.5)
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 1.62, 0)), 1.18, 0.14, 20)
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.12, 2.35, 0)), Vector3(1.66, 1.20, 1.60), Vector2(0.88, 0.88))
	rig.on(torso, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(-0.12, 2.98, 0)), Vector3(1.72, 0.16, 1.66))
	# Buttresses on the corners.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			rig.on(torso, Rig.TEAM)
			rig.beam(Vector3(-0.12 + x * 0.88, 1.80, z * 0.86), Vector3(-0.12 + x * 0.72, 3.0, z * 0.70), Vector2(0.40, 0.40), Vector2(0.75, 0.75))
			# Each buttress ends in a pinnacle.
			rig.on(torso, Rig.BRASS)
			rig.box(LowPoly.at(Vector3(-0.12 + x * 0.90, 2.74, z * 0.88)), Vector3(0.30, 0.12, 0.30))
			rig.on(torso, Rig.STEEL)
			rig.beam(Vector3(-0.12 + x * 0.90, 2.78, z * 0.88), Vector3(-0.12 + x * 0.98, 3.48, z * 0.96), Vector2(0.24, 0.24), Vector2.ZERO)
	# A railing of nails around the platform.
	rig.on(torso, Rig.BRASS)
	for face in 4:
		var place := LowPoly.at(Vector3(-0.12, 0, 0), Vector3(0, face * 90.0, 0))
		for z: float in [-0.42, -0.14, 0.14, 0.42]:
			rig.beam(place * Vector3(0.80, 3.04, z), place * Vector3(0.88, 3.34, z), Vector2(0.10, 0.10), Vector2.ZERO)
		rig.beam(place * Vector3(0.83, 3.12, -0.60), place * Vector3(0.83, 3.12, 0.60), Vector2(0.06, 0.06))
	# Low arched windows with the fire behind.
	for degrees: float in [90.0, 180.0]:
		var place := LowPoly.at(Vector3(-0.12, 0, 0), Vector3(0, degrees, 0))
		for z: float in [-0.24, 0.24]:
			rig.on(torso, Rig.HOLE)
			rig.box(place * LowPoly.at(Vector3(0.78, 2.32, z)), Vector3(0.12, 0.66, 0.26), Vector2(1, 0.5))
			rig.on(torso, Rig.FIRE)
			rig.box(place * LowPoly.at(Vector3(0.80, 2.24, z)), Vector3(0.12, 0.42, 0.14), Vector2(1, 0.5))
			rig.on(torso, Rig.BRASS)
			for side: float in [-1.0, 1.0]:
				rig.beam(place * Vector3(0.84, 2.50, z + side * 0.15), place * Vector3(0.82, 2.76, z + side * 0.005), Vector2(0.07, 0.07))


## Bowed under the weight.
static func _mask(rig: Rig, torso: int) -> void:
	var head := rig.bone(torso, Vector3(0.75, 2.6, 0), { "idle": 0.05, "rate": 0.5, "cast": Vector4(-0.25, 0.2, 0, -0.4), "late": 0.06, "jolt": -0.04 })
	rig.on(head, Rig.STEEL)
	rig.beam(Vector3(0.82, 2.86, 0), Vector3(1.16, 1.86, 0), Vector2(0.28, 0.62), Vector2(0.6, 0.4))
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.06, 2.42, 0), Vector3(0, 0, 18)), Vector3(0.14, 0.17, 0.46))
	rig.on(head, Rig.GLOW)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(1.10, 2.42, side * 0.13), Vector3(0, 0, 18)), Vector3(0.12, 0.09, 0.14))
	rig.on(head, Rig.TEAM)
	rig.beam(Vector3(1.26, 2.66, 0), Vector3(0.60, 2.98, 0), Vector2(0.18, 0.88), Vector2(1, 1.15))
	# The nails of a crown, and slits to breathe through.
	rig.on(head, Rig.BRASS)
	for i in 5:
		var z := (i - 2) * 0.20
		rig.beam(Vector3(1.16, 2.74, z), Vector3(1.30 - absf(z) * 0.2, 3.14 - absf(z) * 0.35, z * 1.2), Vector2(0.13, 0.13), Vector2.ZERO)
	rig.on(head, Rig.HOLE)
	for z: float in [-0.10, 0.0, 0.10]:
		rig.box(LowPoly.at(Vector3(1.20, 2.14, z), Vector3(0, 0, 18)), Vector3(0.08, 0.24, 0.045))


## Open on all sides, so that one sees the bell from everywhere, also from above.
static func _belfry(rig: Rig, torso: int) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var low := Vector3(-0.15 + x * 0.76, 3.0, z * 0.76)
			var top := Vector3(-0.15 + x * 1.0, 5.55, z * 1.0)
			rig.on(torso, Rig.COLD)
			rig.beam(low, top, Vector2(0.25, 0.25), Vector2(0.9, 0.9))
			rig.on(torso, Rig.RUST)
			rig.beam(low.lerp(top, 0.30), Vector3(-0.15, 3.0, z * 0.80), Vector2(0.13, 0.13))
			rig.on(torso, Rig.TEAM)
			# Thorns in the color of the army instead of a roof.
			rig.beam(top - Vector3(0, 0.15, 0), top + Vector3(x * 0.26, 1.15, z * 0.26), Vector2(0.36, 0.36), Vector2.ZERO)
			rig.box(LowPoly.at(top, Vector3(0, 45, 0)), Vector3(0.44, 0.24, 0.44), Vector2(0.8, 0.8))
			rig.on(torso, Rig.BRASS)
			rig.box(LowPoly.at(top - Vector3(0, 0.16, 0), Vector3(0, 45, 0)), Vector3(0.50, 0.09, 0.50))
			rig.box(LowPoly.at(low.lerp(top, 0.32)), Vector3(0.34, 0.11, 0.34))
			rig.on(torso, Rig.STEEL)
			# Thorns climb the posts.
			for share: float in [0.45, 0.62, 0.79]:
				var at := low.lerp(top, share)
				rig.beam(at, at + Vector3(x * 0.34, 0.26, z * 0.34), Vector2(0.14, 0.14), Vector2.ZERO)
	# A pointed arch on each side, through which one sees the bell.
	rig.on(torso, Rig.BRASS)
	for face in 4:
		var place := LowPoly.at(Vector3(-0.15, 0, 0), Vector3(0, face * 90.0, 0))
		for side: float in [-1.0, 1.0]:
			rig.beam(place * Vector3(0.93, 4.72, side * 0.90), place * Vector3(0.97, 5.16, side * 0.56), Vector2(0.11, 0.11))
			rig.beam(place * Vector3(0.97, 5.12, side * 0.60), place * Vector3(1.0, 5.50, side * 0.02), Vector2(0.11, 0.11))
	rig.on(torso, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-1.15, 5.50, side), Vector3(0.85, 5.50, side), Vector2(0.20, 0.20))
	rig.on(torso, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		rig.joint(Vector3(-0.15, 5.55, side * 0.98), 0.24, 0.30)


## Its relic. The crack never closed, and its ember shines through it.
static func _bell(rig: Rig, torso: int) -> void:
	var hinge := Vector3(-0.15, 5.55, 0)
	var bell := rig.bone(torso, hinge, {
		"cast": Vector4(0.55, 0.95, -0.4, 1.15), "attack": 0.40, "walk": 0.13, "idle": 0.05, "rate": 1.05,
		"late": 0.07, "loose": 0.35, "jolt": 0.05, "brace": 0.25,
	})
	rig.on(bell, Rig.COLD)
	rig.tube(hinge - Vector3(0, 0, 0.95), hinge + Vector3(0, 0, 0.95), 0.12, -1.0, 6)
	rig.beam(hinge, hinge - Vector3(0, 0.36, 0), Vector2(0.34, 0.34))
	# From above one sees its shoulders.
	rig.on(bell, Rig.BRASS)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.50, 0)), 16, 1.02, 0.96, 0.10)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.42, 0)), 16, 0.96, 0.76, 0.28)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.14, 0)), 16, 0.74, 0.56, 0.74)
	rig.prism(LowPoly.at(BELL + Vector3(0, -0.40, 0)), 16, 0.56, 0.26, 0.40)
	# The loops that carry it, and a band of nails: one for each time it has called.
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0)
		rig.beam(BELL + turn * Vector3(0.24, -0.04, 0), BELL + turn * Vector3(0.20, 0.26, 0), Vector2(0.11, 0.11))
		rig.beam(BELL + turn * Vector3(0.21, 0.24, 0), BELL + turn * Vector3(0.03, 0.34, 0), Vector2(0.11, 0.11))
	rig.on(bell, Rig.COLD)
	for i in 14:
		var turn := Basis(Vector3.UP, (i + 0.5) * TAU / 14.0 + 0.24)
		rig.beam(BELL + turn * Vector3(0.68, -0.92, 0), BELL + turn * Vector3(0.64, -0.66, 0), Vector2(0.07, 0.10), Vector2(1, 0.3))
	# It is hollow.
	rig.on(bell, Rig.HOLE)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.515, 0)), 16, 0.86, 0.86, 0.02)
	rig.on(bell, Rig.RUST)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.12, 0)), 16, 0.79, 0.77, 0.10)
	rig.prism(LowPoly.at(BELL + Vector3(0, -0.46, 0)), 16, 0.61, 0.59, 0.09)
	rig.on(bell, Rig.EMBER)
	var crack: Array[Vector3] = [Vector3(0.99, -1.40, 0.10), Vector3(0.79, -1.10, -0.06), Vector3(0.71, -0.78, 0.09), Vector3(0.60, -0.42, -0.04), Vector3(0.44, -0.18, 0.05)]
	for i in 4:
		rig.beam(BELL + crack[i], BELL + crack[i + 1], Vector2(0.09, 0.15 - i * 0.02), Vector2(1, 0.8))
	var clapper := rig.bone(bell, BELL + Vector3(0, -0.5, 0), { "cast": Vector4(-0.9, -1.4, 0.6, -1.6), "attack": -0.7, "walk": -0.2, "late": 0.11, "loose": 0.4, "brace": 0.3 })
	rig.on(clapper, Rig.STEEL)
	rig.tube(BELL + Vector3(0, -0.6, 0), BELL + Vector3(0, -1.5, 0), 0.07, -1.0, 6)
	rig.prism(LowPoly.at(BELL + Vector3(0, -1.72, 0)), 8, 0.14, 0.24, 0.30)


## A mortar as wide as the bell.
static func _gun(rig: Rig, torso: int) -> void:
	var z := 1.62
	var root := Vector3(-0.1, 2.35, z)
	var mount := rig.bone(torso, root, { "charge": 0.16, "cast": Vector4(0.10, 0, 0, 0.25), "attack": 0.03, "late": 0.02, "jolt": -0.015 })
	rig.on(torso, Rig.COLD)
	rig.beam(Vector3(-0.1, 2.35, 0.6), Vector3(-0.1, 2.35, z - 0.55), Vector2(0.66, 0.66))
	rig.on(torso, Rig.BRASS)
	rig.joint(Vector3(-0.1, 2.35, z - 0.62), 0.46, 0.18)
	var barrel := rig.bone(mount, root, { "way": Vector3(0.95, 0.30, 0), "pull": -0.70, "push": Vector4(-0.6, 0, 0, -0.8) })
	var along := LowPoly.at(root, Vector3(0, 0, -72))
	var ring := func(y: float, r1: float, r2: float, h: float) -> void: rig.prism(along * LowPoly.at(Vector3(0, y, 0)), 12, r1, r2, h)
	rig.on(barrel, Rig.COLD)
	ring.call(-1.05, 0.34, 0.60, 0.42)
	ring.call(-0.63, 0.60, 0.56, 0.95)
	ring.call(0.32, 0.50, 0.46, 1.15)
	rig.on(barrel, Rig.BRASS)
	ring.call(1.42, 0.50, 0.70, 0.55)
	ring.call(0.24, 0.62, 0.62, 0.16)
	rig.on(barrel, Rig.RUST)
	ring.call(-0.66, 0.65, 0.65, 0.13)
	ring.call(0.92, 0.54, 0.54, 0.12)
	rig.on(barrel, Rig.HOLE)
	ring.call(1.965, 0.58, 0.58, 0.02)
	rig.on(barrel, Rig.FIRE)
	ring.call(1.975, 0.24, 0.20, 0.02)
	# Teeth around the muzzle, bolts on the bands, and the wheel that raises it.
	rig.on(barrel, Rig.STEEL)
	for i in 9:
		var way := Vector3(cos(i * TAU / 9.0), 0, sin(i * TAU / 9.0))
		rig.beam(along * (way * 0.64 + Vector3(0, 1.84, 0)), along * (way * 0.76 + Vector3(0, 2.28, 0)), Vector2(0.18, 0.18), Vector2.ZERO)
	rig.rivets(along * LowPoly.at(Vector3(0, -0.60, 0)), 0.66, 12, 0.10)
	rig.rivets(along * LowPoly.at(Vector3(0, 0.32, 0)), 0.63, 12, 0.09)
	rig.beam(along * Vector3(0, -1.0, 0), along * Vector3(0, -1.52, 0), Vector2(0.40, 0.40), Vector2.ZERO)
	rig.on(torso, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(-0.10, 2.35, z - 0.50), Vector3(-90, 0, 0)), 0.62, 0.10, 14)
	rig.on(barrel, Rig.TEAM)
	rig.plate(along * LowPoly.at(Vector3(0, -0.15, 0.60), Vector3(90, 0, 0)), Vector3(0.80, 0.20, 1.15), 0.07)
	rig.plate(along * LowPoly.at(Vector3(-0.60, -0.15, 0), Vector3(0, 0, 90)), Vector3(1.10, 0.20, 0.76), 0.07)


## Shells in a rack, so that the gun does not pull it over.
static func _counterweight(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.1, 2.30, -1.28)), Vector3(1.42, 0.86, 0.70), Vector2(0.92, 0.9))
	rig.on(torso, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(-0.1, 2.30, -1.66)), Vector3(1.16, 0.66, 0.14), Vector2(0.88, 1))
	for i in 3:
		var x := -0.54 + i * 0.44
		rig.on(torso, Rig.STEEL)
		rig.prism(LowPoly.at(Vector3(x, 2.66, -1.28)), 8, 0.19, 0.19, 0.42)
		rig.on(torso, Rig.RUST)
		rig.prism(LowPoly.at(Vector3(x, 3.08, -1.28)), 8, 0.19, 0.03, 0.30)
		rig.on(torso, Rig.BRASS)
		rig.prism(LowPoly.at(Vector3(x, 2.96, -1.28)), 8, 0.215, 0.215, 0.09)
		rig.beam(Vector3(x, 1.96, -1.74), Vector3(x, 2.62, -1.74), Vector2(0.10, 0.08))
	# A strap over the shells, and a chain that hangs down.
	rig.on(torso, Rig.STEEL)
	rig.beam(Vector3(-0.86, 2.80, -1.06), Vector3(0.66, 2.80, -1.06), Vector2(0.10, 0.07))
	rig.beam(Vector3(-0.86, 2.80, -1.50), Vector3(0.66, 2.80, -1.50), Vector2(0.10, 0.07))
	rig.chain(Vector3(-0.72, 1.98, -1.66), Vector3(-0.10, 1.62, -1.72), 0.18)
	rig.chain(Vector3(-0.10, 1.62, -1.72), Vector3(0.52, 1.98, -1.66), 0.18)
