class_name Announcer
extends VBoxContainer
## Important news at the top of the screen, one after the other.

const SHOWN := 3.0

var _queue: Array[Array] = []
var _panel := PanelContainer.new()
var _title := Style.title("", 34)
var _text := Style.label("", 17, Color(Style.BONE, 0.85))
var _is_busy := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_BEGIN
	_panel.theme = Style.theme()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := Style.panel(10)
	box.content_margin_left = 34
	box.content_margin_right = 34
	_panel.add_theme_stylebox_override("panel", box)
	_panel.modulate.a = 0.0
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_panel.add_child(column)
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)


func announce(title: String, text: String, sound: String, color := Style.BONE) -> void:
	# In a hurry, older news lose their turn.
	if _queue.size() >= 2:
		_queue.pop_front()
	_queue.append([title, text, sound, color])
	if not _is_busy:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_is_busy = false
		return
	_is_busy = true
	var next: Array = _queue.pop_front()
	_title.text = next[0]
	_title.add_theme_color_override("font_color", next[3])
	_text.text = next[1]
	_text.visible = next[1] != ""
	if next[2] != "":
		Sounds.play(next[2])
	_panel.reset_size()
	var tween := create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.25)
	tween.tween_interval(SHOWN if _queue.is_empty() else SHOWN * 0.6)
	tween.tween_property(_panel, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_show_next)
