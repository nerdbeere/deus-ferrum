class_name UnitMeshes
## Low poly models of all units and structures. They face +X; `unit.gdshader` colors
## them, moves the legs and turns the turrets.

const FORWARD := Vector3(0, 0, -90)


static func build(kind: int) -> ArrayMesh:
	match kind:
		GameSim.KILN:
			return KilnMesh.build()
		GameSim.BARROW:
			return BarrowMesh.build()
		GameSim.SHRIKE:
			return ShrikeMesh.build()
		GameSim.BOT:
			return _bot()
		GameSim.ANTI_ARMOR:
			return _anti_armor()
		GameSim.TANK:
			return _tank()
		GameSim.ARTILLERY:
			return _artillery()
		GameSim.COLOSSUS:
			return _colossus()
		GameSim.FACTORY:
			return _factory()
		GameSim.BASTION:
			return _bastion()
	return _structure(kind)


static func _start(hip: float, stride: float) -> LowPoly:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(hip, stride)
	return mesh


## Nimble scout: a wedge on two legs between two guns. There are thousands of these, so
## it has to do with few faces.
static func _bot() -> ArrayMesh:
	var mesh := _start(0.42, 0.3)
	for side: float in [-1.0, 1.0]:
		var leg := KilnMesh.LEFT_LEG if side < 0.0 else KilnMesh.RIGHT_LEG
		mesh.uv = Vector2(leg, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0, 0.25, side * 0.19), Vector3(0, 0, 8)), Vector3(0.13, 0.42, 0.12))
		mesh.box(LowPoly.at(Vector3(0.05, 0.05, side * 0.19)), Vector3(0.32, 0.1, 0.17), Vector2(0.6, 0.8))
		mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
		mesh.box(LowPoly.at(Vector3(0.2, 0.74, side * 0.35)), Vector3(0.62, 0.12, 0.11), Vector2(1, 0.7))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 0.64, 0)), Vector3(0.58, 0.34, 0.54), Vector2(0.5, 0.62), Vector2(-0.07, 0))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(-0.28, 0.66, 0)), Vector3(0.2, 0.3, 0.34))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.2, 0.7, 0), Vector3(0, 0, 40)), Vector3(0.1, 0.05, 0.26))
	return mesh.commit()


## Broad shoulders under a rocket launcher.
static func _anti_armor() -> ArrayMesh:
	var mesh := _start(0.55, 0.35)
	for side: float in [-1.0, 1.0]:
		var leg := KilnMesh.LEFT_LEG if side < 0.0 else KilnMesh.RIGHT_LEG
		mesh.uv = Vector2(leg, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0, 0.32, side * 0.25), Vector3(0, 0, 10)), Vector3(0.2, 0.52, 0.19))
		mesh.uv = Vector2(leg, KilnMesh.STEEL)
		mesh.box(LowPoly.at(Vector3(0.07, 0.07, side * 0.25)), Vector3(0.44, 0.14, 0.26), Vector2(0.6, 0.8))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 0.82, 0)), Vector3(0.52, 0.5, 0.78), Vector2(0.75, 0.8))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.26, 0.92, -0.12)), Vector3(0.06, 0.08, 0.3))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(-0.32, 0.8, 0)), Vector3(0.22, 0.44, 0.5), Vector2(0.8, 0.8))
	# Launcher with three tubes.
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
	mesh.box(LowPoly.at(Vector3(0.05, 1.28, 0.24)), Vector3(1.05, 0.34, 0.5), Vector2(0.92, 0.8))
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.05, 1.47, 0.24)), Vector3(0.6, 0.06, 0.3))
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.BRASS)
	for z: float in [0.1, 0.38]:
		mesh.prism(LowPoly.at(Vector3(0.52, 1.28, z), FORWARD), 5, 0.1, 0.07, 0.14)
	return mesh.commit()


static func _tracks(mesh: LowPoly, length: float, z: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0, 0.17, side * z)), Vector3(length * 0.78, 0.34, width), Vector2(1.28, 1))
		mesh.box(LowPoly.at(Vector3(0, 0.45, side * z)), Vector3(length, 0.24, width), Vector2(0.8, 1))
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
		for x: float in [-0.3, 0.0, 0.3]:
			mesh.box(LowPoly.at(Vector3(x * length, 0.28, side * (z + width * 0.5))), Vector3(0.24, 0.24, 0.05))


## Low and wide, with sloped armor.
static func _tank() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.0, 0.76, 0.42)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 0.55, 0)), Vector3(1.95, 0.42, 1.2), Vector2(0.72, 0.88), Vector2(-0.12, 0))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(-0.05, 0.64, side * 0.8)), Vector3(1.7, 0.1, 0.5), Vector2(0.94, 0.9))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(-0.7, 0.74, 0)), Vector3(0.6, 0.2, 0.95))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.08, 0.74, 0)), 8, 0.5, 0.5, 0.1)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.1, 1.05, 0)), Vector3(1.12, 0.44, 0.96), Vector2(0.62, 0.68), Vector2(-0.1, 0))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(-0.3, 1.26, -0.12)), 6, 0.2, 0.16, 0.1)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.14, 1.24, 0.2), Vector3(0, 0, -35)), Vector3(0.16, 0.05, 0.18))
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(0.35, 1.05, 0), FORWARD), 6, 0.12, 0.085, 1.05)
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(1.32, 1.05, 0), FORWARD), 6, 0.14, 0.14, 0.2)
	mesh.box(LowPoly.at(Vector3(0.42, 1.05, 0)), Vector3(0.26, 0.3, 0.36), Vector2(0.8, 0.8))
	return mesh.commit()


## A long barrel that points at the sky, on a chassis with spades.
static func _artillery() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.1, 0.8, 0.36)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0.1, 0.58, 0)), Vector3(1.8, 0.4, 1.25), Vector2(0.85, 0.85))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(-1.1, 0.42, side * 0.45), Vector3(0, 0, -35)), Vector3(0.5, 0.12, 0.3))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 0.78, 0)), 8, 0.55, 0.5, 0.14)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(-0.05, 1.2, side * 0.34)), Vector3(0.85, 0.65, 0.16), Vector2(0.45, 1), Vector2(-0.05, 0))
	var raised := Vector3(0, 0, -62)
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.45, 1.12, 0), raised), 6, 0.24, 0.2, 0.75)
	mesh.prism(LowPoly.at(Vector3(0.2, 1.46, 0), raised), 6, 0.14, 0.11, 1.35)
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(1.32, 2.05, 0), raised), 6, 0.18, 0.18, 0.24)
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.BRASS)
	mesh.prism(LowPoly.at(Vector3(0.12, 1.42, 0), raised), 6, 0.25, 0.25, 0.1)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.36, 1.1, 0.34)), Vector3(0.05, 0.1, 0.17))
	return mesh.commit()


## Walking fortress with two beam cannons and a reactor in its chest.
static func _colossus() -> ArrayMesh:
	var mesh := _start(2.5, 1.2)
	for side: float in [-1.0, 1.0]:
		var leg := KilnMesh.LEFT_LEG if side < 0.0 else KilnMesh.RIGHT_LEG
		var z := side * 1.1
		mesh.uv = Vector2(leg, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0.1, 2.05, z), Vector3(0, 0, 16)), Vector3(0.75, 1.25, 0.66))
		mesh.box(LowPoly.at(Vector3(-0.1, 0.98, z), Vector3(0, 0, -12)), Vector3(0.62, 1.3, 0.6))
		mesh.uv = Vector2(leg, KilnMesh.TEAM)
		mesh.box(LowPoly.at(Vector3(0.36, 1.62, z)), Vector3(0.45, 0.72, 0.86), Vector2(0.6, 0.8))
		mesh.box(LowPoly.at(Vector3(0.18, 0.86, z), Vector3(0, 0, -12)), Vector3(0.3, 0.85, 0.74), Vector2(0.7, 0.85))
		mesh.uv = Vector2(leg, KilnMesh.STEEL)
		mesh.box(LowPoly.at(Vector3(0.15, 0.24, z)), Vector3(1.9, 0.48, 1.12), Vector2(0.62, 0.75), Vector2(-0.12, 0))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 2.35, 0)), 8, 0.95, 1.15, 0.45)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0, 3.5, 0)), Vector3(2.3, 1.5, 2.9), Vector2(0.78, 0.72))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(-1.15, 3.55, 0)), Vector3(0.8, 1.35, 1.9), Vector2(0.8, 0.85))
	mesh.box(LowPoly.at(Vector3(0.05, 4.32, 0)), Vector3(1.5, 0.22, 1.7))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(0.98, 3.45, 0), FORWARD), 8, 0.62, 0.52, 0.2)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.prism(LowPoly.at(Vector3(1.16, 3.45, 0), FORWARD), 8, 0.4, 0.34, 0.08)
	# Head.
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.STEEL)
	mesh.box(LowPoly.at(Vector3(0.45, 4.68, 0)), Vector3(0.95, 0.6, 0.9), Vector2(0.65, 0.75), Vector2(-0.12, 0))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.88, 4.64, 0)), Vector3(0.1, 0.13, 0.62))
	for side: float in [-1.0, 1.0]:
		var z := side * 2.05
		mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
		mesh.box(LowPoly.at(Vector3(-0.05, 4.2, side * 1.85), Vector3(side * 14, 0, 0)), Vector3(1.6, 0.55, 1.15), Vector2(0.65, 0.65))
		mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0, 3.75, side * 1.8)), Vector3(0.75, 0.7, 0.7))
		mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.IRON)
		mesh.box(LowPoly.at(Vector3(0.35, 3.55, z)), Vector3(1.7, 0.75, 0.72), Vector2(0.85, 0.8))
		mesh.prism(LowPoly.at(Vector3(1.15, 3.55, z), FORWARD), 6, 0.3, 0.22, 1.7)
		mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
		for x: float in [1.35, 1.85, 2.35]:
			mesh.prism(LowPoly.at(Vector3(x, 3.55, z), FORWARD), 6, 0.4, 0.4, 0.14)
		mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.EYES)
		mesh.prism(LowPoly.at(Vector3(2.84, 3.55, z), FORWARD), 6, 0.18, 0.15, 0.06)
	return mesh.commit()


## Where units are cast: a hall with a glowing gate, sawtooth roof and chimneys.
static func _factory() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(0, 0.15, 0)), Vector3(5.2, 0.3, 5.0), Vector2(0.94, 0.94))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	mesh.box(LowPoly.at(Vector3(-0.35, 1.25, 0)), Vector3(3.7, 2.0, 4.0), Vector2(0.92, 0.92))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	for x: float in [-1.55, -0.4, 0.75]:
		mesh.box(LowPoly.at(Vector3(x, 2.55, 0)), Vector3(1.1, 0.75, 3.7), Vector2(0.12, 1), Vector2(-0.45, 0))
	# Gate towards the front, with the fire behind it.
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(1.65, 1.3, side * 1.25)), Vector3(0.7, 2.3, 0.55), Vector2(0.75, 0.8))
	mesh.box(LowPoly.at(Vector3(1.6, 2.35, 0)), Vector3(0.75, 0.45, 3.0), Vector2(0.8, 0.9))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.FIRE)
	mesh.box(LowPoly.at(Vector3(1.48, 1.15, 0)), Vector3(0.12, 1.7, 1.9))
	for side: float in [-1.0, 1.0]:
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
		mesh.prism(LowPoly.at(Vector3(-1.75, 2.0, side * 1.45)), 6, 0.42, 0.3, 2.6)
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
		mesh.prism(LowPoly.at(Vector3(-1.75, 4.45, side * 1.45)), 6, 0.4, 0.4, 0.22)
	return mesh.commit()


## Fortification on a lane: a pointed tower with a gun on top.
static func _bastion() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3.ZERO), 8, 2.3, 2.0, 0.6)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(0, 0.6, 0)), 8, 1.6, 1.15, 4.0)
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0), Vector3.ZERO)
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
		mesh.box(turn * LowPoly.at(Vector3(1.55, 1.9, 0), Vector3(0, 0, 9)), Vector3(0.6, 3.2, 0.5), Vector2(0.5, 0.7))
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
		mesh.prism(turn * LowPoly.at(Vector3(1.28, 3.4, 0)), 4, 0.3, 0.0, 1.5)
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.EYES)
		mesh.box(Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO) * LowPoly.at(Vector3(1.36, 2.5, 0), Vector3(0, 0, 6)), Vector3(0.08, 1.3, 0.2))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.prism(LowPoly.at(Vector3(0, 4.6, 0)), 8, 1.35, 1.55, 0.45)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
	mesh.prism(LowPoly.at(Vector3(0, 5.05, 0)), 8, 1.2, 1.1, 0.2)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.15, 5.8, 0)), Vector3(1.7, 1.1, 1.4), Vector2(0.6, 0.6))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.2, 6.3, 0)), 4, 0.5, 0.0, 1.5)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	mesh.box(LowPoly.at(Vector3(0.6, 6.0, 0)), Vector3(0.1, 0.14, 0.7))
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(0.5, 5.7, 0), FORWARD), 6, 0.32, 0.24, 1.9)
	mesh.uv = Vector2(KilnMesh.CANNON, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(2.2, 5.7, 0), FORWARD), 6, 0.36, 0.36, 0.3)
	return mesh.commit()


static func _structure(kind: int) -> ArrayMesh:
	var mesh := LowPoly.new()
	var paint := func(motion: float, color: float) -> void: mesh.uv = Vector2(motion, color)
	paint.call(KilnMesh.BODY, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3.ZERO), 8, 1.55, 1.3, 0.35)
	paint.call(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.prism(LowPoly.at(Vector3(0, 0.35, 0)), 8, 1.15, 0.95, 0.25)
	match kind:
		GameSim.RADAR_TOWER:
			paint.call(KilnMesh.BODY, KilnMesh.IRON)
			mesh.prism(LowPoly.at(Vector3(0, 0.6, 0)), 6, 0.42, 0.2, 3.7)
			for i in 3:
				var angle := i * 120.0
				var foot := Vector3(0.85, 0.5, 0).rotated(Vector3.UP, deg_to_rad(angle))
				mesh.box(LowPoly.at(foot * 0.75 + Vector3(0, 0.55, 0), Vector3(0, angle, 32)), Vector3(0.16, 1.5, 0.16))
			paint.call(KilnMesh.BODY, KilnMesh.BRASS)
			mesh.prism(LowPoly.at(Vector3(0, 4.2, 0)), 6, 0.4, 0.4, 0.25)
			# Dish: a shallow bowl on its side.
			paint.call(KilnMesh.UPPER, KilnMesh.TEAM)
			mesh.prism(LowPoly.at(Vector3(0.05, 5.0, 0), Vector3(0, 0, -75)), 8, 0.35, 1.25, 0.4)
			paint.call(KilnMesh.UPPER, KilnMesh.STEEL)
			mesh.prism(LowPoly.at(Vector3(0.44, 5.1, 0), Vector3(0, 0, -75)), 8, 1.12, 1.05, 0.03)
			paint.call(KilnMesh.UPPER, KilnMesh.EYES)
			mesh.prism(LowPoly.at(Vector3(0.45, 5.1, 0), Vector3(0, 0, -75)), 4, 0.12, 0.06, 0.6)
		GameSim.TURRET:
			paint.call(KilnMesh.BODY, KilnMesh.IRON)
			mesh.prism(LowPoly.at(Vector3(0, 0.6, 0)), 8, 0.75, 0.6, 0.9)
			paint.call(KilnMesh.UPPER, KilnMesh.TEAM)
			mesh.box(LowPoly.at(Vector3(-0.1, 2.0, 0)), Vector3(1.5, 0.95, 1.5), Vector2(0.65, 0.7))
			paint.call(KilnMesh.UPPER, KilnMesh.BRASS)
			mesh.prism(LowPoly.at(Vector3(0, 1.42, 0)), 8, 0.95, 0.95, 0.12)
			for z: float in [-0.35, 0.35]:
				paint.call(KilnMesh.CANNON, KilnMesh.IRON)
				mesh.prism(LowPoly.at(Vector3(0.5, 2.0, z), FORWARD), 6, 0.2, 0.15, 1.5)
				paint.call(KilnMesh.CANNON, KilnMesh.STEEL)
				mesh.prism(LowPoly.at(Vector3(1.85, 2.0, z), FORWARD), 6, 0.22, 0.22, 0.25)
			paint.call(KilnMesh.UPPER, KilnMesh.EYES)
			mesh.box(LowPoly.at(Vector3(0.56, 2.22, 0)), Vector3(0.1, 0.12, 0.3))
		GameSim.REPAIR_PAD:
			paint.call(KilnMesh.BODY, KilnMesh.IRON)
			mesh.prism(LowPoly.at(Vector3(0, 0.6, 0)), 8, 0.85, 0.8, 0.12)
			paint.call(KilnMesh.BODY, KilnMesh.EYES)
			mesh.box(LowPoly.at(Vector3(0, 0.75, 0)), Vector3(1.0, 0.08, 0.3))
			mesh.box(LowPoly.at(Vector3(0, 0.75, 0)), Vector3(0.3, 0.08, 1.0))
			for i in 4:
				var angle := i * 90.0 + 45.0
				var foot := Vector3(1.05, 0, 0).rotated(Vector3.UP, deg_to_rad(angle))
				paint.call(KilnMesh.BODY, KilnMesh.STEEL)
				mesh.box(LowPoly.at(foot + Vector3(0, 0.8, 0), Vector3(0, angle, 0)), Vector3(0.3, 1.1, 0.4), Vector2(0.6, 0.7), Vector2(-0.12, 0))
				paint.call(KilnMesh.BODY, KilnMesh.BRASS)
				mesh.box(LowPoly.at(foot * 0.92 + Vector3(0, 1.38, 0), Vector3(0, angle, 0)), Vector3(0.24, 0.14, 0.34))
	return mesh.commit()
