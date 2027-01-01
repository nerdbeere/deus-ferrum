class_name Diorama
## Parts of the staged scenes: the menu shows them live, and `tools/make_intro_pictures.gd` and
## `tools/cinema.gd` take pictures of them.

## Banners of the host. No teams here.
const HOST_RED := Color("8a1c18")


static func matte(color: Color, glow := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.12
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(1.0, 0.42, 0.1)
		material.emission_energy_multiplier = glow
	return material


static func shining(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


## A ring with long and short thorns, as in the emblem: broken at the upper right.
## `gap` is the part of the ring that is missing.
static func halo(radius: float, gap := 0.07) -> ArrayMesh:
	var mesh := LowPoly.new()
	var steps := 48
	var break_at := 0.125
	var thick := radius * 0.085
	for i in steps:
		var turn := (i + 0.5) / steps
		if absf(turn - break_at) < gap * 0.5:
			continue
		var a := around(float(i) / steps) * radius
		var b := around(float(i + 1) / steps) * radius
		mesh.beam(a, b * 1.0, Vector2(thick, thick * 0.8))
	for i in 24:
		var turn := i / 24.0
		if absf(turn - break_at) < gap * 0.5 + 0.012:
			continue
		var out := around(turn)
		var side := around(turn + 0.25)
		var length: float = radius * [0.62, 0.24, 0.4, 0.24][i % 4]
		# Each thorn leans a little, so that the ring seems to turn.
		var from := out * radius * 1.02
		mesh.beam(from, from + out * length + side * length * 0.16, Vector2(radius * 0.075, radius * 0.06), Vector2.ZERO)
		if i % 2 == 1:
			from = out * radius * 0.97
			mesh.beam(from, from - out * radius * 0.13, Vector2(radius * 0.045, radius * 0.04), Vector2.ZERO)
	return mesh.commit()


## A turn of 0 is up, and goes clockwise.
static func around(turn: float) -> Vector3:
	return Vector3(sin(turn * TAU), cos(turn * TAU), 0)


## Plates of the crust.
static func ground(random: RandomNumberGenerator) -> ArrayMesh:
	var plates := LowPoly.new()
	for x in range(-24, 24):
		for z in range(-26, 6):
			var at := Vector3(x * 9.0 + random.randf_range(-2, 2), -0.6 + random.randf_range(-0.12, 0.12), z * 9.0 + random.randf_range(-2, 2))
			plates.prism(LowPoly.at(at, Vector3(random.randf_range(-1, 1), random.randf_range(0, 60), random.randf_range(-1, 1))), 6, 6.6, 6.3, 0.6)
	return plates.commit()


## Far towers on both sides: the stone, and the windows.
static func spires(random: RandomNumberGenerator) -> Array[ArrayMesh]:
	var stone := LowPoly.new()
	var windows := LowPoly.new()
	for i in 16:
		@warning_ignore("integer_division")
		var x := (54.0 + (i / 2) * 17.0 + random.randf_range(-4, 4)) * (1 if i % 2 == 0 else -1)
		var z := -95.0 - random.randf_range(0, 50)
		var width := random.randf_range(5, 9)
		var height := random.randf_range(34, 72)
		stone.prism(LowPoly.at(Vector3(x, -1, z)), 6, width, width * 0.8, height * 0.6)
		stone.prism(LowPoly.at(Vector3(x, height * 0.6 - 1, z)), 6, width * 0.86, 0.0, height * 0.5)
		for k in 3:
			windows.box(LowPoly.at(Vector3(x, height * (0.16 + k * 0.14), z + width * 0.86)), Vector3(0.9, 3.6, 0.6))
	return [stone.commit(), windows.commit()]


## From one color to the other, without a visible edge.
static func fading(near: Color, far: Color) -> Gradient:
	var gradient := Gradient.new()
	var colors := PackedColorArray()
	var offsets := PackedFloat32Array()
	for i in 33:
		var away := i / 32.0
		offsets.append(away)
		colors.append(Color(far.lerp(near, exp(-5.0 * away * away) * (1.0 - away * away)), 1.0))
	gradient.colors = colors
	gradient.offsets = offsets
	return gradient


static func disc(color: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.colors = [Color(1, 0.97, 0.86), color, Color(1.0, 0.5, 0.14), Color.BLACK]
	gradient.offsets = [0.0, 0.7, 0.92, 1.0]
	return gradient


## A round light. With `adds`, it only makes what is behind it brighter.
static func light(gradient: Gradient, adds: bool) -> StandardMaterial3D:
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	picture.width = 1024
	picture.height = 1024
	var material := shining(Color.WHITE)
	material.albedo_texture = picture
	material.disable_fog = true
	if adds:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return material


## Many units of one kind. `packed` is the first number of their color, see `unit.gdshader`.
static func units(kind: int, places: Array[Transform3D], packed: int, phases: PackedFloat32Array, is_close := true) -> MultiMeshInstance3D:
	var material := UnitLook.material(kind)
	material.set_shader_parameter("team_colors", PackedColorArray([HOST_RED, HOST_RED, HOST_RED]))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = UnitLook.mesh(kind) if is_close else UnitLook.far_mesh(kind)
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, Color(packed, phases[i], 0, 0))
		many.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	return node
