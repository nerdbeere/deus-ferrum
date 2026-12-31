class_name NamePrompt
extends Control
## Asks for the name of the player at the first start. Covers the menu until there is one.

## The server cuts off the rest.
const MAX_LENGTH := 20

var _name := field()
var _confirm := Style.button("Continue", _finish)


## A name can only be changed to another one, never removed.
static func field() -> LineEdit:
	var result := LineEdit.new()
	result.max_length = MAX_LENGTH
	return result


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(Style.SOOT, 0.8)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(28))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(Style.title("Who goes to war?", 44))
	column.add_child(Style.label("Other players see this name. You can change it in the settings.", 17, Color(Style.BONE, 0.75)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_name.placeholder_text = "Your name"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size = Vector2(0, 44)
	_name.add_theme_font_size_override("font_size", 22)
	_name.text_changed.connect(func(text: String) -> void: _confirm.disabled = text.strip_edges() == "")
	_name.text_submitted.connect(func(_text: String) -> void: _finish())
	row.add_child(_name)
	_confirm.custom_minimum_size = Vector2(130, 44)
	_confirm.disabled = true
	row.add_child(_confirm)
	# The menu behind it must not get the focus.
	for pair: Array in [[_name, _confirm], [_confirm, _name]]:
		pair[0].focus_next = pair[0].get_path_to(pair[1])
		pair[0].focus_previous = pair[0].focus_next
	# Enter and Escape end the editing, but there is nothing else to do here.
	_name.editing_toggled.connect(func(_on: bool) -> void: _keep_editing.call_deferred())
	_name.edit()


func _keep_editing() -> void:
	if _name.has_focus() and not _name.is_editing():
		_name.edit()


func _finish() -> void:
	var text := _name.text.strip_edges()
	if text != "":
		Settings.write("player/name", text)
		queue_free()
