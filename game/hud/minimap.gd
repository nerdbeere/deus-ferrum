class_name Minimap
extends Control
## The whole map from above. Left-click looks there, right-click sends the selection.

signal looked_at(place: Vector2)
signal ordered(place: Vector2)

const WIDTH := 300.0
const INTERVAL := 0.12
## The same as the own units have in the picture of the map.
const OWN := Color8(45, 215, 195)
## A ring falls onto its place, and then waves go out from there. Seconds.
const FALL := 0.45
const WAVE := 0.85
const ALARM_SECONDS := 4.0

## Corners of what the camera sees, in map coordinates.
var view: PackedVector2Array:
	set(value):
		if value != view:
			view = value
			queue_redraw()

var _texture: ImageTexture
var _image_size: Vector2i
var _map_size: Vector2
var _wait := 0.0
var _sleeper := {}
## Where the own commander is, in pixels, or INF while it is dead.
var _own := Vector2.INF
## Places that need attention: place, seconds since then, how long, and the color.
var _alarms: Array[Array] = []


static func create(sim: GameSim) -> Minimap:
	var minimap := Minimap.new()
	minimap._map_size = sim.map_size()
	minimap.tooltip_text = "Left-click: look there\nRight-click: send your commander there"
	minimap._image_size = sim.minimap_size()
	minimap.custom_minimum_size = Vector2(WIDTH, roundf(WIDTH * minimap._map_size.y / minimap._map_size.x))
	minimap.clip_contents = true
	return minimap


func update(sim: GameSim, delta: float) -> void:
	if not _alarms.is_empty():
		for alarm in _alarms:
			alarm[1] += delta
		_alarms = _alarms.filter(func(alarm: Array) -> bool: return alarm[1] < alarm[2])
		queue_redraw()
	_follow_commander(sim)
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
	_alarms.append([place, 0.0, ALARM_SECONDS, Style.EMBER])


## Shows where the own commander is, if it lives.
func find_commander() -> void:
	if _own != Vector2.INF:
		_alarms.append([_own * _map_size / size, 0.0, FALL + WAVE, Style.BONE])


func _follow_commander(sim: GameSim) -> void:
	var id := sim.commander()
	if id < 0:
		_own = Vector2.INF
		return
	var at := sim.unit_position(id, 1.0)
	var place := Vector2(at.x, at.z) * size / _map_size
	var has_risen := _own == Vector2.INF
	# Less than half a pixel is not visible.
	if has_risen or place.distance_squared_to(_own) > 0.25:
		_own = place
		queue_redraw()
	if has_risen:
		find_commander()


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
		_draw_view(scale_)
	if not _sleeper.is_empty():
		# A skull would be too small: a diamond, bright once it can be woken.
		var at: Vector2 = _sleeper.place * scale_
		var is_awake: bool = _sleeper.wait <= 0.0
		var color := Style.WHITE_HEAT if is_awake else Color(Style.BONE, 0.45)
		draw_colored_polygon([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)], Style.SOOT)
		draw_colored_polygon([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)], color)
		if _sleeper.claim > 0.0:
			draw_arc(at, 9.0, -PI / 2.0, -PI / 2.0 + TAU * _sleeper.claim, 24, WorldView.TEAM_COLORS[_sleeper.side], 3.0)
	if _own != Vector2.INF:
		draw_circle(_own, 8.0, Color(Style.SOOT, 0.85), true, -1.0, true)
		draw_circle(_own, 6.5, Color.WHITE, true, -1.0, true)
		draw_circle(_own, 4.0, OWN.darkened(0.2), true, -1.0, true)
	for alarm_: Array in _alarms:
		_draw_alarm(alarm_[0] * scale_, alarm_[1], alarm_[3])


## What the camera sees is brighter, with a frame.
func _draw_view(scale_: Vector2) -> void:
	var corners: PackedVector2Array
	for corner in view:
		corners.append(corner * scale_)
	var b := size - Vector2.ONE
	for part in Geometry2D.intersect_polygons(corners, [Vector2.ONE, Vector2(b.x, 1), b, Vector2(1, b.y)]):
		draw_colored_polygon(part, Color(Style.BONE, 0.1))
		part.append(part[0])
		draw_polyline(part, Color(Style.SOOT, 0.7), 3.5)
		draw_polyline(part, Style.BONE, 1.5)


func _draw_alarm(at: Vector2, age: float, color: Color) -> void:
	if age < FALL:
		var way := pow(1.0 - age / FALL, 2.0)
		draw_arc(at, 9.0 + 70.0 * way, 0, TAU, 40, Color(color, 1.0 - way * 0.7), 2.5, true)
		return
	var part := fmod(age - FALL, WAVE) / WAVE
	draw_arc(at, 9.0 + 19.0 * part, 0, TAU, 28, Color(color, 1.0 - part), 2.5, true)
