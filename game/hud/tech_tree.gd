class_name TechTree
extends Control
## The lane upgrades of the own saint: one branch for each works, and four steps in each. The
## match goes on behind it.

signal closed
## The player wants the next step of this works.
signal wanted(kind: int)
## The player wants an experimental.
signal sent(kind: int)

const BRANCH := 300.0

var _saint := 0
var _nodes: Array[TechNode] = []
var _giants: Array[GiantCard] = []
var _advice: Label
var _plate: Container


static func create(saint: int) -> TechTree:
	var tree := TechTree.new()
	tree._saint = saint
	return tree


func _init() -> void:
	theme = Style.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate = Plate.create(22)
	_plate.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_plate.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	var crest := TextureRect.new()
	crest.texture = Commanders.of(_saint).crest
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.custom_minimum_size = Vector2(54, 54)
	head.add_child(crest)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	words.add_child(Style.title("The Forge", 40))
	_advice = Style.label("", 17, Color(Style.BONE, 0.8))
	words.add_child(_advice)
	var close := Style.button("Close", closed.emit)
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(close)
	column.add_child(Overlay.Rule.create(BRANCH * 3 + 40))
	var branches := HBoxContainer.new()
	branches.add_theme_constant_override("separation", 20)
	column.add_child(branches)
	for works in Techs.WORKS:
		var branch := VBoxContainer.new()
		branch.add_theme_constant_override("separation", 12)
		branches.add_child(branch)
		var title := Style.label(tr(Hud.TIPS[works]).get_slice("\n", 0), 22, Style.WHITE_HEAT)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		branch.add_child(title)
		# From the ground up, like the works themselves.
		for step in range(Techs.STEPS, 0, -1):
			var node := TechNode.create(_saint, works, step)
			node.pressed.connect(func() -> void: wanted.emit(works))
			branch.add_child(node)
			_nodes.append(node)
	var note := Style.label("Each step adds a crew and makes all units of your waves 6% stronger. Only one of the three works can reach the last step.", 16, Color(Style.BONE, 0.6))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	column.add_child(Overlay.Rule.create(BRANCH * 3 + 40))
	var heading := Style.label("Or send an experimental with the next wave. It helps once, and at once.", 18, Style.WHITE_HEAT)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var giants := HBoxContainer.new()
	giants.add_theme_constant_override("separation", 20)
	column.add_child(giants)
	for i in Techs.GIANTS.size():
		var card := GiantCard.new()
		card.index = i
		card.pressed.connect(func() -> void: sent.emit(Techs.GIANTS[i]))
		giants.add_child(card)
		_giants.append(card)


func open() -> void:
	show()
	Motion.enter(_plate, Motion.FROM_BELOW * 0.6, 0.0, Motion.SHORT)


func update(sim: GameSim) -> void:
	if not visible:
		return
	var is_home := sim.can_forge()
	_advice.text = "Choose what your works bring to the lanes." if is_home else tr("Your works only obey you in your base. Return with %s.") % Settings.key_label("recall")
	_advice.modulate = Color.WHITE if is_home else Color(1.0, 0.72, 0.4)
	for node in _nodes:
		var works := sim.building(sim.find_building(node.works))
		if not works.is_empty():
			node.follow(works, sim.metal(), is_home)
	for card in _giants:
		card.follow(sim, is_home)


## One step of a branch.
class TechNode extends Control:
	signal pressed

	enum State { DONE, BUSY, NEXT, LATER, CLOSED }

	const SIZE := Vector2(TechTree.BRANCH, 74)

	var works := 0
	var step := 0
	var _saint := 0
	var _state := State.LATER
	var _price := 0
	var _is_ready := false
	var _share := 0.0
	var _hovered := false

	static func create(saint: int, works_: int, step_: int) -> TechNode:
		var node := TechNode.new()
		node._saint = saint
		node.works = works_
		node.step = step_
		node.custom_minimum_size = SIZE
		return node

	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if _state == State.NEXT:
				pressed.emit()
				if not _is_ready:
					Motion.refuse(self)

	func follow(building: Dictionary, metal: float, is_home: bool) -> void:
		var level: int = building.level
		var is_busy: bool = building.built < 1.0
		var state := State.LATER
		if step < level or step == level and not is_busy:
			state = State.DONE
		elif step == level:
			state = State.BUSY
		elif step == level + 1 and building.price >= 0.0:
			state = State.NEXT
		elif step == Techs.STEPS and building.is_closed:
			state = State.CLOSED
		if state == State.DONE and _state == State.BUSY:
			Motion.pulse(self, 0.05)
		_state = state
		_price = roundi(building.price)
		_is_ready = state == State.NEXT and is_home and not is_busy and building.price <= metal
		_share = building.built
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _is_ready else CURSOR_ARROW
		queue_redraw()

	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		var is_own := Techs.has_name(step)
		var lit := _state == State.DONE or _is_ready
		# The way up from the step below.
		if step > 1:
			var x := size.x * 0.5
			draw_line(Vector2(x, size.y), Vector2(x, size.y + 12), Style.EMBER if _state in [State.DONE, State.BUSY] else Color(1, 1, 1, 0.16), 4.0)
		var fill := Color("4a2410") if _state == State.DONE else Color("33200f") if _is_ready else Color("1a191d")
		var border := Style.EMBER if _state == State.DONE else Style.WHITE_HEAT if _is_ready else Color("4a4745")
		if _hovered and _is_ready:
			fill = fill.lightened(0.1)
		draw_rect(area, fill)
		if _state == State.BUSY:
			draw_rect(Rect2(0, 0, size.x * _share, size.y), Color(Style.EMBER, 0.28))
		draw_rect(area.grow(-1.0), border, false, 3.0 if step == Techs.STEPS else 2.0)
		if is_own:
			# The mark of the saint.
			var crest: Texture2D = Commanders.of(_saint).crest
			draw_texture_rect(crest, Rect2(size.x - 46, size.y - 44, 38, 38), false, Color(1, 1, 1, 0.9 if lit else 0.3))
		var ink := Color(Style.BONE, 1.0 if lit or _state == State.BUSY else 0.55)
		var title := Style.WHITE_HEAT if is_own and lit else ink
		draw_string(Style.BOLD_FONT, Vector2(12, 23), tr(Techs.name_of(_saint, works, step)), HORIZONTAL_ALIGNMENT_LEFT, size.x - 84, 19, title)
		var lines := Techs.text_of(_saint, works, step).split("\n")
		for i in lines.size():
			draw_string(Style.TEXT_FONT, Vector2(12, 43 + i * 17), lines[i], HORIZONTAL_ALIGNMENT_LEFT, size.x - 62 if is_own else size.x - 20, 15, ink)
		if _state == State.NEXT:
			SkillButton.draw_ingot(self, Vector2(size.x - 62, 17), 0.6, title)
			draw_string(Style.BOLD_FONT, Vector2(size.x - 50, 23), str(_price), HORIZONTAL_ALIGNMENT_RIGHT, 40, 18, title)
		elif _state == State.CLOSED:
			draw_string(Style.TEXT_FONT, Vector2(size.x - 112, 22), tr("Closed"), HORIZONTAL_ALIGNMENT_RIGHT, 100, 15, Color(Style.BONE, 0.5))


## One experimental: a picture, what it does, and its price.
class GiantCard extends Control:
	signal pressed

	var index := 0
	var _is_ready := false
	var _is_waiting := false
	var _hovered := false

	func _init() -> void:
		custom_minimum_size = Vector2(TechTree.BRANCH, 78)

	func _ready() -> void:
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw()
		)
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw()
		)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit()
			if not _is_ready:
				Motion.refuse(self)

	func follow(sim: GameSim, is_home: bool) -> void:
		var kind := Techs.GIANTS[index]
		var was_waiting := _is_waiting
		_is_waiting = sim.sent_giant() == kind
		_is_ready = is_home and sim.sent_giant() < 0 and GameSim.send_price(kind) <= sim.metal()
		if _is_waiting and not was_waiting:
			Motion.pulse(self, 0.05)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _is_ready else CURSOR_ARROW
		queue_redraw()

	func _draw() -> void:
		var kind := Techs.GIANTS[index]
		var area := Rect2(Vector2.ZERO, size)
		var lit := _is_ready or _is_waiting
		var fill := Color("4a2410") if _is_waiting else Color("33200f") if _is_ready else Color("1a191d")
		draw_rect(area, fill.lightened(0.1) if _hovered and _is_ready else fill)
		draw_rect(area.grow(-1.0), Style.EMBER if _is_waiting else Style.WHITE_HEAT if _is_ready else Color("4a4745"), false, 2.0)
		var ink := Color(Style.BONE, 1.0 if lit else 0.55)
		var title := Style.WHITE_HEAT if lit else ink
		draw_string(Style.BOLD_FONT, Vector2(12, 23), tr(Hud.TIPS[kind]).get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, size.x - 120, 19, title)
		var width := Style.BOLD_FONT.get_string_size(tr(Hud.TIPS[kind]).get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		draw_string(Style.TEXT_FONT, Vector2(20 + width, 23), tr(Techs.PHASES[index]), HORIZONTAL_ALIGNMENT_LEFT, 90, 15, Color(Style.EMBER, 1.0 if lit else 0.6))
		var lines := tr(Techs.POWERS[index]).split("\n")
		for i in lines.size():
			draw_string(Style.TEXT_FONT, Vector2(12, 43 + i * 17), lines[i], HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 15, ink)
		if _is_waiting:
			draw_string(Style.BOLD_FONT, Vector2(size.x - 130, 23), tr("Comes next"), HORIZONTAL_ALIGNMENT_RIGHT, 120, 16, Style.EMBER)
		else:
			SkillButton.draw_ingot(self, Vector2(size.x - 62, 17), 0.6, title)
			draw_string(Style.BOLD_FONT, Vector2(size.x - 50, 23), str(roundi(GameSim.send_price(kind))), HORIZONTAL_ALIGNMENT_RIGHT, 40, 18, title)
