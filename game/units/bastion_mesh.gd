class_name BastionMesh
## Bastion: a pillar of iron with a furnace inside, and on top a hooded skull with horns
## that turns to whoever it is about to burn. Its shots come out of the open mouth, which
## glows brighter with every shot at a commander.

const HEAD := 5.9
## Iron that never glows, or the whole tower would when it gets hot.
const COLD_IRON := 6.0


static func build() -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(1.0, 0.0)
	_add_pillar(mesh)
	_add_head(mesh)
	return mesh.commit()


static func _add_pillar(mesh: LowPoly) -> void:
	mesh.uv = Vector2(KilnMesh.BODY, COLD_IRON)
	mesh.prism(LowPoly.at(Vector3.ZERO), 8, 2.5, 2.1, 0.6)
	mesh.prism(LowPoly.at(Vector3(0, 0.6, 0)), 8, 1.75, 0.95, 4.9)
	# The fire shows through the ribs.
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.FIRE)
	for i in 4:
		var turn := Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		for k in 3:
			mesh.box(turn * LowPoly.at(Vector3(1.42 - k * 0.17, 1.7 + k * 1.0, 0), Vector3(0, 0, 9)), Vector3(0.14, 0.6, 0.55 - k * 0.1), Vector2(1, 0.4))
	for i in 4:
		mesh.frame = Transform3D(Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0), Vector3.ZERO)
		# Buttresses that end in blades.
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.STEEL)
		mesh.beam(Vector3(2.35, 0.2, 0), Vector3(1.05, 5.0, 0), Vector2(0.75, 0.5), Vector2(0.55, 0.7))
		mesh.uv = Vector2(KilnMesh.BODY, COLD_IRON)
		mesh.beam(Vector3(2.0, 1.2, 0), Vector3(3.15, 2.5, 0), Vector2(0.42, 0.3), Vector2.ZERO)
		mesh.beam(Vector3(1.6, 2.8, 0), Vector3(2.65, 4.3, 0), Vector2(0.38, 0.26), Vector2.ZERO)
		mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.TEAM)
		mesh.beam(Vector3(1.2, 4.4, 0), Vector3(2.25, 6.3, 0), Vector2(0.42, 0.3), Vector2.ZERO)
		mesh.box(LowPoly.at(Vector3(2.15, 1.35, 0), Vector3(0, 0, 15)), Vector3(0.12, 1.1, 0.62), Vector2(1, 0.6))
	mesh.frame = Transform3D.IDENTITY
	mesh.uv = Vector2(KilnMesh.BODY, KilnMesh.BRASS)
	mesh.prism(LowPoly.at(Vector3(0, 5.3, 0)), 8, 1.15, 1.45, 0.4)
	mesh.uv = Vector2(KilnMesh.BODY, COLD_IRON)
	mesh.prism(LowPoly.at(Vector3(0, 5.7, 0)), 8, 0.95, 0.95, 0.3)


static func _add_head(mesh: LowPoly) -> void:
	# Large and bent forward, because everyone looks at it from above.
	mesh.frame = LowPoly.at(Vector3(-0.1, HEAD, 0), Vector3(0, 0, -12)).scaled_local(Vector3.ONE * 1.45)
	# Hood.
	mesh.uv = Vector2(KilnMesh.UPPER, COLD_IRON)
	mesh.box(LowPoly.at(Vector3(-0.35, 1.25, 0)), Vector3(1.7, 2.5, 1.9), Vector2(0.45, 0.4), Vector2(-0.1, 0))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.TEAM)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(-0.2, 1.0, side * 0.98), Vector3(side * 8, 0, 0)), Vector3(1.2, 1.2, 0.16), Vector2(0.5, 1))
	mesh.beam(Vector3(-0.9, 2.2, 0), Vector3(-0.5, 3.7, 0), Vector2(0.7, 0.24), Vector2.ZERO)
	# Skull: brow, cheeks and a jaw that hangs open.
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.STEEL)
	mesh.box(LowPoly.at(Vector3(0.62, 1.95, 0), Vector3(0, 0, -14)), Vector3(0.7, 0.42, 1.35), Vector2(0.7, 0.75))
	mesh.box(LowPoly.at(Vector3(0.78, 1.42, 0)), Vector3(0.4, 0.62, 0.3), Vector2(1.2, 0.7))
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(0.55, 1.15, side * 0.52), Vector3(0, side * -12, 0)), Vector3(0.55, 0.42, 0.36))
		mesh.beam(Vector3(0.0, 0.75, side * 0.62), Vector3(1.0, -0.05, side * 0.42), Vector2(0.3, 0.22), Vector2(0.8, 0.8))
	mesh.box(LowPoly.at(Vector3(1.0, -0.05, 0), Vector3(0, 0, -30)), Vector3(0.36, 0.3, 1.05))
	# Teeth.
	for i in 4:
		var z := (i - 1.5) * 0.25
		mesh.beam(Vector3(0.82, 1.05, z), Vector3(0.88, 0.62, z), Vector2(0.14, 0.14), Vector2.ZERO)
		mesh.beam(Vector3(1.04, 0.05, z), Vector3(1.0, 0.42, z), Vector2(0.14, 0.14), Vector2.ZERO)
	# Eyes under the brow, and the fire in the throat.
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.EYES)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(0.72, 1.56, side * 0.38), Vector3(side * -18, 0, 0)), Vector3(0.34, 0.26, 0.42), Vector2(1, 0.7))
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.FIRE)
	mesh.box(LowPoly.at(Vector3(0.42, 0.55, 0)), Vector3(0.6, 0.95, 0.85))
	# Horns forward, and a broken halo of blades behind.
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.1, 2.05, side * 0.6), Vector3(0.0, 2.5, side * 1.5), Vector2(0.42, 0.36), Vector2(0.75, 0.75))
		mesh.beam(Vector3(0.0, 2.45, side * 1.45), Vector3(0.95, 3.4, side * 1.65), Vector2(0.32, 0.28), Vector2.ZERO)
	mesh.uv = Vector2(KilnMesh.UPPER, KilnMesh.BRASS)
	for i in 9:
		if i == 6:
			continue
		var angle := deg_to_rad(-20.0 + i * 27.5)
		var way := Vector3(0, sin(angle), cos(angle))
		mesh.beam(Vector3(-0.95, 1.5, 0) + way * 1.35, Vector3(-1.05, 1.5, 0) + way * (2.5 if i % 2 == 0 else 2.0), Vector2(0.14, 0.34), Vector2.ZERO)
	mesh.hoop(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.95, 1.5, 0)), 1.35, Vector2(0.2, 0.16), 14)
	mesh.frame = Transform3D.IDENTITY
