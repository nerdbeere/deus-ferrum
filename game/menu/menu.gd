class_name Menu
extends Control
## Title screen: play alone, host, find and join matches, settings; and the lobby.

const MAX_PER_TEAM := 5
const SKILLS: Array[String] = ["Easy", "Normal", "Hard"]
const SKILL_TIP := "Easy: the bot reacts late and aims badly.\nNormal: the bot makes mistakes, like most people.\nHard: the bot dodges and aims well."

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
var _solo_commander := CommanderCard.new()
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

var _lobby_options: MatchOptions
var _lobby_commander := CommanderCard.new()
var _teams: Array[VBoxContainer] = []
var _start: Button
var _fill: Button
var _lobby_hint: Label
var _lobby_kind := KindSwitch.new()
## How friends join: a code online, or an address in the local network.
var _access := HBoxContainer.new()
var _access_title := Style.label("", 16, Color(Style.BONE, 0.65))
var _access_key := Style.label("", 28, Style.WHITE_HEAT)
var _access_hint := Style.label("", 15, Color(Style.BONE, 0.65))
var _copy: Button
var _public := CheckBox.new()
## Replaces the access during a move between online and LAN. Shows a question or the status.
var _notice := HBoxContainer.new()
var _notice_text := Style.label("", 17, Style.WHITE_HEAT)
var _notice_yes: Button
var _notice_no: Button
## Whether the host must confirm that the other people cannot move.
var _is_asking := false
var _move: LobbyMove
var _move_error := ""
var _shown_lobby := {}
## Set when the match starts without showing the lobby: what is still to be set up.
var _quick_start := {}


func _ready() -> void:
	theme = Style.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Backdrop.new())
	_build_home()
	_add_page("solo", "Go to war", _build_solo())
	_add_page("multiplayer", "Multiplayer", _build_multiplayer())
	_add_page("settings", "Settings", SettingsPage.new())
	_add_page("licenses", "Licenses", _build_licenses())
	_add_page("update", "A new version", _build_update())
	_add_page("lobby", "Before the match", _build_lobby(), true)
	_message = Style.label("", 17, Style.WHITE_HEAT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	_message.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_add_corner()
	add_child(_select)
	add_child(_campaign)
	_campaign.hide()
	_campaign.started.connect(_start_mission)
	if Settings.read("player/name") == "":
		add_child(NamePrompt.new())


## Texts that are put together do not follow a new language on their own.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_shown_lobby = {}
		_show_solo()
		_show_update()


func _process(_delta: float) -> void:
	var phase := session.phase()
	if phase == Session.PLAYING:
		# Stays as it is behind the closing curtain. Afterwards there is an ordinary lobby.
		_quick_start = {}
		_shown_lobby = {}
		_stop_move()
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
	var is_in_lobby := phase == Session.IN_LOBBY and _quick_start.is_empty()
	_home.visible = not is_in_lobby
	for entry in _entries.values():
		entry.disabled = is_waiting
	var is_blocked := updater.blocks_playing()
	for name: String in ["campaign", "solo", "multiplayer"]:
		_entries[name].disabled = is_waiting or is_blocked
	_entries.campaign.visible = Settings.read("experiments/campaign")
	if is_in_lobby != (_page == "lobby"):
		_open("lobby" if is_in_lobby else "")
	if is_blocked and _page in ["", "solo", "multiplayer"]:
		_select.hide()
		_open("update")
	elif _page == "update" and not is_blocked:
		_open("")
	if phase == Session.IN_LOBBY:
		_follow_move()
		_update_lobby()
	else:
		# The next lobby may look just like the last one.
		_shown_lobby = {}
		_stop_move()
		_select.show_teams([])
		if phase == Session.OFFLINE:
			_quick_start = {}
	if session.is_returning():
		_message.text = "The connection was lost. Going back into the match ..."
	else:
		_message.text = "One moment ..." if is_waiting else Language.from_server(session.error())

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


func _add_page(name: String, title: String, content: Control, is_centered := false) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(20))
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(Style.title(title, 38))
	column.add_child(content)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER if is_centered else Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 0 if is_centered else 44)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH if is_centered else Control.GROW_DIRECTION_BEGIN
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
	_solo_commander.pressed.connect(_select_solo.bind("Choose"))
	column.add_child(_solo_commander)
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
	bots.tooltip_text = SKILL_TIP
	bots.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(_wide_gap())
	row.add_child(bots)
	for i in SKILLS.size():
		var skill := Style.button(SKILLS[i], _choose_skill.bind(i))
		skill.toggle_mode = true
		skill.tooltip_text = SKILL_TIP
		row.add_child(skill)
		_skills.append(skill)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(_wide_gap())
	var battle := Style.button("Endless battle", _start_battle)
	battle.tooltip_text = "5,000 units that never stop fighting, to test the engine."
	row.add_child(battle)
	var start := Style.button("Fight", _select_solo.bind("Fight"))
	start.custom_minimum_size = Vector2(150, 0)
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
	_solo_choice.size = clampi(_solo_choice.size + by, 1, MAX_PER_TEAM)
	_show_solo()


func _show_solo() -> void:
	_solo_commander.display(Commanders.preferred())
	_solo.display(_solo_choice, true)
	for i in _skills.size():
		_skills[i].set_pressed_no_signal(i == Settings.read("player/bot_skill"))
	_size_label.text = tr("%d vs %d") % [_solo_choice.size, _solo_choice.size]


## Choose a commander, and with "Fight" start right after.
func _select_solo(confirm: String) -> void:
	_select.open(Commanders.preferred(), confirm, func(kind: int) -> void:
		Commanders.prefer(kind)
		_show_solo()
		if confirm == "Fight":
			_start_solo()
	)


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


# ----------------------------------------------------------------------- lobby


func _build_lobby() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	_lobby_kind.chosen.connect(_ask_move)
	page.add_child(_lobby_kind)
	page.add_child(_build_access())
	page.add_child(_build_notice())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	page.add_child(row)
	for team in 2:
		var side := VBoxContainer.new()
		side.custom_minimum_size = Vector2(205, 0)
		row.add_child(side)
		side.add_child(Style.heading(["West", "East"][team]))
		var slots := VBoxContainer.new()
		slots.custom_minimum_size = Vector2(0, 230)
		side.add_child(slots)
		_teams.append(slots)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	_lobby_commander.pressed.connect(func() -> void: _select.open(Commanders.preferred(), "Choose", _choose_in_lobby))
	column.add_child(_lobby_commander)
	_lobby_options = MatchOptions.create(session)
	_lobby_options.custom_minimum_size = Vector2(560, 0)
	_lobby_options.map_chosen.connect(session.set_map)
	_lobby_options.fog_chosen.connect(session.set_fog)
	column.add_child(_lobby_options)
	_lobby_hint = Style.label("", 15, Color(Style.BONE, 0.65))
	_lobby_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_hint.custom_minimum_size = Vector2(480, 24)
	column.add_child(_lobby_hint)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	buttons.add_child(Style.button("Leave", session.leave))
	_fill = Style.button("Fill with bots", _fill_with_bots)
	_fill.tooltip_text = "Adds bots until both sides are equal. They make room when more people join than fit."
	buttons.add_child(_fill)
	_start = Style.button("Start", session.start)
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_start)
	# The page grows with what is shown, but does not get smaller than it is now.
	for part: Control in [_lobby_kind, _access, _notice]:
		part.hide()
	return page


func _build_access() -> Control:
	_access.custom_minimum_size = Vector2(0, 38)
	_access.add_theme_constant_override("separation", 12)
	_access.add_child(_access_title)
	_access.add_child(_access_key)
	_copy = Style.button("Copy", func() -> void:
		DisplayServer.clipboard_set(_access_key.text)
		_copy.text = "Copied"
		get_tree().create_timer(1.5).timeout.connect(func() -> void: _copy.text = "Copy")
	)
	_copy.custom_minimum_size = Vector2(80, 0)
	_copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_access.add_child(_copy)
	_access_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_access_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width, the page would keep space for one word in each line.
	_access_hint.custom_minimum_size = Vector2(480, 0)
	_access.add_child(_access_hint)
	_public.text = "Public game"
	_public.tooltip_text = "All players see a public game in the list. Only friends with the code can join a private game."
	_public.toggled.connect(session.set_open)
	_access.add_child(_public)
	return _access


func _build_notice() -> Control:
	_notice.custom_minimum_size = Vector2(0, 38)
	_notice.add_theme_constant_override("separation", 12)
	_notice_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_text.custom_minimum_size = Vector2(480, 0)
	_notice.add_child(_notice_text)
	_notice_yes = Style.button("Switch", _start_move)
	_notice_no = Style.button("", _stop_move)
	for button: Button in [_notice_yes, _notice_no]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_notice.add_child(button)
	return _notice


func _add_bot(team: int) -> void:
	session.add_bot(team, Settings.read("player/bot_skill"))


## The next level for this bot, and for those that come after it.
func _change_skill(index: int, skill: int) -> void:
	Settings.write("player/bot_skill", skill)
	session.set_skill(index, skill)


## As many on both sides, and at least one.
func _fill_with_bots() -> void:
	var sizes := [0, 0]
	for slot: Dictionary in session.lobby().slots:
		sizes[slot.team] += 1
	for team in 2:
		for i in maxi(sizes.max(), 1) - sizes[team]:
			_add_bot(team)


func _update_lobby() -> void:
	var lobby := session.lobby()
	if lobby.is_empty() or lobby == _shown_lobby:
		return
	_shown_lobby = lobby
	_select.show_teams(lobby.slots if _quick_start.is_empty() else [])
	var sizes := [0, 0]
	for i: int in lobby.slots.size():
		var slot: Dictionary = lobby.slots[i]
		sizes[slot.team] += 1
		if slot.is_me and slot.commander != Commanders.preferred() and not _quick_start.has("mission"):
			# The server answers with a new lobby.
			session.set_commander(i, Commanders.preferred())
			return
	if not _quick_start.is_empty():
		_prepare_quick_start(lobby, sizes)
		return

	var is_host: bool = lobby.is_host
	# If the other people left, the question is not necessary.
	_is_asking = _is_asking and LobbyMove.count_others(lobby) > 0
	# The new lobby does not get changes that the host makes during the move.
	var may_change := is_host and _move == null
	for team in 2:
		_clear(_teams[team])
	for i: int in lobby.slots.size():
		_teams[lobby.slots[i].team].add_child(_slot(i, lobby.slots[i], may_change))
	if may_change:
		for team in 2:
			if sizes[team] < MAX_PER_TEAM:
				_teams[team].add_child(Style.button("+ Bot", _add_bot.bind(team)))
	_lobby_options.display(lobby, may_change)
	_lobby_commander.display(Commanders.preferred())
	_show_access(lobby)
	_show_notice(lobby)
	_fill.visible = is_host
	_fill.disabled = not may_change or sizes[0] == sizes[1]
	_start.disabled = not may_change or not lobby.can_start or updater.blocks_playing()
	_start.text = "Start" if is_host else "The host starts"
	if is_host and updater.blocks_playing():
		_lobby_hint.text = tr("Version %s is out. Install it before you start a match.") % updater.version
	elif not lobby.can_start:
		_lobby_hint.text = "Both sides need at least one player. Bots count."
	elif is_host:
		_lobby_hint.text = "When you are ready, start the match." if lobby.is_alone else "When all players are here, start the match."
	else:
		_lobby_hint.text = "Waiting for the host."


func _show_access(lobby: Dictionary) -> void:
	var is_lan: bool = lobby.code == ""
	var is_host: bool = lobby.is_host
	_lobby_kind.visible = not lobby.is_alone
	_lobby_kind.display(is_lan, is_host and _move == null, "" if is_host else "Only the host can change this.")
	_access_title.text = "Address" if is_lan else "Code"
	_access_key.text = _own_address() if is_lan else String(lobby.code)
	# The game of a guest does not know the address of the host.
	for part: Control in [_access_title, _access_key, _copy]:
		part.visible = is_host or not is_lan
	_public.visible = not is_lan
	_public.set_pressed_no_signal(lobby.is_open)
	_public.disabled = not is_host
	if is_lan and is_host:
		_access_hint.text = "Friends in your network see this game under Multiplayer, LAN. If they do not see it, they can enter this address."
	elif is_lan:
		_access_hint.text = "Friends in your network see this game under Multiplayer, LAN."
	elif lobby.is_open:
		_access_hint.text = "All players see this game under Multiplayer, Online. Friends can also enter the code."
	else:
		_access_hint.text = "Friends enter this code under Multiplayer, Online. Other players do not see this game."
	if not is_lan and _online.address() != OnlinePage.SERVER:
		_access_hint.text = tr(_access_hint.text) + " " + tr("Friends must also enter the server %s.") % _online.address()


# ------------------------------------------------- moving between online and LAN


func _ask_move(is_lan: bool) -> void:
	var lobby := session.lobby()
	if lobby.is_empty() or is_lan == (lobby.code == ""):
		return
	_move_error = ""
	_is_asking = LobbyMove.count_others(lobby) > 0
	if _is_asking:
		_shown_lobby = {}
	else:
		_start_move()


func _start_move() -> void:
	var lobby := session.lobby()
	_is_asking = false
	_shown_lobby = {}
	_move = LobbyMove.create(lobby, lobby.code != "", _online.address(), Settings.read("player/name"))


## The lobby stays as it is.
func _stop_move() -> void:
	_is_asking = false
	_move = null
	_move_error = ""
	_shown_lobby = {}


func _follow_move() -> void:
	if _move == null:
		return
	match _move.state():
		LobbyMove.State.FAILED:
			var error := _move.error()
			_stop_move()
			_move_error = error
		LobbyMove.State.READY:
			var move := _move
			var others := LobbyMove.count_others(session.lobby())
			_stop_move()
			if others > move.left_behind:
				# Another person joined during the move.
				_is_asking = true
				return
			move.finish(session)
			Settings.write("online/is_lan", move.is_lan)
			_show_kind()


func _show_notice(lobby: Dictionary) -> void:
	var is_lan: bool = lobby.code == ""
	_notice.visible = _is_asking or _move != null or _move_error != ""
	_access.visible = not _notice.visible and not lobby.is_alone
	_notice_yes.visible = _is_asking
	if _is_asking:
		var others := LobbyMove.count_others(lobby)
		var who := tr_n("%d other player is here.", "%d other players are here.", others) % others
		var result := "Other players cannot move with you to a LAN game. They stay in this game."
		if is_lan:
			result = "Other players cannot move with you to an online game. This game closes. They can join the new game with its code."
		_notice_text.text = who + " " + tr(result)
		_notice_no.text = "Stay"
	elif _move:
		_notice_text.text = "The lobby moves to an online game ..." if is_lan else "The lobby moves to a LAN game ..."
		_notice_no.text = "Cancel"
	else:
		var problem := "The switch to an online game failed. This game stays open." if is_lan else "The switch to a LAN game failed. This game stays open."
		_notice_text.text = tr(problem) + " " + tr(Language.from_server(_move_error))
		_notice_no.text = "OK"


## One step per answer of the server, until the match can start.
func _prepare_quick_start(lobby: Dictionary, sizes: Array) -> void:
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
		_add_bot(1)
	elif sizes[0] < _quick_start.size:
		_add_bot(0)
	else:
		session.start()


func _slot(index: int, slot: Dictionary, is_host: bool) -> Control:
	var row := HBoxContainer.new()
	var crest := CommanderCard.crest(slot.commander, 24)
	crest.mouse_filter = Control.MOUSE_FILTER_STOP
	crest.tooltip_text = Commanders.of(slot.commander).title
	row.add_child(crest)
	if is_host and slot.is_bot:
		crest.tooltip_text = tr(crest.tooltip_text) + "\n" + tr("Click for another commander")
		crest.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		crest.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_select.open(slot.commander, tr("Choose for %s") % slot.name, func(kind: int) -> void: session.set_commander(index, kind))
		)
	var label := Style.name(slot.name, 18, Style.WHITE_HEAT if slot.is_me else Style.BONE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if slot.is_bot and is_host:
		var skill := Style.button(SKILLS[slot.skill], _change_skill.bind(index, (slot.skill + 1) % SKILLS.size()))
		skill.tooltip_text = SKILL_TIP
		skill.add_theme_font_size_override("font_size", 13)
		row.add_child(skill)
	elif slot.is_bot:
		row.add_child(Style.label(SKILLS[slot.skill], 13, Style.BRASS))
	if slot.is_host:
		row.add_child(Style.label("host", 13, Style.BRASS))
	if is_host or slot.is_me and _move == null:
		var switch := Style.button(">" if slot.team == 0 else "<", session.set_team.bind(index, 1 - slot.team))
		switch.tooltip_text = "Switch sides"
		row.add_child(switch)
	if is_host and not slot.is_me:
		var kick := Style.button("x", session.remove.bind(index))
		kick.tooltip_text = "Remove"
		row.add_child(kick)
	return row


func _choose_in_lobby(kind: int) -> void:
	Commanders.prefer(kind)
	_lobby_commander.display(kind)
	var lobby := session.lobby()
	for i: int in lobby.slots.size():
		if lobby.slots[i].is_me:
			session.set_commander(i, kind)


func _own_address() -> String:
	var port := session.port()
	var suffix := "" if port == Session.PORT else ":%d" % port
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or address.begins_with("172."):
			return address + suffix
	return tr("your IP address") + suffix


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
	# The lobby has to know as well.
	_shown_lobby = {}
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
