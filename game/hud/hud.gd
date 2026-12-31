class_name Hud
extends CanvasLayer
## Everything on the screen during a match, except the world itself.

signal ability_clicked(ability: int)
signal learn_clicked(ability: int)
signal attack_clicked
signal stop_clicked
signal build_menu_clicked
signal recall_clicked
signal upgrade_clicked
## A unit to queue (or to take back, with a negative count), or a building to place.
signal item_clicked(kind: int, count: int)
signal factory_clicked(id: int)
signal repeat_clicked
signal leave_clicked
signal minimap_clicked(place: Vector2)
signal minimap_ordered(place: Vector2)
signal end_clicked

const PRODUCTS: Array[int] = [GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK, GameSim.ARTILLERY, GameSim.COLOSSUS]
## In Lanes matches, instead of the factory.
const WORKS: Array[int] = [GameSim.BOT_WORKS, GameSim.TANK_WORKS, GameSim.AIR_WORKS]
const STRUCTURES: Array[int] = [GameSim.FACTORY, GameSim.TURRET, GameSim.RADAR_TOWER, GameSim.REPAIR_PAD]
const TIPS := {
	GameSim.BOT: "Bot\nFast and cheap. Good in masses, bad against tanks.",
	GameSim.ANTI_ARMOR: "Anti-armor\nRockets against tanks, giants and commanders. Weak against bots.",
	GameSim.TANK: "Tank\nHolds the front line. Good against bots and turrets.",
	GameSim.ARTILLERY: "Artillery\nFires rockets at targets far away, but not at close ones.",
	GameSim.COLOSSUS: "Colossus\nWalking siege machine. Only one per team at a time.",
	GameSim.FACTORY: "Factory\nProduces units. Has to be near your Core.",
	GameSim.TURRET: "Turret\nDefends the area around it.",
	GameSim.RADAR_TOWER: "Radar tower\nShows enemies far away as blips.",
	GameSim.REPAIR_PAD: "Repair pad\nRepairs allies around it.",
	GameSim.BOT_WORKS: "Bot works\nEvery level adds 6 bots and 1 anti-armor to every wave.\nIt also makes all units of your waves 4% stronger.",
	GameSim.TANK_WORKS: "Tank works\nEvery level adds 2 tanks to every wave, and artillery to every third.\nIt also makes all units of your waves 4% stronger.",
	GameSim.AIR_WORKS: "Air works\nEvery level adds 3 wasps to every wave. They fly over cliffs, and tanks\nand artillery cannot hit them.\nIt also makes all units of your waves 4% stronger.",
}
## What the next level of a building brings.
const UPGRADES := {
	GameSim.FACTORY: "Produces 35% faster",
	GameSim.TURRET: "40% more damage",
	GameSim.RADAR_TOWER: "Reaches 30% further",
	GameSim.REPAIR_PAD: "Repairs 50% faster",
	GameSim.BOT_WORKS: "+6 bots per wave",
	GameSim.TANK_WORKS: "+2 tanks per wave",
	GameSim.AIR_WORKS: "+3 wasps per wave",
}
const FIRE := Color(1.0, 0.52, 0.14)
const COOL := Color(0.35, 0.62, 1.0)
const GREEN := Color(0.35, 0.80, 0.45)

var _status: Label
var _army: Label
var _title: Label
var _crest: TextureRect
var _metal: Label
var _goal: Label
var _advice: Label
var _passive_name := ""
var _health: Control
var _charge: Control
var _level: Label
var _recall: SkillButton
var _return: Control
var _return_share := 0.0
var _return_left := 0.0
var _statistics := Statistics.new()
var _experience: Control
var _experience_share := 0.0
var _learn: Array[Button] = []
var _abilities: Array[SkillButton] = []
## Names below buttons.
var _titles: Dictionary[SkillButton, Label] = {}
var _attack: SkillButton
var _build: SkillButton
var _items: Dictionary[int, SkillButton] = {}
var _product_row: HBoxContainer
var _structure_row: BoxContainer
var _building_panel: HBoxContainer
var _building_text: Label
var _upgrade: SkillButton
var _factory_row: HBoxContainer
var _factories: Array = []
var _selected := -1
var _factories_label: Label
var _repeat: Button
var _income: Label
var _reinforcements: Label
var _clock: Label
var _wave: Label
var _core_bars: Array[Control] = []
var _core_health := [1.0, 1.0]
## 0 while protected, otherwise the seconds until it is again, or -1 if it stays open.
var _core_open := [-1, -1]
var _bastions := [0, 0]
## As many as there were at the start.
var _all_bastions := [0, 0]
var _bank: Button
var _message: Label
var _message_left := 0.0
var _names: Array[Label] = []
var _menu: Overlay
var _result: Overlay
var _minimap: Minimap
var _dread := ColorRect.new()
var _dread_share := 0.0
var _announcer := Announcer.new()
var _kill_feed := KillFeed.new()
var _numbers := DamageNumbers.new()
var _countdown := Countdown.new()
var _voice := SaintVoice.create(24)
## Only in the campaign.
var _director: Director
var _saint: Control
var _saint_health := 0.0
var _commander: Dictionary
var _is_host := false
var _has_factories := false
var _has_works := false
var _drag_box: Panel
var _wait := 0.0
var _health_share := 1.0
var _shield_share := 0.0
var _charge_share := 0.0
var _is_hot := false
var _full_health := 1.0


func _ready() -> void:
	# The edges of the screen turn red while a bastion shoots at the commander.
	var fear := ShaderMaterial.new()
	fear.shader = preload("res://game/hud/dread.gdshader")
	_dread.material = fear
	_dread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dread.hide()
	add_child(_dread)
	_dread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag_box = Panel.new()
	_drag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_box.add_theme_stylebox_override("panel", Style.box(Color(0.45, 1, 0.5, 0.12), Color(0.45, 1, 0.5, 0.9), 1, 0))
	_drag_box.hide()
	add_child(_drag_box)
	_status = _label(13)
	_status.position = Vector2(12, 8)
	add_child(_status)


## Call this once, as soon as the match is known.
func build(sim: GameSim, is_host: bool) -> void:
	_is_host = is_host
	_has_factories = sim.has_factories()
	_has_works = sim.has_works()
	if sim.mission() >= 0:
		_director = Director.create(sim)
	_commander = Commanders.of(sim.commander_kind())
	_add_top_bar(sim)
	_add_commander_panel()
	_add_command_panel(sim)
	_add_minimap(sim)
	add_child(_announcer)
	add_child(_numbers)
	# Below all panels.
	move_child(_numbers, 0)
	add_child(_countdown)
	_announcer.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_announcer.offset_top = 124
	add_child(_kill_feed)
	_kill_feed.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	_kill_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_message = _label(20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 206)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_return = _bar(18, _draw_return)
	_return.custom_minimum_size.x = 260
	add_child(_return)
	_return.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 236)
	_return.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_return.hide()
	add_child(_voice)
	_voice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 262)
	_voice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# In the campaign, there is no lobby to go back to.
	_menu = Overlay.create_menu(is_host and not _director)
	_add_overlay(_menu)
	_menu.closed.connect(toggle_menu)
	_menu.hide()
	add_child(_statistics)
	_statistics.hide()
	if _director:
		add_child(_director)
		_director.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
		_director.grow_vertical = Control.GROW_DIRECTION_BOTH
	_write_tooltips()


## Texts that are put together do not follow a new language on their own.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_write_tooltips()
		for bar in _core_bars:
			bar.queue_redraw()


func _write_tooltips() -> void:
	if _commander:
		_passive_name = tr(_commander.get("charge", _commander.passive.tip)).get_slice("\n", 0).get_slice(" (", 0)
	for i in _learn.size():
		var tip := tr("Improve this ability: 22%% stronger, 8%% less cooldown (Ctrl + %s)")
		if _abilities[i].is_locked:
			tip = tr("Learn this ability (Ctrl + %s)")
		_learn[i].tooltip_text = tip % Settings.key_label("ability_%d" % (i + 1))
	for kind in _items:
		var more := ""
		if kind in PRODUCTS:
			more = tr("Shift: 5, %s: 20. Right-click takes back.") % ("Cmd" if OS.get_name() == "macOS" else tr("Ctrl"))
		elif kind in WORKS:
			more = tr("Click to upgrade it, from wherever you are. It takes a moment, and\nevery level costs more. Nobody can destroy it.")
		elif kind != GameSim.FACTORY:
			more = tr("The commander walks there if it is too far away.")
		_items[kind].tooltip_text = (tr(TIPS[kind]) + "\n\n" + more).strip_edges()
	for button in _titles:
		_titles[button].text = tr(button.tooltip_text).get_slice("\n", 0).get_slice(" (", 0)


func update(sim: GameSim, selection: PackedInt32Array, aiming: int, attack_armed: bool, placing: int, delta: float) -> void:
	var dread := 0.45 + 0.55 * sim.dread() if sim.hunters() > 0 else 0.0
	_dread_share = move_toward(_dread_share, dread, delta * 3.0)
	_dread.visible = _dread_share > 0.0
	_dread.material.set_shader_parameter("strength", _dread_share)
	_health_share = sim.commander_health()
	_shield_share = sim.shield()
	_full_health = sim.full_health()
	_charge_share = sim.charge()
	_is_hot = sim.is_melting_down()
	_health.queue_redraw()
	_charge.queue_redraw()
	var is_alive := sim.commander() >= 0
	# Burnt out until the commander is back.
	_crest.modulate = Color.WHITE if is_alive else Color(0.28, 0.26, 0.28)
	for i in _abilities.size():
		var button := _abilities[i]
		button.seconds_left = sim.cooldown(i)
		button.cooldown = sim.cooldown(i) / sim.full_cooldown(i)
		button.is_active = aiming == i
		button.is_disabled = not is_alive
		if _has_works:
			button.rank = sim.rank(i)
			button.max_rank = sim.max_rank(i)
			if button.is_locked != (button.rank == 0):
				button.is_locked = button.rank == 0
				_write_tooltips()
			button.caption = str(sim.learn_level(i)) if button.is_locked and sim.learn_level(i) > sim.commander_level() else ""
			_learn[i].visible = sim.can_learn(i)
	if _has_works:
		_advice.text = "Choose your first ability" if _abilities.all(func(button: SkillButton) -> bool: return button.is_locked) else "Learn or improve an ability"
		_advice.visible = is_alive and _learn.any(func(button: Button) -> bool: return button.visible)
		_level.text = tr("Level %d") % sim.commander_level()
		_experience_share = sim.experience()
		_experience.queue_redraw()
	_attack.is_active = attack_armed
	_build.is_active = _structure_row.visible
	_return_left = sim.recall_left()
	_return_share = 1.0 - _return_left / sim.recall_seconds()
	_return.visible = _return_left > 0.0
	_return.queue_redraw()
	if _recall:
		_recall.is_active = _return_left > 0.0
		_recall.is_disabled = not is_alive
	if _statistics.visible:
		_statistics.display(sim)
	_minimap.update(sim, delta)
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_selected = -1
	if not selection.is_empty() and sim.unit_kind(selection[0]) == GameSim.FACTORY:
		_selected = selection[0]
	_update_building(sim, selection)
	if _has_factories:
		_factories = sim.factories()
		_update_factories()
	for kind in _items:
		var button := _items[kind]
		var is_structure := kind in STRUCTURES or kind in WORKS
		button.is_active = is_structure and placing == kind
		if kind in WORKS:
			var works := sim.building(sim.find_building(kind))
			if works.is_empty():
				continue
			var card: WorksCard = button
			card.level = works.level
			card.max_level = works.max_level
			card.caption = str(roundi(works.price)) if works.price >= 0.0 else ""
			card.cooldown = 1.0 - works.built
			card.is_busy = works.built < 1.0
			card.is_disabled = works.price < 0.0 or works.price > sim.metal()
			card.title = tr(TIPS[kind]).get_slice("\n", 0)
			card.effect = tr("Under construction") if card.is_busy else tr("Highest level") if works.price < 0.0 else tr(UPGRADES[kind])
		elif is_structure:
			button.is_disabled = sim.metal() < sim.cost(kind) or kind != GameSim.FACTORY and not is_alive
			button.caption = str(roundi(sim.cost(kind)))
		else:
			button.is_disabled = _factories.is_empty()
	for side in _core_bars.size():
		var open := 0 if sim.is_core_guarded(side) else ceili(sim.guard_return(side))
		var bastions := sim.bastions(side)
		_all_bastions[side] = maxi(_all_bastions[side], bastions)
		if _core_health[side] != sim.core_health(side) or _core_open[side] != open or _bastions[side] != bastions:
			_bastions[side] = bastions
			_core_health[side] = sim.core_health(side)
			_core_open[side] = open
			_core_bars[side].queue_redraw()
	if sim.result() != 0 and not _result:
		_show_result(sim)

	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	_metal.text = "%d" % sim.metal()
	_income.text = tr("+%d per second") % roundi(sim.income())
	if _goal:
		_update_goal()
	if _saint:
		_saint_health = sim.saint_health()
		_saint.visible = _saint_health > 0.0
		_saint.queue_redraw()
	var seconds := int(sim.seconds())
	@warning_ignore("integer_division")
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	if sim.next_wave() >= 0.0:
		_wave.text = tr("Wave in %d s") % ceili(sim.next_wave())
	if _reinforcements:
		_reinforcements.text = tr("Next wave: +%d units from the metal of your team") % sim.reinforcements()
	if _bank:
		_update_bank(sim)
	_title.text = _commander.title if is_alive else tr("Back in %d") % ceili(sim.respawn_seconds())
	_status.visible = Settings.read("display/show_stats")
	_status.text = tr("%d FPS\nserver %s ms\nnetwork %.0f ms") % [
		Engine.get_frames_per_second(), Language.decimal(sim.step_milliseconds()), sim.delay_milliseconds(),
	]
	_army.visible = not _has_works and sim.mission_waves() == 0
	_army.text = tr("%d in your army") % sim.army_size() if selection.size() < 2 else tr("%d in your army   %d selected") % [sim.army_size(), selection.size()]


## What to do now, in one sentence.
func _update_goal() -> void:
	if _director:
		_goal.text = _director.goal()
		return
	var color := Style.BONE
	if _core_open[1] != 0:
		_goal.text = "Destroy the enemy Core!"
		color = Style.WHITE_HEAT
	elif _core_open[0] != 0:
		_goal.text = "Protect your Core!"
		color = Style.EMBER
	else:
		_goal.text = "Break through on a lane, then destroy both bastions at the enemy Core."
	_goal.add_theme_color_override("font_color", color)


## A short hint for the player.
func say(text: String, sound := "deny") -> void:
	Sounds.play(sound)
	_message.text = text
	_message_left = 2.0


## Names above the other commanders.
func show_names(names: Array, camera: Camera3D) -> void:
	while _names.size() < names.size():
		var label := _label(14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(160, 20)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_child(label)
		move_child(label, 0)
		_names.append(label)
	for i in _names.size():
		var label := _names[i]
		label.visible = i < names.size() and not camera.is_position_behind(names[i].position)
		if label.visible:
			label.text = "%s  %d" % [names[i].name, names[i].level] if _has_works else names[i].name
			label.modulate = WorldView.TEAM_COLORS[names[i].side].lightened(0.45)
			var top: Vector3 = names[i].position + Vector3(0, 8.4, 0)
			label.position = camera.unproject_position(top) - Vector2(80, 18)


## News for the player, with a sound.
## What moves with each picture: the numbers of the damage, and the countdown.
func show_moment(countdown: float, camera: Camera3D, delta: float) -> void:
	_numbers.update(camera, delta)
	_countdown.update(countdown)


func show_hits(hits: PackedFloat32Array) -> void:
	_numbers.add(hits)


func announce(title: String, text: String, sound: String, color := Style.BONE) -> void:
	_announcer.announce(title, text, sound, color)


## A commander or a bastion fell.
func report_kill(sim: GameSim, kill: Dictionary) -> void:
	_kill_feed.add(kill)
	# The match itself says what the loss of a bastion means.
	if kill.victim.kind == "commander" and sim.result() == 0:
		_announcer.announce_kill(_kill_feed.describe(kill, ceili(sim.respawn_seconds())))


## A line of the player's own commander. In the campaign, the story has its own lines for
## the great moments.
func speak(sim: GameSim, moment: String, delay := 0.0) -> void:
	if _director and moment not in SaintVoice.POLITE:
		return
	create_tween().tween_callback(_voice.say.bind(sim.commander_kind(), moment)).set_delay(delay)


## Something happens there that the player should look at.
func alarm(place: Vector2) -> void:
	_minimap.alarm(place)


## Corners of the ground that the camera sees.
func show_view(corners: PackedVector2Array) -> void:
	_minimap.view = corners


## Use a unit or building of the visible panel, by its number.
func use_item(index: int) -> void:
	var row := _structure_row if _structure_row.visible else _product_row
	if row.visible and index < row.get_child_count():
		var place := row.get_child(index)
		var button: SkillButton = place if place is SkillButton else place.get_child(0)
		button.pressed.emit()


func toggle_menu() -> void:
	if _result:
		# The match is over: there is only the result to go back to.
		_result.show()
	else:
		_menu.close_settings()
		_menu.visible = not _menu.visible


## Escape was pressed. True if that closed something.
func go_back() -> bool:
	for overlay in [_result, _menu]:
		if overlay and overlay.visible:
			overlay.go_back()
			return true
	return false


## For the selected factory, or for all of them.
func toggle_repeat(sim: GameSim) -> void:
	var are_repeating := not _factories.is_empty()
	for factory in _factories:
		if _selected < 0 or factory.id == _selected:
			are_repeating = are_repeating and factory.repeat
	sim.set_repeat(_selected, not are_repeating)


## The list of all keys; the same key closes it again.
func toggle_help() -> void:
	if _menu.visible:
		toggle_menu()
		return
	toggle_menu()
	_menu.show_keybindings()


func show_build_menu(shown: bool) -> void:
	if _has_works:
		return
	_structure_row.visible = shown
	_product_row.visible = _has_factories and not shown
	_factories_label.visible = not shown and _has_factories


func is_build_menu_open() -> bool:
	# In Lanes the works are always there.
	return _structure_row.visible and not _has_works


func show_drag_box(rect: Rect2) -> void:
	_drag_box.show()
	_drag_box.position = rect.position
	_drag_box.size = rect.size


func hide_drag_box() -> void:
	_drag_box.hide()


func _add_commander_panel() -> void:
	var panel := _panel(Control.PRESET_CENTER_BOTTOM)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 14)
	panel.add_child(sides)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	sides.add_child(left)
	_crest = TextureRect.new()
	_crest.texture = _commander.crest
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.custom_minimum_size = Vector2(84, 0)
	_crest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_crest)
	if _has_works:
		_level = _label(16)
		_level.add_theme_font_override("font", Style.BOLD_FONT)
		_level.add_theme_color_override("font_color", Style.WHITE_HEAT)
		_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(_level)
		_experience = _bar(6, _draw_experience)
		_experience.mouse_filter = Control.MOUSE_FILTER_STOP
		_experience.tooltip_text = "Experience\nEnemies that die near your commander fill this bar. A full bar is a new level."
		left.add_child(_experience)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	sides.add_child(column)
	_title = Style.title("", 22)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for i: int in _commander.abilities.size():
		var ability: Dictionary = _commander.abilities[i]
		var button := SkillButton.create(ability.symbol, "ability_%d" % (i + 1), ability.tip)
		button.accent = ability.accent
		button.pressed.connect(func() -> void: ability_clicked.emit(i))
		_abilities.append(button)
		var learn := Style.button("+", learn_clicked.emit.bind(i))
		learn.focus_mode = Control.FOCUS_NONE
		learn.add_theme_font_size_override("font_size", 20)
		learn.add_theme_stylebox_override("normal", Style.box(Style.EMBER, Style.WHITE_HEAT, 2, 2))
		learn.add_theme_stylebox_override("hover", Style.box(Style.WHITE_HEAT, Style.WHITE_HEAT, 2, 2))
		learn.add_theme_color_override("font_color", Style.SOOT)
		learn.add_theme_color_override("font_hover_color", Style.SOOT)
		learn.position = Vector2(0, -8)
		learn.size = Vector2(64, 24)
		learn.hide()
		button.add_child(learn)
		_learn.append(learn)
		row.add_child(_named(button, 88))

	_health = _bar(22, _draw_health)
	column.add_child(_health)
	_charge = _bar(18, _draw_charge)
	_charge.mouse_filter = Control.MOUSE_FILTER_STOP
	_charge.tooltip_text = _commander.passive.tip
	column.add_child(_charge)
	if _has_works:
		_advice = _label(18)
		_advice.text = "Learn or improve an ability"
		_advice.add_theme_font_override("font", Style.BOLD_FONT)
		_advice.add_theme_color_override("font_color", Style.WHITE_HEAT)
		add_child(_advice)
		_advice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 212)
		_advice.grow_horizontal = Control.GROW_DIRECTION_BOTH


## A button with its name below, which is the first line of its tooltip.
func _named(button: SkillButton, width: float) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	var name_ := _label(13)
	name_.custom_minimum_size.x = width
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(name_)
	_titles[button] = name_
	return column


func _add_top_bar(sim: GameSim) -> void:
	var panel := _panel(Control.PRESET_CENTER_TOP)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	if sim.has_cores():
		# In a defense, the enemy has no Core.
		for side in 2 if sim.mission_waves() == 0 else 1:
			var bar := _bar(58 if _has_works else 38, func() -> void: _draw_core(side))
			bar.custom_minimum_size.x = 248
			bar.mouse_filter = Control.MOUSE_FILTER_STOP
			_core_bars.append(bar)
			if _has_works:
				bar.tooltip_text = "The two bastions at a Core protect it. When both have fallen, the Core is open\nuntil one of them returns. Whoever destroys the enemy Core wins."
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", -2)
	middle.custom_minimum_size.x = 96
	_clock = _label(28)
	_clock.add_theme_font_override("font", Style.BOLD_FONT)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_clock)
	if sim.next_wave() >= 0.0:
		_wave = _label(15)
		_wave.add_theme_color_override("font_color", Style.WHITE_HEAT)
		_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		middle.add_child(_wave)
	if not _core_bars.is_empty():
		row.add_child(_core_bars[0])
	row.add_child(middle)
	if _core_bars.size() > 1:
		row.add_child(_core_bars[1])
	elif _director:
		_saint = _bar(38, _draw_saint)
		_saint.custom_minimum_size.x = 248
		row.add_child(_saint)
	if _has_works or _director:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		column.add_child(line)
		line.add_child(Style.heading("Goal"))
		_goal = _label(16)
		line.add_child(_goal)
	if _has_factories:
		_bank = Style.button("", _press_bank.bind(sim))
		_bank.focus_mode = Control.FOCUS_NONE
		_bank.custom_minimum_size = Vector2(178, 0)
		_bank.tooltip_text = "Core upgrade\nMore metal per second for everyone in the team. The bank pays for it:\na quarter of all reclaimed metal goes there."
		row.add_child(_bank)


func _press_bank(sim: GameSim) -> void:
	if sim.upgrade_seconds() > 0.0:
		sim.cancel_upgrade()
	else:
		sim.upgrade_core()


func _update_bank(sim: GameSim) -> void:
	var cost := sim.upgrade_cost()
	if sim.upgrade_seconds() > 0.0:
		_bank.text = tr("Upgrading, cancel (%s)  %d") % [Settings.key_label("upgrade"), ceili(sim.upgrade_seconds())]
		_bank.disabled = false
	elif cost < 0.0:
		_bank.text = "Core at highest level"
		_bank.disabled = true
	else:
		_bank.text = tr("Core %d   bank %d / %d (%s)") % [sim.core_level(), sim.bank(), cost, Settings.key_label("upgrade")]
		_bank.disabled = sim.bank() < cost


## The saint that a defense ends with.
func _draw_saint() -> void:
	var width := _saint.size.x
	var color := WorldView.TEAM_COLORS[1]
	_saint.draw_string(Style.BOLD_FONT, Vector2(0, 14), "Brood", HORIZONTAL_ALIGNMENT_RIGHT, width, 17, color.lightened(0.45))
	_saint.draw_rect(Rect2(0, 20, width, 17), Style.SOOT)
	_saint.draw_rect(Rect2(0, 20, width * _saint_health, 17), color.darkened(0.2))
	_saint.draw_rect(Rect2(0, 20, width, 17), Color(Style.BRASS, 0.7), false)
	_draw_centered(_saint, "%d%%" % ceili(_saint_health * 100.0), Vector2(0, 34), width, 14)


## Name and state, health, and the bastions that still stand. Mirrored around the clock.
func _draw_core(side: int) -> void:
	var bar := _core_bars[side]
	var width := bar.size.x
	var color := WorldView.TEAM_COLORS[side]
	var near := HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var far := HORIZONTAL_ALIGNMENT_RIGHT if side == 0 else HORIZONTAL_ALIGNMENT_LEFT
	bar.draw_string(Style.BOLD_FONT, Vector2(0, 14), tr(["Your Core", "Enemy Core"][side]), near, width, 17, color.lightened(0.45))
	if _core_open[side] == 0:
		bar.draw_string(Style.TEXT_FONT, Vector2(0, 14), tr("Protected"), far, width, 15, Style.BONE)
	else:
		var text := tr("Open") if _core_open[side] < 0 else tr("Open for %d s") % _core_open[side]
		if _has_works:
			bar.draw_string(Style.BOLD_FONT, Vector2(0, 14), text, far, width, 15, Style.EMBER)

	var back := Rect2(0, 20, width, 17)
	bar.draw_rect(back, Style.SOOT)
	var filled: float = width * _core_health[side]
	# Both shrink towards the clock.
	bar.draw_rect(Rect2(width - filled if side == 0 else 0.0, 20, filled, 17), color.darkened(0.2))
	# A frame of light while it is protected.
	bar.draw_rect(back, Style.BONE if _core_open[side] == 0 else Color(Style.BRASS, 0.7), false, 2.0 if _core_open[side] == 0 else 1.0)
	_draw_centered(bar, "%d%%" % ceili(_core_health[side] * 100.0), Vector2(0, 34), width, 14)

	if _all_bastions[side] == 0:
		return
	var text_width := Style.TEXT_FONT.get_string_size(tr("Bastions"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	bar.draw_string(Style.TEXT_FONT, Vector2(0, 54), tr("Bastions"), near, width, 14, Color(Style.BONE, 0.85))
	for i: int in _all_bastions[side]:
		var x := text_width + 14.0 + i * 17.0
		var at := Vector2(x if side == 0 else width - x, 49)
		# The mask with its horns.
		var mask: PackedVector2Array = [at + Vector2(-7, -6), at + Vector2(-3, -3), at + Vector2(3, -3), at + Vector2(7, -6), at + Vector2(5, 3), at + Vector2(0, 7), at + Vector2(-5, 3)]
		if i < _bastions[side]:
			bar.draw_colored_polygon(mask, color.lightened(0.1))
			bar.draw_circle(at + Vector2(0, 0.5), 1.8, Style.WHITE_HEAT)
		else:
			mask.append(mask[0])
			bar.draw_polyline(mask, Color(Style.BONE, 0.35), 1.0)


static func _draw_centered(on: Control, text: String, at: Vector2, width: float, size_: int) -> void:
	on.draw_string_outline(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size_, 5, Color(0, 0, 0, 0.85))
	on.draw_string(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, size_, Color.WHITE)


func _add_command_panel(sim: GameSim) -> void:
	var panel := _panel(Control.PRESET_BOTTOM_RIGHT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	# Metal is shown where it is spent.
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 8)
	purse.tooltip_text = tr("Metal\nYou get it all the time, and from wrecks within %d m of your commander:\nthe circle on the ground shows how far it reaches.\nSpend it here.") % roundi(sim.own_reclaim_radius())
	column.add_child(purse)
	var ingot := Control.new()
	ingot.custom_minimum_size = Vector2(36, 28)
	ingot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ingot.draw.connect(func() -> void: SkillButton.draw_ingot(ingot, Vector2(16, 16), 1.05, Style.WHITE_HEAT))
	purse.add_child(ingot)
	_metal = _label(28)
	_metal.add_theme_font_override("font", Style.BOLD_FONT)
	_metal.add_theme_color_override("font_color", Style.WHITE_HEAT)
	purse.add_child(_metal)
	_income = _label(15)
	_income.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	purse.add_child(_income)
	if _has_works:
		_reinforcements = _label(14)
		column.add_child(_reinforcements)
		column.add_child(Style.heading("Strengthen your waves"))

	_army = _label(14)
	column.add_child(_army)
	_factories_label = _label(14)
	_factories_label.visible = _has_factories
	column.add_child(_factories_label)
	_factory_row = HBoxContainer.new()
	column.add_child(_factory_row)
	_product_row = HBoxContainer.new()
	_product_row.visible = _has_factories
	column.add_child(_product_row)
	for i in PRODUCTS.size():
		_add_item(_product_row, PRODUCTS[i], i)
	_structure_row = BoxContainer.new()
	_structure_row.vertical = _has_works
	column.add_child(_structure_row)
	var structures := WORKS if _has_works else STRUCTURES if _has_factories else STRUCTURES.slice(1)
	structures = structures.filter(func(kind: int) -> bool: return sim.is_allowed(kind))
	for i in structures.size():
		_add_item(_structure_row, structures[i], i)
	_structure_row.visible = _has_works
	_building_panel = HBoxContainer.new()
	column.add_child(_building_panel)
	_upgrade = SkillButton.create(SkillButton.Symbol.UPGRADE, "upgrade", "Upgrade this building. It is out of service until that is done.", 48)
	_upgrade.accent = GREEN
	_upgrade.pressed.connect(upgrade_clicked.emit)
	_building_panel.add_child(_upgrade)
	_building_text = _label(14)
	_building_panel.add_child(_building_text)
	_building_panel.hide()

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	_attack = SkillButton.create(SkillButton.Symbol.ATTACK, "attack", "Attack\nClick: attack the enemy closest to the cursor, or go there and fight on the way.\nDrag a circle: attack everything inside that area.", 48)
	_attack.accent = COOL
	_attack.pressed.connect(attack_clicked.emit)
	row.add_child(_named(_attack, 84))
	var stop := SkillButton.create(SkillButton.Symbol.STOP, "stop", "Stop", 48)
	stop.accent = COOL
	stop.pressed.connect(stop_clicked.emit)
	row.add_child(_named(stop, 84))
	if sim.has_cores():
		_recall = SkillButton.create(SkillButton.Symbol.RECALL, "recall", "Return\nStand still for 6 seconds, and your commander is back at the fountain\nbehind your Core, where it recovers quickly. Moving, fighting and\ndamage interrupt it.", 48)
		_recall.accent = COOL
		_recall.pressed.connect(recall_clicked.emit)
		row.add_child(_named(_recall, 84))
	_build = SkillButton.create(SkillButton.Symbol.BUILD, "build", "Build", 48)
	_build.accent = GREEN
	_build.pressed.connect(build_menu_clicked.emit)
	var build_ := _named(_build, 84)
	build_.visible = not _has_works
	row.add_child(build_)
	if _has_factories:
		_repeat = Style.button("", repeat_clicked.emit)
		_repeat.toggle_mode = true
		_repeat.focus_mode = Control.FOCUS_NONE
		_repeat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_repeat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_repeat.tooltip_text = "Finished units go back into the queue."
		row.add_child(_repeat)


func _add_item(row: Container, kind: int, index: int) -> void:
	var action := "item_%d" % (index + 1)
	var button := WorksCard.create_card(kind, action) if kind in WORKS else SkillButton.create_for(kind, action, "", 48)
	button.accent = GREEN if kind in STRUCTURES or kind in WORKS else COOL
	button.pressed.connect(func() -> void: item_clicked.emit(kind, _count()))
	button.taken_back.connect(func() -> void:
		if kind not in STRUCTURES and kind not in WORKS:
			item_clicked.emit(kind, -_count())
	)
	_items[kind] = button
	# The cards of the works show their names themselves.
	row.add_child(button if kind in WORKS else _named(button, 74))


static func _count() -> int:
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return 20
	return 5 if Input.is_key_pressed(KEY_SHIFT) else 1


## The menu of the selected building: its level, and what the next one brings.
func _update_building(sim: GameSim, selection: PackedInt32Array) -> void:
	var id := selection[0] if not selection.is_empty() else -1
	var building := sim.building(id) if id >= 0 else {}
	var is_core := id >= 0 and sim.unit_kind(id) == GameSim.CORE
	_building_panel.visible = is_core or not building.is_empty()
	if not _building_panel.visible:
		return
	var level: int = sim.core_level() if is_core else building.level
	var price: float = sim.upgrade_cost() if is_core else building.price
	var title := tr("Core") if is_core else tr(TIPS[building.kind]).get_slice("\n", 0)
	var effect := tr("More metal for the whole team,\npaid by the bank") if is_core else tr(UPGRADES[building.kind])
	if not is_core and building.kind not in WORKS:
		effect = tr("%s,\n40%% more health") % effect
	_upgrade.rank = 0 if is_core else level
	_upgrade.max_rank = 0 if is_core or building.max_level > 3 else building.max_level
	_upgrade.cooldown = 0.0
	if is_core and sim.upgrade_seconds() > 0.0:
		effect = tr("Upgrading. Click again to cancel: %d") % ceili(sim.upgrade_seconds())
	elif not is_core and building.built < 1.0:
		_upgrade.cooldown = 1.0 - building.built
		effect = tr("Under construction")
	elif price < 0.0:
		effect = tr("Highest level")
	_upgrade.is_disabled = price < 0.0 or price > (sim.bank() if is_core else sim.metal())
	_upgrade.caption = str(roundi(price)) if price >= 0.0 else ""
	_building_text.text = tr("%s, level %d\n%s") % [title, level, effect]


## One small button per factory: what it makes, how far, and how much is waiting.
func _update_factories() -> void:
	_factories_label.text = tr("No factory yet: press %s") % Settings.key_label("build") if _factories.is_empty() else ("This factory" if _selected >= 0 else "All factories")
	while _factory_row.get_child_count() < _factories.size():
		var button := SkillButton.create_for(GameSim.FACTORY, "", "Select this factory. Right-click on the ground then sets where its units go.", 40)
		var index := _factory_row.get_child_count()
		button.accent = COOL
		button.pressed.connect(func() -> void: factory_clicked.emit(_factories[index].id))
		_factory_row.add_child(button)
	var waiting := {}
	var are_repeating := not _factories.is_empty()
	for i in _factory_row.get_child_count():
		var button: SkillButton = _factory_row.get_child(i)
		button.visible = i < _factories.size()
		if not button.visible:
			continue
		var factory: Dictionary = _factories[i]
		var queue: PackedInt32Array = factory.queue
		var total := 0
		var is_chosen: bool = _selected < 0 or factory.id == _selected
		for k in range(0, queue.size(), 2):
			total += queue[k + 1]
			if is_chosen:
				waiting[queue[k]] = waiting.get(queue[k], 0) + queue[k + 1]
		button.picture = queue[0] if total > 0 else GameSim.FACTORY
		button.cooldown = 1.0 - factory.progress if total > 0 else 0.0
		button.caption = str(total) if total > 0 else ""
		button.is_active = factory.id == _selected
		if is_chosen:
			are_repeating = are_repeating and factory.repeat
	_repeat.set_pressed_no_signal(are_repeating)
	_repeat.text = tr("Repeat (%s)") % Settings.key_label("repeat")
	for kind in PRODUCTS:
		_items[kind].caption = str(waiting[kind]) if waiting.has(kind) else ""


## The table of what everyone did, as long as its key is held.
func show_statistics(shown: bool) -> void:
	if _result:
		return
	_statistics.visible = shown
	if shown:
		_statistics.move_to_front()


func _show_result(sim: GameSim) -> void:
	_menu.hide()
	Statistics.write_log(sim)
	@warning_ignore("integer_division")
	var time := "%d:%02d" % [int(sim.seconds()) / 60, int(sim.seconds()) % 60]
	var has_won := sim.result() > 0
	if _director:
		_show_mission_result(sim.mission(), has_won)
		return
	_result = Overlay.create_result(_is_host, has_won, [
		["Time", time],
	], _statistics if sim.has_cores() else null)
	_add_overlay(_result)
	_result.closed.connect(_result.hide)
	Sounds.play("victory" if has_won else "defeat")
	Sounds.music("hymn")
	# In front of the result, below its buttons.
	_voice.move_to_front()
	_voice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	speak(sim, "win" if has_won else "lose", 1.2)


func _show_mission_result(mission: int, has_won: bool) -> void:
	_director.queue_free()
	if has_won:
		Campaign.win(mission)
		Campaign.next = ["outro", mission]
		_result = Overlay.create_mission_result(true, "The ember is yours", "Ten thousand engines feel the warmth.")
	else:
		_result = Overlay.create_mission_result(false, "The ember is out", "Ten thousand engines stand still.")
		Sounds.speak(Campaign.voice("lost"))
	_add_overlay(_result)
	_result.retried.connect(func() -> void:
		Campaign.next = ["retry", mission]
		leave_clicked.emit()
	)
	Sounds.play("victory" if has_won else "defeat")
	Sounds.music("hymn")


## Call this after every tick.
func watch() -> void:
	if is_instance_valid(_director):
		_director.watch()


func _add_overlay(overlay: Overlay) -> void:
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.ended.connect(end_clicked.emit)
	overlay.left.connect(leave_clicked.emit)


func _add_minimap(sim: GameSim) -> void:
	var panel := _panel(Control.PRESET_BOTTOM_LEFT)
	_minimap = Minimap.create(sim)
	_minimap.looked_at.connect(minimap_clicked.emit)
	_minimap.ordered.connect(minimap_ordered.emit)
	panel.add_child(_minimap)


func _panel(corner: Control.LayoutPreset) -> Plate:
	var panel := Plate.create()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 10)
	panel.grow_vertical = Control.GROW_DIRECTION_END if corner == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_BEGIN
	match corner:
		Control.PRESET_BOTTOM_RIGHT:
			panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_BOTTOM_LEFT:
			panel.grow_horizontal = Control.GROW_DIRECTION_END
		_:
			panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return panel


static func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Style.TEXT_FONT)
	label.add_theme_color_override("font_color", Style.BONE)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	# Opaque, because the outlines of neighboring letters overlap.
	label.add_theme_color_override("font_outline_color", Style.SOOT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _bar(height: float, draw: Callable) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(draw)
	return bar


func _draw_health() -> void:
	var size := _health.size
	_health.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.05))
	# When health and shield do not fit, both get narrower.
	var total := maxf(1.0, _health_share + _shield_share)
	var health := size.x * _health_share / total
	var shield := size.x * _shield_share / total
	var color := GREEN if _health_share > 0.35 else Color(0.95, 0.35, 0.2)
	_health.draw_rect(Rect2(0, 0, health, size.y), color)
	_health.draw_rect(Rect2(0, 0, health, size.y * 0.4), color.lightened(0.18))
	_health.draw_rect(Rect2(health, 0, shield, size.y), Color(0.82, 0.86, 0.96))
	_health.draw_rect(Rect2(health, 0, shield, size.y * 0.4), Color(0.95, 0.97, 1.0))
	# One notch per 1,000.
	var notches := floori(_full_health * total / 1000.0)
	for i in range(1, notches + 1):
		var x := size.x * i * 1000.0 / (_full_health * total)
		_health.draw_line(Vector2(x, 0), Vector2(x, size.y * 0.4), Color(0, 0, 0, 0.5), 1.0)
	var text := "%d / %d" % [roundi(_health_share * _full_health), roundi(_full_health)]
	if _shield_share > 0.0:
		text += "   +%d" % roundi(_shield_share * _full_health)
	_draw_centered(_health, text, Vector2(0, size.y - 6), size.x, 15)


func _draw_return() -> void:
	var size := _return.size
	_return.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.05, 0.9))
	_return.draw_rect(Rect2(2, 2, (size.x - 4) * _return_share, size.y - 4), COOL)
	var text := tr("Returning  %s") % Language.decimal(_return_left)
	_return.draw_string_outline(Style.BOLD_FONT, Vector2(0, size.y - 4), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, 4, Style.SOOT)
	_return.draw_string(Style.BOLD_FONT, Vector2(0, size.y - 4), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Style.WHITE_HEAT)


func _draw_experience() -> void:
	_experience.draw_rect(Rect2(Vector2.ZERO, _experience.size), Color(0.04, 0.04, 0.05))
	_experience.draw_rect(Rect2(0, 0, _experience.size.x * _experience_share, _experience.size.y), Style.WHITE_HEAT)


func _draw_charge() -> void:
	var size := _charge.size
	_charge.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.05))
	var color: Color = _commander.charge_colors[0].lerp(_commander.charge_colors[1], _charge_share)
	if _is_hot:
		color = Color(1.0, 0.85, 0.5).lerp(FIRE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02))
	_charge.draw_rect(Rect2(0, 0, size.x * _charge_share, size.y), color.darkened(0.25))
	_draw_centered(_charge, "%s  %d%%" % [_passive_name, roundi(_charge_share * 100.0)], Vector2(0, size.y - 5), size.x, 13)
