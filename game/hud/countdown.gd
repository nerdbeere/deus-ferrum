class_name Countdown
extends Control
## The last seconds before a match, large in the middle. Everybody already sees the map.

## The time before that is for slow computers.
const FROM := 5
const RADIUS := 92.0
const FONT_SIZE := 124
const SPIKES := 12
## Seconds that a number falls until it strikes, and that the glow of the blow lasts.
const FALL := 0.13
const GLOW := 0.35
## Seconds that the halo takes to burst at the end.
const BURST := 0.6

var _left := 0.0
var _last := 0
## How far the halo has burst, from 0 to 1.
var _burst := 0.0:
	set(value):
		_burst = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()


func update(left: float) -> void:
	if left <= 0.0:
		if _last > 0:
			_last = 0
			var tween := create_tween()
			tween.tween_property(self, "_burst", 1.0, BURST)
			tween.tween_callback(hide)
		return
	show()
	_left = left
	var number := ceili(left)
	if number != _last and number <= FROM:
		Sounds.play("count")
	_last = number
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(size.x / 2.0, size.y * 0.3)
	if _last == 0:
		_draw_burst(middle)
		return
	var is_waiting := _left > FROM
	var age := 1.0 if is_waiting else ceilf(_left) - _left
	var glow := clampf(1.0 - (age - FALL) / GLOW, 0.0, 1.0) if age > FALL else 0.0
	# The rest of the second burns down along a broken halo.
	_draw_plate(middle, glow)
	draw_arc(middle, RADIUS, 0.0, TAU, 96, Color(Style.BRASS, 0.5), 2.0, true)
	draw_arc(middle, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * (1.0 if is_waiting else 1.0 - age), 96, Style.EMBER, 6.0, true)
	for i in SPIKES:
		_draw_spike(middle, i, RADIUS + 5.0 + 8.0 * glow, Color(Style.BRASS.lerp(Style.WHITE_HEAT, glow), 0.9))
	var heading := tr("The match begins in").to_upper()
	var at := middle + Vector2(-Style.BOLD_FONT.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2.0, -RADIUS - 32.0)
	draw_string_outline(Style.BOLD_FONT, at, heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 8, Color(Style.SOOT, 0.9))
	draw_string(Style.BOLD_FONT, at, heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Style.BONE)
	# Each number falls from above, and it strikes.
	var fallen := pow(minf(age / FALL, 1.0), 3.0)
	var text := str(clampi(ceili(_left), 1, FROM))
	var width := Style.TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_set_transform(middle, 0.0, Vector2.ONE * lerpf(2.3, 1.0, fallen))
	draw_string(Style.TITLE_FONT, Vector2(-width / 2.0, FONT_SIZE * 0.33), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(Style.WHITE_HEAT.lerp(Color.WHITE, glow), fallen))


## Cracked iron. Each blow makes the embers in its cracks glow.
func _draw_plate(middle: Vector2, glow: float) -> void:
	var rim: PackedVector2Array = []
	var places: PackedVector2Array = []
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		rim.append(middle + way * RADIUS)
		places.append(Vector2(0.44, 0.58) + way * 0.16)
	draw_colored_polygon(rim, Color(Style.IRON, 0.92), places, IronBox.SURFACE)
	draw_colored_polygon(rim, Color(1, 1, 1, 0.25 + 0.75 * glow), places, IronBox.EMBERS)


## The halo breaks, and its pieces fly over the map.
func _draw_burst(middle: Vector2) -> void:
	var reach := 1.0 - pow(1.0 - _burst, 3.0)
	var left := pow(1.0 - _burst, 2.0)
	draw_circle(middle, RADIUS * (1.0 + 0.5 * reach), Color(Style.WHITE_HEAT, 0.45 * pow(1.0 - _burst, 5.0)), true, -1.0, true)
	draw_arc(middle, RADIUS * (1.0 + 2.4 * reach), 0.0, TAU, 96, Color(Style.EMBER, 0.8 * left), 2.0 + 12.0 * left, true)
	for i in SPIKES:
		var way := Vector2.from_angle(TAU * i / SPIKES) * RADIUS * 3.2 * reach
		var turn := TAU * (i + 0.5) / SPIKES
		draw_arc(middle + way * 0.7, RADIUS, turn - 0.2, turn + 0.2, 6, Color(Style.WHITE_HEAT, left), 5.0, true)
		_draw_spike(middle + way, i, RADIUS + 5.0, Color(Style.WHITE_HEAT, left))


func _draw_spike(middle: Vector2, i: int, from: float, color: Color) -> void:
	var way := Vector2.from_angle(TAU * i / SPIKES)
	var side := way.orthogonal() * 5.0
	draw_colored_polygon([middle + way * from - side, middle + way * (from + (10.0 if i % 3 else 22.0)), middle + way * from + side], color)
