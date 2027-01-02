class_name SlagGlass
## The mountains: where the crust burst, the melt shot up and froze to black glass. The
## blades stand close together and lean away from the break.

const STEP := 2.9
const DARK := Color(0.098, 0.081, 0.075)
const LIGHT := Color(0.188, 0.156, 0.146)


## `clearings` stay free, for what stands between the blades.
static func build(land: Land, clearings: PackedVector2Array) -> ArrayMesh:
	var mesh := LowPoly.new()
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for row in int(land.size.y / STEP):
		for column in int(land.size.x / STEP):
			var at := (Vector2(column + (row % 2) * 0.5, row) + Vector2(random.randf(), random.randf()) * 0.55) * STEP
			var depth := land.rock(at)
			if depth < 0.9:
				continue
			var share := 1.0
			for clearing in clearings:
				if clearing.distance_to(at) < 3.3:
					# The camera looks north: low blades hide the foot, but not the building.
					share = 0.5 if at.y > clearing.y + 1.7 else 0.0
			if share > 0.0:
				_add_blade(mesh, land, random, at, depth, share)
	return mesh.commit()


static func _add_blade(mesh: LowPoly, land: Land, random: RandomNumberGenerator, at: Vector2, depth: float, share: float) -> void:
	var out := land.out_of_rock(at)
	# Broad and low at the edge, so that nothing sticks out over the way.
	var inside := smoothstep(0.9, 6.0, depth)
	var height := lerpf(3.0, 11.0, inside) * random.randf_range(0.75, 1.2) * share
	# The camera looks north. Tall blades at that edge would hide whoever stands behind them.
	height *= lerpf(1.0, 0.45, smoothstep(0.2, 0.8, -out.y) * (1.0 - smoothstep(4.0, 9.0, depth)))
	var width := lerpf(1.35, 2.05, inside) * random.randf_range(0.85, 1.15)
	var lean := lerpf(13.0, 4.0, inside)
	var tilt := Vector3(out.y * lean, 0, -out.x * lean)
	var turned := Transform3D(Basis(Vector3.UP, random.randf() * TAU), Vector3.ZERO)
	var place := LowPoly.at(Vector3(at.x, -0.7, at.y), tilt) * turned
	var paint := DARK.lerp(LIGHT, random.randf())
	mesh.color = paint
	mesh.prism(place, 5, width, width * 0.86, height * 0.66)
	mesh.color = paint.lightened(0.13)
	var top := place * Transform3D(Basis.IDENTITY, Vector3(0, height * 0.66, 0))
	if random.randf() < 0.24:
		# Snapped: a flat break that looks to one side.
		mesh.prism(top * LowPoly.at(Vector3.ZERO, Vector3(random.randf_range(-16, 16), 0, random.randf_range(10, 20))), 5, width * 0.80, width * 0.56, height * 0.13)
		return
	mesh.prism(top, 5, width * 0.86, width * 0.10, height * 0.40)
