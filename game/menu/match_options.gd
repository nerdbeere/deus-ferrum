class_name MatchOptions
extends VBoxContainer
## Choice of mode, map and fog, for playing alone and for the lobby.

signal mode_chosen(mode: int)
signal map_chosen(map: int)
signal fog_chosen(on: bool)
signal turrets_chosen(on: bool)
signal repair_pads_chosen(on: bool)

const MODES := {
	Session.MODE_RTS: ["Factories", "Build factories, queue units and command every one of them."],
	Session.MODE_LANES: ["Lanes", "Waves march on their own. Break the bastions that stop them. What you reclaim makes your waves bigger."],
}
const PICTURE_SIZE := Vector2(166, 104)

## The pictures are computed, which takes a moment, so only once.
static var _pictures: Array[Texture2D] = []

var _session: Session
var _modes: Dictionary[int, Button] = {}
var _maps: Array[Button] = []
var _pictures_shown: Array[TextureRect] = []
var _fog := CheckBox.new()
var _turrets := CheckBox.new()
var _repair_pads := CheckBox.new()


static func create(session: Session) -> MatchOptions:
	var options := MatchOptions.new()
	options._session = session
	return options


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	add_child(Style.heading("Mode"))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	add_child(modes)
	for mode: int in MODES:
		var card := card(func() -> void: mode_chosen.emit(mode))
		card.custom_minimum_size = Vector2(0, 116)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := inside(card)
		column.add_child(Style.title(MODES[mode][0], 28))
		var text := Style.label(MODES[mode][1], 14, Color(Style.BONE, 0.8))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(text)
		modes.add_child(card)
		_modes[mode] = card

	add_child(Style.heading("Map"))
	var maps := HBoxContainer.new()
	maps.add_theme_constant_override("separation", 8)
	add_child(maps)
	var names := _session.map_names()
	for i in names.size():
		var card := card(func() -> void: map_chosen.emit(i))
		card.custom_minimum_size = PICTURE_SIZE + Vector2(12, 34)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := inside(card)
		var picture := TextureRect.new()
		picture.custom_minimum_size = PICTURE_SIZE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(picture)
		_pictures_shown.append(picture)
		var label := Style.label(names[i], 15)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		maps.add_child(card)
		_maps.append(card)
	_fog.text = "Fog of war"
	_fog.tooltip_text = "Without it, everybody sees everything."
	_fog.toggled.connect(func(on: bool) -> void: fog_chosen.emit(on))
	_turrets.text = "Turrets"
	_turrets.tooltip_text = "Commanders may build turrets. The bastions are always there."
	_turrets.toggled.connect(func(on: bool) -> void: turrets_chosen.emit(on))
	_repair_pads.text = "Repair pads"
	_repair_pads.tooltip_text = "Commanders may build repair pads, which heal everyone around them."
	_repair_pads.toggled.connect(func(on: bool) -> void: repair_pads_chosen.emit(on))
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 22)
	for box: CheckBox in [_fog, _turrets, _repair_pads]:
		rules.add_child(box)
	add_child(rules)


## Make the picture of one more map, if any is missing. One per frame keeps things smooth.
static func prepare(session: Session) -> void:
	if _pictures.size() < session.map_names().size():
		_pictures.append(ImageTexture.create_from_image(session.map_picture(_pictures.size())))


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		prepare(_session)
	for i in _pictures.size():
		_pictures_shown[i].texture = _pictures[i]


## `choice` has the mode, the map, fog, turrets and repair_pads.
func display(choice: Dictionary, may_change: bool) -> void:
	for m in _modes:
		_modes[m].set_pressed_no_signal(m == choice.mode)
		_modes[m].disabled = not may_change and m != choice.mode
	for i in _maps.size():
		_maps[i].set_pressed_no_signal(i == choice.map)
		_maps[i].disabled = not may_change and i != choice.map
	_fog.set_pressed_no_signal(choice.fog)
	_turrets.set_pressed_no_signal(choice.turrets)
	_repair_pads.set_pressed_no_signal(choice.repair_pads)
	for box: CheckBox in [_fog, _turrets, _repair_pads]:
		box.disabled = not may_change


static func card(action: Callable) -> Button:
	var card := Style.button("", action)
	card.toggle_mode = true
	var plain := Style.box(Color(Style.IRON, 0.55), Color(Style.BRASS, 0.35), 1, 6)
	var hover := Style.box(Color(Style.IRON, 0.9), Style.BRASS, 1, 6)
	var chosen := Style.box(Color(Style.DRIED_BLOOD, 0.55), Style.EMBER, 2, 6)
	for box: StyleBoxFlat in [plain, hover, chosen]:
		box.corner_detail = 1
	card.add_theme_stylebox_override("normal", plain)
	card.add_theme_stylebox_override("disabled", plain)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", chosen)
	card.add_theme_stylebox_override("hover_pressed", chosen)
	return card


static func inside(card: Button) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["left", "right"] else 5)
	card.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	margin.add_child(column)
	return column
