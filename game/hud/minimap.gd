class_name Minimap
extends Control
## The whole map from above. Left-click looks there, right-click sends the selection.

signal looked_at(place: Vector2)
signal ordered(place: Vector2)

const WIDTH := 300.0
const INTERVAL := 0.12

## Corners of what the camera sees, in map coordinates.
var view: PackedVector2Array

var _texture: ImageTexture
var _image_size: Vector2i
var _map_size: Vector2
var _wait := 0.0
var _sleeper := {}
## Places that need attention, with the seconds they still pulse.
var _alarms: Array[Array] = []


static func create(sim: GameSim) -> Minimap:
	var minimap := Minimap.new()
	minimap._map_size = sim.map_size()
	minimap.tooltip_text = "Left-click: look there\nRight-click: send your commander there"
	minimap._image_size = sim.minimap_size()
	minimap.custom_minimum_size = Vector2(WIDTH, roundf(WIDTH * minimap._map_size.y / minimap._map_size.x))
	return minimap


func update(sim: GameSim, delta: float) -> void:
	for alarm in _alarms:
		alarm[1] -= delta
	_alarms = _alarms.filter(func(alarm: Array) -> bool: return alarm[1] > 0.0)
	_wait -= delta
	if _wait <= 0.0:
		_wait = INTERVAL
		var image := Image.create_from_data(_image_size.x, _image_size.y, false, Image.FORMAT_RGB8, sim.minimap())
		if _texture:
			_texture.update(image)
		else:
			_texture = ImageTexture.create_from_image(image)
	_sleeper = sim.sleeper()
	queue_redraw()


func alarm(place: Vector2) -> void:
	_alarms.append([place, 4.0])


func _gui_input(event: InputEvent) -> void:
	var is_drag: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if event is InputEventMouseButton and event.pressed or is_drag:
		var place: Vector2 = (event.position / size).clamp(Vector2.ZERO, Vector2.ONE) * _map_size
		if is_drag or event.button_index == MOUSE_BUTTON_LEFT:
			looked_at.emit(place)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			ordered.emit(place)
		accept_event()


func _draw() -> void:
	if _texture:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)
	var scale_ := size / _map_size
	if view.size() == 4:
		var corners: PackedVector2Array
		for corner in view:
			corners.append((corner * scale_).clamp(Vector2.ONE, size - Vector2.ONE))
		corners.append(corners[0])
		draw_polyline(corners, Color(Style.BONE, 0.85), 1.2)
	if not _sleeper.is_empty():
		# A skull would be too small: a diamond, bright once it can be woken.
		var at: Vector2 = _sleeper.place * scale_
		var is_awake: bool = _sleeper.wait <= 0.0
		var color := Style.WHITE_HEAT if is_awake else Color(Style.BONE, 0.45)
		draw_colored_polygon([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)], Style.SOOT)
		draw_colored_polygon([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)], color)
		if _sleeper.claim > 0.0:
			draw_arc(at, 9.0, -PI / 2.0, -PI / 2.0 + TAU * _sleeper.claim, 24, WorldView.TEAM_COLORS[_sleeper.side], 3.0)
	for alarm_: Array in _alarms:
		var pulse := fmod(alarm_[1], 0.8) / 0.8
		draw_arc(alarm_[0] * scale_, 4.0 + 16.0 * pulse, 0, TAU, 20, Color(Style.EMBER, 1.0 - pulse * 0.6), 2.0)
