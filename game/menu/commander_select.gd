class_name CommanderSelect
extends Control
## Everybody chooses a commander after the host has started: all commanders are on the left, the
## chosen one is in the middle, and what it can do is on the right. The sides are below. The match
## begins when everybody has locked in, or when the time is over.

const DIFFICULTIES := ["", "Easy to play", "Needs some practice", "Hard to play"]
const BETTER := Color(0.45, 0.80, 0.52)
## In the last seconds, each one is felt.
const LATE := 10
## The page needs this room. With a larger interface it gets smaller, so that nothing is cut off.
const SMALLEST := Vector2(1530, 800)

var session: Session

var _kind := -1
## The place of the player among the slots.
var _place := -1
var _is_locked := false
var _shown := {}
var _seconds := -1
var _cards: Dictionary[int, Button] = {}
var _crests: Dictionary[int, TextureRect] = {}
var _stage := CommanderStage.new()
## Everything in front of the hall.
var _page := Control.new()
## Darkness behind all texts.
var _shade := ColorRect.new()
## The commander stands behind this empty part of the page.
var _space := Control.new()
var _voice := SaintVoice.create(23)
var _name := Style.title("", 54, Style.WHITE_HEAT)
var _role := Style.label("", 18, Style.BRASS.lightened(0.25))
var _summary := Style.label("", 19)
var _strengths: Dictionary[String, StrengthBar] = {}
var _reach := StrengthBar.new()
var _reach_note := Style.label("", 15, Style.DIM)
## How the commander differs in team matches and in duels with rounds, only there.
var _team_rule := HBoxContainer.new()
var _rule_name := Style.label("", 17)
var _dealt := Style.label("", 17)
var _taken := Style.label("", 17)
## The passive ability is the first one.
var _abilities: Array[AbilityRow] = []
var _details := VBoxContainer.new()
var _confirm: Button
var _leave: Button
## Who is still choosing, and how long they may.
var _waiting := Style.label("", 18, Style.DIM)
var _time := Style.title("", 60, Style.WHITE_HEAT)
var _teams := HBoxContainer.new()
## In the order of the slots.
var _plates: Array[ChoicePlate] = []
## The side of each slot that the plates were made for.
var _sides: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.material = ShaderMaterial.new()
	_shade.material.shader = preload("res://game/shaders/hall_shade.gdshader")
	_shade.material.set_shader_parameter("color", Style.SOOT)
	_page.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := _through(MarginContainer.new())
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	_page.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := _through(VBoxContainer.new())
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	column.add_child(Style.title("Choose your commander", 40))

	var row := _through(HBoxContainer.new())
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	row.add_child(_build_list())
	row.add_child(_build_middle())
	_build_details()
	row.add_child(_details)

	var bottom := _through(HBoxContainer.new())
	bottom.add_theme_constant_override("separation", 14)
	column.add_child(bottom)
	_leave = Style.button("", _go_back)
	_leave.custom_minimum_size = Vector2(130, 64)
	bottom.add_child(_leave)
	_through(_teams)
	_teams.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teams.alignment = BoxContainer.ALIGNMENT_CENTER
	_teams.add_theme_constant_override("separation", 10)
	bottom.add_child(_teams)
	_confirm = Style.button("", _finish)
	_confirm.custom_minimum_size = Vector2(360, 64)
	_confirm.add_theme_font_override("font", Style.TITLE_FONT)
	_confirm.add_theme_font_size_override("font_size", 34)
	Style.make_primary(_confirm)
	# The seal on the decision.
	_confirm.add_theme_stylebox_override("disabled", Style.box(Color(Style.SOOT, 0.85), Style.BRASS, 2, 8))
	_confirm.add_theme_color_override("font_disabled_color", Style.WHITE_HEAT)
	bottom.add_child(_confirm)
	# The arrow keys choose a commander, whatever was clicked before.
	for button: Button in [_leave, _confirm] + _cards.values():
		button.focus_mode = Control.FOCUS_NONE
	_space.item_rect_changed.connect(_frame_stage)
	resized.connect(_fit)


## The mouse reaches the commander through it.
static func _through(container: Container) -> Container:
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return container


func _fit() -> void:
	var small := minf(minf(size.x / SMALLEST.x, size.y / SMALLEST.y), 1.0)
	_page.scale = Vector2.ONE * small
	_page.size = size / small
	_shade.material.set_shader_parameter("area", _page.size)
	_frame_stage()


func _frame_stage() -> void:
	_stage.frame(_space.get_global_rect())


func _build_list() -> Control:
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(270, 0)
	list.add_theme_constant_override("separation", 7)
	for kind: int in Commanders.LIST:
		var commander := Commanders.of(kind)
		var card := MatchOptions.card(_choose.bind(kind))
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 66)
		var plain := Style.box(Color(Style.SOOT, 0.6), Color(Style.BRASS, 0.22), 1, 6)
		var hover := Style.box(Color(Style.IRON.lightened(0.06), 0.95), Style.BRASS.lightened(0.2), 1, 6)
		# In the colors of the saint.
		var own := Commanders.color(kind)
		var chosen := Style.chosen(8)
		chosen.bg_color = Color(own.darkened(0.72), 0.94)
		chosen.border_color = own
		chosen.ember = own.lerp(Color.WHITE, 0.25)
		for state: String in ["normal", "disabled"]:
			card.add_theme_stylebox_override(state, plain)
		card.add_theme_stylebox_override("hover", hover)
		for state: String in ["pressed", "hover_pressed"]:
			card.add_theme_stylebox_override(state, chosen)
		# A second click takes it.
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				_finish.call_deferred()
		)
		card.mouse_entered.connect(_show_card.bind(kind))
		card.mouse_exited.connect(_show_card.bind(kind))
		list.add_child(card)
		var row := _through(HBoxContainer.new())
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 14)
		var inside := MatchOptions.inside(card)
		inside.add_child(row)
		_crests[kind] = Commanders.picture(kind, 44)
		row.add_child(_crests[kind])
		var texts := _through(VBoxContainer.new())
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override("separation", -2)
		row.add_child(texts)
		texts.add_child(Style.title(commander.name, 28, Style.BONE))
		texts.add_child(Style.label(commander.role, 15, Style.DIM))
		_cards[kind] = card
	return list


func _build_middle() -> Control:
	var middle := _through(VBoxContainer.new())
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 2)
	_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_space)
	# Above the head of the commander, beside the title of the page.
	var clock := _through(VBoxContainer.new())
	clock.add_theme_constant_override("separation", -6)
	_space.add_child(clock)
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	clock.offset_top = -74
	_time.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for label: Label in [_time, _waiting]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clock.add_child(label)
	middle.add_child(_voice)
	for label: Label in [_name, _role, _summary]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Style.SOOT)
		label.add_theme_constant_override("outline_size", 6)
		middle.add_child(label)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(0, 54)
	return middle


func _build_details() -> void:
	_through(_details)
	_details.custom_minimum_size = Vector2(540, 0)
	_details.add_theme_constant_override("separation", 6)
	_details.add_child(Style.heading("Strengths"))
	var grid := _through(GridContainer.new())
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 1)
	_details.add_child(grid)
	# All commanders have the same ones.
	for what: String in Commanders.of(GameSim.KILN).strengths:
		_strengths[what] = StrengthBar.new()
		grid.add_child(Style.label(what, 17))
		grid.add_child(_strengths[what])
		grid.add_child(_through(BoxContainer.new()))
	grid.add_child(Style.label("Metal from wrecks", 17))
	grid.add_child(_reach)
	grid.add_child(_reach_note)
	_through(_team_rule)
	_team_rule.add_theme_constant_override("separation", 16)
	_team_rule.add_child(_rule_name)
	_team_rule.add_child(_dealt)
	_team_rule.add_child(_taken)
	_details.add_child(_team_rule)
	_details.add_child(Style.heading("Abilities"))
	for slot in range(CommanderStage.PASSIVE, 4):
		var row := AbilityRow.create("" if slot == CommanderStage.PASSIVE else "ability_%d" % (slot + 1))
		row.mouse_entered.connect(_stage.show_ability.bind(slot))
		row.mouse_exited.connect(_stage.release_ability.bind(slot))
		_details.add_child(row)
		_abilities.append(row)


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
	# A choice that the server does not know yet is final, too.
	_is_locked = mine.is_locked or visible and _is_locked
	if not visible:
		_open()
		if mine.commander != Commanders.preferred():
			session.set_commander(_place, Commanders.preferred())
	_team_rule.visible = lobby.has_team_rule or lobby.has_round_rule
	_rule_name.text = "In rounds" if lobby.has_round_rule else "In team matches"
	_show_teams(lobby)
	var people: Array = lobby.slots.filter(func(slot: Dictionary) -> bool: return not slot.is_bot)
	var left := people.filter(func(slot: Dictionary) -> bool: return not slot.is_locked).size()
	_waiting.visible = people.size() > 1
	_waiting.text = tr_n("%d player still chooses", "%d players still choose", left) % left
	_confirm.text = "Fight" if people.size() == 1 else ("Ready" if _is_locked else "Lock in")
	_confirm.disabled = _is_locked
	_leave.text = "Back" if lobby.is_host else "Leave"
	_show_cards()


func _open() -> void:
	# A button of the page before would keep the arrow keys.
	get_viewport().gui_release_focus()
	# The next lobby can have the same sides, but other rights and another own side.
	_sides = []
	_kind = -1
	_seconds = -1
	_stage.clear()
	_show(Commanders.preferred())
	show()
	move_to_front()
	_fit.call_deferred()
	Motion.enter(self, Vector2.ZERO, 0.0, Motion.SHORT)
	Motion.enter_all(_cards.values(), Motion.FROM_LEFT)
	Motion.enter(_confirm)


func _show_time() -> void:
	var seconds := ceili(session.choice_seconds())
	if seconds == _seconds:
		return
	_seconds = seconds
	_time.visible = seconds >= 0
	_time.text = str(seconds)
	var is_late := seconds <= LATE
	_time.add_theme_color_override("font_color", Style.EMBER if is_late else Style.WHITE_HEAT)
	if is_late and seconds > 0:
		Motion.pulse(_time, 0.75 - 0.04 * seconds)
		if not _is_locked:
			_stage.beat()
			Sounds.play("count")


## Behind the closing curtain, one still sees the choice, but it is over.
func _is_open() -> bool:
	return is_visible_in_tree() and session.phase() == Session.IN_LOBBY


## The host takes everybody back to the lobby. Who plays alone goes back to the menu.
func _go_back() -> void:
	if not _is_open():
		return
	var lobby := session.lobby()
	if lobby.get("is_host", false) and not lobby.is_alone:
		session.back_to_lobby()
	else:
		session.leave()


## Everyone with their commander. The own side comes first.
func _show_teams(lobby: Dictionary) -> void:
	var sides: Array = lobby.slots.map(func(slot: Dictionary) -> int: return slot.team)
	if sides != _sides:
		_sides = sides
		_build_teams(lobby)
	for i in _plates.size():
		_plates[i].display(lobby.slots[i])


func _build_teams(lobby: Dictionary) -> void:
	for child in _teams.get_children():
		_teams.remove_child(child)
		child.queue_free()
	_plates.clear()
	var own: int = lobby.slots[_place].team
	for i: int in lobby.slots.size():
		var slot: Dictionary = lobby.slots[i]
		var plate := ChoicePlate.create(slot.team == own, slot.is_bot and lobby.is_host)
		plate.pressed.connect(_change_bot.bind(i))
		_plates.append(plate)
	for team: int in [own, 1 - own]:
		if team != own:
			_teams.add_child(_divider())
		for i in _plates.size():
			if _sides[i] == team:
				_teams.add_child(_plates[i])
	Motion.enter_all(_teams.get_children())


## A nail between the two sides.
func _divider() -> Control:
	var nail := Control.new()
	nail.custom_minimum_size = Vector2(56, 0)
	nail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nail.draw.connect(func() -> void:
		var middle := nail.size * 0.5
		var end := nail.size.y
		nail.draw_colored_polygon([Vector2(middle.x - 5, 6), Vector2(middle.x + 5, 6), Vector2(middle.x, end)], Style.BRASS)
		nail.draw_colored_polygon([Vector2(middle.x, 6), Vector2(middle.x + 5, 6), Vector2(middle.x, end)], Style.BRASS.darkened(0.4))
		nail.draw_colored_polygon([Vector2(middle.x - 12, 0), Vector2(middle.x + 12, 0), Vector2(middle.x + 8, 7), Vector2(middle.x - 8, 7)], Style.BRASS.lightened(0.25))
	)
	return nail


func _change_bot(index: int) -> void:
	var kinds := Commanders.LIST.keys()
	session.set_commander(index, kinds[(kinds.find(_shown.slots[index].commander) + 1) % kinds.size()])
	Sounds.play("click")


## Everybody sees what the player thinks about.
func _choose(kind: int) -> void:
	if _is_locked or not _is_open():
		# The click has already moved the mark.
		for k in _cards:
			_cards[k].set_pressed_no_signal(k == _kind)
		return
	_show(kind)
	session.set_commander(_place, kind)


func _finish() -> void:
	if _is_open() and not _is_locked:
		_is_locked = true
		Commanders.prefer(_kind)
		session.set_commander(_place, _kind)
		session.lock_commander()
		_stage.swear()
		_show_cards()
		_confirm.disabled = true
		_confirm.self_modulate = Color(4.0, 3.2, 2.4)
		_confirm.create_tween().tween_property(_confirm, "self_modulate", Color.WHITE, 0.7)
		Motion.pulse(_crests[_kind], 0.4)
		Sounds.play("place", 0.75)
		Sounds.play("giant_step")


func _unhandled_key_input(event: InputEvent) -> void:
	if not _is_open() or not event.is_pressed():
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


## The one that is chosen, the one under the mouse, the others, and those that are out of reach.
func _show_card(kind: int) -> void:
	var card := _cards[kind]
	var is_chosen := kind == _kind
	card.disabled = _is_locked and not is_chosen
	var is_bright := is_chosen or card.is_hovered() and not card.disabled
	_crests[kind].modulate = Color.WHITE if is_bright else Color(0.72, 0.7, 0.7)
	var inside: Control = card.get_child(0)
	inside.modulate.a = 0.35 if card.disabled else 1.0


func _show_cards() -> void:
	for kind in _cards:
		_show_card(kind)


func _show(kind: int) -> void:
	for k in _cards:
		_cards[k].set_pressed_no_signal(k == kind)
	if kind == _kind:
		return
	var is_first := _kind == -1
	_kind = kind
	_show_cards()
	Motion.pulse(_crests[kind], 0.25)
	var commander := Commanders.of(kind)
	_stage.display(kind)
	_voice.say(kind, "chosen")
	_name.text = commander.title
	_name.add_theme_color_override("font_color", Commanders.color(_kind).lerp(Style.WHITE_HEAT, 0.3).lightened(0.15))
	_role.text = "%s   ·   %s" % [tr(commander.role), tr(DIFFICULTIES[commander.difficulty])]
	_summary.text = commander.summary
	for what in _strengths:
		_strengths[what].display(commander.strengths[what], is_first)
	# How far it reclaims wrecks: from 10 to 19 m, like the others from 1 to 5.
	var reach := roundi(GameSim.reclaim_radius(kind))
	_reach.display(clampi(roundi((reach - 7) / 2.5), 1, 5), is_first)
	_reach_note.text = tr("within %d m") % reach
	_show_team_rule(GameSim.team_rule(kind, _shown.has_round_rule))
	_abilities[0].display(commander.passive, [])
	for i in 4:
		var marks: Array[String] = []
		for mark: String in AbilityRow.MARKS:
			if i in commander[mark]:
				marks.append(mark)
		_abilities[i + 1].display(commander.abilities[i], marks)
	_arrive([_name, _role, _summary], Motion.FROM_BELOW)
	_arrive(_abilities, Motion.FROM_RIGHT)


func _show_team_rule(rule: Vector2) -> void:
	var dealt := roundi(rule.x * 100.0) - 100
	var taken := roundi(rule.y * 100.0) - 100
	_dealt.visible = dealt != 0 or taken == 0
	_taken.visible = taken != 0
	_dealt.text = "no difference"
	if dealt != 0:
		_dealt.text = (tr("deals %d%% more damage") if dealt > 0 else tr("deals %d%% less damage")) % absi(dealt)
	_taken.text = (tr("takes %d%% more damage") if taken > 0 else tr("takes %d%% less damage")) % absi(taken)
	_dealt.add_theme_color_override("font_color", Style.DIM if dealt == 0 else BETTER if dealt > 0 else Style.EMBER)
	_taken.add_theme_color_override("font_color", Style.EMBER if taken > 0 else BETTER)


## One after another, but all of them can be read at once.
func _arrive(controls: Array, from: Vector2) -> void:
	Motion.enter_all(controls, from)
	for control: Control in controls:
		control.modulate.a = 0.55
