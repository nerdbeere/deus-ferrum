class_name TechTree
extends Control
## The specializations of the own saint. At first, three cards: the player picks one of them.
## Two cards appear when the team reaches a fork of its tree, and the player takes one. The
## whole tree can be seen at any time, and the player can change the specialization there.

signal picked(specialization: int)
signal chosen(fork: int, option: int)

## Three of them fit next to the command panel.
const CARD := Vector2(312, 126)
## From the lower edge of the screen to the cards.
const OFFER_BOTTOM := 236.0

var _saint := 0
var _offer: VBoxContainer
var _offer_title: Label
## What the cards offer: -2 nothing, -1 a specialization, or else a fork.
var _offered := -2
var _cards: Array[ChoiceCard] = []
var _all: CenterContainer
var _plate: Container
var _tabs: Array[ChoiceCard] = []
var _rows: Array[ChoiceCard] = []
var _change: Button
var _note: Label
## Which specialization the panel shows.
var _shown := 0
var _current := -1


static func create(saint: int) -> TechTree:
	var tree := TechTree.new()
	tree._saint = saint
	return tree


func _init() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_offer = VBoxContainer.new()
	_offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offer.add_theme_constant_override("separation", 6)
	add_child(_offer)
	_offer_title = Style.label("", 22, Style.WHITE_HEAT)
	_offer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offer_title.add_theme_constant_override("outline_size", 8)
	_offer_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_offer.add_child(_offer_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_offer.add_child(row)
	for option in 3:
		var card := ChoiceCard.create(_saint)
		card.option = option
		card.action = "item_%d" % (option + 1)
		card.pressed.connect(func() -> void: take(option))
		row.add_child(card)
		_cards.append(card)
	_offer.hide()
	_offer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(OFFER_BOTTOM))
	_offer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_offer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel()


func _build_panel() -> void:
	_all = CenterContainer.new()
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_all)
	_all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate = Plate.create(20)
	_plate.mouse_filter = Control.MOUSE_FILTER_STOP
	_all.add_child(_plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_plate.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Style.title("Specializations", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Style.button("Close", toggle)
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(close)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for i in 3:
		var tab := ChoiceCard.create(_saint)
		tab.option = i
		tab.custom_minimum_size = Vector2(296, 112)
		tab.pressed.connect(func() -> void: _show_tree(i))
		tabs.add_child(tab)
		_tabs.append(tab)
	column.add_child(Overlay.Rule.create(900))
	var levels := GameSim.fork_levels()
	for fork in levels.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var level := Style.label(tr("Level %d") % levels[fork], 18, Style.EMBER)
		level.custom_minimum_size.x = 92
		level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(level)
		for option in 2:
			var card := ChoiceCard.create(_saint)
			card.fork = fork
			card.option = option
			card.custom_minimum_size = Vector2(394, 92)
			card.pressed.connect(func() -> void:
				if _shown == _current:
					chosen.emit(fork, option)
			)
			row.add_child(card)
			_rows.append(card)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	column.add_child(foot)
	_note = Style.label("", 16, Color(Style.BONE, 0.85))
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note)
	_change = Style.button("Change to this", func() -> void: picked.emit(_shown))
	_change.focus_mode = Control.FOCUS_NONE
	foot.add_child(_change)
	_all.hide()


func _show_tree(specialization: int) -> void:
	_shown = specialization
	for card in _rows:
		card.specialization = specialization


func toggle() -> void:
	_all.visible = not _all.visible
	if _all.visible:
		_show_tree(maxi(_current, 0))
		Motion.enter(_plate, Motion.FROM_BELOW * 0.6, 0.0, Motion.SHORT)


## Make room below the cards for `height` pixels.
func lift(height: float) -> void:
	var bottom := -OFFER_BOTTOM - height
	if _offer.offset_bottom != bottom:
		_offer.offset_bottom = bottom
		_offer.offset_top = bottom


## The cards of the current choice.
func offer() -> Control:
	return _offer


func is_open() -> bool:
	return _all.visible


## Take one of the cards. False if there is nothing to take.
func take(option: int) -> bool:
	if _offered < -1 or not _cards[option].visible:
		return false
	if _offered == -1:
		picked.emit(option)
	else:
		chosen.emit(_offered, option)
	Motion.pulse(_cards[option], 0.05)
	return true


func update(sim: GameSim) -> void:
	_current = sim.specialization() - 1
	var wanted := -1 if _current < 0 else sim.open_fork() if sim.open_fork() >= 0 else -2
	if wanted != _offered:
		_offered = wanted
		_offer_title.text = "Choose your specialization. Its unit joins every wave." if wanted == -1 else "Choose an upgrade"
		for i in _cards.size():
			_cards[i].visible = wanted == -1 or i < 2
			_cards[i].fork = wanted
			_cards[i].specialization = i if wanted == -1 else _current
			_cards[i].state = ChoiceCard.State.OPEN
		if wanted > -2:
			Motion.enter(_offer, Motion.FROM_BELOW, 0.0)
		else:
			Motion.leave(_offer)
	if _all.visible:
		_update_panel(sim)


func _update_panel(sim: GameSim) -> void:
	for i in _tabs.size():
		_tabs[i].specialization = i
		_tabs[i].state = ChoiceCard.State.TAKEN if i == _current else ChoiceCard.State.OPEN
		_tabs[i].is_marked = i == _shown
	var choices := sim.choices()
	var open := sim.open_fork()
	for card in _rows:
		var taken := int(choices[card.fork]) if _shown == _current else 0
		var state := ChoiceCard.State.LATER
		if taken == card.option + 1:
			state = ChoiceCard.State.TAKEN
		elif taken > 0:
			state = ChoiceCard.State.LOST
		elif card.fork == open and _shown == _current:
			state = ChoiceCard.State.OPEN
		card.state = state
	var wait := ceili(sim.relight_seconds())
	_change.visible = _shown != _current
	_change.disabled = wait > 0
	_change.text = tr("Change to this") if _current >= 0 else tr("Choose this")
	if wait > 0:
		_note.text = tr("The new fires need %d more seconds.") % wait
	elif _shown == _current or _current < 0:
		_note.text = ""
	else:
		_note.text = tr("You lose all upgrades of the old tree. For %d seconds, you have\nno own units and cannot choose. Then you choose again, up to your level.") % GameSim.relight_time()


## A specialization, or one of the two choices at a fork.
class ChoiceCard extends Control:
	signal pressed

	enum State { LATER, OPEN, TAKEN, LOST }

	var _saint := 0
	var specialization := 0:
		set(value):
			if value != specialization:
				queue_redraw()
			specialization = value
	## -1 for the specialization itself.
	var fork := -1:
		set(value):
			if value != fork:
				queue_redraw()
			fork = value
	var option := 0
	## Key that takes it, or empty.
	var action := ""
	var state := State.LATER:
		set(value):
			if value != state:
				queue_redraw()
			state = value
	## The panel shows its tree.
	var is_marked := false:
		set(value):
			if value != is_marked:
				queue_redraw()
			is_marked = value
	static var _iron := Style.box(Color.BLACK, Color.WHITE, 2, 10)

	var _hovered := false

	static func create(saint: int) -> ChoiceCard:
		var card := ChoiceCard.new()
		card._saint = saint
		card.custom_minimum_size = TechTree.CARD
		return card

	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

	## The unit that the card is about, with its values.
	func _unit() -> int:
		return Techs.unit_of(_saint, specialization) if fork < 0 else Techs.picture_of(_saint, specialization, fork, option)

	func _get_tooltip(_at: Vector2) -> String:
		return Hud.TIPS[_unit()] if _unit() >= 0 else ""

	func _make_custom_tooltip(text: String) -> Object:
		return FactTip.create(tr(text), GameSim.unit_facts(_unit()))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if state == State.OPEN or fork < 0:
				pressed.emit()

	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		var is_lit := state in [State.OPEN, State.TAKEN]
		var own := Commanders.color(_saint)
		_iron.bg_color = Color(Style.CLAY if state == State.TAKEN else own.darkened(0.84) if state == State.OPEN else Color("1c1817"), 0.96)
		if _hovered and state == State.OPEN:
			_iron.bg_color = _iron.bg_color.lightened(0.10)
		_iron.border_color = Style.COPPER.lightened(0.2) if state == State.TAKEN else own if state == State.OPEN and (fork >= 0 or is_marked or action != "") else Color("4d4643")
		_iron.set_border_width_all(3 if is_marked or is_lit else 2)
		_iron.heat = 1.0 if state == State.TAKEN else 0.7 if state == State.OPEN else 0.0
		_iron.ember = Color(1.0, 0.62, 0.34) if state == State.TAKEN else own.lerp(Color.WHITE, 0.2)
		draw_style_box(_iron, area.grow(-1.0))
		var ink := Color(Style.BONE, 1.0 if is_lit else 0.35 if state == State.LOST else 0.65)
		var is_root := fork < 0
		var picture := Techs.unit_of(_saint, specialization) if is_root else Techs.picture_of(_saint, specialization, fork, option)
		if picture >= 0:
			@warning_ignore("integer_division")
			var cell := Rect2(picture % 4 * 128, picture / 4 * 128, 128, 128)
			draw_texture_rect_region(preload("res://game/icons.svg"), Rect2(8, 10, 58, 58), cell, Color(Style.WHITE_HEAT, ink.a))
		else:
			draw_texture_rect(Commanders.of(_saint).crest, Rect2(16, 10, 44, 55), false, Color(1, 1, 1, ink.a))
		const LEFT := 76.0
		var title := tr(Techs.NAMES[_saint][specialization]) if is_root else Techs.title_of(_saint, specialization, fork, option)
		var text := tr(Hud.TIPS[picture]).replace("\n", ": ") if is_root else Techs.text_of(_saint, specialization, fork, option)
		draw_string(Style.BOLD_FONT, Vector2(LEFT, 28), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - LEFT - 34, 20, Color(Style.WHITE_HEAT, ink.a))
		draw_multiline_string(Style.TEXT_FONT, Vector2(LEFT, 48), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - LEFT - 10, 15, 5, ink)
		if action != "":
			var key := Settings.key_label(action)
			draw_rect(Rect2(size.x - 30, 8, 22, 22), Color(0, 0, 0, 0.82))
			draw_string(Style.BOLD_FONT, Vector2(size.x - 30, 25), key, HORIZONTAL_ALIGNMENT_CENTER, 22, 16, Color.WHITE)
