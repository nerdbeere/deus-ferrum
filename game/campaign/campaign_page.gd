class_name CampaignPage
extends Control
## The campaign in the menu: all acts on the left, and the chosen mission on the right. It
## tells the story around the missions, and lets the player choose the gifts. The map shows
## the road, and below the list stands how long the ember lasts and who of the three lives.

signal started(mission: int)
signal walk_started

## Stands for the walk, in place of the number of a mission.
const WALK := -1

var _mission := 0
var _picture := TextureRect.new()
var _walk: Button
var _map := RoadMap.new()
var _nights := Style.title("", 46, Style.EMBER)
var _nights_text := Style.label("", 17, Style.DIM)
var _children: Array[Label] = []
var _company := Style.label("", 15, Color(Style.BONE, 0.6))
var _entries: Array[Button] = []
var _kind := Style.heading("")
var _title := Style.title("", 58, Style.WHITE_HEAT)
var _enemy := Style.label("", 20)
var _crest := TextureRect.new()
var _about := Style.label("", 21)
var _gift_heading := Style.heading("")
var _gifts := HBoxContainer.new()
var _gift_buttons: Array[Button] = []
var _start: Button
var _continue: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var back := ColorRect.new()
	back.color = Style.SOOT
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.anchor_left = 0.18
	_add_shade(Vector2(1, 0), [Style.SOOT, Style.SOOT, Color(Style.SOOT, 0.0)], [0.0, 0.2, 0.55])
	_add_shade(Vector2(0, 1), [Color(Style.SOOT, 0.0), Color(Style.SOOT, 0.97)], [0.4, 0.78])
	_build_list()
	_build_mission()
	add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_map.anchor_left = 0.36
	_map.offset_right = -56
	_map.offset_top = 34
	_map.offset_bottom = 204
	_map.chosen.connect(_choose)


func _add_shade(to: Vector2, colors: PackedColorArray, offsets: PackedFloat32Array) -> void:
	var gradient := Gradient.new()
	gradient.colors = colors
	gradient.offsets = offsets
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = to
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_list() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 46)
	column.custom_minimum_size = Vector2(360, 0)
	column.add_child(Style.title("The Last Ember", 54))
	column.add_child(_gap(20))
	column.add_child(Style.heading("Act one: The Gathering"))
	_walk = Style.entry(Campaign.WALK.title, 34, _choose.bind(WALK))
	column.add_child(_walk)
	for i in Campaign.MISSIONS.size():
		var entry := Style.entry(Campaign.MISSIONS[i].title, 34, _choose.bind(i))
		column.add_child(entry)
		_entries.append(entry)
	for act: Array in Campaign.LATER:
		column.add_child(_gap(14))
		column.add_child(Style.heading(act[0]))
		for title: String in act[1]:
			column.add_child(Style.title(title, 24, Color(Style.BONE, 0.28)))
	column.add_child(_gap(8))
	column.add_child(Style.label("Acts two and three are not playable yet.", 15, Color(Style.BONE, 0.5)))
	column.add_child(_gap(10))
	column.add_child(Style.heading("The ember of Lastlight"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	row.add_child(_nights)
	_nights_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nights_text.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_nights_text)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 16)
	column.add_child(names)
	for child in Campaign.CHILDREN:
		var label := Style.label(child.capitalize(), 21)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		names.add_child(label)
		_children.append(label)
	column.add_child(_company)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	column.add_child(Style.entry("Hear the prologue", 24, _tell_prologue))
	column.add_child(Style.entry("Back", 30, hide))


func _build_mission() -> void:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.anchor_left = 0.36
	column.anchor_right = 1.0
	column.anchor_bottom = 1.0
	column.offset_right = -56
	column.offset_bottom = -46
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_kind)
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.custom_minimum_size = Vector2(38, 46)
	row.add_child(_crest)
	row.add_child(_enemy)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(600, 0)
	column.add_child(_about)
	column.add_child(_gap(6))
	column.add_child(_gift_heading)
	_gifts.add_theme_constant_override("separation", 12)
	column.add_child(_gifts)
	for i in 2:
		var button := Style.button("", _choose_gift.bind(i))
		button.toggle_mode = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(390, 76)
		button.add_theme_font_size_override("font_size", 18)
		_gifts.add_child(button)
		_gift_buttons.append(button)
	column.add_child(_gap(10))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_continue = Style.primary("Next mission", func() -> void: _choose(_mission + 1))
	buttons.add_child(_continue)
	_start = Style.primary("March", _march)
	buttons.add_child(_start)


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Texts that are put together do not follow a new language on their own.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show()


func open() -> void:
	show()
	# The first mission that is still to be won.
	_mission = 0
	while _mission < Campaign.MISSIONS.size() - 1 and Campaign.is_won(_mission):
		_mission += 1
	if not Campaign.has_walked() and not Campaign.is_won(0):
		_mission = WALK
	_show()


## Back from a match: fight it again, or hear how it ends.
func go_on(what: String, mission: int) -> void:
	_mission = mission
	_show()
	if what == "retry":
		started.emit(mission)
	elif what == "walked":
		Campaign.hear_prologue()
		_tell(Campaign.PROLOGUE.slice(Campaign.AFTER_WALK))
	else:
		_tell(Campaign.MISSIONS[mission].outro)


func _tell_prologue() -> void:
	Campaign.hear_prologue()
	_tell(Campaign.PROLOGUE)


func _tell(scenes: Array) -> Story:
	var story := Story.create(scenes)
	add_child(story)
	return story


func _march() -> void:
	if _mission == WALK:
		walk_started.emit()
		return
	var mission := _mission
	var scenes: Array = Campaign.MISSIONS[mission].intro
	if not Campaign.has_heard_prologue():
		# Without the walk, the story begins here.
		Campaign.hear_prologue()
		scenes = Campaign.PROLOGUE + scenes
	_tell(scenes).ended.connect(func() -> void: started.emit(mission))


func _choose(mission: int) -> void:
	_mission = mission
	_show()


func _choose_gift(choice: int) -> void:
	Campaign.choose_gift(_mission, choice)
	_show()


func _show() -> void:
	var is_walk := _mission == WALK
	var mission: Dictionary = Campaign.WALK if is_walk else Campaign.MISSIONS[_mission]
	var is_won := not is_walk and Campaign.is_won(_mission)
	_walk.add_theme_color_override("font_color", Style.EMBER if is_walk else Style.BONE if Campaign.has_walked() else Style.DIM)
	for i in _entries.size():
		_entries[i].disabled = not Campaign.is_open(i)
		_entries[i].add_theme_color_override("font_color", Style.EMBER if i == _mission else Style.BONE if Campaign.is_won(i) else Style.DIM)
		_entries[i].add_theme_color_override("font_disabled_color", Color(Style.BONE, 0.28))
	_picture.texture = Campaign.picture(mission.picture)
	_map.mission = _mission
	_nights.text = str(Campaign.nights())
	_nights_text.text = tr_n("night left", "nights left", Campaign.nights())
	for i in _children.size():
		var is_alive := Campaign.living() >> i & 1 != 0
		_children[i].modulate = Color.WHITE if is_alive else Color(1, 1, 1, 0.3)
		_children[i].tooltip_text = "Marches with Kiln in every mission." if is_alive else "Died on the march."
	_company.text = tr("%d others march with them.") % Campaign.company()
	_kind.text = tr(Campaign.PLACES[mission.place]) + "   " + tr(mission.kind)
	_title.text = mission.title
	_crest.texture = Commanders.of(GameSim.KILN if is_walk else mission.enemy).crest
	_enemy.text = tr(Commanders.of(GameSim.KILN).title) if is_walk else tr("Against %s") % tr(Commanders.of(mission.enemy).title)
	_about.text = mission.about
	_gift_heading.visible = is_won
	_gifts.visible = is_won
	_continue.visible = is_walk and Campaign.has_walked()
	if is_walk:
		if Campaign.has_walked():
			var saved := Campaign.walk_saved()
			_about.text = tr(mission.about) + "\n" + (tr_n("%d child followed Kiln out of the furnace.", "%d children followed Kiln out of the furnace.", saved) % saved)
		_start.text = "Walk again" if Campaign.has_walked() else "Walk"
		return
	var chosen := Campaign.gift(_mission)
	_gift_heading.text = "Choose what the ember gives to Kiln" if chosen < 0 else "The gift of the ember. It works in every mission."
	for i in 2:
		var gift: Array = Campaign.GIFTS[_mission * 2 + i]
		_gift_buttons[i].text = tr(gift[0]) + "\n" + tr(gift[1])
		_gift_buttons[i].set_pressed_no_signal(i == chosen)
	_start.text = "Fight again" if is_won else "March"
	# The gift comes first.
	_continue.visible = is_won and chosen >= 0 and _mission + 1 < Campaign.MISSIONS.size()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()
