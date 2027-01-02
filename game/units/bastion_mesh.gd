class_name BastionMesh
## Bastion: a pillar with a furnace in it, and on it a mask of iron with horns and one eye.
## It looks down at whoever comes near and turns after them. The eye gets brighter with
## every shot at a commander. Its right side has suffered: a horn is gone, and clamps hold
## the split brow together.

const HEAD := Vector3(0, 6.9, 0)


static func build() -> Rig:
	var rig := Rig.new()
	var body := rig.bone(0, Vector3.ZERO)
	var neck := rig.bone(body, Vector3(0, 5.8, 0), { "axis": Vector3.UP, "aims": true })
	var head := rig.bone(neck, HEAD, { "idle": 0.03, "rate": 0.6, "attack": 0.14, "loose": 0.35 })
	# The camera never sees a face that looks down.
	rig.hidden = [Vector3.DOWN]
	_pillar(rig, body)
	_neck(rig, neck)
	_mask(rig, head)
	return rig


static func _pillar(rig: Rig, body: int) -> void:
	rig.on(body, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, -0.4, 0)), 8, 2.9, 2.5, 0.95)
	rig.prism(LowPoly.at(Vector3(0, 0.5, 0)), 8, 1.95, 1.05, 4.7)
	rig.on(body, Rig.BRASS)
	rig.prism(LowPoly.at(Vector3(0, 0.52, 0)), 8, 2.42, 2.38, 0.12)
	rig.on(body, Rig.RUST)
	for y: float in [2.1, 3.5]:
		var radius := lerpf(1.95, 1.05, (y - 0.5) / 4.7) + 0.08
		rig.prism(LowPoly.at(Vector3(0, y, 0)), 8, radius, radius - 0.05, 0.24, false)
	for i in 4:
		var place := LowPoly.at(Vector3.ZERO, Vector3(0, i * 90.0, 0))
		# Its grate, and the slag that ran out of it.
		rig.on(body, Rig.HOLE)
		rig.plank(place, Vector3(1.78, 0.95, 0), Vector3(1.55, 2.0, 0), Vector2(0.30, 0.95), Vector2(1, 0.6))
		rig.on(body, Rig.FIRE)
		rig.plank(place, Vector3(1.84, 0.95, 0), Vector3(1.66, 1.75, 0), Vector2(0.28, 0.72), Vector2(1, 0.6))
		rig.on(body, Rig.COLD)
		for z: float in [-0.22, 0.0, 0.22]:
			rig.plank(place, Vector3(2.0, 0.90, 0) + Vector3(0, 0, z), Vector3(1.76, 1.98, 0) + Vector3(0, 0, z), Vector2(0.09, 0.10))
		rig.on(body, Rig.TEAM)
		rig.plank(place, Vector3(1.66, 2.42, 0), Vector3(1.36, 3.42, 0), Vector2(0.14, 0.86), Vector2(1, 0.8))
		rig.plank(place, Vector3(1.38, 3.82, 0), Vector3(1.18, 4.72, 0), Vector2(0.14, 0.66), Vector2(1, 0.8))
		# Buttresses, each with a stake against climbers.
		var corner := LowPoly.at(Vector3.ZERO, Vector3(0, 45.0 + i * 90.0, 0))
		rig.on(body, Rig.COLD)
		rig.plank(corner, Vector3(2.62, 0.2, 0), Vector3(1.90, 2.5, 0), Vector2(0.80, 0.52), Vector2(0.85, 0.9))
		rig.plank(corner, Vector3(1.90, 2.4, 0), Vector3(1.12, 5.2, 0), Vector2(0.66, 0.46), Vector2(0.8, 0.8))
		rig.on(body, Rig.STEEL)
		rig.plank(corner, Vector3(2.05, 2.1, 0), Vector3(3.10, 3.3, 0), Vector2(0.36, 0.26), Vector2.ZERO)
		rig.on(body, Rig.BRASS)
		rig.plank(corner, Vector3(2.0, 2.28, 0), Vector3(1.94, 2.62, 0), Vector2(0.84, 0.64))
	rig.on(body, Rig.BRASS)
	rig.gear(LowPoly.at(Vector3(0, 5.2, 0)), 1.45, 0.26, 16)


static func _neck(rig: Rig, neck: int) -> void:
	rig.on(neck, Rig.COLD)
	rig.prism(LowPoly.at(Vector3(0, 5.46, 0)), 8, 1.20, 0.86, 0.6)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(-0.1, 5.7, side * 0.9), Vector3(-0.1, 7.0, side * 1.42), Vector2(0.62, 0.30), Vector2(0.8, 1))
		rig.on(neck, Rig.BRASS)
		rig.joint(Vector3(-0.1, 6.95, side * 1.42), 0.42, 0.42)
		rig.on(neck, Rig.COLD)
	# A halo of blades in the color of the army behind it.
	for i in 7:
		var angle := deg_to_rad(-66.0 + i * 22.0)
		var out := Vector3(-0.12, cos(angle), sin(angle)).normalized()
		if i == 5:
			# One blade broke off short.
			rig.on(neck, Rig.BURNT)
			rig.beam(Vector3(-1.05, 7.0, 0) + out * 1.25, Vector3(-1.15, 7.0, 0) + out * 1.8, Vector2(0.18, 0.50), Vector2(1, 0.6))
			continue
		rig.on(neck, Rig.TEAM if i % 2 == 0 else Rig.STEEL)
		rig.beam(Vector3(-1.05, 7.0, 0) + out * 1.25, Vector3(-1.25, 7.0, 0) + out * (3.25 if i % 2 == 0 else 2.45), Vector2(0.18, 0.50), Vector2.ZERO)
	rig.on(neck, Rig.COLD)
	rig.beam(Vector3(-0.7, 5.8, 0), Vector3(-1.1, 7.4, 0), Vector2(0.4, 1.1), Vector2(1, 1.3))


## A mask, not a skull: a brow, a nose guard and a grate where a mouth would be.
static func _mask(rig: Rig, head: int) -> void:
	var whole := rig.frame
	rig.frame = LowPoly.at(HEAD, Vector3(0, 0, -26)).scaled_local(Vector3.ONE * 1.32)
	rig.on(head, Rig.COLD)
	rig.box(LowPoly.at(Vector3(-0.25, 0.10, 0)), Vector3(1.35, 1.75, 1.60), Vector2(0.75, 0.72))
	rig.on(head, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		rig.beam(Vector3(0.62, 0.12, side * 0.42), Vector3(0.86, -1.08, side * 0.22), Vector2(0.24, 0.66), Vector2(0.9, 0.55), side * -14)
		rig.beam(Vector3(0.45, 0.30, side * 0.66), Vector3(0.40, 0.92, side * 0.54), Vector2(0.44, 0.34), Vector2(0.9, 0.8))
	# The brow leaves room for the eye.
	rig.on(head, Rig.COLD)
	rig.beam(Vector3(0.86, 0.62, 0), Vector3(-0.35, 1.12, 0), Vector2(0.30, 1.40), Vector2(0.9, 0.75))
	rig.on(head, Rig.TEAM)
	rig.beam(Vector3(0.80, 0.80, 0), Vector3(-0.75, 1.42, 0), Vector2(0.18, 0.62), Vector2(1, 0.5))
	rig.on(head, Rig.HOLE)
	rig.box(LowPoly.at(Vector3(0.52, 0.30, 0)), Vector3(0.40, 0.56, 1.02))
	rig.on(head, Rig.FIRE)
	rig.prism(LowPoly.at(Vector3(0.70, 0.30, 0), Rig.FORWARD), 10, 0.30, 0.22, 0.12)
	rig.on(head, Rig.EMBER)
	rig.prism(LowPoly.at(Vector3(0.80, 0.30, 0), Rig.FORWARD), 6, 0.13, 0.08, 0.05)
	rig.on(head, Rig.BRASS)
	rig.hoop(LowPoly.at(Vector3(0.76, 0.30, 0), Vector3(0, 0, 90)), 0.36, Vector2(0.11, 0.12), 10)
	rig.on(head, Rig.HOLE)
	for z: float in [-0.15, 0.0, 0.15]:
		rig.beam(Vector3(0.90, -0.40, z), Vector3(0.99, -0.86, z * 0.8), Vector2(0.08, 0.07))
	# Horns: out, then up and forward.
	for side: float in [-1.0, 1.0]:
		rig.on(head, Rig.COLD)
		rig.beam(Vector3(-0.15, 0.62, side * 0.62), Vector3(-0.10, 1.02, side * 1.45), Vector2(0.50, 0.46), Vector2(0.8, 0.8))
		rig.on(head, Rig.BRASS)
		rig.beam(Vector3(-0.13, 0.90, side * 1.20), Vector3(-0.10, 1.00, side * 1.42), Vector2(0.48, 0.46))
		rig.on(head, Rig.STEEL)
		if side > 0.0:
			# Broken: a jagged stump, still hot inside.
			rig.beam(Vector3(-0.10, 0.98, 1.40), Vector3(0.04, 1.40, 1.56), Vector2(0.48, 0.44), Vector2(0.85, 0.85))
			rig.on(head, Rig.EMBER)
			rig.box(LowPoly.at(Vector3(0.04, 1.43, 1.57), Vector3(20, 0, -20)), Vector3(0.32, 0.08, 0.30))
			rig.on(head, Rig.BURNT)
			rig.beam(Vector3(-0.14, 1.28, 1.44), Vector3(-0.12, 1.92, 1.52), Vector2(0.24, 0.22), Vector2.ZERO)
			rig.beam(Vector3(0.14, 1.32, 1.66), Vector3(0.34, 1.70, 1.76), Vector2(0.20, 0.20), Vector2.ZERO)
			continue
		rig.beam(Vector3(-0.10, 0.98, side * 1.40), Vector3(0.20, 1.85, side * 1.72), Vector2(0.38, 0.34), Vector2(0.7, 0.7))
		rig.beam(Vector3(0.18, 1.78, side * 1.70), Vector3(0.95, 2.35, side * 1.55), Vector2(0.28, 0.25), Vector2.ZERO)
	# A split across the brow, and two clamps over it.
	var split: Array[Vector3] = [Vector3(0.99, 0.70, 0.42), Vector3(0.62, 0.95, 0.60), Vector3(0.20, 1.09, 0.38), Vector3(-0.36, 1.33, 0.52)]
	for i in 3:
		rig.on(head, Rig.HOLE)
		rig.beam(split[i], split[i + 1], Vector2(0.32, 0.08), Vector2.ONE, 0.0, false)
		rig.on(head, Rig.EMBER)
		rig.beam(split[i] + Vector3(0.02, 0.04, 0), split[i + 1] + Vector3(0.02, 0.04, 0), Vector2(0.15, 0.05), Vector2.ONE, 0.0, false)
	rig.on(head, Rig.BRASS)
	for clamp: Vector3 in [Vector3(0.76, 0.93, 0.52), Vector3(0.02, 1.25, 0.45)]:
		rig.beam(clamp - Vector3(0, 0, 0.27), clamp + Vector3(0, 0, 0.24), Vector2(0.13, 0.15))
	rig.on(head, Rig.BURNT)
	rig.drips([Vector3(0.50, -0.40, 0.62), Vector3(0.20, -0.62, 0.66), Vector3(-0.2, -0.65, 0.66), Vector3(0.1, -0.62, -0.68)], 0.7, 0.18)
	rig.frame = whole
