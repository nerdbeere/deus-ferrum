class_name CommanderSelect
extends Control
## Everybody chooses a commander after the host has started: all commanders are on the left, the
## chosen one is in the middle, and what it can do is on the right. The sides are below. The match
## begins when everybody has locked in, or when the time is over.

const MARKS := { "helps": ["Strengthens allies", Color(0.45, 0.80, 0.52)], "clears": ["Clears waves", Color(1.0, 0.62, 0.25)] }
const DIFFICULTIES := ["", "Easy to play", "Needs some practice", "Hard to play"]

var _cards: Dictionary[int, Button] = {}
var session: Session

var _kind := -1
## The place of the player among the slots.
var _place := -1
var _is_locked := false
var _shown := {}
var _seconds := -1
var _stage := CommanderStage.new()
var _voice := SaintVoice.create(23)
var _name := Style.title("", 54, Style.WHITE_HEAT)
var _role := Style.label("", 18, Style.BRASS.lightened(0.25))
var _summary := Style.label("", 19)
var _details := VBoxContainer.new()
var _confirm: Button
var _leave: Button
## Who is still choosing, and how long they may.
var _waiting := Style.label("", 18, Style.DIM)
var _time := Style.title("", 44, Style.WHITE_HEAT)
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
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.title("Choose your commander", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_waiting.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_waiting)
	_time.custom_minimum_size = Vector2(76, 0)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_time)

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
	_leave = Style.button("", _go_back)
	_leave.custom_minimum_size = Vector2(130, 60)
	_leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_leave)
	_teams.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teams.alignment = BoxContainer.ALIGNMENT_CENTER
	_teams.add_theme_constant_override("separation", 12)
	bottom.add_child(_teams)
	_confirm = Style.button("", _finish)
	_confirm.custom_minimum_size = Vector2(280, 60)
	_confirm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
		var card := MatchOptions.card(_choose.bind(kind))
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
		row.add_child(Commanders.picture(kind, 40))
		var texts := VBoxContainer.new()
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -2)
		row.add_child(texts)
		texts.add_child(Style.title(commander.name, 28, Style.BONE))
		texts.add_child(Style.label(commander.role, 15, Style.DIM))
		_cards[kind] = card
	return list


## Call this every frame while everybody chooses.
func follow(lobby: Dictionary) -> void:
	_show_time()
	if visible and lobby == _shown:
		return
	_shown = lobby
	for i: int in lobby.slots.size():
		if lobby.slots[i].is_me:
			_place = i
	var mine: Dictionary = lobby.slots[_place]
	_is_locked = mine.is_locked
	if not visible:
		_open()
		if mine.commander != Commanders.preferred():
			session.set_commander(_place, Commanders.preferred())
	_show_teams(lobby)
	var people: Array = lobby.slots.filter(func(slot: Dictionary) -> bool: return not slot.is_bot)
	var left := people.filter(func(slot: Dictionary) -> bool: return not slot.is_locked).size()
	_waiting.visible = people.size() > 1
	_waiting.text = tr_n("%d player still chooses", "%d players still choose", left) % left
	_confirm.text = "Fight" if people.size() == 1 else ("Ready" if _is_locked else "Lock in")
	_confirm.disabled = _is_locked
	_leave.text = "Back" if lobby.is_host else "Leave"
	for kind in _cards:
		_cards[kind].disabled = _is_locked and kind != _kind


func _open() -> void:
	_kind = -1
	_seconds = -1
	_show(Commanders.preferred())
	show()
	move_to_front()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func _show_time() -> void:
	var seconds := ceili(session.choice_seconds())
	if seconds == _seconds:
		return
	_seconds = seconds
	_time.visible = seconds >= 0
	_time.text = str(seconds)
	var is_late := seconds <= 10
	_time.add_theme_color_override("font_color", Style.EMBER if is_late else Style.WHITE_HEAT)
	if is_late and seconds > 0 and not _is_locked:
		Sounds.play("count")


## The host takes everybody back to the lobby. Who plays alone goes back to the menu.
func _go_back() -> void:
	var lobby := session.lobby()
	if lobby.get("is_host", false) and not lobby.is_alone:
		session.back_to_lobby()
	else:
		session.leave()


## Everyone with their commander. The own side comes first.
func _show_teams(lobby: Dictionary) -> void:
	for child in _teams.get_children():
		_teams.remove_child(child)
		child.queue_free()
	var own: int = lobby.slots[_place].team
	for team: int in [own, 1 - own]:
		if team != own:
			_teams.add_child(Style.title("against", 24, Style.DIM))
		for i: int in lobby.slots.size():
			if lobby.slots[i].team == team:
				_teams.add_child(_fighter(i, lobby.slots[i], team == own, lobby.is_host))


func _fighter(index: int, slot: Dictionary, is_own: bool, is_host: bool) -> Control:
	var plate := PanelContainer.new()
	var color := LobbyPage.side_color(is_own)
	# The border says whether the choice is final.
	var is_final: bool = slot.is_locked or slot.is_bot
	var box := Style.box(Color(color.darkened(0.75), 0.8), Color(color, 1.0 if is_final else 0.3), 2 if is_final else 1, 6)
	box.corner_detail = 1
	box.set_content_margin_all(5)
	plate.add_theme_stylebox_override("panel", box)
	plate.tooltip_text = "%s: %s" % [slot.name, tr(Commanders.of(slot.commander).title)]
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	plate.add_child(column)
	var crest := Commanders.picture(slot.commander, 34)
	crest.modulate.a = 1.0 if is_final else 0.55
	column.add_child(crest)
	var name := Style.name(slot.name, 13, Style.WHITE_HEAT if slot.is_me else Style.BONE)
	name.custom_minimum_size = Vector2(62, 0)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name)
	if slot.is_bot and is_host:
		plate.tooltip_text += "\n" + tr("Click for another commander")
		plate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		plate.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var kinds := Commanders.LIST.keys()
				session.set_commander(index, kinds[(kinds.find(slot.commander) + 1) % kinds.size()])
				Sounds.play("click")
		)
	return plate


## Everybody sees what the player thinks about.
func _choose(kind: int) -> void:
	if _is_locked:
		_cards[_kind].set_pressed_no_signal(true)
		return
	_show(kind)
	session.set_commander(_place, kind)


func _finish() -> void:
	if visible and not _is_locked:
		_is_locked = true
		Commanders.prefer(_kind)
		session.set_commander(_place, _kind)
		session.lock_commander()
		Sounds.play("place")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed():
		return
	var kinds := Commanders.LIST.keys()
	if event.is_action_pressed("ui_cancel"):
		_go_back()
	elif event.is_action_pressed("ui_accept"):
		_finish()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		var step := 1 if event.is_action_pressed("ui_down", true) else -1
		_choose(kinds[posmod(kinds.find(_kind) + step, kinds.size())])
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
	_add_strengths(commander.strengths, roundi(GameSim.reclaim_radius(kind)))
	_details.add_child(Style.heading("Abilities"))
	_add_ability(commander.passive, "", [], 56.0)
	for i in 4:
		var marks: Array[String] = []
		for mark: String in MARKS:
			if i in commander[mark]:
				marks.append(mark)
		_add_ability(commander.abilities[i], "ability_%d" % (i + 1), marks, 56.0)


## `reach` is how far it reclaims wrecks, in meters.
func _add_strengths(strengths: Dictionary, reach: int) -> void:
	_details.add_child(Style.heading("Strengths"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 3)
	_details.add_child(grid)
	for what: String in strengths:
		_add_strength(grid, what, strengths[what])
	# From 10 to 19 m, like the others from 1 to 5.
	_add_strength(grid, "Metal from wrecks", clampi(roundi((reach - 7) / 2.5), 1, 5), tr("within %d m") % reach)


func _add_strength(grid: GridContainer, what: String, value: int, note := "") -> void:
	grid.add_child(Style.label(what, 17))
	var row := HBoxContainer.new()
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(226, 20)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		for i in 5:
			bar.draw_rect(Rect2(i * 44.0, 6, 39, 9), Style.EMBER if i < value else Color(Style.IRON, 0.9))
	)
	row.add_child(bar)
	row.add_child(Style.label(note, 15, Style.DIM))
	grid.add_child(row)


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
