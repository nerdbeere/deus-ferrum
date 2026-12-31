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
	var iron := Style.box(Color("131216", 0.94), Color(Style.BRASS, 0.9), 2, int(CUT))
	iron.corner_detail = 1
	iron.set_content_margin_all(margin)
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
		var a := Vector2.ONE
		var b := size - Vector2.ONE
		var frame: PackedVector2Array = [
			Vector2(a.x + CUT, a.y), Vector2(b.x - CUT, a.y), Vector2(b.x, a.y + CUT), Vector2(b.x, b.y - CUT),
			Vector2(b.x - CUT, b.y), Vector2(a.x + CUT, b.y), Vector2(a.x, b.y - CUT), Vector2(a.x, a.y + CUT), Vector2(a.x + CUT, a.y),
		]
		draw_polyline(frame, Color(_heat_color, _heat * 0.25), 8.0, true)
		draw_polyline(frame, Color(_heat_color, _heat), 2.5, true)
