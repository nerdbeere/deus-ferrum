class_name UnitLook
## The mesh of a kind of unit together with the material that moves it.

static var _rigs: Dictionary[int, Rig] = {}
static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _far_meshes: Dictionary[int, ArrayMesh] = {}


static func mesh(kind: int) -> ArrayMesh:
	if kind not in _meshes:
		var rig := _rig(kind)
		_meshes[kind] = rig.commit() if rig else UnitMeshes.build(kind)
	return _meshes[kind]


## The same unit from far away, with fewer faces. Units with joints are few, and have only one mesh.
static func far_mesh(kind: int) -> ArrayMesh:
	if has_joints(kind):
		return mesh(kind)
	if kind not in _far_meshes:
		_far_meshes[kind] = UnitMeshes.build(kind, false)
	return _far_meshes[kind]


## `null` for those that `unit.gdshader` moves: common engines, of which there are thousands.
static func _rig(kind: int) -> Rig:
	if kind not in _rigs:
		_rigs[kind] = UnitMeshes.rig(kind)
	return _rigs[kind]


static func has_joints(kind: int) -> bool:
	return _rig(kind) != null


static func material(kind: int) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	var rig := _rig(kind)
	made.shader = preload("res://game/shaders/rig.gdshader") if rig else preload("res://game/shaders/unit.gdshader")
	if rig:
		rig.dress(made)
	made.set_shader_parameter("team_colors", WorldView.TEAM_COLORS)
	return made
