class_name Plate
extends PanelContainer
## A riveted plate of iron: the background of everything on the screen during a match.


static func create(margin := 12.0) -> Plate:
	var plate := Plate.new()
	plate.theme = Style.theme()
	var iron := Style.box(Color("131216", 0.94), Color(Style.BRASS, 0.9), 2, 9)
	iron.corner_detail = 1
	iron.set_content_margin_all(margin)
	iron.shadow_color = Color(0, 0, 0, 0.35)
	iron.shadow_size = 5
	plate.add_theme_stylebox_override("panel", iron)
	return plate


func _draw() -> void:
	for corner: Vector2 in [Vector2(8, 8), Vector2(size.x - 8, 8), Vector2(8, size.y - 8), size - Vector2(8, 8)]:
		draw_circle(corner, 2.6, Style.SOOT)
		draw_circle(corner, 1.8, Color(Style.BRASS, 0.9))
