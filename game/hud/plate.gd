class_name Plate
extends PanelContainer
## A riveted plate of iron: the background of everything on the screen during a match.

const CUT := 9.0
const FLARE := 0.8

var _heat := 0.0
var _heat_color: Color
var _tween: Tween


static func create(margin := 14.0) -> Plate:
	var plate := Plate.new()
	plate.theme = Style.theme()
	var iron := Style.panel(margin)
	iron.bg_color.a = 0.95
	iron.cut = CUT
	iron.set_border_width_all(2)
	iron.shadow_color = Color(0, 0, 0, 0.35)
	iron.shadow_size = 5
	plate.add_theme_stylebox_override("panel", iron)
	return plate


## Its frame glows for a moment: something on it is new.
func flare(color: Color) -> void:
	_heat_color = color
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(value: float) -> void:
		_heat = value
		queue_redraw()
	, 1.0, 0.0, FLARE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	for corner: Vector2 in [Vector2(8, 8), Vector2(size.x - 8, 8), Vector2(8, size.y - 8), size - Vector2(8, 8)]:
		draw_circle(corner, 2.6, Style.SOOT)
		draw_circle(corner, 1.8, Color(Style.BRASS, 0.9))
	if _heat > 0.0:
		var frame := IronBox.outline(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), CUT)
		frame.append(frame[0])
		draw_polyline(frame, Color(_heat_color, _heat * 0.25), 8.0, true)
		draw_polyline(frame, Color(_heat_color, _heat), 2.5, true)
