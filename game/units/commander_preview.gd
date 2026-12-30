extends Node3D
## Shows the commander models side by side. Run this scene on its own (F6).

const WALK_SPEED := 9.0
const SPACING := 7.0
const ALL_DISTANCE := 48.0
const ONE_DISTANCE := 17.0

var _walks := true
var _team := 0
var _is_charged := true
var _phase := 0.0
var _yaw := 0.0
var _pitch := -0.3
var _distance := ALL_DISTANCE
var _focus := 0.0
var _commanders: Array[MultiMesh] = []

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	get_window().mode = Window.MODE_WINDOWED
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/unit.gdshader")
	material.set_shader_parameter("team_colors", WorldView.TEAM_COLORS)
	var meshes: Dictionary[String, ArrayMesh] = {
		"Kiln": KilnMesh.build(),
		"Shrike": ShrikeMesh.build(),
		"Paragon": ParagonMesh.build(),
		"Barrow": BarrowMesh.build(),
		"Tempest": TempestMesh.build(),
		"Toll": TollMesh.build(),
		"Brood": BroodMesh.build(),
		"Drone": BroodMesh.drone(),
	}
	for title in meshes:
		_add(title, meshes[title], _place(_commanders.size(), meshes.size()), material)


func _process(delta: float) -> void:
	if _walks:
		_phase = fmod(_phase + WALK_SPEED * delta, TAU)
	# See `unit.gdshader` for the packing: team, full size, walk amount, heat.
	var packed := _team | 15 << 5 | (31 if _walks else 0) << 9 | (31 if _is_charged else 0) << 14
	for commander in _commanders:
		commander.set_instance_color(0, Color(packed, _phase, 0, 0))
	_camera.basis = Basis.from_euler(Vector3(_pitch, _yaw, 0))
	_camera.position = Vector3(_focus, 2.8, 0) + _camera.basis.z * _distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch - event.relative.y * 0.008, -1.5, 0.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance / 1.1, 6.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(_distance * 1.1, 80.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		var number: int = event.keycode - KEY_1
		if event.keycode == KEY_SPACE:
			_walks = not _walks
		elif event.keycode == KEY_T:
			_team = 1 - _team
		elif event.keycode == KEY_C:
			_is_charged = not _is_charged
		elif event.keycode == KEY_0:
			_focus = 0.0
			_distance = ALL_DISTANCE
		elif number >= 0 and number < _commanders.size():
			_focus = _place(number, _commanders.size()).x
			_distance = ONE_DISTANCE


func _place(index: int, count: int) -> Vector3:
	return Vector3((index - (count - 1) * 0.5) * SPACING, 0, 0)


func _add(title: String, mesh: ArrayMesh, place: Vector3, material: ShaderMaterial) -> void:
	var commander := MultiMesh.new()
	commander.transform_format = MultiMesh.TRANSFORM_3D
	commander.use_colors = true
	commander.use_custom_data = true
	commander.mesh = mesh
	commander.instance_count = 1
	# The models face +X; turn them towards the camera.
	commander.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(-65)), place))
	commander.set_instance_custom_data(0, Color(0, 0, 0, 0))
	_commanders.append(commander)
	var node := MultiMeshInstance3D.new()
	node.multimesh = commander
	node.material_override = material
	add_child(node)

	var label := Label3D.new()
	label.text = "%d  %s" % [_commanders.size(), title]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.02
	label.position = place + Vector3(0, 0.7, 4)
	add_child(label)
