class_name StrengthBar
extends Control
## Five blocks for a strength. From one commander to the next they slide to the new value, so
## one sees who is better.

const BLOCKS := 5
const GAP := 5.0

var _value := 0
var _shown := 0.0
var _tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(0, 20)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `from_empty` for the first commander.
func display(value: int, from_empty: bool) -> void:
	_value = value
	if from_empty:
		_shown = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_show_part, _shown, float(value), Motion.LONG).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _show_part(blocks: float) -> void:
	_shown = blocks
	queue_redraw()


func _draw() -> void:
	var width := (size.x + GAP) / BLOCKS - GAP
	# Only the highest value burns.
	var color := Style.EMBER if _value == BLOCKS else Style.BRASS.lightened(0.2)
	for i in BLOCKS:
		var block := Rect2(i * (width + GAP), 6, width, 9)
		draw_rect(block, Color(Style.IRON, 0.9))
		block.size.x *= clampf(_shown - i, 0.0, 1.0)
		draw_rect(block, color)
		if block.size.x > 2.0:
			# Light from above, as on all iron.
			draw_rect(Rect2(block.position, Vector2(block.size.x, 2)), Color(1, 1, 1, 0.22))
			draw_rect(Rect2(block.position + Vector2(0, 7), Vector2(block.size.x, 2)), Color(0, 0, 0, 0.3))
