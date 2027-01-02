extends SceneTree
## Makes the models of the saints from tools/saints, and the noise in their surfaces:
##   godot --path . --windowed --script tools/make_saints.gd [-- kiln toll ...]
## Not with --headless: without a graphics card, Godot cannot save the noise.
## Run it after each change there or in `Rig`. The game only loads the results, because these models
## have so many faces that building them at the start would take more than a second.

const SAINTS: Array[String] = ["kiln", "shrike", "paragon", "barrow", "tempest", "toll", "brood"]
const FOLDER := "res://game/units/saints/"
const NOISE := "res://game/shaders/noise.res"
## `base.gdshaderinc` has the same number.
const SIZE := 32


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if not FileAccess.file_exists(NOISE):
		_save(_noise(), NOISE)
	var words := OS.get_cmdline_user_args()
	for saint in SAINTS:
		if words.size() > 0 and saint not in words:
			continue
		var rig: Rig = load("res://tools/saints/%s.gd" % saint).rig()
		var mesh := _without_colors(rig.commit())
		var material := ShaderMaterial.new()
		material.shader = load("res://game/shaders/saints/%s.gdshader" % saint)
		rig.dress(material)
		material.set_shader_parameter("noise_map", load(NOISE))
		_save(mesh, FOLDER + saint + "_mesh.res")
		_save(_shadow(mesh), FOLDER + saint + "_shadow.res")
		_save(material, FOLDER + saint + "_look.res")
		print("%s: %d triangles, %d vertices" % [saint, mesh.surface_get_array_index_len(0) / 3, mesh.surface_get_array_len(0)])
	quit()


## Colors come from the instance. Without white ones in the mesh, there is less to read.
func _without_colors(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	arrays[Mesh.ARRAY_COLOR] = null
	var custom := 0
	if arrays[Mesh.ARRAY_CUSTOM0] != null:
		custom = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, custom)
	return made


## The same shape for the shadow. Flat faces need an own corner for each face. A shadow has no light on
## it, so neighbors can share their corners, and only a quarter of them is left.
func _shadow(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var parts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var hangs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		# The paint does not matter, only the joint does.
		tool.set_uv(Vector2(parts[i].x, 0))
		tool.set_uv2(hangs[i])
		tool.add_vertex(points[i])
	tool.index()
	tool.optimize_indices_for_cache()
	return tool.commit()


func _noise() -> ImageTexture3D:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var slices: Array[Image] = []
	for z in SIZE:
		var data := PackedByteArray()
		for i in SIZE * SIZE:
			data.append(random.randi_range(0, 255))
		slices.append(Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, data))
	var texture := ImageTexture3D.new()
	texture.create(Image.FORMAT_R8, SIZE, SIZE, SIZE, false, slices)
	return texture


func _save(what: Resource, path: String) -> void:
	var problem := ResourceSaver.save(what, path, ResourceSaver.FLAG_COMPRESS)
	assert(problem == OK, "Could not save " + path)
