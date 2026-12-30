class_name Hud
extends CanvasLayer
## Everything on the screen during a match, except the world itself.

signal ability_clicked(ability: int)
signal attack_clicked
signal stop_clicked
signal build_menu_clicked
## A unit to queue (or to take back, with a negative count), or a building to place.
signal item_clicked(kind: int, count: int)
signal factory_clicked(id: int)
signal leave_clicked
signal end_clicked

const PRODUCTS: Array[int] = [GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK, GameSim.ARTILLERY, GameSim.COLOSSUS]
const STRUCTURES: Array[int] = [GameSim.FACTORY, GameSim.TURRET, GameSim.RADAR_TOWER, GameSim.REPAIR_PAD]
## The bottom row of the keyboard, by position: it says Y instead of Z in Germany.
const ITEM_KEYS: Array[Key] = [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_G]
const TIPS := {
	GameSim.BOT: "Bot\nFast and cheap. Good in masses, bad against tanks.",
	GameSim.ANTI_ARMOR: "Anti-armor\nRockets against tanks, giants and commanders. Weak against bots.",
	GameSim.TANK: "Tank\nHolds the front line. Good against bots and turrets.",
	GameSim.ARTILLERY: "Artillery\nShells targets far away, but not close ones.",
	GameSim.COLOSSUS: "Colossus\nWalking siege machine. Only one per team at a time.",
	GameSim.FACTORY: "Factory\nProduces units. Has to be near your Core.",
	GameSim.TURRET: "Turret\nDefends the area around it.",
	GameSim.RADAR_TOWER: "Radar tower\nShows enemies far away as blips.",
	GameSim.REPAIR_PAD: "Repair pad\nRepairs allies around it.",
}
## Copy of `brand/crests/kiln.svg`.
const CREST := preload("res://game/ui/crest_kiln.svg")
const FIRE := Color(1.0, 0.52, 0.14)
const COOL := Color(0.35, 0.62, 1.0)
const GREEN := Color(0.35, 0.80, 0.45)

var _status: Label
var _title: Label
var _crest: TextureRect
var _metal: Label
var _health: Control
var _heat: Control
var _passive: SkillButton
var _abilities: Array[SkillButton] = []
var _attack: SkillButton
var _build: SkillButton
var _items: Dictionary[int, SkillButton] = {}
var _product_row: HBoxContainer
var _structure_row: HBoxContainer
var _factory_row: HBoxContainer
var _factories: Array = []
var _selected := -1
var _factories_label: Label
var _repeat: Button
var _income: Label
var _clock: Label
var _wave: Label
var _core_bars: Array[Control] = []
var _core_health := [1.0, 1.0]
var _bank: Button
var _message: Label
var _message_left := 0.0
var _names: Array[Label] = []
var _menu: Control
var _result: Control
var _is_host := false
var _has_factories := false
var _drag_box: Panel
var _wait := 0.0
var _health_share := 1.0
var _shield_share := 0.0
var _heat_share := 0.0
var _is_hot := false
var _full_health := 1.0
var _help: Label


func _ready() -> void:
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
	_add_top_bar(sim)
	_add_commander_panel()
	_add_command_panel()
	_add_help()
	_message = _label(20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 170)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu = _add_dialog("Menu", "The match goes on.", [["Go on", toggle_menu]])
	_menu.hide()


func update(sim: GameSim, selection: PackedInt32Array, aiming: int, attack_armed: bool, placing: int, delta: float) -> void:
	_health_share = sim.commander_health()
	_shield_share = sim.shield()
	_full_health = sim.full_health()
	_heat_share = sim.heat()
	_is_hot = sim.is_melting_down()
	_health.queue_redraw()
	_heat.queue_redraw()
	_passive.is_active = _is_hot
	var is_alive := sim.commander() >= 0
	# Burnt out until the commander is back.
	_crest.modulate = Color.WHITE if is_alive else Color(0.28, 0.26, 0.28)
	for i in _abilities.size():
		var button := _abilities[i]
		button.seconds_left = sim.cooldown(i)
		button.cooldown = sim.cooldown(i) / sim.full_cooldown(i)
		button.is_active = aiming == i
		button.is_disabled = not is_alive
	_attack.is_active = attack_armed
	_build.is_active = _structure_row.visible
	_message_left -= delta
	_message.visible = _message_left > 0.0
	_selected = -1
	if not selection.is_empty() and sim.unit_kind(selection[0]) == GameSim.FACTORY:
		_selected = selection[0]
	if _has_factories:
		_factories = sim.factories()
		_update_factories()
	for kind in _items:
		var button := _items[kind]
		var is_structure := kind in STRUCTURES
		button.is_active = is_structure and placing == kind
		if is_structure:
			button.is_disabled = sim.metal() < sim.cost(kind) or kind != GameSim.FACTORY and not is_alive
		else:
			button.is_disabled = _factories.is_empty()
	for side in _core_bars.size():
		if _core_health[side] != sim.core_health(side):
			_core_health[side] = sim.core_health(side)
			_core_bars[side].queue_redraw()
	if sim.result() != 0 and not _result:
		_show_result(sim)

	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.1
	_metal.text = "%d" % sim.metal()
	_income.text = "metal  +%d/s" % roundi(sim.income())
	var seconds := int(sim.seconds())
	@warning_ignore("integer_division")
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	if sim.next_wave() >= 0.0:
		_wave.text = "Next wave in %d s    Metal for waves %d" % [ceili(sim.next_wave()), sim.bank()]
	if _bank:
		_update_bank(sim)
	_title.text = "Kiln, the Walking Foundry" if is_alive else "Back in %d" % ceili(sim.respawn_seconds())
	_status.text = "%d FPS\nserver %.1f ms\nnetwork %.0f ms\n%d in your army, %d selected" % [
		Engine.get_frames_per_second(), sim.step_milliseconds(), sim.delay_milliseconds(),
		sim.army_size(), selection.size(),
	]


## A short hint for the player.
func say(text: String) -> void:
	_message.text = text
	_message_left = 2.0


## Names above the other commanders.
func show_names(names: Array, camera: Camera3D) -> void:
	while _names.size() < names.size():
		var label := _label(14)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(160, 20)
		add_child(label)
		move_child(label, 0)
		_names.append(label)
	for i in _names.size():
		var label := _names[i]
		label.visible = i < names.size() and not camera.is_position_behind(names[i].position)
		if label.visible:
			label.text = names[i].name
			label.modulate = WorldView.TEAM_COLORS[names[i].side].lightened(0.45)
			var top: Vector3 = names[i].position + Vector3(0, 8.4, 0)
			label.position = camera.unproject_position(top) - Vector2(80, 18)


## True if the key belongs to a unit or building in the visible panel.
func use_item_key(key: Key) -> bool:
	var row := _structure_row if _structure_row.visible else _product_row
	var index := ITEM_KEYS.find(key)
	if index < 0 or not row.visible or index >= row.get_child_count():
		return false
	(row.get_child(index) as SkillButton).pressed.emit()
	return true


func toggle_menu() -> void:
	if not _result:
		_menu.visible = not _menu.visible


## For the selected factory, or for all of them.
func toggle_repeat(sim: GameSim) -> void:
	var are_repeating := not _factories.is_empty()
	for factory in _factories:
		if _selected < 0 or factory.id == _selected:
			are_repeating = are_repeating and factory.repeat
	sim.set_repeat(_selected, not are_repeating)


func toggle_help() -> void:
	_help.visible = not _help.visible


func show_build_menu(shown: bool) -> void:
	_structure_row.visible = shown
	_product_row.visible = _has_factories and not shown
	_factories_label.visible = not shown and _has_factories


func is_build_menu_open() -> bool:
	return _structure_row.visible


func show_drag_box(rect: Rect2) -> void:
	_drag_box.show()
	_drag_box.position = rect.position
	_drag_box.size = rect.size


func hide_drag_box() -> void:
	_drag_box.hide()


func _add_commander_panel() -> void:
	var panel := _panel(Control.PRESET_CENTER_BOTTOM)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 8)
	panel.add_child(sides)
	_crest = TextureRect.new()
	_crest.texture = CREST
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest.custom_minimum_size = Vector2(76, 0)
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sides.add_child(_crest)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	sides.add_child(column)
	_title = Style.title("", 22)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	_passive = SkillButton.create(SkillButton.Symbol.HEAT, "", "Heat (passive)\nAttacks and abilities heat Kiln up. At full heat it melts down:\nfor 6 seconds its attacks are twice as fast and explode.", 44)
	_passive.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_passive)
	var tips: Array[Array] = [
		[SkillButton.Symbol.SLAG, "Q", "Slag Shot\nMolten shot along a line. Goes through light units, bursts on\nheavy ones and leaves burning ground."],
		[SkillButton.Symbol.STOKE, "W", "Stoke\nShields Kiln. Allies around it move and fire faster for 5 seconds."],
		[SkillButton.Symbol.DASH, "E", "Piston Dash\nCharges forward and throws enemies out of the way."],
		[SkillButton.Symbol.ERUPTION, "R", "Eruption (ultimate)\nAfter a short warning the ground erupts and leaves a lake of lava."],
	]
	for i in tips.size():
		var button := SkillButton.create(tips[i][0], tips[i][1], tips[i][2] + "\n\nHold the key to aim, release it to cast.")
		button.accent = FIRE if i < 3 else Color(1.0, 0.30, 0.16)
		button.pressed.connect(func() -> void: ability_clicked.emit(i))
		_abilities.append(button)
		row.add_child(button)

	_health = _bar(18, _draw_health)
	column.add_child(_health)
	_heat = _bar(8, _draw_heat)
	column.add_child(_heat)


func _add_top_bar(sim: GameSim) -> void:
	var panel := _panel(Control.PRESET_CENTER_TOP)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	_metal = _label(26)
	_metal.add_theme_font_override("font", Style.BOLD_FONT)
	_metal.add_theme_color_override("font_color", Style.WHITE_HEAT)
	_metal.custom_minimum_size = Vector2(52, 0)
	_metal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_metal)
	_income = _label(14)
	_income.custom_minimum_size = Vector2(84, 0)
	row.add_child(_income)
	if sim.has_cores():
		for side in 2:
			var bar := _bar(20, func() -> void: _draw_core(side))
			bar.custom_minimum_size.x = 150
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_core_bars.append(bar)
	_clock = _label(22)
	_clock.custom_minimum_size = Vector2(54, 0)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not _core_bars.is_empty():
		row.add_child(_core_bars[0])
	row.add_child(_clock)
	if not _core_bars.is_empty():
		row.add_child(_core_bars[1])
	if _has_factories:
		_bank = Style.button("", _press_bank.bind(sim))
		_bank.focus_mode = Control.FOCUS_NONE
		_bank.custom_minimum_size = Vector2(178, 0)
		_bank.tooltip_text = "Core upgrade (U)\nMore metal per second for everyone in the team. The bank pays for it:\na quarter of all reclaimed metal goes there."
		row.add_child(_bank)
	else:
		_wave = _label(14)
		_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(_wave)
		_wave.visible = sim.next_wave() >= 0.0


func _press_bank(sim: GameSim) -> void:
	if sim.upgrade_seconds() > 0.0:
		sim.cancel_upgrade()
	else:
		sim.upgrade_core()


func _update_bank(sim: GameSim) -> void:
	var cost := sim.upgrade_cost()
	if sim.upgrade_seconds() > 0.0:
		_bank.text = "Upgrading, cancel (U)  %d" % ceili(sim.upgrade_seconds())
		_bank.disabled = false
	elif cost < 0.0:
		_bank.text = "Core at highest level"
		_bank.disabled = true
	else:
		_bank.text = "Core %d   bank %d / %d (U)" % [sim.core_level(), sim.bank(), cost]
		_bank.disabled = sim.bank() < cost


func _draw_core(side: int) -> void:
	var bar := _core_bars[side]
	var size := bar.size
	bar.draw_rect(Rect2(Vector2.ZERO, size), Style.SOOT)
	var width: float = size.x * _core_health[side]
	# Both shrink towards the clock.
	bar.draw_rect(Rect2(size.x - width if side == 0 else 0.0, 0, width, size.y), WorldView.TEAM_COLORS[side].darkened(0.15))
	bar.draw_rect(Rect2(Vector2.ZERO, size), Style.BRASS, false, 1.0)
	var text := "%s  %d%%" % [["Your Core", "Enemy Core"][side], ceili(_core_health[side] * 100.0)]
	bar.draw_string(Style.BOLD_FONT, Vector2(0, size.y - 5), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14)


func _add_command_panel() -> void:
	var panel := _panel(Control.PRESET_BOTTOM_RIGHT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	_factories_label = _label(14)
	_factories_label.visible = _has_factories
	column.add_child(_factories_label)
	_factory_row = HBoxContainer.new()
	column.add_child(_factory_row)
	_product_row = HBoxContainer.new()
	_product_row.visible = _has_factories
	column.add_child(_product_row)
	for i in PRODUCTS.size():
		var button := _add_item(_product_row, PRODUCTS[i], i)
		button.tooltip_text += "\n\nShift: 5, %s: 20. Right-click takes back." % ("Cmd" if OS.get_name() == "macOS" else "Ctrl")
	_structure_row = HBoxContainer.new()
	column.add_child(_structure_row)
	var structures := STRUCTURES if _has_factories else STRUCTURES.slice(1)
	for i in structures.size():
		var button := _add_item(_structure_row, structures[i], i)
		if structures[i] != GameSim.FACTORY:
			button.tooltip_text += "\n\nThe commander walks there if it is too far away."
	_structure_row.hide()

	var row := HBoxContainer.new()
	column.add_child(row)
	_attack = SkillButton.create(SkillButton.Symbol.ATTACK, "A", "Attack\nClick: attack-move, fighting everyone on the way.\nDrag a circle: attack everything inside that area.", 48)
	_attack.accent = COOL
	_attack.pressed.connect(attack_clicked.emit)
	row.add_child(_attack)
	var stop := SkillButton.create(SkillButton.Symbol.STOP, "S", "Stop", 48)
	stop.accent = COOL
	stop.pressed.connect(stop_clicked.emit)
	row.add_child(stop)
	_build = SkillButton.create(SkillButton.Symbol.BUILD, "B", "Build", 48)
	_build.accent = GREEN
	_build.pressed.connect(build_menu_clicked.emit)
	row.add_child(_build)
	if _has_factories:
		_repeat = Style.button("Repeat (T)", func() -> void: _press_key(KEY_T))
		_repeat.toggle_mode = true
		_repeat.focus_mode = Control.FOCUS_NONE
		_repeat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_repeat.tooltip_text = "Finished units go back into the queue."
		row.add_child(_repeat)


## Buttons for things that have a key do the same as the key.
func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)


func _add_item(row: Container, kind: int, index: int) -> SkillButton:
	var key := DisplayServer.keyboard_get_label_from_physical(ITEM_KEYS[index])
	var button := SkillButton.create_for(kind, OS.get_keycode_string(key), TIPS[kind], 48)
	button.accent = GREEN if kind in STRUCTURES else COOL
	button.pressed.connect(func() -> void: item_clicked.emit(kind, _count()))
	button.taken_back.connect(func() -> void:
		if kind not in STRUCTURES:
			item_clicked.emit(kind, -_count())
	)
	_items[kind] = button
	row.add_child(button)
	return button


static func _count() -> int:
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return 20
	return 5 if Input.is_key_pressed(KEY_SHIFT) else 1


## One small button per factory: what it makes, how far, and how much is waiting.
func _update_factories() -> void:
	_factories_label.text = "No factory yet: press B" if _factories.is_empty() else ("This factory" if _selected >= 0 else "All factories")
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
	for kind in PRODUCTS:
		_items[kind].caption = str(waiting[kind]) if waiting.has(kind) else ""


func _show_result(sim: GameSim) -> void:
	_menu.hide()
	var won := sim.result() > 0
	@warning_ignore("integer_division")
	var minutes := int(sim.seconds()) / 60
	var text := "%d:%02d minutes, you reclaimed %d metal" % [minutes, int(sim.seconds()) % 60, sim.reclaimed()]
	_result = _add_dialog("Victory" if won else "Defeat", text, [["Keep watching", func() -> void: _result.hide()]])


func _add_dialog(title: String, text: String, buttons: Array) -> Control:
	var panel := PanelContainer.new()
	panel.theme = Style.theme()
	add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(260, 0)
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var heading := Style.title(title, 48)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var line := Style.label(text, 16)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(line)
	for button: Array in buttons:
		column.add_child(Style.button(button[0], button[1]))
	if _is_host:
		column.add_child(Style.button("End the match, back to the lobby", end_clicked.emit))
	column.add_child(Style.button("Leave", leave_clicked.emit))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	return panel


func _add_help() -> void:
	_help = _label(14)
	_help.text = """1  commander (twice: go there)      Q W E R  hold to aim, release to cast
Right-click  move / attack      Right-drag  formation (Alt: fight on the way)
Double-click  all of this type on the screen      Ctrl + 2-9  set group
A + click  attack-move      A + drag  attack area      Shift  queue
B  build      F  camera follows      Esc  menu      F11  fullscreen
H  hide this help"""
	add_child(_help)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _panel(corner: Control.LayoutPreset) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme = Style.theme()
	panel.add_theme_stylebox_override("panel", Style.panel(9))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, 10)
	panel.grow_vertical = Control.GROW_DIRECTION_END if corner == Control.PRESET_CENTER_TOP else Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if corner == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_BOTH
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
	var font := _health.get_theme_default_font()
	_health.draw_string_outline(font, Vector2(0, size.y - 5), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, 4, Color(0, 0, 0, 0.8))
	_health.draw_string(font, Vector2(0, size.y - 5), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12)


func _draw_heat() -> void:
	var size := _heat.size
	_heat.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.05))
	var color := Color(0.75, 0.22, 0.06).lerp(Color(1.0, 0.72, 0.25), _heat_share)
	if _is_hot:
		color = Color(1.0, 0.85, 0.5).lerp(FIRE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02))
	_heat.draw_rect(Rect2(0, 0, size.x * _heat_share, size.y), color)
