class_name TempestMesh
## The commander "Tempest, the Caged Storm": a cracked cage of furnace iron, and in it a
## storm that holds it up. Its feet are gone; four broken chains swing below it, those
## that once held it in the furnace. It never hangs quite still.


static func build() -> Rig:
	var rig := Rig.new(KilnMesh.SIZE)
	rig.gait = Vector4(1.1, 0.6, 0.0, 0.0)
	# It strikes before one sees it, and shakes long after.
	rig.hover = 0.20
	rig.weight = Vector4(0.14, 0.06, 0.18, 0.12)
	rig.temper = Vector4(0.06, 0.9, 0.22, 0.24)
	var body := rig.bone(0, Vector3(0, 2.5, 0), { "cast": Vector4(0.16, 0.06, -0.42, 0.16), "push": Vector4(0, 0.25, 0.1, 0.5), "attack": 0.04, "idle": 0.035, "rate": 1.9 })
	var torso := rig.bone(body, Vector3(0, 2.5, 0), { "axis": Vector3.UP, "aims": true, "cast": Vector4(-0.3, 0, 0, 0), "attack": -0.08, "late": 0.01, "loose": 0.1 })
	_storm(rig, torso)
	_cage(rig, torso)
	_mask(rig, torso)
	_ring(rig, torso)
	for side: float in [-1.0, 1.0]:
		_arm(rig, torso, side)
	for i in 4:
		_chain(rig, body, i)
	return rig


## A shard of the ember that turned blue or red from its army.
static func _storm(rig: Rig, torso: int) -> void:
	var middle := Vector3(0, 2.95, 0)
	var storm := rig.bone(torso, middle, { "axis": Vector3(0.2, 1, 0.1), "spin": 2.6, "pump": 0.07, "rate": 7.0, "cast": Vector4(2, 5, 2, 9) })
	rig.on(storm, Rig.GLOW)
	rig.prism(LowPoly.at(middle), 5, 0.52, 0.0, 1.25)
	rig.prism(LowPoly.at(middle - Vector3(0, 0.70, 0)), 5, 0.0, 0.52, 0.70)
	# Splinters that broke off and never fell.
	for i in 5:
		var turn := Basis(Vector3.UP, i * TAU / 5.0 + 0.5)
		var at := middle + turn * Vector3(0.66, -0.50 + 0.26 * i, 0)
		rig.beam(at, at + Vector3(0, 0.26, 0), Vector2(0.10, 0.10), Vector2.ZERO)
		rig.beam(at, at - Vector3(0, 0.15, 0), Vector2(0.10, 0.10), Vector2.ZERO)
	# Bolts that jump to the bars, turning the other way.
	var bolts := rig.bone(torso, middle, { "axis": Vector3.UP, "spin": -4.3, "idle": 0.8, "rate": 9.0 })
	rig.on(bolts, Rig.GLOW)
	for i in 5:
		var turn := Basis(Vector3.UP, i * TAU / 5.0)
		var high := (i % 3 - 1) * 0.45
		var a := middle + turn * Vector3(0.35, high * 0.4, 0)
		var b := middle + turn * Vector3(0.62, high * 0.7 + 0.20, 0.16)
		var c := middle + turn * Vector3(0.70, high - 0.08, -0.10)
		var d := middle + turn * Vector3(0.98, high + 0.10, 0.06)
		rig.beam(a, b, Vector2(0.07, 0.07))
		rig.beam(b, c, Vector2(0.06, 0.06))
		rig.beam(c, d, Vector2(0.06, 0.06), Vector2.ZERO)


static func _cage(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 1.62, 0)), 8, 0.18, 0.66, 0.42)
	rig.beam(Vector3(0, 1.75, 0), Vector3(0, 0.95, 0), Vector2(0.34, 0.34), Vector2.ZERO)
	rig.on(torso, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 2.02, 0)), 8, 0.74, 0.74, 0.14)
	for i in 4:
		var turn := Basis(Vector3.UP, PI / 4.0 + i * PI / 2.0)
		rig.beam(turn * Vector3(0.40, 1.80, 0), turn * Vector3(0.66, 1.14, 0), Vector2(0.20, 0.20), Vector2.ZERO)
	rig.on(torso, Rig.STEEL)
	rig.rivets(LowPoly.at(Vector3(0, 2.09, 0)), 0.76, 16, 0.08)
	# Bars like ribs. Two are broken outward, where it tried to get out.
	for i in 8:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, 22.5 + i * 45.0, 0))
		rig.on(torso, Rig.BURNT if i in [2, 3, 4] else Rig.STEEL)
		rig.plank(place, Vector3(0.66, 2.08, 0), Vector3(1.08, 2.72, 0), Vector2(0.17, 0.26))
		if i in [0, 5]:
			rig.plank(place, Vector3(1.08, 2.66, 0), Vector3(1.52, 3.10, 0), Vector2(0.17, 0.24), Vector2(0.3, 0.2))
			rig.plank(place, Vector3(0.78, 3.90, 0), Vector3(1.22, 3.46, 0), Vector2(0.17, 0.24), Vector2(0.3, 0.2))
		else:
			rig.plank(place, Vector3(1.08, 2.66, 0), Vector3(1.06, 3.34, 0), Vector2(0.17, 0.24))
			rig.plank(place, Vector3(1.06, 3.28, 0), Vector3(0.66, 3.94, 0), Vector2(0.17, 0.26))
			# A nail where each bar bends, and the clamps that were put there when it began to crack.
			rig.on(torso, Rig.BRASS)
			for y: float in [2.68, 3.30]:
				rig.box(place * LowPoly.at(Vector3(1.08, y, 0)), Vector3(0.25, 0.14, 0.32))
			rig.on(torso, Rig.STEEL)
			rig.beam(place * Vector3(1.14, 3.00, 0), place * Vector3(1.44, 3.10 + 0.05 * (i % 3), 0), Vector2(0.15, 0.15), Vector2.ZERO)
	# Open above, so that one can look down into the storm.
	rig.on(torso, Rig.BRASS)
	rig.hoop(LowPoly.at(Vector3(0, 3.96, 0)), 0.70, Vector2(0.17, 0.17), 8)
	for i in 8:
		var turn := Basis(Vector3.UP, i * TAU / 8.0)
		if i != 0:
			rig.beam(turn * Vector3(0.70, 4.02, 0), turn * Vector3(0.80, 4.42 if i % 2 == 0 else 4.26, 0), Vector2(0.13, 0.13), Vector2.ZERO)
	for side: float in [-1.0, 1.0]:
		for x: float in [-0.42, 0.42]:
			rig.on(torso, Rig.TEAM)
			rig.beam(Vector3(x * 0.8, 4.10, side * 0.72), Vector3(x * 1.5, 3.66, side * 1.24), Vector2(0.62, 0.17), Vector2(1.1, 1))
			rig.beam(Vector3(x * 1.5, 3.70, side * 1.20), Vector3(x * 2.1, 3.98, side * 1.58), Vector2(0.52, 0.15), Vector2(0.1, 0.6))
			rig.beam(Vector3(x * 1.3, 3.78, side * 1.16), Vector3(x * 1.7, 3.36, side * 1.46), Vector2(0.46, 0.10), Vector2(0.3, 1))
			rig.on(torso, Rig.STEEL)
			for share: float in [0.2, 0.8]:
				rig.box(LowPoly.at(Vector3(x * 0.95, 4.11, side * 0.82).lerp(Vector3(x * 1.45, 3.80, side * 1.20), share)), Vector3(0.10, 0.10, 0.10))
	rig.on(torso, Rig.TEAM)
	rig.beam(Vector3(-0.66, 4.02, 0), Vector3(-1.16, 3.30, 0), Vector2(0.17, 0.66), Vector2(1, 1.2))


static func _mask(rig: Rig, torso: int) -> void:
	# It twitches rather than turns.
	var head := rig.bone(torso, Vector3(0.7, 3.9, 0), { "axis": Vector3(0.3, 1, 0.2), "idle": 0.10, "rate": 5.3, "cast": Vector4(0.2, -0.3, 0.2, 0.5) })
	rig.frame = rig.frame * LowPoly.at(Vector3(0.52, -0.30, 0))
	rig.on(head, Rig.COLD)
	rig.beam(Vector3(0.12, 4.02, 0), Vector3(0.20, 4.70, 0), Vector2(0.34, 0.44), Vector2(0.9, 0.8))
	rig.on(head, Rig.STEEL)
	rig.beam(Vector3(0.26, 4.86, 0), Vector3(0.54, 3.78, 0), Vector2(0.22, 0.60), Vector2(0.6, 0.3))
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.44, 4.40, 0), Vector3(0, 0, 14)), Vector3(0.16, 0.16, 0.46))
	rig.on(head, Rig.GLOW)
	rig.box(LowPoly.at(Vector3(0.48, 4.40, 0), Vector3(0, 0, 14)), Vector3(0.12, 0.075, 0.40))
	# Three slits below the eye, and blades at its cheeks.
	rig.on(head, Rig.HOLE)
	for z: float in [-0.10, 0.0, 0.10]:
		rig.box(LowPoly.at(Vector3(0.575, 4.12, z), Vector3(0, 0, 14)), Vector3(0.08, 0.22, 0.045))
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.30, 4.50, side * 0.26), Vector3(-0.06, 4.96, side * 0.58), Vector2(0.26, 0.08), Vector2.ZERO)
		rig.beam(Vector3(0.36, 4.24, side * 0.24), Vector3(0.44, 3.72, side * 0.34), Vector2(0.22, 0.08), Vector2(0.1, 1))
	# Bent lightning rods for a crown.
	for i in 3:
		var side := i - 1.0
		var bend := Vector3(-0.12, 5.10 - absf(side) * 0.12, side * 0.42)
		rig.on(head, Rig.BRASS)
		rig.beam(Vector3(0.10, 4.62, side * 0.18), bend, Vector2(0.11, 0.11))
		rig.beam(bend, bend + Vector3(0.14, 0.62, side * 0.10), Vector2(0.10, 0.10), Vector2.ZERO)
		# Insulators on each rod.
		for share: float in [0.45, 0.80]:
			var on_rod := Vector3(0.10, 4.62, side * 0.18).lerp(bend, share)
			rig.tube(on_rod, on_rod + (bend - Vector3(0.10, 4.62, side * 0.18)).normalized() * 0.07, 0.13, -1.0, 6)
	rig.frame = rig.frame * LowPoly.at(Vector3(-0.52, 0.30, 0))


## The broken ring of its crest: an iron hoop, torn open in front.
static func _ring(rig: Rig, torso: int) -> void:
	var middle := Vector3(0, 2.92, 0)
	var ring := rig.bone(torso, middle, { "axis": Vector3(0.25, 1, 0.12), "spin": -0.7, "cast": Vector4(1.0, 3.0, 0.5, 5.0), "attack": -0.15, "idle": 0.1, "rate": 2.7, "late": 0.04 })
	var tilt := Basis(Vector3(1, 0, 0.4).normalized(), 0.24)
	for i in 16:
		if i in [0, 1, 9]:
			continue
		var a := middle + tilt * Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * 1.86
		var b := middle + tilt * Vector3(cos((i + 1) * TAU / 16.0), 0, sin((i + 1) * TAU / 16.0)) * 1.86
		rig.on(ring, Rig.BURNT if i in [2, 15, 8, 10] else Rig.COLD)
		rig.beam(a, b, Vector2(0.20, 0.24))
		# Signs of the smiths that forged it, and stumps of the chains that it tore.
		if i % 2 == 0:
			rig.on(ring, Rig.STEEL)
			rig.beam(a.lerp(b, 0.28) * Vector3(1.03, 1, 1.03), a.lerp(b, 0.72) * Vector3(1.03, 1, 1.03), Vector2(0.14, 0.26))
		if i in [4, 7, 12]:
			rig.on(ring, Rig.RUST)
			rig.chain(a.lerp(b, 0.5), a.lerp(b, 0.5) * Vector3(1.08, 1, 1.08) - Vector3(0, 0.48, 0), 0.17)
		if i % 4 == 3:
			rig.on(ring, Rig.BRASS)
			rig.beam(a, middle + (a - middle) * 1.28, Vector2(0.18, 0.24), Vector2.ZERO)


## Arms that float beside it, held by nothing but lightning.
static func _arm(rig: Rig, torso: int, side: float) -> void:
	var z := side * 1.72
	var gun := side > 0.0
	var arm := rig.bone(torso, Vector3(0, 3.3, z), {
		"cast": Vector4(0.25, 0.9, -0.5, 1.5) if gun else Vector4(1.1, 0.9, -0.7, 1.5), "attack": 0.12, "idle": 0.07, "pump": 0.08, "rate": 2.3 + side * 0.4,
		"late": 0.02 if gun else 0.05, "loose": 0.2, "brace": 0.15,
	})
	rig.on(arm, Rig.TEAM)
	rig.plate(LowPoly.at(Vector3(0, 3.52, z), Vector3(side * 16, 0, 0)), Vector3(0.98, 0.32, 0.74), 0.13, Vector2(0.9, 0.9))
	rig.beam(Vector3(0, 3.38, z + side * 0.34), Vector3(-0.04, 2.86, z + side * 0.44), Vector2(0.64, 0.09), Vector2(0.25, 1))
	rig.on(arm, Rig.STEEL)
	for x: float in [-0.26, 0.0, 0.26]:
		rig.beam(Vector3(x, 3.58, z + side * 0.16), Vector3(x * 1.4 - 0.06, 4.06 - absf(x) * 0.5, z + side * 0.44), Vector2(0.16, 0.16), Vector2.ZERO)
	rig.on(arm, Rig.COLD)
	rig.beam(Vector3(0, 3.36, z), Vector3(-0.2, 2.62, z), Vector2(0.34, 0.32), Vector2(0.7, 0.7))
	rig.beam(Vector3(-0.35, 2.55, z), Vector3(0.62, 2.55, z), Vector2(0.34, 0.34), Vector2(1.1, 1.1))
	rig.on(arm, Rig.BRASS)
	for i in 3:
		rig.prism(LowPoly.at(Vector3(0.05 + i * 0.22, 2.55, z), Rig.FORWARD), 10, 0.31 - i * 0.02, 0.31 - i * 0.02, 0.09)
	rig.on(arm, Rig.STEEL)
	rig.beam(Vector3(-0.34, 2.55, z), Vector3(-0.86, 2.62, z), Vector2(0.26, 0.26), Vector2.ZERO)
	for k: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.20, 2.58 + 0.10 * k, z + side * 0.16), Vector3(-0.56, 2.72 + 0.20 * k, z + side * 0.48), Vector2(0.14, 0.14), Vector2.ZERO)
	if gun:
		for k: float in [-1.0, 1.0]:
			var bend := Vector3(1.10, 2.55, z + k * 0.34)
			rig.beam(Vector3(0.66, 2.55, z + k * 0.12), bend, Vector2(0.20, 0.16))
			rig.beam(bend - Vector3(0.05, 0, 0), Vector3(2.45, 2.55, z + k * 0.20), Vector2(0.22, 0.14), Vector2(0.3, 0.5))
			rig.on(arm, Rig.BRASS)
			for x: float in [1.30, 1.72]:
				rig.box(LowPoly.at(Vector3(x, 2.55, z + k * (0.335 - (x - 1.10) * 0.10))), Vector3(0.10, 0.28, 0.20))
			rig.on(arm, Rig.STEEL)
			rig.beam(Vector3(1.16, 2.55, z + k * 0.38), Vector3(1.02, 2.55, z + k * 0.72), Vector2(0.15, 0.15), Vector2.ZERO)
		rig.on(arm, Rig.GLOW)
		var last := Vector3(0.75, 2.55, z)
		for i in 4:
			var next := Vector3(1.10 + i * 0.36, 2.55, z + [0.14, -0.13, 0.11, 0.0][i])
			rig.beam(last, next, Vector2(0.075, 0.075))
			last = next
	else:
		# A claw around a spark.
		for i in 4:
			var around := Vector3(0, 1, 0).rotated(Vector3.RIGHT, PI / 4.0 + i * PI / 2.0)
			var bend := Vector3(1.02, 2.55, z) + around * 0.46
			rig.beam(Vector3(0.62, 2.55, z) + around * 0.16, bend, Vector2(0.14, 0.14))
			rig.beam(bend, Vector3(1.66, 2.55, z) + around * 0.18, Vector2(0.14, 0.14), Vector2.ZERO)
		rig.on(arm, Rig.GLOW)
		rig.prism(LowPoly.at(Vector3(1.15, 2.55, z)), 6, 0.22, 0.0, 0.28)
		rig.prism(LowPoly.at(Vector3(1.15, 2.27, z)), 6, 0.0, 0.22, 0.28)


## Its relic. Each link lags behind the one above.
static func _chain(rig: Rig, body: int, i: int) -> void:
	var turn := Basis(Vector3.UP, PI / 4.0 + i * PI / 2.0)
	var top := turn * Vector3(0.62, 2.05, 0)
	var length: float = [2.0, 1.55, 1.75, 1.35][i]
	var swing := rig.bone(body, top, {
		"axis": Vector3.BACK, "cast": Vector4(-0.3, -0.7, -0.9, -1.0), "attack": -0.14, "walk": 0.12, "idle": 0.13, "rate": 1.3 + i * 0.17,
		"late": 0.06 + i * 0.015, "loose": 0.5, "brace": 0.4,
	})
	var links := 6
	var last := top
	for k in links:
		var next := top + turn * Vector3(0.10 + 0.05 * k, -length * (k + 1) / links, 0)
		rig.on(swing, Rig.STEEL if k < 4 else Rig.BURNT)
		rig.hang(top.y + 0.2, top.y - length)
		var across := (turn * Vector3.BACK if k % 2 == 0 else turn * Vector3.RIGHT) * 0.12
		rig.beam(last + across, next + across, Vector2(0.09, 0.09))
		rig.beam(last - across, next - across, Vector2(0.09, 0.09))
		rig.beam(next - across, next + across, Vector2(0.09, 0.09))
		last = next
	# The shackle, torn off.
	rig.on(swing, Rig.RUST)
	rig.hang(top.y + 0.2, top.y - length)
	rig.box(Transform3D(turn, last), Vector3(0.18, 0.13, 0.46))
	for side: float in [-1.0, 1.0]:
		rig.beam(last + turn * Vector3(0, 0, side * 0.22), last + turn * Vector3(0, 0.02, side * 0.40), Vector2(0.11, 0.11), Vector2.ZERO)
	rig.beam(last + turn * Vector3(0, 0, -0.18), last + turn * Vector3(0.05, -0.34, -0.12), Vector2(0.15, 0.13), Vector2(0.4, 0.4))
	rig.beam(last + turn * Vector3(0, 0, 0.18), last + turn * Vector3(0.05, -0.20, 0.20), Vector2(0.15, 0.13), Vector2(0.4, 0.4))
