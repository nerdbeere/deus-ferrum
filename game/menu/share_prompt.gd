class_name SharePrompt
extends Control
## Asks once whether our server may save how well the game runs. Nothing is shared before the
## player agrees, and both answers look the same. What is in the data: `Performance` in
## `rust/net/src/protocol.rs`.

signal answered

const WIDTH := 640.0
const PRIVACY := "https://deusferrum.dev/privacy.html"
const PRIVACY_GERMAN := "https://deusferrum.dev/de/privacy.html"

var _plate := PanelContainer.new()
var _no := Style.button("No, thanks", _answer.bind(false))
var _yes := Style.button("Share", _answer.bind(true))
var _more := Style.button("Read more on the website", _read_more)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(Style.SOOT, 0.7)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.add_theme_stylebox_override("panel", Style.panel(28))
	add_child(_plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_plate.add_child(column)
	column.add_child(Style.title("Will you help to make the game faster?", 40))
	_add_text(column, "Our server can save how well your online matches run. Thus we find out why the game is slow for some players.")
	_add_part(column, "What we save", "Times of the pictures, ping and stalls. Processor, graphics card, memory and system. Your picture settings. Map, mode, size and length of the match.")
	_add_part(column, "What we do not save", "Your name, your IP address, or anything else that says who you are.")
	_add_text(column, "We delete the data after 90 days. You can change your answer in the settings at any time.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_more.flat = true
	row.add_child(_more)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	for button: Button in [_no, _yes]:
		button.custom_minimum_size = Vector2(150, 46)
		button.add_theme_font_size_override("font_size", 20)
		row.add_child(button)
	# The menu behind it must not get the focus.
	var buttons: Array[Button] = [_more, _no, _yes]
	for i in buttons.size():
		var next := buttons[i].get_path_to(buttons[(i + 1) % buttons.size()])
		var previous := buttons[i].get_path_to(buttons[i - 1])
		buttons[i].focus_next = next
		buttons[i].focus_neighbor_right = next
		buttons[i].focus_neighbor_bottom = next
		buttons[i].focus_previous = previous
		buttons[i].focus_neighbor_left = previous
		buttons[i].focus_neighbor_top = previous
	_plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	Motion.enter(shade, Vector2.ZERO, 0.2)
	Motion.enter(_plate, Motion.FROM_BELOW, 0.3)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_answer(false)
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
		_no.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _add_text(column: Control, text: String) -> void:
	var label := Style.label(text, 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0)
	column.add_child(label)


func _add_part(column: Control, title: String, text: String) -> void:
	var part := VBoxContainer.new()
	part.add_theme_constant_override("separation", 2)
	part.add_child(Style.heading(title))
	_add_text(part, text)
	column.add_child(part)


func _read_more() -> void:
	OS.shell_open(PRIVACY_GERMAN if TranslationServer.get_locale().begins_with("de") else PRIVACY)


func _answer(is_shared: bool) -> void:
	Settings.write("online/was_asked_to_share", true)
	Settings.write("online/share_performance", is_shared)
	# The menu gets the input at once.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_unhandled_key_input(false)
	for button: Button in [_more, _no, _yes]:
		button.release_focus()
		button.disabled = true
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	answered.emit()
	Motion.leave(self, Vector2.ZERO).finished.connect(queue_free)
