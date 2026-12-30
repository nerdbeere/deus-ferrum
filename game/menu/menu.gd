class_name Menu
extends Control
## Title screen: play alone, host, find and join matches; and the lobby before a match.

const SETTINGS := "user://settings.cfg"
const MODES := {
	Session.MODE_RTS: ["Factories", "Build factories, queue units and command every one of them."],
	Session.MODE_LANES: ["Lanes", "Waves march down the lanes on their own. Break the bastions that stop them; what you reclaim makes your waves bigger."],
}

var session: Session
var updater: Updater

var _home: Control
var _lobby: Control
var _name: LineEdit
var _address: LineEdit
var _found: VBoxContainer
var _message: Label
var _update_label: Label
var _update_button: Button
var _licenses: Control
var _teams: Array[VBoxContainer] = []
var _mode_buttons: Dictionary[int, Button] = {}
var _mode_text: Label
var _maps: OptionButton
var _fog: CheckBox
var _start: Button
var _hint: Label
var _wait := 0.0
## What is on display, to rebuild lists only when something changed.
var _shown_lobby := {}
var _shown_matches: Array = []
var _plays_alone := false
## The endless battle skips the lobby.
var _starts_at_once := false


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var picture := TextureRect.new()
	picture.texture = preload("res://game/ui/title.png")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home = _build_home()
	_lobby = _build_lobby()
	_message = Style.label("", 17, Style.WHITE_HEAT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_constant_override("outline_size", 6)
	_message.add_theme_color_override("font_outline_color", Style.SOOT)
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_add_corner()
	_load_name()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var phase := session.phase()
	_home.visible = phase == Session.OFFLINE or phase == Session.CONNECTING
	_lobby.visible = phase == Session.IN_LOBBY and not _starts_at_once
	if phase == Session.CONNECTING:
		_message.text = "Connecting ..."
	elif phase == Session.IN_LOBBY:
		_message.text = ""
		_update_lobby()
	else:
		_message.text = session.error()
	if updater.state == Updater.State.DOWNLOADING:
		_update_label.text = "Downloading version %s  %d%%" % [updater.version, roundi(updater.progress() * 100.0)]
	_wait -= delta
	if _home.visible and _wait <= 0.0:
		_wait = 0.25
		_update_found()


## Version, updates and licenses.
func _add_corner() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_update_label = Style.label("Version " + Updater.current_version(), 14, Color(Style.BONE, 0.7))
	row.add_child(_update_label)
	_update_button = Style.button("", func() -> void: updater.install(true))
	_update_button.hide()
	row.add_child(_update_button)
	row.add_child(Style.button("Licenses", _toggle_licenses))
	updater.changed.connect(_show_update)


func _show_update() -> void:
	_update_button.visible = updater.state == Updater.State.READY
	if updater.state == Updater.State.READY:
		_update_label.text = "Version %s is ready" % updater.version
		_update_button.text = "Restart to update"
		_update_button.tooltip_text = "Otherwise it is installed when you quit."
	elif updater.state == Updater.State.FAILED:
		_update_label.text = updater.problem


func _toggle_licenses() -> void:
	if _licenses:
		_licenses.queue_free()
		_licenses = null
		return
	_licenses = PanelContainer.new()
	add_child(_licenses)
	_licenses.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	var column := VBoxContainer.new()
	_licenses.add_child(column)
	var text := RichTextLabel.new()
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.selection_enabled = true
	var parts: PackedStringArray = [FileAccess.get_file_as_string("res://game/ui/licenses.txt")]
	parts.append("Godot Engine\n\n" + Engine.get_license_text())
	for font: String in ["PirataOne", "BarlowCondensed"]:
		parts.append(FileAccess.get_file_as_string("res://game/ui/%s-OFL.txt" % font))
	text.text = "\n\n----------\n\n".join(parts)
	column.add_child(text)
	column.add_child(Style.button("Close", _toggle_licenses))


# ------------------------------------------------------------------------ home


func _build_home() -> Control:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 28)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(300, 0)
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)

	column.add_child(Style.label("Your name", 14, Color(Style.BONE, 0.7)))
	_name = LineEdit.new()
	_name.max_length = 20
	column.add_child(_name)

	column.add_child(_gap(4))
	column.add_child(Style.button("Play against bots", _play_alone))
	column.add_child(Style.button("Host a LAN match", _host))

	column.add_child(_gap(4))
	column.add_child(Style.label("Matches in your network", 14, Color(Style.BONE, 0.7)))
	_found = VBoxContainer.new()
	_found.custom_minimum_size = Vector2(0, 66)
	column.add_child(_found)
	var row := HBoxContainer.new()
	column.add_child(row)
	_address = LineEdit.new()
	_address.placeholder_text = "or its IP address"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text_submitted.connect(func(address: String) -> void: _join(address))
	row.add_child(_address)
	row.add_child(Style.button("Join", func() -> void: _join(_address.text)))

	column.add_child(_gap(4))
	var last := HBoxContainer.new()
	column.add_child(last)
	var battle := Style.button("Endless battle", _stress_test)
	battle.tooltip_text = "5,000 units that never stop fighting, to test the engine."
	battle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last.add_child(battle)
	last.add_child(Style.button("Quit", func() -> void: get_tree().quit()))
	return panel


func _play_alone() -> void:
	_plays_alone = true
	_starts_at_once = false
	_save_name()
	session.host(_name.text, false, Session.MODE_RTS)


func _host() -> void:
	_plays_alone = false
	_starts_at_once = false
	_save_name()
	session.host(_name.text, true, Session.MODE_RTS)


func _stress_test() -> void:
	_plays_alone = true
	_starts_at_once = true
	session.host(_name.text, false, Session.MODE_BATTLE)


func _join(address: String) -> void:
	if address.strip_edges().is_empty():
		return
	_plays_alone = false
	_starts_at_once = false
	_save_name()
	session.join(address, _name.text)


func _update_found() -> void:
	var matches := session.search()
	if matches == _shown_matches and _found.get_child_count() > 0:
		return
	_shown_matches = matches
	_clear(_found)
	for found in matches:
		var mode: String = MODES[found.mode][0] if MODES.has(found.mode) else ""
		var text := "%s   %s, %d players" % [found.host, mode, found.players]
		if found.is_playing:
			text += " (running)"
		elif not found.fits:
			text += " (other version)"
		var button := Style.button(text, func() -> void: _join(found.address))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = found.is_playing or not found.fits
		_found.add_child(button)
	if matches.is_empty():
		_found.add_child(Style.label("Searching ...", 15, Color(Style.BONE, 0.45)))


func _load_name() -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	var fallback := OS.get_environment("USER").capitalize()
	_name.text = settings.get_value("player", "name", fallback)


func _save_name() -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	settings.set_value("player", "name", _name.text)
	settings.save(SETTINGS)


# ----------------------------------------------------------------------- lobby


func _build_lobby() -> Control:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)

	for team in 2:
		var side := VBoxContainer.new()
		side.custom_minimum_size = Vector2(210, 0)
		row.add_child(side)
		side.add_child(Style.title(["West", "East"][team], 30))
		var slots := VBoxContainer.new()
		slots.custom_minimum_size = Vector2(0, 200)
		side.add_child(slots)
		_teams.append(slots)

	var options := VBoxContainer.new()
	options.custom_minimum_size = Vector2(290, 0)
	options.add_theme_constant_override("separation", 7)
	row.add_child(options)
	options.add_child(Style.title("The match", 30))
	var modes := HBoxContainer.new()
	options.add_child(modes)
	for mode: int in MODES:
		var button := Style.button(MODES[mode][0], func() -> void: session.set_mode(mode))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(button)
		_mode_buttons[mode] = button
	_mode_text = Style.label("", 14, Color(Style.BONE, 0.75))
	_mode_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_text.custom_minimum_size = Vector2(0, 56)
	options.add_child(_mode_text)
	_maps = OptionButton.new()
	for map in session.map_names():
		_maps.add_item(map)
	_maps.item_selected.connect(func(map: int) -> void: session.set_map(map))
	options.add_child(_maps)
	_fog = CheckBox.new()
	_fog.text = "Fog of war"
	_fog.toggled.connect(func(on: bool) -> void: session.set_fog(on))
	options.add_child(_fog)
	_hint = Style.label("", 14, Color(Style.BONE, 0.6))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options.add_child(_hint)
	var buttons := HBoxContainer.new()
	options.add_child(buttons)
	buttons.add_child(Style.button("Leave", session.leave))
	_start = Style.button("Start", session.start)
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_start)
	return panel


func _update_lobby() -> void:
	var lobby := session.lobby()
	if lobby.is_empty() or lobby == _shown_lobby:
		return
	_shown_lobby = lobby
	var is_host: bool = lobby.is_host
	var sizes := [0, 0]
	for slot in lobby.slots:
		sizes[slot.team] += 1
	if is_host and _plays_alone and sizes[1] == 0:
		session.add_bot(1)
	if is_host and _starts_at_once and lobby.can_start:
		session.start()

	for team in 2:
		_clear(_teams[team])
	for i: int in lobby.slots.size():
		_teams[lobby.slots[i].team].add_child(_slot(i, lobby.slots[i], is_host))
	if is_host:
		for team in 2:
			if sizes[team] < 5:
				_teams[team].add_child(Style.button("+ Bot", func() -> void: session.add_bot(team)))
	for mode in _mode_buttons:
		_mode_buttons[mode].set_pressed_no_signal(mode == lobby.mode)
		_mode_buttons[mode].disabled = not is_host
		if mode == lobby.mode:
			_mode_text.text = MODES[mode][1]
	_maps.select(lobby.map)
	_maps.disabled = not is_host
	_fog.set_pressed_no_signal(lobby.fog)
	_fog.disabled = not is_host
	_start.disabled = not is_host or not lobby.can_start
	_start.text = "Start" if is_host else "The host starts"
	if not lobby.can_start:
		_hint.text = "Both sides need at least one player."
	elif is_host and not _plays_alone:
		_hint.text = "Others in your network see this match in their menu, or join with %s" % _own_address()
	else:
		_hint.text = ""


func _slot(index: int, slot: Dictionary, is_host: bool) -> Control:
	var row := HBoxContainer.new()
	var text: String = slot.name + (" (host)" if slot.is_host and not _plays_alone else "")
	var label := Style.label(text, 18, Style.WHITE_HEAT if slot.is_me else Style.BONE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)
	if is_host or slot.is_me:
		var switch := Style.button(">" if slot.team == 0 else "<", func() -> void: session.set_team(index, 1 - slot.team))
		switch.tooltip_text = "Switch sides"
		row.add_child(switch)
	if is_host and not slot.is_me:
		var kick := Style.button("x", func() -> void: session.remove(index))
		kick.tooltip_text = "Remove"
		row.add_child(kick)
	return row


func _own_address() -> String:
	var port := session.port()
	var suffix := "" if port == Session.PORT else ":%d" % port
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or address.begins_with("172."):
			return address + suffix
	return "your IP address" + suffix


static func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	return gap


static func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
