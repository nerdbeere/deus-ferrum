class_name WorksMesh
## The three works that add units to the waves. All share a scaffolded furnace hall, thin
## and open, because they do not withstand much; the roof tells what they make.


static func build(kind: int) -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(1.0, 0.0)
	_add_hall(mesh)
	match kind:
		GameSim.BOT_WORKS:
			_add_bot_roof(mesh)
		GameSim.TANK_WORKS:
			_add_tank_roof(mesh)
		GameSim.AIR_WORKS:
			_add_air_roof(mesh)
	return mesh.commit()


static func _add_hall(mesh: LowPoly) -> void:
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3.ZERO), 8, 2.3, 2.1, 0.3)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.FIRE)
	mesh.prism(LowPoly.at(Vector3(0, 0.3, 0)), 8, 1.0, 0.7, 1.1)
	# Four thin legs around the fire.
	for x: float in [-1.25, 1.25]:
		for z: float in [-1.25, 1.25]:
			mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
			mesh.beam(Vector3(x * 1.15, 0.2, z * 1.15), Vector3(x * 0.85, 2.2, z * 0.85), Vector2(0.3, 0.3), Vector2(0.8, 0.8))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
	mesh.box(LowPoly.at(Vector3(0, 2.2, 0)), Vector3(2.9, 0.18, 2.9), Vector2(0.94, 0.94))


## A row of heads that wait to be sent out.
static func _add_bot_roof(mesh: LowPoly) -> void:
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.2, 2.75, 0)), Vector3(2.0, 0.95, 2.6), Vector2(0.45, 0.9))
	for i in 3:
		var z := (i - 1) * 0.85
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
		mesh.box(LowPoly.at(Vector3(0.95, 2.65, z)), Vector3(0.6, 0.6, 0.6), Vector2(0.6, 0.7))
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.EYES)
		mesh.box(LowPoly.at(Vector3(1.24, 2.62, z)), Vector3(0.08, 0.12, 0.4))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.9, 2.3, 0.8)), 6, 0.26, 0.2, 2.0)


## A heavy press with a gun barrel on it.
static func _add_tank_roof(mesh: LowPoly) -> void:
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.box(LowPoly.at(Vector3(-0.1, 2.75, 0)), Vector3(2.5, 0.9, 2.5), Vector2(0.85, 0.85))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.2, 3.5, 0)), Vector3(1.6, 0.7, 1.5), Vector2(0.65, 0.65))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	mesh.prism(LowPoly.at(Vector3(0.3, 3.5, 0), Vector3(0, 0, -90)), 6, 0.2, 0.16, 1.9)
	for side: float in [-1.0, 1.0]:
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
		mesh.joint(Vector3(-0.7, 2.75, side * 1.35), 0.5, 0.25)
		mesh.joint(Vector3(0.7, 2.75, side * 1.35), 0.5, 0.25)


## A perch with a landing ring, and wings above it.
static func _add_air_roof(mesh: LowPoly) -> void:
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.prism(LowPoly.at(Vector3(0, 2.25, 0)), 6, 0.5, 0.3, 2.3)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
	mesh.hoop(LowPoly.at(Vector3(0, 4.5, 0)), 1.55, Vector2(0.26, 0.2), 12)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0)
		mesh.beam(turn * Vector3(0.2, 4.1, 0), turn * Vector3(1.55, 4.5, 0), Vector2(0.16, 0.2))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.1, 2.7, side * 0.3), Vector3(-0.9, 4.0, side * 2.2), Vector2(0.14, 0.9), Vector2(1, 0.2))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.FIRE)
	mesh.prism(LowPoly.at(Vector3(0, 4.45, 0)), 6, 0.4, 0.0, 0.7)


## Aircraft: an iron insect with four blades for wings and a stinger that fires rockets.
static func build_wasp() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(1.0, 0.0)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
	mesh.box(LowPoly.at(Vector3(0.1, 0.6, 0), Vector3(0, 0, -90)), Vector3(0.6, 1.3, 0.62), Vector2(0.55, 0.6))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.IRON)
	mesh.beam(Vector3(-0.4, 0.62, 0), Vector3(-1.5, 0.3, 0), Vector2(0.5, 0.46), Vector2(0.25, 0.25))
	mesh.box(LowPoly.at(Vector3(0.85, 0.55, 0)), Vector3(0.45, 0.42, 0.44), Vector2(0.7, 0.7))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(1.0, 0.63, side * 0.17)), Vector3(0.22, 0.16, 0.14))
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.35, 0.85, side * 0.2), Vector3(0.05, 1.15, side * 1.75), Vector2(0.07, 0.5), Vector2(1, 0.25))
		mesh.beam(Vector3(-0.1, 0.85, side * 0.2), Vector3(-0.75, 1.0, side * 1.35), Vector2(0.07, 0.42), Vector2(1, 0.25))
		mesh.prism(LowPoly.at(Vector3(0.0, 0.3, side * 0.42), Vector3(0, 0, -90)), 6, 0.13, 0.13, 0.8)
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.FIRE)
	mesh.box(LowPoly.at(Vector3(-0.55, 0.62, 0)), Vector3(0.3, 0.54, 0.5), Vector2(0.9, 0.9))
	return mesh.commit()
