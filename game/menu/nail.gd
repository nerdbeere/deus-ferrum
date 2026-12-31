class_name Nail
extends Control
## Marks an entry of the menu. The entry steps aside for the nail while the mouse or the
## keyboard is on it. The nail of the open page is driven in and burns.

signal lit(is_on: bool)

const LENGTH := 36.0
## How far the text steps aside.
const ROOM := 50.0
const FONT_COLORS: Array[String] = ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]

var is_driven := false:
	set(value):
		if value != is_driven:
			is_driven = value
			_move()

var _entry: Button
var _is_lit := false
var _space := StyleBoxEmpty.new()
var _tween: Tween
## From 0 (hidden) to 1 (in front of the text).
var _out := 0.0:
	set(value):
		_out = value
		_space.content_margin_left = ROOM * value
		_show_color()
## From 0 (cold) to 1 (burns).
var _heat := 0.0:
	set(value):
		_heat = value
		_show_color()


## `entry` is from `Style.entry`.
static func add_to(entry: Button) -> Nail:
	var nail := Nail.new()
	nail._entry = entry
	nail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		entry.add_theme_stylebox_override(state, nail._space)
	entry.add_child(nail)
	nail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A button draws itself again after each change of its state, and only then.
	entry.draw.connect(nail._follow)
	return nail


func _follow() -> void:
	var is_on := not _entry.disabled and (_entry.is_hovered() or _entry.has_focus(true))
	if is_on != _is_lit:
		_is_lit = is_on
		_move()
		lit.emit(is_on)


func _move() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_out", 1.0 if _is_lit or is_driven else 0.0, 0.24)
	_tween.tween_property(self, "_heat", 1.0 if is_driven else 0.0, 0.24)


func _show_color() -> void:
	var color := Style.DIM.lerp(Style.WHITE_HEAT, _out).lerp(Style.EMBER, _heat)
	_entry.begin_bulk_theme_override()
	for state in FONT_COLORS:
		_entry.add_theme_color_override(state, color)
	_entry.end_bulk_theme_override()
	queue_redraw()


func _draw() -> void:
	if _out < 0.01:
		return
	var light := Color(Style.BRASS.lerp(Style.EMBER, _heat), 0.2 * _out)
	var none := Color(light, 0.0)
	draw_polygon([Vector2(-46, 3), Vector2(size.x * 0.75, 3), Vector2(size.x * 0.75, size.y - 3), Vector2(-46, size.y - 3)], [light, none, none, light])
	# It comes from the left, and sits deeper when it is driven in.
	var head := Vector2(-22.0 * (1.0 - _out) + 5.0 * _heat, size.y * 0.5 + 2.0)
	var tip := head + Vector2(LENGTH, 0)
	var bright := Color(Style.BONE.lerp(Style.WHITE_HEAT, _heat), _out)
	var dark := Color(Style.BRASS.lerp(Style.EMBER, _heat), _out)
	_draw_half([head, head + Vector2(0, -7), head + Vector2(6, -10), head + Vector2(6, -4.5), tip], bright)
	_draw_half([head, head + Vector2(0, 7), head + Vector2(6, 10), head + Vector2(6, 4.5), tip], dark)


func _draw_half(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)
	# Only lines have smooth edges.
	draw_polyline(points, color, 1.0, true)
