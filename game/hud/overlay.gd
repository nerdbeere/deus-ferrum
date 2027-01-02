class_name Overlay
extends Control
## Covers the match: the menu during it, and the result at its end.
##
## The result is a stage: first one still sees the battlefield, then the title strikes, then
## it rises and the numbers arrive below it. Its entries work from the first moment, and any
## click or key shows everything at once.

signal closed
signal paused
signal ended
signal left
## Try the mission again.
signal retried

## Seconds that the menu takes to open.
const OPENING := 0.14
## Seconds of the stage. The title falls, and it lands with the second blow of the sound
## `victory`. The second bell of `defeat` puts the fire out. Then the title makes room, and the
## numbers arrive below it.
const STRIKE := 0.64
const LANDING := 0.9
const OUT := 1.6
const RISE := 2.0
const FACTS := 2.25
const TABLE := 2.35
const COUNTING := 1.2
## Milliseconds. Clicks before that were still meant for the battle.
const LAST_ORDERS := 500
## How much larger the title is while nothing is below it.
const ALONE := 1.45
const EMBLEM := 134.0
const TITLE_SIZE := 92
const COLD := Color(0.3, 0.27, 0.29)

var _is_host := false
## Takes everybody back to the lobby. Only the host sees it.
var _end: Button
## Everything except the settings.
var _front: Container
var _column := VBoxContainer.new()
var _entries: BoxContainer
var _settings: PanelContainer
var _has_won := false
var _is_alone := false
var _shade: TextureRect
var _embers: CPUParticles2D
var _header := VBoxContainer.new()
## The emblem in front of its fire.
var _furnace := Control.new()
var _glow: TextureRect
var _emblem := TextureRect.new()
var _title: Label
var _rule: Rule
var _text: Label
var _facts := HBoxContainer.new()
var _table: Statistics
## The stage still runs, with all these movements since then.
var _is_staged := false
var _moves: Array[Tween] = []
var _began := 0
## The interface of the match, which is away while the result is visible.
var _interface: CanvasLayer
var _return: Button
var _fade: Tween


static func create_menu(is_host: bool) -> Overlay:
	var overlay := Overlay.new()
	overlay._is_host = is_host
	overlay._build_menu("Halt", "The match goes on.")
	overlay._add_entry("Fight on", overlay.closed.emit)
	overlay._add_entry("Pause", overlay.paused.emit)
	overlay._add_entry("Settings", overlay._toggle_settings)
	overlay._add_entry("Keybindings", overlay.show_keybindings)
	overlay._entries.add_child(Rule.create(240))
	overlay._add_exits("End the match for all")
	return overlay


## The menu of a level that waits for the player.
static func create_pause() -> Overlay:
	var overlay := Overlay.new()
	overlay._build_menu("Halt", "The fire waits for you.")
	overlay._add_entry("Walk on", overlay.closed.emit)
	overlay._add_entry("Settings", overlay._toggle_settings)
	overlay._add_entry("Leave", overlay.left.emit)
	return overlay


## `facts` are titles and values. `table` is shown below them, if there is one.
static func create_result(is_host: bool, has_won: bool, facts: Array, table: Statistics) -> Overlay:
	var overlay := Overlay.new()
	overlay._is_host = is_host
	if has_won:
		overlay._build_stage(true, "Victory", "The flame is yours.")
	else:
		overlay._build_stage(false, "Defeat", "Nothing is forgiven.")
	overlay._add_numbers(facts, table)
	overlay._add_entry("Look at the battlefield", overlay.closed.emit)
	overlay._add_exits("Back to the lobby")
	return overlay


## The end of a mission of the campaign.
static func create_mission_result(has_won: bool, title: String, text: String) -> Overlay:
	var overlay := Overlay.new()
	overlay._build_stage(has_won, title, text, true)
	if has_won:
		overlay._add_entry("Continue", overlay.left.emit)
	else:
		overlay._add_entry("Try again", overlay.retried.emit)
		overlay._add_entry("Leave", overlay.left.emit)
	return overlay


# ------------------------------------------------------------------------- menu


func _build_menu(title: String, text: String) -> void:
	theme = Style.theme()
	var shade := ColorRect.new()
	shade.color = Color(Style.SOOT, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front = Plate.create(26)
	_front.custom_minimum_size.x = 420
	center.add_child(_front)
	_column.add_theme_constant_override("separation", 4)
	_front.add_child(_column)
	for label: Label in [Style.title(title, 60), Style.label(text, 20, Color(Style.BONE, 0.75))]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(label)
	_column.add_child(Rule.create(340))
	_entries = VBoxContainer.new()
	_entries.add_theme_constant_override("separation", 2)
	_column.add_child(_entries)
	visibility_changed.connect(func() -> void:
		if visible:
			Motion.enter(_front, Motion.FROM_ABOVE, 0.0, OPENING)
	)


func set_host(is_host: bool) -> void:
	_is_host = is_host
	_end.visible = is_host


func _add_entry(text: String, action: Callable) -> Button:
	var entry := Style.entry(text, 34, action)
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entries.add_child(entry)
	return entry


func _add_exits(end: String) -> void:
	_end = _add_entry(end, ended.emit)
	_end.visible = _is_host
	_add_entry("Leave", left.emit)


## Escape closes the settings first, and it does not leave the result before one has seen it.
func go_back() -> void:
	if _settings:
		_toggle_settings()
	elif _is_staged:
		_show_all()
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
		_front.show()
		return
	_front.hide()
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
	Motion.enter(_settings, Motion.FROM_BELOW, 0.0, OPENING)


# ----------------------------------------------------------------------- result


## `is_alone`: nothing comes below the title, so it is larger and stays in the middle.
func _build_stage(has_won: bool, title: String, text: String, is_alone := false) -> void:
	theme = Style.theme()
	_is_staged = true
	_has_won = has_won
	_is_alone = is_alone
	# One can read the entries from the start, while the battlefield is still visible.
	var foot := _gradient([Color(Style.SOOT, 0.0), Color(Style.SOOT, 0.95)], Vector2.ZERO, Vector2(0, 1), GradientTexture2D.FILL_LINEAR)
	add_child(foot)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -200
	_shade = _gradient([Color("26100a", 0.94) if has_won else Color("17161b", 0.94), Color(Style.SOOT, 0.97)], Vector2(0.5, 0.25), Vector2(1.0, 0.9))
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_embers = _make_embers(has_won)
	add_child(_embers)
	resized.connect(_spread_embers)

	_front = MarginContainer.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_theme_constant_override("margin_top", 10)
	# The commander speaks at the bottom.
	_front.add_theme_constant_override("margin_bottom", 44)
	add_child(_front)
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override("separation", 8)
	_front.add_child(_column)

	var size_ := ALONE if is_alone else 1.0
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_theme_constant_override("separation", -4)
	_column.add_child(_header)
	_furnace.custom_minimum_size.y = EMBLEM * size_
	_furnace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(_furnace)
	_glow = _gradient([Color(Style.EMBER, 0.6), Color(Style.DRIED_BLOOD, 0.4), Color(Style.SOOT, 0.0)], Vector2(0.5, 0.5), Vector2(1.0, 0.5))
	_glow.modulate.a = 0.0
	Forged.dress(_emblem, Forged.EMBLEM, 0.0 if has_won else 1.0)
	_emblem.modulate = COLD if has_won else Color.WHITE
	for part: TextureRect in [_glow, _emblem]:
		_furnace.add_child(part)
		part.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		var reach := EMBLEM * size_ * (0.5 if part == _emblem else 1.9)
		part.offset_left = -reach
		part.offset_top = -reach
		part.offset_right = reach
		part.offset_bottom = reach
	_title = Style.title(title, roundi(TITLE_SIZE * size_), Style.WHITE_HEAT if has_won else Style.BONE.darkened(0.15))
	_title.add_theme_color_override("font_outline_color", Style.SOOT)
	_title.add_theme_constant_override("outline_size", 14)
	_text = Style.label(text, roundi(20 * size_), Color(Style.BONE, 0.8))
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule = Rule.create(560 * size_)
	for part: Control in [_title, _rule, _text]:
		_header.add_child(part)

	_entries = HBoxContainer.new()
	_entries.alignment = BoxContainer.ALIGNMENT_CENTER
	_entries.add_theme_constant_override("separation", 64)
	_column.add_child(_entries)
	if is_alone:
		for place: int in [0, 2]:
			_column.add_child(_space())
			_column.move_child(_column.get_child(-1), place)


func _add_numbers(facts: Array, table: Statistics) -> void:
	_facts.alignment = BoxContainer.ALIGNMENT_CENTER
	_facts.add_theme_constant_override("separation", 18)
	_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for fact: Array in facts:
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.custom_minimum_size.x = 150
		column.add_theme_constant_override("separation", -3)
		var value := Style.label(fact[1], 34, Style.BONE)
		value.add_theme_font_override("font", Style.BOLD_FONT)
		value.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		for label: Label in [value, Style.heading(fact[0])]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(label)
		_facts.add_child(column)
	_table = table
	var numbers: Array[Control] = [_facts, _space()]
	if table:
		if table.get_parent():
			table.get_parent().remove_child(table)
		table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		# A short table stays near the facts.
		numbers = [_facts, _space(0.4), table, _space()]
	for part in numbers:
		_column.add_child(part)
		_column.move_child(part, _entries.get_index())


static func _space(share := 1.0) -> Control:
	var space := Control.new()
	space.size_flags_stretch_ratio = share
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space


static func _gradient(colors: PackedColorArray, from: Vector2, to: Vector2, fill := GradientTexture2D.FILL_RADIAL) -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = colors
	var offsets: PackedFloat32Array = []
	for i in colors.size():
		offsets.append(float(i) / (colors.size() - 1))
	gradient.offsets = offsets
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = fill
	texture.fill_from = from
	texture.fill_to = to
	texture.width = 256
	texture.height = 256
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


func _ready() -> void:
	set_process(_is_staged and _has_won)
	set_process_input(_is_staged)
	if _is_staged:
		_began = Time.get_ticks_msec()
		_run_stage()


func _run_stage() -> void:
	_moves = [
		Motion.enter(_entries),
		Motion.strike(_title, 2.4, STRIKE),
		Motion.enter(_text, Motion.FROM_BELOW, LANDING),
	]
	var plan := create_tween().set_parallel()
	_moves.append(plan)
	_shade.modulate.a = 0.0
	plan.tween_property(_shade, "modulate:a", 1.0, 0.45).set_delay(STRIKE - 0.2)
	_furnace.modulate.a = 0.0
	plan.tween_property(_furnace, "modulate:a", 1.0, 0.2).set_delay(STRIKE - 0.1)
	_rule.offset_transform_enabled = true
	_rule.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_rule.offset_transform_scale = Vector2(0, 1)
	plan.tween_property(_rule, "offset_transform_scale", Vector2.ONE, 0.5).set_delay(LANDING).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	plan.tween_callback(_embers.set_emitting.bind(true)).set_delay(LANDING)
	if _has_won:
		# The blow lights the furnace.
		plan.tween_property(_emblem, "modulate", Color(1.7, 1.6, 1.4), 0.1).set_delay(LANDING)
		plan.tween_property(_emblem, "modulate", Color.WHITE, 0.7).set_delay(LANDING + 0.1)
		plan.tween_property(_emblem, Forged.FIRE, 2.0, 0.1).set_delay(LANDING)
		plan.tween_property(_emblem, Forged.FIRE, 1.0, 0.9).set_delay(LANDING + 0.1)
		plan.tween_property(_glow, "modulate", Color(1.5, 1.5, 1.5), 0.1).set_delay(LANDING)
		plan.tween_property(_glow, "modulate", Color.WHITE, 0.7).set_delay(LANDING + 0.1)
	else:
		# It still burns.
		_glow.modulate.a = 0.8
		plan.tween_property(_glow, "modulate:a", 0.0, 0.7).set_delay(OUT)
		plan.tween_property(_emblem, "modulate", COLD, 0.9).set_delay(OUT)
		plan.tween_property(_emblem, Forged.FIRE, 0.0, 0.9).set_delay(OUT)

	var ends := OUT + 0.9
	if not _is_alone:
		var middle := _front.get_theme_constant("margin_top") + _header.get_combined_minimum_size().y * 0.5
		_header.offset_transform_enabled = true
		_header.offset_transform_visual_only = true
		_header.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		_header.offset_transform_scale = Vector2.ONE * ALONE
		_header.offset_transform_position.y = get_viewport_rect().size.y * 0.42 - middle
		for property: String in ["offset_transform_scale", "offset_transform_position"]:
			var place := Vector2.ONE if property.ends_with("scale") else Vector2.ZERO
			plan.tween_property(_header, property, place, 0.5).set_delay(RISE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		for i in _facts.get_child_count():
			var column: Control = _facts.get_child(i)
			var value: Label = column.get_child(0)
			_moves.append(Motion.enter(column, Motion.FROM_BELOW, FACTS + i * 0.06))
			plan.tween_method(_count_up.bind(value, value.text), 0.0, 1.0, COUNTING).set_delay(FACTS + i * 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			value.text = ""
		if _table:
			_moves.append(Motion.enter(_table, Motion.FROM_BELOW, TABLE))
			_moves.append(_table.arrive(TABLE + 0.1, COUNTING))
		ends = TABLE + COUNTING + 0.1
	plan.tween_callback(_end_stage).set_delay(ends)


func _end_stage() -> void:
	_is_staged = false
	_moves.clear()
	set_process_input(false)


func _show_all() -> void:
	for move: Tween in _moves.duplicate():
		if move.is_valid():
			move.custom_step(60.0)
	Motion.settle(_title)


## All numbers of a text run up, like the wheels of a counter.
static func _count_up(share: float, label: Label, text: String) -> void:
	var result := ""
	var number := ""
	for letter in text + " ":
		if letter.is_valid_int():
			number += letter
			continue
		if number != "":
			result += str(roundi(number.to_int() * share)).pad_zeros(number.length())
			number = ""
		result += letter
	label.text = result.strip_edges()


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or Time.get_ticks_msec() - _began < LAST_ORDERS:
		return
	if event is InputEventKey:
		if event.keycode == KEY_F11:
			return
		_show_all()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index <= MOUSE_BUTTON_MIDDLE:
		_show_all()


func _process(_delta: float) -> void:
	# The fire is not steady.
	var time := Time.get_ticks_msec() * 0.001
	_glow.self_modulate.a = 0.86 + 0.09 * sin(time * 7.3) + 0.05 * sin(time * 17.1)


## Embers rise from the winner's fire. Over the loser, only ash comes down.
func _spread_embers() -> void:
	_embers.position = Vector2(size.x * 0.5, size.y + 10.0 if _has_won else -10.0)
	_embers.emission_rect_extents = Vector2(size.x * 0.5, 4.0)


static func _make_embers(has_won: bool) -> CPUParticles2D:
	var embers := CPUParticles2D.new()
	embers.emitting = false
	embers.amount = 44
	embers.lifetime = 9.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.direction = Vector2.UP if has_won else Vector2.DOWN
	embers.spread = 22.0
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 45.0
	embers.initial_velocity_max = 130.0 if has_won else 75.0
	embers.scale_amount_min = 2.0
	embers.scale_amount_max = 5.0
	var ramp := Gradient.new()
	ramp.offsets = [0.0, 0.5, 1.0]
	ramp.colors = [Color(Style.WHITE_HEAT, 0.9), Color(Style.EMBER, 0.7), Color(Style.DRIED_BLOOD, 0.0)] if has_won else [Color(Style.DIM, 0.4), Color(Style.DIM, 0.25), Color(Style.DIM, 0.0)]
	embers.color_ramp = ramp
	return embers


## Takes the place of the interface of the match. That comes back for as long as the player
## looks at the battlefield.
func replace(interface: CanvasLayer) -> void:
	_interface = interface
	var stage := CanvasLayer.new()
	stage.layer = interface.layer + 1
	interface.add_child(stage)
	_return = Style.button("Back to the result (Esc)", show)
	_return.theme = Style.theme()
	_return.focus_mode = Control.FOCUS_NONE
	stage.add_child(_return)
	_return.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 136)
	_return.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stage.add_child(self)
	visibility_changed.connect(_swap)
	_swap()


func _swap() -> void:
	_return.visible = not visible
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if visible:
		_fade.tween_method(_fade_interface, 1.0, 0.0, 0.3)
		_fade.tween_callback(_interface.hide)
	else:
		_interface.show()
		_fade.tween_method(_fade_interface, 0.0, 1.0, 0.15)


func _fade_interface(alpha: float) -> void:
	for part in _interface.get_children():
		if part is Control:
			part.modulate.a = alpha


## A line of brass that a nail holds in the middle.
class Rule extends Control:
	static func create(width: float) -> Rule:
		var rule := Rule.new()
		rule.custom_minimum_size = Vector2(width, 16)
		rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return rule

	func _draw() -> void:
		var middle := size * 0.5
		for way: float in [-1.0, 1.0]:
			var near := middle + Vector2(12.0 * way, 0)
			var far := middle + Vector2(middle.x * way, 0)
			draw_polyline_colors([near, far], [Style.BRASS, Color(Style.BRASS, 0.0)], 2.0)
		# The ember in the middle.
		draw_colored_polygon([middle + Vector2(-8, 0), middle + Vector2(0, -8), middle + Vector2(8, 0), middle + Vector2(0, 8)], Style.BRASS.darkened(0.35))
		draw_colored_polygon([middle + Vector2(-4, 0), middle + Vector2(0, -5), middle + Vector2(4, 0), middle + Vector2(0, 5)], Style.EMBER)
