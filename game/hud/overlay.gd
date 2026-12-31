class_name Overlay
extends Control
## Covers the match: the menu during it, and the result at its end.

signal closed
signal ended
signal left
## Try the mission again.
signal retried

var _is_host := false
var _column := VBoxContainer.new()
var _settings: PanelContainer


static func create_menu(is_host: bool) -> Overlay:
	var overlay := Overlay.new()
	overlay._is_host = is_host
	overlay._build(Color(Style.SOOT, 0.72))
	overlay._add_title("Halt", Style.BONE, "The match goes on.")
	overlay._add_entry("Fight on", overlay.closed.emit)
	overlay._add_entry("Settings", overlay._toggle_settings)
	overlay._add_entry("Keybindings", overlay.show_keybindings)
	overlay._add_exits()
	return overlay


## The menu of a level that waits for the player.
static func create_pause() -> Overlay:
	var overlay := Overlay.new()
	overlay._build(Color(Style.SOOT, 0.72))
	overlay._add_title("Halt", Style.BONE, "The fire waits for you.")
	overlay._add_entry("Walk on", overlay.closed.emit)
	overlay._add_entry("Settings", overlay._toggle_settings)
	overlay._add_exits()
	return overlay


## `table` is shown below the facts, if there is one.
static func create_result(is_host: bool, has_won: bool, facts: Array, table: Control) -> Overlay:
	var overlay := Overlay.new()
	overlay._is_host = is_host
	overlay._build(Color(Style.SOOT, 0.35), Color("5a1c0a") if has_won else Style.SOOT)
	if has_won:
		overlay._add_title("Victory", Style.WHITE_HEAT, "The flame is yours.", 80)
	else:
		overlay._add_title("Defeat", Style.DIM, "Nothing is forgiven.", 80)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 46)
	overlay._column.add_child(row)
	for fact: Array in facts:
		var column := VBoxContainer.new()
		var value := Style.label(fact[1], 30, Style.WHITE_HEAT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(value)
		var what := Style.heading(fact[0])
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(what)
		row.add_child(column)
	if table:
		overlay._add_space(8)
		if table.get_parent():
			table.get_parent().remove_child(table)
		table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		table.show()
		overlay._column.add_child(table)
	overlay._add_space(12)
	overlay._add_entry("Look at the battlefield", overlay.closed.emit)
	overlay._add_exits()
	overlay.modulate.a = 0.0
	overlay.ready.connect(func() -> void:
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 1.4)
	)
	return overlay


## The end of a mission of the campaign.
static func create_mission_result(has_won: bool, title: String, text: String) -> Overlay:
	var overlay := Overlay.new()
	overlay._build(Color(Style.SOOT, 0.35), Color("5a1c0a") if has_won else Style.SOOT)
	overlay._add_title(title, Style.WHITE_HEAT if has_won else Style.DIM, text, 80)
	if has_won:
		overlay._add_entry("Continue", overlay.left.emit)
	else:
		overlay._add_entry("Try again", overlay.retried.emit)
		overlay._add_entry("Leave", overlay.left.emit)
	overlay.modulate.a = 0.0
	overlay.ready.connect(func() -> void:
		overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 1.4)
	)
	return overlay


func _build(edge: Color, middle := Color.TRANSPARENT) -> void:
	theme = Style.theme()
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = [Color(middle, 0.92) if middle.a > 0.0 else edge, Color(Style.SOOT, 0.94) if middle.a > 0.0 else edge]
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.42)
	texture.fill_to = Vector2(1.0, 0.9)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column.add_theme_constant_override("separation", 4)
	center.add_child(_column)


func _add_title(title: String, color: Color, text: String, size_ := 60) -> void:
	for label: Label in [Style.title(title, size_, color), Style.label(text, 20, Color(Style.BONE, 0.75))]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(label)
	_add_space(14)


func _add_space(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size = Vector2(0, height)
	_column.add_child(space)


func _add_entry(text: String, action: Callable) -> void:
	var entry := Style.entry(text, 34, action)
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(entry)


func _add_exits() -> void:
	if _is_host:
		_add_entry("End the match for all", ended.emit)
	_add_entry("Leave", left.emit)


## Escape closes the settings first.
func go_back() -> void:
	if _settings:
		_toggle_settings()
	else:
		closed.emit()


func close_settings() -> void:
	if _settings:
		_toggle_settings()


func show_keybindings() -> void:
	if not _settings:
		_toggle_settings(SettingsPage.KEYBINDINGS)


func _toggle_settings(tab := 0) -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
		_column.show()
		return
	_column.hide()
	_settings = PanelContainer.new()
	_settings.add_theme_stylebox_override("panel", Style.panel(20))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_settings.add_child(column)
	column.add_child(Style.title("Settings", 38))
	var page := SettingsPage.new()
	column.add_child(page)
	column.add_child(Style.button("Back", _toggle_settings))
	add_child(_settings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_settings.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_settings.grow_vertical = Control.GROW_DIRECTION_BOTH
	page.open(tab)
