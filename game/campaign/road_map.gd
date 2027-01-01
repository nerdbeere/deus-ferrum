class_name RoadMap
extends Control
## The Ash Road on the screen of the campaign: where each mission is, and how far Kiln has come.

signal chosen(mission: int)

## Places of `Campaign.PLACES` on the map, as parts of its size.
const AT: Array[Vector2] = [Vector2(0.05, 0.62), Vector2(0.20, 0.42), Vector2(0.35, 0.66), Vector2(0.51, 0.40), Vector2(0.66, 0.64), Vector2(0.80, 0.42), Vector2(0.94, 0.55)]
const REACH := 26.0

## The number of the chosen mission, or `CampaignPage.WALK`.
var mission := 0:
	set(value):
		mission = value
		queue_redraw()
var _hovered := -1


func _ready() -> void:
	mouse_exited.connect(func() -> void: _hover(-1))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _draw() -> void:
	var points := PackedVector2Array()
	for i in AT.size() - 1:
		for k in 12:
			points.append(_spot(i).lerp(_spot(i + 1), k / 12.0) + Vector2(0, sin(k / 12.0 * PI) * (7.0 if i % 2 == 0 else -7.0)))
	points.append(_spot(AT.size() - 1))
	draw_polyline(points, Color(Style.SOOT, 0.75), 11.0, true)
	draw_polyline(points, Color(Style.BONE, 0.55), 3.0, true)
	var here: int = Campaign.WALK.place if mission == CampaignPage.WALK else Campaign.MISSIONS[mission].place
	for i in AT.size():
		_draw_place(i, i == here)


func _draw_place(i: int, is_here: bool) -> void:
	var at := _spot(i)
	var is_known := _mission_at(i) != null
	var color := Style.EMBER if is_here else Style.WHITE_HEAT if i == _hovered else Style.BONE if is_known else Color(Style.BONE, 0.62)
	draw_circle(at, 13.0, Style.SOOT)
	if i == 0:
		# The ember of Lastlight.
		draw_colored_polygon([at + Vector2(0, -15), at + Vector2(7, 0), at + Vector2(0, 11), at + Vector2(-7, 0)], Style.EMBER)
		draw_colored_polygon([at + Vector2(0, -8), at + Vector2(3.5, 0), at + Vector2(0, 6), at + Vector2(-3.5, 0)], Style.WHITE_HEAT)
	elif i == AT.size() - 1:
		# The halo of the dead god, broken.
		draw_arc(at, 11.0, -0.4, TAU - 1.3, 24, color, 2.5, true)
		for k in 7:
			var out := Vector2.from_angle(k * TAU / 8.0)
			draw_line(at + out * 12.0, at + out * 18.0, color, 2.0, true)
	else:
		draw_colored_polygon([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)], color)
	if is_here:
		draw_arc(at, 20.0, 0, TAU, 32, Style.EMBER, 2.0, true)
	var text := tr(Campaign.PLACES[i])
	var width := Style.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var left := clampf(at.x - width * 0.5, 0.0, size.x - width)
	var base := at.y + (43.0 if AT[i].y > 0.5 else -27.0)
	draw_string_outline(Style.BOLD_FONT, Vector2(left, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Style.SOOT)
	draw_string(Style.BOLD_FONT, Vector2(left, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)


func _spot(i: int) -> Vector2:
	return AT[i] * size


## The mission that can be chosen at a place, or null.
func _mission_at(i: int) -> Variant:
	if i == Campaign.WALK.place:
		return CampaignPage.WALK
	for m in Campaign.MISSIONS.size():
		if Campaign.MISSIONS[m].place == i and Campaign.is_open(m):
			return m
	return null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(_under(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var place := _under(event.position)
		if place >= 0:
			Sounds.play("click")
			chosen.emit(_mission_at(place))


func _under(point: Vector2) -> int:
	for i in AT.size():
		if _spot(i).distance_to(point) < REACH and _mission_at(i) != null:
			return i
	return -1


func _hover(place: int) -> void:
	if place != _hovered:
		_hovered = place
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if place >= 0 else Control.CURSOR_ARROW
		queue_redraw()
