class_name CommanderSelect
extends Control
## The selection of a commander: all of them on the left, the chosen one in the middle, and
## what it can do on the right. In a lobby, also who plays what.

const MARKS := { "helps": ["Strengthens allies", Color(0.45, 0.80, 0.52)], "clears": ["Clears waves", Color(1.0, 0.62, 0.25)] }
const DIFFICULTIES := ["", "Easy to play", "Needs some practice", "Hard to play"]

var _cards: Dictionary[int, Button] = {}
var _kind := -1
var _action := Callable()
var _stage := CommanderStage.new()
var _voice := SaintVoice.create(23)
var _name := Style.title("", 54, Style.WHITE_HEAT)
var _role := Style.label("", 18, Style.BRASS.lightened(0.25))
var _summary := Style.label("", 19)
var _details := VBoxContainer.new()
var _confirm: Button
var _teams := HBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	var back := ColorRect.new()
	back.color = Style.SOOT
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	column.add_child(Style.title("Choose your commander", 40))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	row.add_child(_build_list())

	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 2)
	row.add_child(middle)
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_stage)
	middle.add_child(_voice)
	for label: Label in [_name, _role, _summary]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(label)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(0, 54)

	_details.custom_minimum_size = Vector2(540, 0)
	_details.add_theme_constant_override("separation", 9)
	row.add_child(_details)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	column.add_child(bottom)
	var leave := Style.button("Back", hide)
	leave.custom_minimum_size = Vector2(130, 52)
	bottom.add_child(leave)
	_teams.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teams.alignment = BoxContainer.ALIGNMENT_CENTER
	_teams.add_theme_constant_override("separation", 10)
	bottom.add_child(_teams)
	_confirm = Style.button("", _finish)
	_confirm.custom_minimum_size = Vector2(280, 52)
	_confirm.add_theme_font_override("font", Style.TITLE_FONT)
	_confirm.add_theme_font_size_override("font_size", 30)
	_confirm.add_theme_stylebox_override("normal", Style.box(Style.DRIED_BLOOD, Style.EMBER, 2, 3))
	_confirm.add_theme_stylebox_override("hover", Style.box(Style.DRIED_BLOOD.lightened(0.15), Style.WHITE_HEAT, 2, 3))
	bottom.add_child(_confirm)


func _build_list() -> Control:
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(270, 0)
	list.add_theme_constant_override("separation", 7)
	for kind: int in Commanders.LIST:
		var commander := Commanders.of(kind)
		var card := MatchOptions.card(_show.bind(kind))
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 66)
		# A second click takes it.
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				_finish.call_deferred()
		)
		list.add_child(card)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 14)
		MatchOptions.inside(card).add_child(row)
		row.add_child(CommanderCard.crest(kind, 40))
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -2)
		row.add_child(texts)
		texts.add_child(Style.title(commander.name, 28, Style.BONE))
		texts.add_child(Style.label(commander.role, 15, Style.DIM))
		_cards[kind] = card
	return list


## `action` gets the chosen commander.
func open(kind: int, confirm: String, action: Callable) -> void:
	_action = action
	_confirm.text = confirm
	_kind = -1
	_show(kind)
	show()
	move_to_front()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


## Everyone in the lobby with their commander. Empty when playing alone.
func show_teams(slots: Array) -> void:
	for child in _teams.get_children():
		_teams.remove_child(child)
		child.queue_free()
	for team in 2:
		if team == 1 and not slots.is_empty():
			_teams.add_child(Style.title("against", 24, Style.DIM))
		for slot: Dictionary in slots:
			if slot.team != team:
				continue
			var crest := CommanderCard.crest(slot.commander, 36)
			crest.mouse_filter = Control.MOUSE_FILTER_STOP
			crest.tooltip_text = "%s: %s" % [slot.name, tr(Commanders.of(slot.commander).title)]
			var column := VBoxContainer.new()
			column.add_theme_constant_override("separation", 0)
			column.add_child(crest)
			var name := Style.name(slot.name, 13, Style.WHITE_HEAT if slot.is_me else Style.DIM)
			name.custom_minimum_size = Vector2(62, 0)
			name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(name)
			_teams.add_child(column)


func _finish() -> void:
	if visible:
		hide()
		_action.call(_kind)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed():
		return
	var kinds := Commanders.LIST.keys()
	if event.is_action_pressed("ui_cancel"):
		hide()
	elif event.is_action_pressed("ui_accept"):
		_finish()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		var step := 1 if event.is_action_pressed("ui_down", true) else -1
		_show(kinds[posmod(kinds.find(_kind) + step, kinds.size())])
	else:
		return
	get_viewport().set_input_as_handled()


func _show(kind: int) -> void:
	for k in _cards:
		_cards[k].set_pressed_no_signal(k == kind)
	if kind == _kind:
		return
	_kind = kind
	var commander := Commanders.of(kind)
	_stage.display(kind)
	_voice.say(kind, "chosen")
	_name.text = commander.title
	_role.text = "%s   ·   %s" % [tr(commander.role), tr(DIFFICULTIES[commander.difficulty])]
	_summary.text = commander.summary
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	_add_strengths(commander.strengths)
	_details.add_child(Style.heading("Abilities"))
	_add_ability(commander.passive, "", [], 56.0)
	for i in 4:
		var marks: Array[String] = []
		for mark: String in MARKS:
			if i in commander[mark]:
				marks.append(mark)
		_add_ability(commander.abilities[i], "ability_%d" % (i + 1), marks, 56.0)


func _add_strengths(strengths: Dictionary) -> void:
	_details.add_child(Style.heading("Strengths"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 3)
	_details.add_child(grid)
	for what: String in strengths:
		grid.add_child(Style.label(what, 17))
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(330, 20)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw.connect(func() -> void:
			for i in 5:
				var place := Rect2(i * 44.0, 6, 39, 9)
				bar.draw_rect(place, Style.EMBER if i < strengths[what] else Color(Style.IRON, 0.9))
		)
		grid.add_child(bar)


func _add_ability(ability: Dictionary, action: String, marks: Array[String], size_: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_details.add_child(row)
	var picture := SkillButton.create(ability.symbol, action, "", size_)
	picture.accent = ability.get("accent", Style.BRASS)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var lines := tr(ability.tip).split("\n")
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	var title := Style.label(lines[0], 19, Style.WHITE_HEAT)
	title.add_theme_font_override("font", Style.BOLD_FONT)
	head.add_child(title)
	for mark in marks:
		head.add_child(Style.label(MARKS[mark][0], 15, MARKS[mark][1]))
	# The tooltips break their lines for a narrower place.
	var text := Style.label(" ".join(lines.slice(1)), 16, Color(Style.BONE, 0.82))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(450, 0)
	column.add_child(text)
