class_name Menu
extends Control
## Title screen: play alone, host, find and join matches, settings. `LobbyPage` and
## `CommanderSelect` come after that.

signal walk_started

var session: Session
var updater: Updater

var _home: Control
var _entries: Dictionary[String, Button] = {}
var _hint: Label
## The panel on the right side; only one is visible.
var _pages: Dictionary[String, Control] = {}
var _page := ""
var _message: Label
var _update_label: Label
var _update_button: Button

var _solo: MatchOptions
var _select := CommanderSelect.new()
var _solo_choice := { "map": 0, "fog": true, "size": 1 }
var _size_label: Label
var _kind := KindSwitch.new()
var _skills: Array[Button] = []
var _progress := ProgressBar.new()
var _update_text: Label
var _update_now: Button
var _online := OnlinePage.new()
var _lan := LanPage.new()

var _campaign := CampaignPage.new()
var _lobby := LobbyPage.new()
var _backdrop := Backdrop.new()
## What the last step of a quick start was made for.
var _shown_lobby := {}
## Set when the match starts without showing the lobby: what is still to be set up.
var _quick_start := {}


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_build_home()
	_add_page("solo", "Go to war", _build_solo())
	_add_page("multiplayer", "Multiplayer", _build_multiplayer())
	_add_page("settings", "Settings", SettingsPage.new())
	_add_page("licenses", "Licenses", _build_licenses())
	_add_page("update", "A new version", _build_update())
	_lobby.session = session
	_lobby.updater = updater
	_lobby.server = _online.address
	_lobby.moved.connect(_show_kind)
	add_child(_lobby)
	_pages.lobby = _lobby
	_lobby.hide()
	_message = Style.label("", 17, Style.WHITE_HEAT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_add_corner()
	_select.session = session
	add_child(_select)
	add_child(_campaign)
	_campaign.hide()
	_campaign.started.connect(_start_mission)
	_campaign.walk_started.connect(walk_started.emit)
	if Settings.read("player/name") == "":
		add_child(NamePrompt.new())


## Texts that are put together do not follow a new language on their own.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_shown_lobby = {}
		_lobby.refresh()
		_show_solo()
		_show_update()


func _process(_delta: float) -> void:
	var phase := session.phase()
	if phase == Session.PLAYING:
		# Stays as it is behind the closing curtain. Afterwards there is an ordinary lobby.
		_quick_start = {}
		_shown_lobby = {}
		_lobby.stop_move()
		_select.hide()
		return
	if not is_visible_in_tree():
		return
	if phase == Session.OFFLINE and not Campaign.next.is_empty():
		var next := Campaign.next
		Campaign.next = []
		_campaign.show()
		_campaign.go_on(next[0], next[1])
		return
	var is_waiting := phase == Session.CONNECTING or not _quick_start.is_empty()
	var lobby := session.lobby() if phase == Session.IN_LOBBY else {}
	var is_choosing: bool = lobby.get("is_choosing", false)
	var is_in_lobby := phase == Session.IN_LOBBY and _quick_start.is_empty()
	_home.visible = not is_in_lobby
	_backdrop.set_view("lobby" if is_in_lobby else "menu", 0.5 if is_in_lobby else 0.0)
	# The selection covers all of it.
	_backdrop.visible = not _select.visible
	for entry in _entries.values():
		entry.disabled = is_waiting
	var is_blocked := updater.blocks_playing()
	for name: String in ["campaign", "solo", "multiplayer"]:
		_entries[name].disabled = is_waiting or is_blocked
	_entries.campaign.visible = Settings.read("experiments/campaign")
	if is_in_lobby != (_page == "lobby"):
		_open("lobby" if is_in_lobby else "")
	if is_blocked and _page in ["", "solo", "multiplayer"]:
		_open("update")
	elif _page == "update" and not is_blocked:
		_open("")
	if is_choosing:
		_lobby.stop_move()
		_select.follow(lobby)
	else:
		_select.hide()
	if phase == Session.IN_LOBBY and not is_choosing:
		if _quick_start.is_empty():
			_lobby.update(lobby)
		elif lobby != _shown_lobby:
			_shown_lobby = lobby
			_prepare_quick_start(lobby)
	else:
		# The next lobby may look just like the last one.
		_shown_lobby = {}
		_lobby.stop_move()
		if phase == Session.OFFLINE:
			_quick_start = {}
	if session.is_returning():
		_message.text = "The connection was lost. Going back into the match ..."
	else:
		_message.text = "One moment ..." if is_waiting and not is_choosing else Language.from_server(session.error())

	if updater.state == Updater.State.DOWNLOADING:
		_update_label.text = tr("Downloading version %s  %d%%") % [updater.version, roundi(updater.progress() * 100.0)]
		_progress.value = updater.progress()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _select.visible and not _campaign.visible and event.is_action_pressed("ui_cancel") and is_visible_in_tree() and _page not in ["", "lobby", "update"]:
		_open("")
		get_viewport().set_input_as_handled()


# ----------------------------------------------------------------------- pages


## Show a page; the open one closes when it is chosen again.
func _open(page: String) -> void:
	page = "" if page == _page and page != "lobby" else page
	_page = page
	for name in _pages:
		_pages[name].visible = name == page
	for name in _entries:
		_entries[name].add_theme_color_override("font_color", Style.EMBER if name == page else Style.DIM)
	if page == "":
		return
	var panel := _pages[page]
	panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.18)


func _add_page(name: String, title: String, content: Control) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(20))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(Style.title(title, 38))
	column.add_child(content)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 44)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.hide()
	_pages[name] = panel


func _build_home() -> void:
	_home = VBoxContainer.new()
	_home.add_theme_constant_override("separation", 0)
	add_child(_home)
	_home.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 46)
	_home.custom_minimum_size = Vector2(380, 0)
	var logo := TextureRect.new()
	logo.texture = preload("res://game/ui/wordmark.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.custom_minimum_size = Vector2(380, 74)
	_home.add_child(logo)
	_home.add_child(_gap(30))
	_add_entry("campaign", "Campaign", "Follow Kiln through the war for the last embers.", _open_campaign)
	_add_entry("solo", "Go to war", "Fight against bots, alone or with bots at your side.", _open.bind("solo"))
	_add_entry("multiplayer", "Multiplayer", "Play with other people, online or in your own network.", _open.bind("multiplayer"))
	_add_entry("settings", "Settings", "Your name, display, sound and controls.", _open.bind("settings"))
	_add_entry("quit", "Leave", "Close the game.", func() -> void: get_tree().quit())
	_entries.campaign.visible = Settings.read("experiments/campaign")
	_home.add_child(_gap(8))
	_hint = Style.label("", 16, Color(Style.BONE, 0.65))
	_hint.custom_minimum_size = Vector2(0, 26)
	_home.add_child(_hint)


## Takes all the room that is left in a row.
func _wide_gap() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return gap


func _add_entry(name: String, text: String, hint: String, action: Callable) -> void:
	var entry := Style.entry(text, 38, action)
	entry.mouse_entered.connect(func() -> void: _hint.text = hint)
	entry.mouse_exited.connect(func() -> void: _hint.text = "")
	_home.add_child(entry)
	_entries[name] = entry


# ---------------------------------------------------------------------- campaign


func _open_campaign() -> void:
	_open("")
	_campaign.open()


func _start_mission(mission: int) -> void:
	_quick_start = { "mission": mission }
	session.host(Settings.read("player/name"), false, Session.MODE_LANES)


# ------------------------------------------------------------------ playing alone


func _build_solo() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_solo = MatchOptions.create(session)
	_solo.custom_minimum_size = Vector2(590, 0)
	_solo.map_chosen.connect(_choose_solo.bind("map"))
	_solo.fog_chosen.connect(_choose_solo.bind("fog"))
	column.add_child(_solo)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(Style.label("Players per side", 16))
	row.add_child(Style.button("-", _change_size.bind(-1)))
	_size_label = Style.label("", 20, Style.WHITE_HEAT)
	_size_label.custom_minimum_size = Vector2(62, 0)
	_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_size_label)
	row.add_child(Style.button("+", _change_size.bind(1)))
	var bots := Style.label("Bots", 16)
	bots.tooltip_text = LobbyPage.SKILL_TIP
	bots.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(_wide_gap())
	row.add_child(bots)
	for i in LobbyPage.SKILLS.size():
		var skill := Style.button(LobbyPage.SKILLS[i], _choose_skill.bind(i))
		skill.toggle_mode = true
		skill.tooltip_text = LobbyPage.SKILL_TIP
		row.add_child(skill)
		_skills.append(skill)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(_wide_gap())
	var battle := Style.button("Endless battle", _start_battle)
	battle.tooltip_text = "5,000 units that never stop fighting, to test the engine."
	row.add_child(battle)
	var start := Style.primary("Fight", _start_solo)
	row.add_child(start)
	column.ready.connect(_show_solo)
	return column


func _choose_solo(value: Variant, what: String) -> void:
	_solo_choice[what] = value
	_show_solo()


func _choose_skill(skill: int) -> void:
	Settings.write("player/bot_skill", skill)
	_show_solo()


func _change_size(by: int) -> void:
	_solo_choice.size = clampi(_solo_choice.size + by, 1, LobbyPage.MAX_PER_TEAM)
	_show_solo()


func _show_solo() -> void:
	_solo.display(_solo_choice, true)
	for i in _skills.size():
		_skills[i].set_pressed_no_signal(i == Settings.read("player/bot_skill"))
	_size_label.text = tr("%d vs %d") % [_solo_choice.size, _solo_choice.size]


func _start_solo() -> void:
	_quick_start = _solo_choice.duplicate()
	session.host(Settings.read("player/name"), false, Session.MODE_LANES)


func _start_battle() -> void:
	_quick_start = { "map": 2, "fog": true, "size": 1 }
	session.host(Settings.read("player/name"), false, Session.MODE_BATTLE)


# ------------------------------------------------------------------- multiplayer


func _build_multiplayer() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(660, 0)
	column.add_theme_constant_override("separation", 14)
	_kind.chosen.connect(func(is_lan: bool) -> void:
		Settings.write("online/is_lan", is_lan)
		_show_kind()
	)
	column.add_child(_kind)
	# Both sides have the same height. Thus the page does not change its size.
	var sides := MarginContainer.new()
	sides.custom_minimum_size = Vector2(0, 410)
	column.add_child(sides)
	_online.session = session
	_online.create.connect(func(server: String, is_open: bool) -> void: session.create_room(server, Settings.read("player/name"), is_open))
	_online.join.connect(func(server: String, code: String) -> void: session.join_room(server, code, Settings.read("player/name")))
	sides.add_child(_online)
	_lan.session = session
	_lan.create.connect(func() -> void: session.host(Settings.read("player/name"), true, Session.MODE_LANES))
	_lan.join.connect(func(address: String) -> void: session.join(address, Settings.read("player/name")))
	sides.add_child(_lan)
	_show_kind()
	return column


func _show_kind() -> void:
	var is_lan: bool = Settings.read("online/is_lan")
	_kind.display(is_lan)
	_online.visible = not is_lan
	_lan.visible = is_lan


## One step per answer of the server, until the match can start.
func _prepare_quick_start(lobby: Dictionary) -> void:
	var sizes := [0, 0]
	for slot: Dictionary in lobby.slots:
		sizes[slot.team] += 1
	if _quick_start.has("mission"):
		if lobby.mission != _quick_start.mission:
			session.set_mission(_quick_start.mission, Campaign.gifts())
		else:
			session.start()
	elif lobby.map != _quick_start.map:
		session.set_map(_quick_start.map)
	elif lobby.fog != _quick_start.fog:
		session.set_fog(_quick_start.fog)
	elif sizes[1] < _quick_start.size:
		session.add_bot(1, Settings.read("player/bot_skill"))
	elif sizes[0] < _quick_start.size:
		session.add_bot(0, Settings.read("player/bot_skill"))
	else:
		session.start()


# ---------------------------------------------------------- version and licenses


func _add_corner() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_update_label = Style.label("", 14, Color(Style.BONE, 0.6))
	row.add_child(_update_label)
	_update_button = Style.button("", func() -> void: updater.install(true))
	_update_button.hide()
	row.add_child(_update_button)
	var licenses := Style.button("Licenses", _open.bind("licenses"))
	licenses.flat = true
	licenses.add_theme_font_size_override("font_size", 14)
	row.add_child(licenses)
	updater.changed.connect(_show_update)
	_show_update()


func _build_update() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(480, 0)
	column.add_theme_constant_override("separation", 14)
	_update_text = Style.label("", 18)
	_update_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_text.custom_minimum_size = Vector2(480, 0)
	column.add_child(_update_text)
	_progress.max_value = 1.0
	_progress.step = 0.001
	_progress.custom_minimum_size = Vector2(0, 26)
	column.add_child(_progress)
	_update_now = Style.button("Restart to update", func() -> void: updater.install(true))
	column.add_child(_update_now)
	return column


func _show_update() -> void:
	_lobby.refresh()
	var is_ready := updater.state == Updater.State.READY
	_progress.visible = not is_ready
	_update_now.visible = is_ready
	if is_ready:
		_update_text.text = tr("Version %s is ready. Restart the game to install it. Then you can play.") % updater.version
	else:
		_update_text.text = tr("The game downloads version %s. You can play when it is installed.") % updater.version
	_update_button.visible = updater.state == Updater.State.READY
	if updater.state == Updater.State.READY:
		_update_label.text = tr("Version %s is ready") % updater.version
		_update_button.text = "Restart to update"
		_update_button.tooltip_text = "Otherwise it is installed when you quit."
	elif updater.state == Updater.State.FAILED:
		_update_label.text = updater.problem
	else:
		_update_label.text = tr("Version %s") % Updater.current_version()


func _build_licenses() -> Control:
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(590, 400)
	text.selection_enabled = true
	var parts: PackedStringArray = [FileAccess.get_file_as_string("res://game/ui/licenses.txt")]
	parts.append("Godot Engine\n\n" + Engine.get_license_text())
	for font: String in ["PirataOne", "BarlowCondensed"]:
		parts.append(FileAccess.get_file_as_string("res://game/ui/%s-OFL.txt" % font))
	text.text = "\n\n----------\n\n".join(parts)
	return text


static func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	return gap


static func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
