class_name GameList
extends ScrollContainer
## The list of games, or a text if there are no games.

var _rows := VBoxContainer.new()


func _init() -> void:
	custom_minimum_size = Vector2(0, 230)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	add_child(_rows)


func clear() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()


func say(text: String) -> void:
	var label := Style.label(text, 17, Color(Style.BONE, 0.6))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_child(label)


## `end` is on the right side: the button to join, or the reason why nobody can join.
func add_game(parts: Array[Control], end: Control, is_dim := false) -> void:
	var panel := PanelContainer.new()
	var box := Style.box(Color(Style.IRON, 0.55), Color(Style.BRASS, 0.35), 1, 6)
	box.corner_detail = 1
	box.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	for part in parts:
		row.add_child(part)
	end.custom_minimum_size = Vector2(110, 0)
	end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if end is Label:
		end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(end)
	if is_dim:
		panel.modulate.a = 0.7
	_rows.add_child(panel)


## Two lines of text, the second one may be empty.
static func texts(first: Label, second: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(first)
	if second != "":
		column.add_child(Style.label(second, 15, Color(Style.BONE, 0.6)))
	return column


## The name of the host takes all the space that is left.
static func host(name: String, second: String) -> VBoxContainer:
	var column := texts(Style.name(name, 20), second)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column
