class_name StructureMesh
## What saints build themselves: cast in one piece, dark like the Core, and with something
## on it that moves. Better ones get more parts; the level goes from 0 to 1. Each was patched
## by hand after the fire, mostly on its right.

const MIDDLE := 0.5
const BEST := 1.0


static func build(kind: int) -> Rig:
	var rig := Rig.new()
	var body := rig.bone(0, Vector3.ZERO)
	# The camera never sees a face that looks down.
	rig.hidden = [Vector3.DOWN]
	match kind:
		GameSim.TURRET:
			_foot(rig, body)
			_turret(rig, body)
		GameSim.RADAR_TOWER:
			_foot(rig, body)
			_radar(rig, body)
		GameSim.REPAIR_PAD:
			_repair_pad(rig, body)
		GameSim.FACTORY:
			_factory(rig, body)
	return rig


static func _foot(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, -0.2, 0)), 8, 1.65, 1.45, 0.55)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 0.33, 0)), 8, 1.42, 1.38, 0.09)
	for i in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, 45.0 + i * 90.0, 0))
		if i == 3:
			# This brace was replaced by two thin girders that do not match.
			rig.on(body, Rig.RUST)
			for z: float in [-0.20, 0.20]:
				rig.plank(place, Vector3(1.72, 0.1, z), Vector3(0.66, 1.42, z * 0.6), Vector2(0.15, 0.13))
			rig.on(body, Rig.STEEL)
			rig.plank(place, Vector3(1.22, 0.68, 0), Vector3(1.08, 0.86, 0), Vector2(0.24, 0.62))
		else:
			rig.on(body, Rig.COLD)
			rig.plank(place, Vector3(1.55, 0.1, 0), Vector3(0.72, 1.35, 0), Vector2(0.42, 0.34), Vector2(0.8, 0.8))
		rig.on(body, Rig.STEEL, MIDDLE)
		rig.plank(place, Vector3(1.25, 0.55, 0), Vector3(1.85, 1.35, 0), Vector2(0.26, 0.20), Vector2.ZERO)


static func _turret(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 0.4, 0)), 8, 0.80, 0.62, 1.05)
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 1.42, 0)), 1.0, 0.14, 14)
	var top := rig.bone(body, Vector3(0, 1.5, 0), { "axis": Vector3.UP, "aims": true })
	rig.on(top, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.18, 1.98, 0)), Vector3(1.35, 0.90, 1.25), Vector2(0.75, 0.75))
	rig.on(top, Rig.TEAM)
	rig.beam(Vector3(-0.1, 1.62, -0.72), Vector3(-0.15, 2.48, -0.52), Vector2(1.25, 0.16), Vector2(0.75, 1))
	# The right plate is torn: its back is gone, and a strap holds what is left.
	rig.beam(Vector3(0.08, 1.62, 0.72), Vector3(0.02, 2.48, 0.52), Vector2(0.90, 0.16), Vector2(0.7, 1))
	rig.beam(Vector3(0.45, 2.42, 0), Vector3(-0.75, 2.56, 0), Vector2(0.15, 0.62), Vector2(1, 0.8))
	rig.on(top, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(-0.55, 1.98, 0.555), Vector3(-10, 0, 0)), Vector3(0.48, 0.70, 0.06))
	rig.on(top, Rig.EMBER)
	rig.box(LowPoly.at(Vector3(-0.56, 1.98, 0.60), Vector3(-10, 0, 35)), Vector3(0.40, 0.14, 0.04))
	rig.on(top, Rig.STEEL)
	rig.beam(Vector3(-0.86, 1.70, 0.68), Vector3(-0.20, 2.40, 0.58), Vector2(0.10, 0.12))
	rig.on(top, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.44, 2.14, 0), Vector3(0, 0, 12)), Vector3(0.14, 0.20, 0.44))
	rig.on(top, Rig.EMBER)
	rig.box(LowPoly.at(Vector3(0.48, 2.14, 0), Vector3(0, 0, 12)), Vector3(0.10, 0.11, 0.32))
	var guns := rig.bone(top, Vector3(0.4, 1.95, 0), { "way": Vector3.RIGHT, "pull": -0.40 })
	for z: float in [-0.36, 0.36]:
		rig.on(guns, Rig.COLD)
		rig.tube(Vector3(0.3, 1.90, z), Vector3(1.75, 1.95, z), 0.19, 0.14, 6)
		rig.on(guns, Rig.BRASS)
		rig.tube(Vector3(0.62, 1.91, z), Vector3(0.76, 1.915, z), 0.24, -1.0, 6)
		rig.on(guns, Rig.STEEL)
		rig.tube(Vector3(1.70, 1.95, z), Vector3(2.02, 1.96, z), 0.17, 0.25, 6)
	# The best one has a third barrel and horns.
	rig.on(guns, Rig.STEEL, BEST)
	rig.tube(Vector3(0.1, 2.62, 0), Vector3(1.9, 2.68, 0), 0.17, 0.13, 6)
	rig.on(top, Rig.STEEL, BEST)
	rig.beam(Vector3(-0.45, 2.35, -0.5), Vector3(-0.35, 3.25, -0.98), Vector2(0.26, 0.22), Vector2.ZERO)
	rig.beam(Vector3(-0.45, 2.35, 0.5), Vector3(-0.41, 2.75, 0.72), Vector2(0.26, 0.22), Vector2(0.65, 0.65))


## An ear on a mast. It listens in a circle all the time.
static func _radar(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 0.4, 0)), 6, 0.46, 0.20, 3.7)
	rig.on(body, Rig.RUST)
	for y: float in [1.5, 2.7]:
		rig.prism(LowPoly.at(Vector3(0, y, 0)), 6, 0.50 - y * 0.06, 0.48 - y * 0.06, 0.15, false)
	# A crack in the mast, and a splint beside it.
	rig.on(body, Rig.EMBER)
	rig.beam(Vector3(0.05, 1.9, 0.36), Vector3(-0.08, 2.55, 0.32), Vector2(0.10, 0.10), Vector2(0.4, 0.4))
	rig.on(body, Rig.STEEL)
	rig.beam(Vector3(0.28, 1.6, 0.36), Vector3(0.18, 2.85, 0.26), Vector2(0.11, 0.11))
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 4.05, 0)), 0.52, 0.16, 10)
	var top := rig.bone(body, Vector3(0, 4.2, 0), { "axis": Vector3.UP, "spin": 0.9 })
	var dish := LowPoly.at(Vector3(0.05, 5.0, 0), Vector3(0, 0, -68))
	rig.on(top, Rig.COLD)
	rig.beam(Vector3(-0.1, 4.2, 0), Vector3(-0.05, 5.0, 0), Vector2(0.30, 0.36))
	rig.prism(dish, 10, 0.32, 1.25, 0.42)
	rig.on(top, Rig.TEAM)
	rig.prism(dish * LowPoly.at(Vector3(0, 0.43, 0)), 10, 1.12, 1.12, 0.03)
	# A piece of the rim is torn out, and the dish is split there.
	rig.on(top, Rig.BRASS)
	_rim(rig, dish * LowPoly.at(Vector3(0, 0.44, 0)), 1.18, Vector2(0.13, 0.12), 10, [2, 3])
	rig.on(top, Rig.HOLE)
	rig.box(dish * LowPoly.at(Vector3(0.06, 0.47, 0.92), Vector3(0, -8, 0)), Vector3(0.55, 0.02, 0.62), Vector2(1, 1))
	rig.on(top, Rig.EMBER)
	rig.box(dish * LowPoly.at(Vector3(0.05, 0.49, 0.62), Vector3(0, 25, 0)), Vector3(0.10, 0.02, 0.50))
	rig.on(top, Rig.STEEL)
	rig.beam(dish * Vector3(0, 0.4, 0), dish * Vector3(0, 1.15, 0), Vector2(0.10, 0.10))
	rig.on(top, Rig.GLOW)
	rig.prism(dish * LowPoly.at(Vector3(0, 1.10, 0)), 6, 0.15, 0.0, 0.32)
	for i in 6:
		var turn := dish * LowPoly.at(Vector3.ZERO, Vector3(0, i * 60.0, 0))
		rig.on(top, Rig.BRASS, MIDDLE if i % 2 == 0 else BEST)
		rig.plank(turn, Vector3(1.2, 0.44, 0), Vector3(1.75, 0.62, 0), Vector2(0.12, 0.22), Vector2.ZERO)


## A hoop with pieces missing.
static func _rim(rig: Rig, place: Transform3D, radius: float, size: Vector2, sides: int, gone: Array) -> void:
	var length := 2.0 * (radius + size.x * 0.5) * tan(PI / sides)
	for i in sides:
		if i in gone:
			continue
		var angle := TAU * i / sides
		var segment := LowPoly.at(Vector3(cos(angle), 0, sin(angle)) * radius, Vector3(0, -rad_to_deg(angle), 0))
		rig.box(place * segment, Vector3(size.x, size.y, length))


## An open hearth between four arms that mend what stands around it.
static func _repair_pad(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, -0.2, 0)), 12, 1.70, 1.52, 0.50)
	rig.on(body, Rig.BRASS)
	_rim(rig, LowPoly.at(Vector3(0, 0.33, 0)), 1.22, Vector2(0.16, 0.12), 12, [2])
	rig.on(body, Rig.TEAM)
	rig.prism(LowPoly.at(Vector3(0, 0.30, 0)), 12, 1.10, 1.05, 0.06)
	# The pad split from the hearth to the rim; a clamp holds it.
	rig.on(body, Rig.HOLE)
	rig.beam(Vector3(0.14, 0.36, 0.45), Vector3(0.40, 0.36, 0.92), Vector2(0.28, 0.04))
	rig.beam(Vector3(0.40, 0.36, 0.92), Vector3(0.14, 0.36, 1.60), Vector2(0.22, 0.04))
	rig.on(body, Rig.MELT)
	rig.beam(Vector3(0.14, 0.38, 0.45), Vector3(0.40, 0.38, 0.92), Vector2(0.11, 0.03))
	rig.beam(Vector3(0.40, 0.38, 0.92), Vector3(0.14, 0.38, 1.56), Vector2(0.09, 0.03))
	rig.on(body, Rig.STEEL)
	rig.beam(Vector3(0.02, 0.43, 1.16), Vector3(0.66, 0.43, 1.28), Vector2(0.14, 0.09))
	rig.on(body, Rig.STEEL)
	rig.prism(LowPoly.at(Vector3(0, 0.34, 0)), 8, 0.52, 0.60, 0.34)
	rig.on(body, Rig.MELT)
	rig.prism(LowPoly.at(Vector3(0, 0.69, 0)), 8, 0.48, 0.46, 0.03)
	for i in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, 45.0 + i * 90.0, 0))
		var level: float = [0.0, MIDDLE, 0.0, BEST][i]
		var arm := rig.bone(body, place * Vector3(1.32, 0.5, 0), { "axis": Vector3.UP, "idle": 0.45, "rate": 0.9 + i * 0.23 })
		if i == 0:
			# One arm got a new shank from scrap.
			rig.on(arm, Rig.RUST, level)
			for z: float in [-0.11, 0.11]:
				rig.plank(place, Vector3(1.30, 0.3, z), Vector3(1.42, 1.35, z), Vector2(0.11, 0.10))
		else:
			rig.on(arm, Rig.COLD, level)
			rig.plank(place, Vector3(1.32, 0.3, 0), Vector3(1.40, 1.35, 0), Vector2(0.28, 0.32), Vector2(0.8, 0.8))
		rig.on(arm, Rig.TEAM, level)
		rig.plank(place, Vector3(1.40, 1.30, 0), Vector3(0.72, 1.72, 0), Vector2(0.22, 0.24))
		rig.on(arm, Rig.STEEL, level)
		rig.plank(place, Vector3(0.76, 1.70, 0), Vector3(0.52, 1.12, 0), Vector2(0.15, 0.17), Vector2(0.2, 0.2))
		rig.on(arm, Rig.BRASS, level)
		rig.box(place * LowPoly.at(Vector3(1.40, 1.32, 0)), Vector3(0.36, 0.30, 0.38))


## A small foundry of its own, around one large mould.
static func _factory(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.box(LowPoly.at(Vector3(0, 0.0, 0)), Vector3(5.3, 0.6, 5.0), Vector2(0.95, 0.95))
	rig.box(LowPoly.at(Vector3(-0.55, 1.45, 0)), Vector3(3.3, 2.4, 4.1), Vector2(0.88, 0.90))
	rig.on(body, Rig.BRASS)
	rig.box(LowPoly.at(Vector3(-0.55, 2.66, 0)), Vector3(3.05, 0.14, 3.85))
	rig.on(body, Rig.TEAM)
	rig.beam(Vector3(-0.55, 2.68, -1.75), Vector3(-0.55, 3.45, -0.52), Vector2(2.9, 0.20))
	# The front corner of the right roof broke, slid down and is propped from below.
	rig.beam(Vector3(-1.05, 2.68, 1.75), Vector3(-1.05, 3.45, 0.52), Vector2(1.9, 0.20))
	rig.beam(Vector3(0.52, 2.50, 2.42), Vector3(0.36, 2.90, 1.22), Vector2(1.05, 0.20), Vector2(0.75, 1))
	rig.on(body, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.44, 2.75, 1.05)), Vector3(0.95, 0.05, 1.5))
	rig.on(body, Rig.EMBER)
	rig.box(LowPoly.at(Vector3(0.28, 2.79, 0.92)), Vector3(0.42, 0.04, 0.8), Vector2(0.5, 0.7))
	rig.on(body, Rig.STEEL)
	rig.beam(Vector3(0.44, 2.75, 1.85), Vector3(0.38, 3.48, 0.50), Vector2(0.12, 0.14))
	rig.on(body, Rig.RUST)
	rig.beam(Vector3(1.90, 0.3, 2.30), Vector3(0.80, 2.42, 2.35), Vector2(0.24, 0.24))
	# The throat of its furnace, open to the sky.
	rig.on(body, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(-0.55, 3.18, 0)), Vector3(2.5, 0.06, 1.0))
	rig.on(body, Rig.MELT)
	rig.box(LowPoly.at(Vector3(-0.55, 3.23, 0)), Vector3(2.0, 0.04, 0.62))
	# The gate.
	rig.on(body, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.box(LowPoly.at(Vector3(1.25, 1.40, side * 1.35)), Vector3(0.74, 2.4, 0.66), Vector2(0.75, 0.8))
	rig.box(LowPoly.at(Vector3(1.22, 2.55, 0)), Vector3(0.76, 0.46, 3.3), Vector2(0.75, 0.9))
	rig.on(body, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(1.10, 1.25, 0)), Vector3(0.10, 2.0, 2.1))
	rig.on(body, Rig.FIRE)
	rig.box(LowPoly.at(Vector3(1.16, 0.85, 0)), Vector3(0.10, 1.05, 1.9), Vector2(1, 0.7))
	var gate := rig.bone(body, Vector3(1.3, 1.9, 0), { "pump": 0.30, "rate": 0.8 })
	rig.on(gate, Rig.COLD)
	for z: float in [-0.72, -0.24, 0.24, 0.72]:
		rig.beam(Vector3(1.28, 2.5, z), Vector3(1.28, 1.15, z), Vector2(0.10, 0.14), Vector2(1, 0.3))
	rig.box(LowPoly.at(Vector3(1.28, 1.75, 0)), Vector3(0.12, 0.13, 1.9))
	for i in 3:
		var at := Vector3(-1.95, 0, [-1.3, 1.3, 0.0][i])
		var level: float = [0.0, MIDDLE, BEST][i]
		rig.on(body, Rig.COLD, level)
		rig.prism(LowPoly.at(at), 8, 0.48, 0.30, 4.6, false)
		rig.prism(LowPoly.at(at + Vector3(0, 4.55, 0)), 8, 0.31, 0.46, 0.34)
		rig.on(body, Rig.RUST, level)
		rig.prism(LowPoly.at(at + Vector3(0, 3.4, 0)), 8, 0.38, 0.37, 0.17, false)
		if i == 0:
			# The old stack cracked below its mouth: straps hold it.
			rig.on(body, Rig.EMBER)
			rig.beam(at + Vector3(0.34, 3.75, 0.12), at + Vector3(0.20, 4.35, 0.28), Vector2(0.11, 0.11), Vector2(0.4, 0.4))
			rig.on(body, Rig.STEEL)
			for z: float in [-0.28, 0.30]:
				rig.beam(at + Vector3(0.36, 3.45, z), at + Vector3(0.33, 4.65, z * 0.8), Vector2(0.09, 0.11))
		rig.on(body, Rig.FIRE, level)
		rig.prism(LowPoly.at(at + Vector3(0, 4.88, 0)), 6, 0.27, 0.24, 0.03)
