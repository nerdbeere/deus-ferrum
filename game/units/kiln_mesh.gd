class_name KilnMesh
## The commander "Kiln, the Walking Foundry": a blast furnace on two pillars. It carries an
## open crucible on its back, a glowing disc from above. The doors in its chest open as it
## gets hotter. A casting cannon on its right, a forge hammer on its left.

## Bigger than its footprint, so that it stands out in a crowd.
const SIZE := 1.2


static func build() -> Rig:
	var rig := Rig.new(SIZE)
	# It stamps its way, and swings its whole weight into every order.
	rig.gait = Vector4(1.1, 0.52, 0.62, 0.22)
	rig.weight = Vector4(0.16, 0.05, 0.07, 0.07)
	rig.temper = Vector4(0.09, 2.6, 0.10, 0.36)
	var body := rig.bone(0, Vector3(0, 1.7, 0), { "cast": Vector4(0.14, 0.12, -0.32, -0.26), "attack": 0.06, "idle": 0.012, "jolt": -0.025 })
	var torso := rig.bone(body, Vector3(0, 1.95, 0), {
		"axis": Vector3.UP, "aims": true, "walk": 0.13, "pump": 0.025, "rate": 1.3, "cast": Vector4(-0.24, 0, 0.12, -0.22), "attack": -0.05, "late": 0.02,
	})
	for side: float in [-1.0, 1.0]:
		_leg(rig, side)
	_hips(rig, body)
	_furnace(rig, torso)
	_doors(rig, torso)
	_crucible(rig, torso)
	_head(rig, torso)
	for side: float in [-1.0, 1.0]:
		_stack(rig, torso, side)
		_shoulder(rig, torso, side)
	_cannon(rig, torso)
	_hammer(rig, torso)
	return rig


## Like the piers of a bridge.
static func _leg(rig: Rig, side: float) -> void:
	var hip := Vector3(0.0, 1.72, side * 0.66)
	var knee := Vector3(0.24, 1.02, side * 0.74)
	var foot := Vector3(-0.02, 0.0, side * 0.78)
	var leg := rig.leg(hip, knee, foot + Vector3(0, 0.3, 0), 0.0 if side < 0.0 else 0.5, 0.6 if side < 0.0 else 0.0, 3)
	rig.on_leg(leg, Rig.THIGH, Rig.IRON)
	rig.tube(hip + Vector3(0, 0.12, 0), knee, 0.36, 0.30)
	rig.on_leg(leg, Rig.THIGH, Rig.TEAM)
	rig.beam(hip + Vector3(0.20, 0.12, side * 0.12), knee + Vector3(0.26, 0.16, side * 0.06), Vector2(0.30, 0.66), Vector2(0.8, 0.8))
	rig.on_leg(leg, Rig.THIGH, Rig.BRASS)
	rig.joint(knee, 0.34, 0.76)
	rig.on_leg(leg, Rig.SHIN, Rig.IRON)
	rig.tube(knee, foot + Vector3(0, 0.3, 0), 0.34, 0.46)
	# A piston behind, and a plate in front that the furnace has burnt.
	rig.on_leg(leg, Rig.SHIN, Rig.POLISHED)
	rig.tube(knee + Vector3(-0.30, -0.02, 0), foot + Vector3(-0.42, 0.34, 0), 0.09)
	rig.on_leg(leg, Rig.SHIN, Rig.BURNT if side < 0.0 else Rig.STEEL)
	rig.beam(knee + Vector3(0.30, 0.02, 0), foot + Vector3(0.40, 0.36, 0), Vector2(0.20, 0.62), Vector2(1.2, 1.25))
	rig.on_leg(leg, Rig.FOOT, Rig.IRON)
	rig.box(LowPoly.at(foot + Vector3(0.06, 0.20, 0)), Vector3(1.30, 0.40, 0.96), Vector2(0.66, 0.74), Vector2(-0.08, 0))
	rig.on_leg(leg, Rig.FOOT, Rig.RUST)
	for toe: float in [-0.25, 0.25]:
		rig.beam(foot + Vector3(0.42, 0.22, toe), foot + Vector3(0.98, 0.07, toe * 1.15), Vector2(0.34, 0.44), Vector2(0.45, 0.85))
	rig.on_leg(leg, Rig.FOOT, Rig.BRASS)
	rig.prism(LowPoly.at(foot + Vector3(-0.02, 0.34, 0)), 8, 0.50, 0.46, 0.12)
	rig.on_leg(leg, Rig.FOOT, Rig.STEEL)
	for toe: float in [-0.25, 0.25]:
		rig.beam(foot + Vector3(0.86, 0.16, toe * 1.12), foot + Vector3(1.24, 0.02, toe * 1.3), Vector2(0.24, 0.26), Vector2(0.1, 0.3))
	rig.beam(foot + Vector3(-0.52, 0.16, 0), foot + Vector3(-0.90, 0.02, 0), Vector2(0.24, 0.30), Vector2(0.1, 0.3))
	rig.rivets(LowPoly.at(foot + Vector3(-0.02, 0.40, 0)), 0.49, 10, 0.07)
	# A nail above each knee, and bolts on the plate of the shin.
	rig.on_leg(leg, Rig.THIGH, Rig.STEEL)
	rig.beam(knee + Vector3(0.28, 0.06, 0), knee + Vector3(0.58, 0.46, side * 0.06), Vector2(0.24, 0.24), Vector2.ZERO)
	rig.on_leg(leg, Rig.SHIN, Rig.BRASS)
	for z: float in [-0.24, 0.24]:
		for share: float in [0.18, 0.82]:
			rig.box(LowPoly.at((knee + Vector3(0.40, 0.02, z)).lerp(foot + Vector3(0.50, 0.36, z * 1.2), share)), Vector3(0.09, 0.09, 0.09))


static func _hips(rig: Rig, body: int) -> void:
	rig.on(body, Rig.IRON)
	rig.prism(LowPoly.at(Vector3(0, 1.38, 0)), 8, 0.58, 0.84, 0.48)
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 1.84, 0)), 1.0, 0.16, 16)
	rig.on(body, Rig.TEAM)
	rig.beam(Vector3(0.74, 1.86, 0), Vector3(0.92, 0.98, 0), Vector2(0.12, 0.52), Vector2(1, 0.7))
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.0, 1.92, side * 0.92), Vector3(0.0, 1.22, side * 1.22), Vector2(0.86, 0.14), Vector2(0.8, 1))
	# A burnt apron behind, and the chains with which it was tied to the furnace.
	for strip: Array in [[-0.42, 0.95], [0.0, 1.20], [0.42, 0.90]]:
		rig.on(body, Rig.CLOTH)
		rig.hang(1.9, 0.6)
		rig.beam(Vector3(-0.80, 1.86, strip[0]), Vector3(-1.02, 1.86 - strip[1], strip[0] * 1.15), Vector2(0.06, 0.40), Vector2(1, 0.4))
	rig.on(body, Rig.STEEL)
	rig.chain(Vector3(0.84, 1.74, 0.34), Vector3(0.66, 1.36, 0.80), 0.19)
	rig.chain(Vector3(0.66, 1.36, 0.80), Vector3(0.20, 1.66, 1.10), 0.19)
	rig.chain(Vector3(0.84, 1.74, -0.34), Vector3(0.72, 1.22, -0.72), 0.19)


## A bellied kettle. Its left side faced the fire: there it is black, and it ran.
static func _furnace(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.IRON)
	rig.prism(LowPoly.at(Vector3(0, 2.02, 0)), 10, 0.86, 1.26, 0.62)
	rig.prism(LowPoly.at(Vector3(0, 2.64, 0)), 10, 1.26, 1.10, 0.74)
	rig.on(torso, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 2.55, 0)), 10, 1.31, 1.31, 0.14)
	rig.on(torso, Rig.STEEL)
	rig.rivets(LowPoly.at(Vector3(0, 2.62, 0)), 1.31, 20, 0.09)
	rig.on(torso, Rig.BURNT)
	for i in 4:
		var angle := deg_to_rad(-150.0 + i * 24.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		rig.beam(out * 1.20 + Vector3(0, 3.36, 0), out * 1.10 + Vector3(0, 2.1 + 0.12 * (i % 2), 0), Vector2(0.24, 0.62), Vector2(0.9, 0.6))
	rig.drips([Vector3(-0.55, 2.35, -1.12), Vector3(-0.15, 2.3, -1.24), Vector3(0.25, 2.35, -1.18), Vector3(-0.9, 2.4, -0.82)], 0.55, 0.22)
	# Staves hold the kettle together.
	rig.on(torso, Rig.STEEL)
	for i in 5:
		var angle := deg_to_rad(44.0 + i * 24.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		rig.beam(out * 1.24 + Vector3(0, 2.70, 0), out * 1.13 + Vector3(0, 3.34, 0), Vector2(0.10, 0.15))
		rig.beam(out * 1.22 + Vector3(0, 2.52, 0), out * 0.96 + Vector3(0, 2.10, 0), Vector2(0.10, 0.15))
	# Pipes around the belly.
	rig.on(torso, Rig.RUST)
	for y: float in [2.22, 3.0]:
		for i in 5:
			var a := deg_to_rad(38.0 + i * 24.0)
			var b := deg_to_rad(38.0 + (i + 1) * 24.0)
			rig.tube(Vector3(cos(a), 0, sin(a)) * 1.27 + Vector3(0, y, 0), Vector3(cos(b), 0, sin(b)) * 1.27 + Vector3(0, y, 0), 0.10, -1.0, 6)


## Two leaves with the fire behind them.
static func _doors(rig: Rig, torso: int) -> void:
	rig.on(torso, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(1.06, 2.64, 0)), Vector3(0.36, 1.26, 1.36), Vector2(1, 0.82))
	rig.on(torso, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.10, 2.62, 0)), Vector3(0.34, 1.04, 1.10), Vector2(1, 0.84))
	rig.on(torso, Rig.FIRE)
	rig.box(LowPoly.at(Vector3(1.235, 2.58, 0)), Vector3(0.10, 0.88, 0.94), Vector2(1, 0.8))
	rig.on(torso, Rig.IRON)
	for z: float in [-0.30, 0.0, 0.30]:
		rig.box(LowPoly.at(Vector3(1.30, 2.60, z)), Vector3(0.07, 0.98, 0.07))
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(1.32, 2.62, side * 0.60)
		var leaf := rig.bone(torso, hinge, {
			"axis": Vector3.UP, "charge": side * 1.7, "cast": Vector4(0.5, 1.6, 0.2, 1.6) * side, "attack": side * 0.25, "late": 0.04, "loose": 0.2,
		})
		rig.on(leaf, Rig.IRON)
		rig.box(LowPoly.at(hinge + Vector3(0.05, 0, -side * 0.29)), Vector3(0.13, 1.06, 0.57), Vector2(1, 0.9))
		rig.on(leaf, Rig.TEAM)
		rig.box(LowPoly.at(hinge + Vector3(0.12, 0.05, -side * 0.30)), Vector3(0.08, 0.66, 0.36), Vector2(1, 0.8))
		rig.on(leaf, Rig.BRASS)
		for y: float in [-0.38, 0.38]:
			rig.box(LowPoly.at(hinge + Vector3(0.08, y, -side * 0.24)), Vector3(0.14, 0.11, 0.56))
		rig.on(leaf, Rig.STEEL)
		for y: float in [-0.38, 0.38]:
			for z: float in [0.06, 0.42]:
				rig.beam(hinge + Vector3(0.14, y, -side * z), hinge + Vector3(0.28, y, -side * z), Vector2(0.11, 0.11), Vector2.ZERO)


## Its relic, and the place where its ember burns.
static func _crucible(rig: Rig, torso: int) -> void:
	# Two arms hold it by its pins.
	rig.on(torso, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.35, 3.1, side * 0.95), Vector3(-0.62, 4.02, side * 1.30), Vector2(0.44, 0.24), Vector2(0.7, 0.9))
		rig.on(torso, Rig.BRASS)
		rig.joint(Vector3(-0.62, 4.02, side * 1.30), 0.27, 0.34)
		rig.on(torso, Rig.STEEL)
	var pot := rig.bone(torso, Vector3(-0.62, 4.02, 0), {
		"idle": 0.035, "walk": 0.07, "rate": 1.1, "cast": Vector4(-0.16, -0.14, 0.26, -0.34), "attack": -0.07, "late": 0.09, "loose": 0.45, "jolt": 0.03, "brace": -0.12,
	})
	var place := LowPoly.at(Vector3(-0.62, 3.40, 0), Vector3(0, 0, -7))
	rig.on(pot, Rig.IRON)
	rig.prism(place, 12, 0.72, 1.16, 0.52)
	rig.prism(place * LowPoly.at(Vector3(0, 0.52, 0)), 12, 1.16, 1.24, 0.44)
	rig.on(pot, Rig.RUST)
	rig.prism(place * LowPoly.at(Vector3(0, 0.46, 0)), 12, 1.21, 1.21, 0.13)
	rig.on(pot, Rig.BRASS)
	for i in 12:
		if i == 6:
			continue
		var turn := place * Transform3D(Basis(Vector3.UP, TAU * i / 12.0), Vector3(0, 1.0, 0))
		rig.box(turn * LowPoly.at(Vector3(1.16, 0, 0)), Vector3(0.22, 0.24, 0.66))
		# Every second part of the rim is a claw.
		if i % 2 == 0:
			rig.beam(turn * Vector3(1.22, 0.06, 0), turn * Vector3(1.40, 0.46, 0), Vector2(0.18, 0.26), Vector2(0.1, 0.1))
	# The spout at the back, where the melt has run over the edge.
	rig.on(pot, Rig.MELT)
	rig.prism(place * LowPoly.at(Vector3(0, 0.94, 0)), 12, 1.10, 1.08, 0.06)
	rig.beam(place * Vector3(-1.0, 0.98, 0), place * Vector3(-1.34, 0.90, 0), Vector2(0.10, 0.46), Vector2(1, 0.8))
	rig.beam(place * Vector3(-1.32, 0.93, 0), place * Vector3(-1.30, 0.22, 0), Vector2(0.09, 0.34), Vector2(1, 0.35))
	rig.on(pot, Rig.STEEL)
	rig.rivets(place * LowPoly.at(Vector3(0, 0.525, 0)), 1.20, 16, 0.09)
	# Slag drifts on it: sharp plates at the edge, and never two that look like eyes.
	rig.on(pot, Rig.BURNT)
	for lump: Array in [[Vector3(0.72, 0.97, 0.10), 0.30, 4], [Vector3(0.46, 0.97, 0.52), 0.36, 5], [Vector3(0.02, 0.97, 0.80), 0.24, 4], [Vector3(0.50, 0.97, -0.44), 0.20, 5], [Vector3(-0.30, 0.97, 0.62), 0.14, 4], [Vector3(-0.10, 0.97, -0.86), 0.16, 5], [Vector3(0.14, 0.97, 0.36), 0.11, 4]]:
		rig.prism(place * LowPoly.at(lump[0], Vector3(3, lump[1] * 400, 4)) * Transform3D(Basis.from_scale(Vector3(1.25, 1, 0.8)), Vector3.ZERO), lump[2], lump[1], lump[1] * 0.6, 0.09)


## Sunk between the shoulders: a smith's mask with one slit.
static func _head(rig: Rig, torso: int) -> void:
	var head := rig.bone(torso, Vector3(0.85, 3.42, 0), { "axis": Vector3.UP, "idle": 0.13, "rate": 0.6 })
	rig.on(head, Rig.IRON)
	rig.prism(LowPoly.at(Vector3(0.85, 3.28, 0)), 8, 0.46, 0.38, 0.22)
	rig.on(head, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(1.02, 3.70, 0)), Vector3(0.72, 0.62, 0.70), Vector2(0.78, 0.74), Vector2(-0.10, 0))
	rig.beam(Vector3(1.36, 3.62, 0), Vector3(1.42, 3.30, 0), Vector2(0.18, 0.50), Vector2(0.7, 0.45))
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.33, 3.74, 0)), Vector3(0.14, 0.17, 0.58))
	rig.on(head, Rig.FIRE)
	rig.box(LowPoly.at(Vector3(1.38, 3.74, 0)), Vector3(0.07, 0.085, 0.50))
	rig.on(head, Rig.TEAM)
	rig.beam(Vector3(1.40, 3.90, 0), Vector3(0.62, 4.10, 0), Vector2(0.20, 0.74), Vector2(0.9, 0.7))
	rig.on(head, Rig.BRASS)
	rig.beam(Vector3(1.36, 4.00, 0), Vector3(0.50, 4.34, 0), Vector2(0.24, 0.12), Vector2(1.5, 1))
	# It breathes through slits, and wears the nails of its trade as a crown.
	rig.on(head, Rig.HOLE)
	for z: float in [-0.14, 0.0, 0.14]:
		rig.box(LowPoly.at(Vector3(1.43, 3.48, z), Vector3(0, 0, 8)), Vector3(0.06, 0.20, 0.05))
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(1.06, 4.02, side * 0.30), Vector3(0.82, 4.50, side * 0.46), Vector2(0.15, 0.15), Vector2.ZERO)
		rig.beam(Vector3(0.72, 4.06, side * 0.28), Vector3(0.42, 4.44, side * 0.42), Vector2(0.14, 0.14), Vector2.ZERO)
		rig.joint(Vector3(0.98, 3.72, side * 0.36), 0.14, 0.10)


static func _stack(rig: Rig, torso: int, side: float) -> void:
	var low := Vector3(-1.14, 2.2, side * 0.80)
	var top := Vector3(-1.58, 4.92, side * 0.84)
	rig.on(torso, Rig.IRON)
	rig.tube(low, top, 0.34, 0.25)
	rig.on(torso, Rig.RUST)
	rig.ring(low, top, 0.34, 0.37, 0.16)
	rig.ring(low, top, 0.64, 0.33, 0.12)
	rig.on(torso, Rig.IRON)
	rig.tube(top - Vector3(-0.02, 0.10, 0), top + Vector3(-0.05, 0.24, 0), 0.28, 0.42)
	rig.on(torso, Rig.HOLE)
	rig.tube(top + Vector3(-0.05, 0.22, 0), top + Vector3(-0.053, 0.25, 0), 0.36, 0.35)
	rig.on(torso, Rig.FIRE)
	rig.tube(top + Vector3(-0.05, 0.22, 0), top + Vector3(-0.055, 0.27, 0), 0.23, 0.21)
	rig.on(torso, Rig.BRASS)
	rig.ring(low, top, 0.92, 0.31, 0.12)
	rig.on(torso, Rig.STEEL)
	for i in 6:
		var out := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		rig.beam(top + Vector3(-0.05, 0.10, 0) + out * 0.38, top + Vector3(-0.05, 0.50, 0) + out * 0.48, Vector2(0.11, 0.13), Vector2.ZERO)


static func _shoulder(rig: Rig, torso: int, side: float) -> void:
	var tilt := Vector3(side * 17, 0, 0)
	rig.on(torso, Rig.IRON)
	rig.tube(Vector3(0.05, 3.0, side * 0.9), Vector3(0.05, 3.05, side * 1.62), 0.32)
	rig.on(torso, Rig.TEAM)
	rig.plate(LowPoly.at(Vector3(0.12, 3.47, side * 1.60), tilt), Vector3(1.48, 0.34, 1.14), 0.14, Vector2(0.86, 0.84))
	# Pennants of iron hang from the edge.
	for x: float in [-0.40, 0.12, 0.64]:
		rig.beam(Vector3(x, 3.10, side * 2.22), Vector3(x, 2.60, side * 2.34), Vector2(0.44, 0.08), Vector2(0.25, 1))
	rig.on(torso, Rig.STEEL)
	for x: float in [-0.34, 0.12, 0.58]:
		rig.beam(Vector3(x, 3.50, side * 1.94), Vector3(x - 0.10, 4.02, side * 2.26), Vector2(0.19, 0.19), Vector2.ZERO)
	rig.on(torso, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(0.12, 3.28, side * 1.62), tilt), Vector3(1.62, 0.13, 1.26))
	rig.on(torso, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(0.12, 3.12, side * 1.72), tilt), Vector3(1.38, 0.24, 1.12), Vector2(1.08, 1.05))
	for x: float in [-0.44, 0.12, 0.68]:
		rig.box(LowPoly.at(Vector3(x, 3.36, side * 2.20), tilt), Vector3(0.15, 0.12, 0.12))
	if side < 0.0:
		rig.on(torso, Rig.BURNT)
		rig.box(LowPoly.at(Vector3(-0.32, 3.56, side * 1.72), tilt), Vector3(0.66, 0.34, 0.98), Vector2(0.7, 0.7))


static func _cannon(rig: Rig, torso: int) -> void:
	var z := 1.78
	var arm := rig.bone(torso, Vector3(0.05, 2.95, z), { "cast": Vector4(0.22, 0.30, -0.35, 0.35), "walk": -0.09, "attack": 0.10, "late": 0.03, "loose": 0.15 })
	rig.on(arm, Rig.IRON)
	rig.tube(Vector3(0.05, 3.0, z), Vector3(0.0, 2.25, z), 0.27)
	var barrel := rig.bone(arm, Vector3(0, 2.1, z), { "way": Vector3.RIGHT, "pull": -0.42, "push": Vector4(-0.75, 0, 0, 0) })
	var forward := func(x: float) -> Transform3D: return LowPoly.at(Vector3(x, 2.10, z), Rig.FORWARD)
	rig.on(barrel, Rig.IRON)
	rig.prism(forward.call(-0.70), 10, 0.40, 0.56, 0.55)
	rig.prism(forward.call(-0.15), 10, 0.56, 0.52, 0.75)
	rig.prism(forward.call(0.60), 10, 0.38, 0.34, 1.30)
	rig.on(barrel, Rig.BRASS)
	for x: float in [-0.18, 0.52]:
		rig.prism(forward.call(x), 10, 0.60, 0.60, 0.13)
	rig.on(barrel, Rig.RUST)
	rig.prism(forward.call(1.22), 10, 0.41, 0.41, 0.12)
	rig.on(barrel, Rig.STEEL)
	rig.prism(forward.call(1.82), 10, 0.40, 0.55, 0.32)
	rig.on(barrel, Rig.FIRE)
	rig.prism(forward.call(2.12), 10, 0.42, 0.38, 0.04)
	for x: float in [0.0, 0.22]:
		rig.box(LowPoly.at(Vector3(x, 2.62, z)), Vector3(0.10, 0.10, 0.44))
	rig.on(barrel, Rig.STEEL)
	rig.rivets(forward.call(-0.115), 0.61, 12, 0.09)
	# A crown of teeth around the muzzle.
	for i in 8:
		var out := Vector3(0, cos(i * TAU / 8.0), sin(i * TAU / 8.0))
		rig.beam(Vector3(1.96, 2.10, z) + out * 0.50, Vector3(2.40, 2.10, z) + out * 0.60, Vector2(0.15, 0.17), Vector2.ZERO)
	rig.on(barrel, Rig.TEAM)
	rig.plate(LowPoly.at(Vector3(0.10, 2.18, z + 0.56), Vector3(90, 0, 0)), Vector3(1.05, 0.18, 0.62), 0.06)


## Its fist is the head of a steam hammer.
static func _hammer(rig: Rig, torso: int) -> void:
	var z := -1.86
	var arm := rig.bone(torso, Vector3(0.05, 3.0, z), {
		"cast": Vector4(-0.45, 0.70, -1.05, 1.15), "attack": 0.40, "walk": 0.34, "idle": 0.02, "late": 0.04, "loose": 0.12, "jolt": -0.05, "brace": 0.15,
	})
	var elbow := Vector3(-0.05, 2.20, z)
	var fore := rig.bone(arm, elbow, { "cast": Vector4(0.25, 0.75, 0.45, 0.10), "walk": 0.14, "attack": 0.35, "late": 0.08, "loose": 0.25, "jolt": -0.04 })
	rig.on(arm, Rig.IRON)
	rig.tube(Vector3(0.05, 3.0, z), elbow, 0.26, 0.24)
	rig.on(arm, Rig.BRASS)
	rig.joint(elbow, 0.29, 0.62)
	rig.on(fore, Rig.IRON)
	rig.tube(elbow, Vector3(0.52, 1.62, z), 0.25, 0.30)
	rig.on(fore, Rig.POLISHED)
	rig.tube(elbow + Vector3(0.18, 0.12, 0.2), Vector3(0.70, 1.80, z + 0.2), 0.07, -1.0, 6)
	rig.tube(elbow + Vector3(0.18, 0.12, -0.2), Vector3(0.70, 1.80, z - 0.2), 0.07, -1.0, 6)
	rig.on(fore, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(0.72, 1.36, z)), Vector3(1.36, 1.0, 1.10), Vector2(0.94, 0.94))
	rig.on(fore, Rig.BRASS)
	for x: float in [0.22, 1.18]:
		rig.box(LowPoly.at(Vector3(x, 1.36, z)), Vector3(0.17, 1.12, 1.22))
	rig.on(fore, Rig.BURNT)
	rig.box(LowPoly.at(Vector3(1.55, 1.36, z), Rig.FORWARD), Vector3(1.02, 0.36, 1.04), Vector2(0.78, 0.78))
	rig.on(fore, Rig.FIRE)
	for y: float in [1.22, 1.50]:
		rig.box(LowPoly.at(Vector3(0.70, y, z - 0.55)), Vector3(0.60, 0.09, 0.06))
	# The face of the hammer breaks what it does not flatten.
	rig.on(fore, Rig.STEEL)
	for y: float in [1.10, 1.62]:
		for side: float in [-0.28, 0.28]:
			rig.beam(Vector3(1.68, y, z + side), Vector3(2.04, y, z + side), Vector2(0.30, 0.30), Vector2.ZERO)
	rig.beam(Vector3(0.10, 1.36, z), Vector3(-0.50, 1.44, z), Vector2(0.44, 0.44), Vector2.ZERO)
	for x: float in [0.22, 1.18]:
		for side: float in [-0.44, 0.44]:
			rig.box(LowPoly.at(Vector3(x, 1.94, z + side)), Vector3(0.12, 0.10, 0.12))
	rig.chain(Vector3(0.20, 1.92, z), Vector3(-0.10, 2.52, z), 0.18)
