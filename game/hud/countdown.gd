class_name Countdown
extends Control
## The last seconds before a match, large in the middle. Everybody already sees the map.

## The time before that is for slow computers.
const FROM := 5

var _left := 0.0
var _last := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func update(left: float) -> void:
	visible = left > 0.0
	if not visible:
		return
	_left = left
	var number := ceili(left)
	if number != _last and number <= FROM:
		Sounds.play("count")
	_last = number
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(size.x / 2.0, size.y * 0.27)
	var part := _left - floorf(_left)
	# The rest of the second burns down along a broken halo.
	draw_circle(middle, 80.0, Color(Style.SOOT, 0.72))
	draw_arc(middle, 80.0, 0.0, TAU, 96, Color(Style.BRASS, 0.45), 2.0, true)
	draw_arc(middle, 80.0, -PI / 2.0, -PI / 2.0 + TAU * part, 96, Style.EMBER, 5.0, true)
	for i in 12:
		var way := Vector2.from_angle(TAU * i / 12.0)
		draw_line(middle + way * 84.0, middle + way * (93.0 if i % 3 else 102.0), Color(Style.BRASS, 0.8), 2.0, true)
	var heading := tr("The match begins in").to_upper()
	var heading_width := Style.BOLD_FONT.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string_outline(Style.BOLD_FONT, middle + Vector2(-heading_width / 2.0, -112.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(Style.SOOT, 0.9))
	draw_string(Style.BOLD_FONT, middle + Vector2(-heading_width / 2.0, -112.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Style.BONE)
	# Each number strikes: large at first, then it settles.
	var font_size := roundi(92.0 * (1.0 + 0.45 * pow(part, 8.0)))
	var text := str(clampi(ceili(_left), 1, FROM))
	var width := Style.TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(Style.TITLE_FONT, middle + Vector2(-width / 2.0, font_size * 0.33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Style.WHITE_HEAT.lerp(Color.WHITE, pow(part, 6.0)))
