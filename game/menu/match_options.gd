class_name MatchOptions
extends VBoxContainer
## Choice of map and fog, for playing alone and for the lobby.

signal map_chosen(map: int)
signal fog_chosen(on: bool)

const PICTURE_SIZE := Vector2(166, 104)

var _session: Session
var _maps: Array[Button] = []
var _pictures_shown: Array[TextureRect] = []
## The change of the light on each picture.
var _lights: Array[Tween] = []
var _fog := ToggleSwitch.new()
## The team of the player.
var _own := 0


static func create(session: Session) -> MatchOptions:
	var options := MatchOptions.new()
	options._session = session
	return options


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	add_child(Style.heading("Map"))
	var maps := HBoxContainer.new()
	maps.add_theme_constant_override("separation", 8)
	add_child(maps)
	var names := _session.map_names()
	# A second click on the chosen map must not deselect it.
	var group := ButtonGroup.new()
	for i in names.size():
		var card := card(func() -> void: map_chosen.emit(i))
		card.button_group = group
		card.mouse_entered.connect(_light_up.bind(i))
		card.mouse_exited.connect(_light_up.bind(i))
		card.custom_minimum_size = PICTURE_SIZE + Vector2(12, 40)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := inside(card)
		var picture := TextureRect.new()
		picture.custom_minimum_size = PICTURE_SIZE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(picture)
		_pictures_shown.append(picture)
		var label := Style.label(names[i], 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		# There is only one map to play on for now. The campaign has the others.
		card.visible = i == 0
		maps.add_child(card)
		_maps.append(card)
		_lights.append(null)
	_fog.text = "Fog of war"
	_fog.tooltip_text = "Without it, everybody sees everything."
	_fog.toggled.connect(func(on: bool) -> void: fog_chosen.emit(on))
	add_child(_fog)


## Until a picture is ready, the one before stays.
func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var is_complete := true
	for i in _maps.size():
		var picture := MapPictures.of(i, _own)
		if picture:
			_pictures_shown[i].texture = picture
		else:
			is_complete = false
	set_process(not is_complete)


## `choice` has the map and fog. `own` is the team of the player.
func display(choice: Dictionary, may_change: bool, own := 0) -> void:
	if own != _own:
		_own = own
		set_process(true)
	for i in _maps.size():
		_maps[i].set_pressed_no_signal(i == choice.map)
		_maps[i].disabled = not may_change and i != choice.map
		_light_up(i)
	_fog.set_pressed_no_signal(choice.fog)
	_fog.disabled = not may_change


## Only the chosen map and the map under the mouse have their full light.
func _light_up(i: int) -> void:
	var is_bright := _maps[i].button_pressed or _maps[i].is_hovered() and not _maps[i].disabled
	var light := Color.WHITE if is_bright else Color(0.7, 0.67, 0.64)
	if _lights[i]:
		_lights[i].kill()
	_lights[i] = create_tween()
	_lights[i].tween_property(_pictures_shown[i], "modulate", light, Motion.SHORT)


static func card(action: Callable) -> Button:
	var card := Style.button("", action)
	card.toggle_mode = true
	var plain := Style.box(Color(Style.IRON, 0.55), Color(Style.BRASS, 0.35), 1, 6)
	var hover := Style.box(Color(Style.IRON, 0.9), Style.BRASS, 1, 6)
	var chosen := Style.box(Color(Style.DRIED_BLOOD, 0.75), Style.WHITE_HEAT, 2, 6)
	chosen.border_width_bottom = 4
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
