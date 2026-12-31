class_name WorksMesh
## The three works that add units to the waves: small foundries, darker than the Core. One
## sees from above what they cast. Every level adds a stack that smokes.

## Bigger than their footprint, as saints are.
const SIZE := 1.25
## Where the stack of each level stands, from side to side. `snapshot.rs` lets them smoke.
const STACKS: Array[float] = [-0.37, 0.37, -1.11, 1.11, -1.85, 1.85]


static func build(kind: int) -> Rig:
	var rig := Rig.new(SIZE)
	var body := rig.bone(0, Vector3.ZERO)
	_floor(rig, body)
	match kind:
		GameSim.BOT_WORKS:
			_bot_foundry(rig, body)
		GameSim.TANK_WORKS:
			_tank_foundry(rig, body)
		GameSim.AIR_WORKS:
			_air_foundry(rig, body)
	for i in STACKS.size():
		_stack(rig, body, Vector3(-1.95, 0, STACKS[i]), 4.6 - 0.4 * (i / 2), i / 5.0)
	return rig


static func _floor(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 0.0, 0)), Vector3(4.9, 0.7, 4.6), Vector2(0.94, 0.94))
	rig.on(body, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(0, 0.31, 0)), Vector3(4.66, 0.09, 4.36))
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 0.33, 0)), Vector3(4.40, 0.11, 4.10))


static func _stack(rig: Rig, body: int, at: Vector3, top: float, level: float) -> void:
	rig.on(body, Rig.COLD, level)
	rig.prism(LowPoly.at(at + Vector3(0, 0.3, 0)), 8, 0.35, 0.22, top - 0.3)
	rig.prism(LowPoly.at(at + Vector3(0, top - 0.05, 0)), 8, 0.23, 0.34, 0.30)
	rig.on(body, Rig.RUST, level)
	rig.prism(LowPoly.at(at + Vector3(0, top * 0.55, 0)), 8, 0.32, 0.31, 0.16)
	rig.on(body, Rig.TEAM, level)
	rig.prism(LowPoly.at(at + Vector3(0, top * 0.78, 0)), 8, 0.30, 0.28, 0.34)
	rig.on(body, Rig.FIRE, level)
	rig.prism(LowPoly.at(at + Vector3(0, top + 0.24, 0)), 6, 0.19, 0.16, 0.03)


static func _wall(rig: Rig, body: int, x: float, z: float, size: Vector3, tip := Vector2.ONE) -> void:
	rig.box(LowPoly.at(Vector3(x, 0.35 + size.y * 0.5, z)), size, tip)


## A hearth with a row of small moulds before it, and a stamp that falls on them.
static func _bot_foundry(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	_wall(rig, body, -0.95, 0.0, Vector3(1.5, 1.9, 4.0), Vector2(0.85, 0.92))
	rig.on(body, Rig.TEAM)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.95, 2.25, side * 1.85), Vector3(-0.95, 2.95, side * 0.35), Vector2(1.5, 0.16))
	rig.on(body, Rig.MELT)
	rig.box(LowPoly.at(Vector3(-0.95, 2.62, 0)), Vector3(0.95, 0.10, 0.60))
	# Moulds, in which small heads and legs cool.
	for i in 4:
		var z := -1.5 + i * 1.0
		rig.on(body, Rig.STEEL)
		_wall(rig, body, 1.15, z, Vector3(1.35, 0.42, 0.80), Vector2(0.92, 0.9))
		rig.on(body, Rig.HOLE)
		rig.box(LowPoly.at(Vector3(1.15, 0.78, z)), Vector3(1.05, 0.03, 0.56))
		rig.on(body, Rig.MELT if i % 2 == 0 else Rig.BURNT)
		rig.box(LowPoly.at(Vector3(1.22, 0.80, z)), Vector3(0.52, 0.06, 0.44), Vector2(0.7, 0.7))
		for leg: float in [-0.13, 0.13]:
			rig.box(LowPoly.at(Vector3(0.80, 0.80, z + leg)), Vector3(0.40, 0.05, 0.11))
	# The gantry, and the stamp.
	rig.on(body, Rig.COLD)
	for z: float in [-2.0, 2.0]:
		rig.beam(Vector3(1.15, 0.3, z), Vector3(1.0, 3.1, z), Vector2(0.36, 0.26), Vector2(0.8, 1))
	rig.on(body, Rig.RUST)
	rig.box(LowPoly.at(Vector3(1.0, 3.12, 0)), Vector3(0.52, 0.30, 4.3))
	var stamp := rig.bone(body, Vector3(1.0, 2.3, 0), { "pump": 0.42, "rate": 3.1 })
	rig.on(stamp, Rig.POLISHED)
	for z: float in [-0.9, 0.9]:
		rig.tube(Vector3(1.0, 1.9, z), Vector3(1.0, 3.6, z), 0.09, -1.0, 6)
	rig.on(stamp, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(1.0, 1.98, 0)), Vector3(0.80, 0.34, 2.9), Vector2(0.8, 0.92))
	rig.on(stamp, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(1.0, 1.72, 0)), Vector3(0.92, 0.22, 3.1))


## Rollers, a press, and a gate as wide as what comes out of it.
static func _tank_foundry(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	_wall(rig, body, -0.55, 0.0, Vector3(2.2, 2.3, 4.2), Vector2(0.90, 0.88))
	rig.on(body, Rig.TEAM)
	rig.box(LowPoly.at(Vector3(-0.55, 2.80, 0)), Vector3(1.9, 0.34, 3.6), Vector2(0.72, 0.84))
	# The gate.
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		_wall(rig, body, 0.70, side * 1.55, Vector3(0.62, 2.35, 0.62), Vector2(0.8, 0.8))
	rig.box(LowPoly.at(Vector3(0.68, 2.58, 0)), Vector3(0.66, 0.44, 3.6), Vector2(0.8, 0.92))
	rig.on(body, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.56, 1.35, 0)), Vector3(0.10, 2.0, 2.5))
	rig.on(body, Rig.FIRE)
	rig.box(LowPoly.at(Vector3(0.61, 0.82, 0)), Vector3(0.10, 0.90, 2.3), Vector2(1, 0.7))
	# A glowing plate runs out over the rollers.
	rig.on(body, Rig.BURNT)
	rig.box(LowPoly.at(Vector3(1.55, 0.86, 0)), Vector3(1.7, 0.14, 1.7))
	rig.on(body, Rig.EMBER)
	rig.box(LowPoly.at(Vector3(1.10, 0.90, 0)), Vector3(0.80, 0.12, 1.5))
	for i in 4:
		var at := Vector3(0.95 + i * 0.42, 0.60, 0)
		var roller := rig.bone(body, at, { "spin": -1.6 })
		rig.on(roller, Rig.POLISHED if i % 2 == 0 else Rig.STEEL)
		rig.tube(at - Vector3(0, 0, 1.15), at + Vector3(0, 0, 1.15), 0.19, -1.0, 6)
	# The press on its roof, with a flywheel on each side.
	var press := rig.bone(body, Vector3(-0.55, 3.4, 0), { "pump": 0.20, "rate": 1.7 })
	rig.on(body, Rig.COLD)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.55, 2.8, side * 0.95), Vector3(-0.55, 4.0, side * 0.80), Vector2(0.60, 0.26), Vector2(0.8, 1))
	rig.box(LowPoly.at(Vector3(-0.55, 4.05, 0)), Vector3(0.72, 0.28, 2.0))
	rig.on(press, Rig.STEEL)
	rig.box(LowPoly.at(Vector3(-0.55, 3.35, 0)), Vector3(0.90, 0.36, 1.25))
	rig.on(press, Rig.POLISHED)
	rig.tube(Vector3(-0.55, 3.4, 0), Vector3(-0.55, 4.45, 0), 0.17)
	for side: float in [-1.0, 1.0]:
		var hub := Vector3(-0.55, 1.75, side * 2.12)
		var wheel := rig.bone(body, hub, { "spin": -1.7 })
		rig.on(wheel, Rig.BRASS)
		rig.gear(LowPoly.at(hub - Vector3(0, 0, 0.10), Vector3(90, 0, 0)), 0.85, 0.20, 12)
		rig.on(wheel, Rig.RUST)
		rig.box(LowPoly.at(hub + Vector3(0, 0, side * 0.10)), Vector3(1.25, 0.18, 0.18))


## No roof: a ramp that points at the sky, and wasps that hang on hooks.
static func _air_foundry(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	for x: float in [-1.35, 1.45]:
		for side: float in [-1.0, 1.0]:
			rig.beam(Vector3(x, 0.3, side * 1.95), Vector3(x, 3.4, side * 1.75), Vector2(0.32, 0.32), Vector2(0.8, 0.8))
	rig.on(body, Rig.RUST)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-1.6, 3.4, side * 1.75), Vector3(1.7, 3.4, side * 1.75), Vector2(0.26, 0.24))
	# A basin of melt below the ramp.
	rig.on(body, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(-0.75, 0.3, 0)), 8, 0.95, 1.05, 0.55)
	rig.on(body, Rig.MELT)
	rig.prism(LowPoly.at(Vector3(-0.75, 0.86, 0)), 8, 0.86, 0.84, 0.03)
	# The ramp.
	rig.on(body, Rig.COLD)
	rig.beam(Vector3(0.9, 0.4, 0), Vector3(0.9, 2.0, 0), Vector2(0.5, 1.0), Vector2(0.8, 0.8))
	rig.beam(Vector3(-0.9, 1.30, 0), Vector3(2.75, 3.25, 0), Vector2(0.20, 1.25))
	for side: float in [-1.0, 1.0]:
		rig.on(body, Rig.TEAM)
		rig.beam(Vector3(-0.9, 1.45, side * 0.62), Vector3(2.85, 3.46, side * 0.62), Vector2(0.34, 0.14))
		rig.on(body, Rig.BRASS)
		rig.beam(Vector3(2.60, 3.25, side * 0.62), Vector3(3.15, 3.75, side * 0.70), Vector2(0.36, 0.20), Vector2.ZERO)
	rig.on(body, Rig.GLOW)
	for i in 4:
		rig.beam(Vector3(0.0 + i * 0.7, 1.90 + i * 0.374, 0), Vector3(0.22 + i * 0.7, 2.02 + i * 0.374, 0), Vector2(0.05, 0.7), Vector2(1, 0.15))
	# Wasps, not yet awake.
	for side: float in [-1.0, 1.0]:
		var hang := Vector3(-0.1 * side, 3.4, side * 1.75)
		var wasp := rig.bone(body, hang, { "axis": Vector3.RIGHT, "idle": 0.10, "rate": 1.2 + side * 0.2 })
		rig.on(wasp, Rig.STEEL)
		rig.chain(hang, hang - Vector3(0, 0.75, 0), 0.25)
		var at := hang - Vector3(0, 1.05, 0)
		rig.on(wasp, Rig.TEAM)
		rig.beam(at + Vector3(-0.25, 0, 0), at + Vector3(0.50, 0, 0), Vector2(0.38, 0.40), Vector2(0.6, 0.6))
		rig.on(wasp, Rig.COLD)
		rig.beam(at + Vector3(-0.2, 0, 0), at + Vector3(-0.95, -0.22, 0), Vector2(0.32, 0.32), Vector2(0.2, 0.2))
		rig.on(wasp, Rig.STEEL)
		for wing: float in [-1.0, 1.0]:
			rig.beam(at + Vector3(0.1, 0.14, wing * 0.12), at + Vector3(-0.1, -0.35, wing * 0.75), Vector2(0.34, 0.06), Vector2(0.3, 1))


## Aircraft: an iron insect with four blades for wings and a stinger that fires rockets.
static func build_wasp() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(1.0, 0.0)
	mesh.uv = Vector2(UnitMeshes.BODY, UnitMeshes.TEAM)
	mesh.box(LowPoly.at(Vector3(0.1, 0.6, 0), Vector3(0, 0, -90)), Vector3(0.6, 1.3, 0.62), Vector2(0.55, 0.6))
	mesh.uv = Vector2(UnitMeshes.BODY, UnitMeshes.IRON)
	mesh.beam(Vector3(-0.4, 0.62, 0), Vector3(-1.5, 0.3, 0), Vector2(0.5, 0.46), Vector2(0.25, 0.25))
	mesh.box(LowPoly.at(Vector3(0.85, 0.55, 0)), Vector3(0.45, 0.42, 0.44), Vector2(0.7, 0.7))
	mesh.uv = Vector2(UnitMeshes.BODY, UnitMeshes.EYES)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(1.0, 0.63, side * 0.17)), Vector3(0.22, 0.16, 0.14))
	mesh.uv = Vector2(UnitMeshes.BODY, UnitMeshes.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.35, 0.85, side * 0.2), Vector3(0.05, 1.15, side * 1.75), Vector2(0.07, 0.5), Vector2(1, 0.25))
		mesh.beam(Vector3(-0.1, 0.85, side * 0.2), Vector3(-0.75, 1.0, side * 1.35), Vector2(0.07, 0.42), Vector2(1, 0.25))
		mesh.prism(LowPoly.at(Vector3(0.0, 0.3, side * 0.42), Vector3(0, 0, -90)), 6, 0.13, 0.13, 0.8)
	mesh.uv = Vector2(UnitMeshes.BODY, UnitMeshes.FIRE)
	mesh.box(LowPoly.at(Vector3(-0.55, 0.62, 0)), Vector3(0.3, 0.54, 0.5), Vector2(0.9, 0.9))
	return mesh.commit()
