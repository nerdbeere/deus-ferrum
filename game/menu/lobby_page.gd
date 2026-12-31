class_name LobbyPage
extends Control
## Before a match: two sides with their places, the map between them, and how friends join.
## Nobody chooses a commander here. That comes after the start, see `CommanderSelect`.

## The lobby is now an online game or a LAN game, other than before.
signal moved

const MAX_PER_TEAM := 5
const SKILLS: Array[String] = ["Easy", "Normal", "Hard"]
const SKILL_TIP := "Easy: the bot reacts late and aims badly.\nNormal: the bot makes mistakes, like most people.\nHard: the bot dodges and aims well."
const SIDES := ["West", "East"]
const PLACE_HEIGHT := 66.0

var session: Session
var updater: Updater
## Gives the address of the online server that the player uses.
var server: Callable

var _about := Style.label("", 19, Style.BRASS.lightened(0.25))
var _kind := KindSwitch.new()
var _options: MatchOptions
var _map_picture := TextureRect.new()
var _map_name := Style.title("", 34)
var _side_titles: Array[Label] = []
var _side_counts: Array[Label] = []
var _side_frames: Array[PanelContainer] = []
var _teams: Array[VBoxContainer] = []
var _start: Button
var _fill: Button
var _leave: Button
var _hint := Style.label("", 17, Color(Style.BONE, 0.8))
## How friends join: a code online, or an address in the local network.
var _access := HBoxContainer.new()
var _access_title := Style.label("", 16, Color(Style.BONE, 0.65))
var _access_key := Style.label("", 34, Style.WHITE_HEAT)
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
var _shown := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 52)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)
	page.add_child(_build_head())
	page.add_child(_build_access())
	page.add_child(_build_notice())
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 26)
	page.add_child(row)
	row.add_child(_build_side(0))
	row.add_child(_build_field())
	row.add_child(_build_side(1))
	page.add_child(_build_foot())
	for part: Control in [_kind, _access, _notice]:
		part.hide()


func _build_head() -> Control:
	var head := HBoxContainer.new()
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -4)
	head.add_child(texts)
	texts.add_child(Style.title("Before the match", 52))
	texts.add_child(_about)
	_kind.custom_minimum_size = Vector2(640, 0)
	_kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kind.chosen.connect(_ask_move)
	head.add_child(_kind)
	return head


## One of the two armies: a banner with its name, and a plate for each place.
func _build_side(team: int) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(390, 0)
	_side_frames.append(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	frame.add_child(column)
	var banner := HBoxContainer.new()
	column.add_child(banner)
	var title := Style.title("", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.add_child(title)
	_side_titles.append(title)
	var count := Style.label("", 20, Style.DIM)
	count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	banner.add_child(count)
	_side_counts.append(count)
	var places := VBoxContainer.new()
	places.size_flags_vertical = Control.SIZE_EXPAND_FILL
	places.add_theme_constant_override("separation", 8)
	column.add_child(places)
	_teams.append(places)
	return frame


## What they fight for.
func _build_field() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", _plate(Color(Style.SOOT, 0.82), Color(Style.BRASS, 0.8), 1, 10))
	column.add_child(frame)
	_map_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_map_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_picture.custom_minimum_size = Vector2(0, 170)
	_map_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var picture := VBoxContainer.new()
	picture.add_theme_constant_override("separation", 2)
	frame.add_child(picture)
	picture.add_child(_map_picture)
	_map_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture.add_child(_map_name)
	var choice := PanelContainer.new()
	choice.add_theme_stylebox_override("panel", _plate(Color(Style.SOOT, 0.82), Color(Style.BRASS, 0.45), 1, 12))
	column.add_child(choice)
	_options = MatchOptions.create(session)
	_options.map_chosen.connect(session.set_map)
	_options.fog_chosen.connect(session.set_fog)
	choice.add_child(_options)
	return column


func _build_foot() -> Control:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	_leave = Style.button("Leave", session.leave)
	_leave.custom_minimum_size = Vector2(150, 58)
	foot.add_child(_leave)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(300, 0)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_hint)
	_fill = Style.button("Fill with bots", _fill_with_bots)
	_fill.tooltip_text = "Adds bots until both sides are equal. They make room when more people join than fit."
	_fill.custom_minimum_size = Vector2(170, 58)
	foot.add_child(_fill)
	_start = Style.primary("Start", session.start)
	_start.custom_minimum_size = Vector2(300, 58)
	_start.add_theme_font_size_override("font_size", 28)
	_start.add_theme_stylebox_override("disabled", Style.box(Color(Style.IRON, 0.8), Color(Style.BRASS, 0.3), 1, 2))
	foot.add_child(_start)
	return foot


func _build_access() -> Control:
	_access.custom_minimum_size = Vector2(0, 46)
	_access.add_theme_constant_override("separation", 14)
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
	_notice.custom_minimum_size = Vector2(0, 46)
	_notice.add_theme_constant_override("separation", 12)
	_notice_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_text.custom_minimum_size = Vector2(480, 0)
	_notice.add_child(_notice_text)
	_notice_yes = Style.button("Switch", _start_move)
	_notice_no = Style.button("", stop_move)
	for button: Button in [_notice_yes, _notice_no]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_notice.add_child(button)
	return _notice


# --------------------------------------------------------------------- content


## Show everything again, also what did not change.
func refresh() -> void:
	_shown = {}


## Call this every frame while the lobby is open.
func update(lobby: Dictionary) -> void:
	_follow_move()
	_map_picture.texture = MatchOptions.picture(lobby.map)
	if lobby == _shown:
		return
	_shown = lobby
	var is_host: bool = lobby.is_host
	# If the other people left, the question is not necessary.
	_is_asking = _is_asking and LobbyMove.count_others(lobby) > 0
	# The new lobby does not get changes that the host makes during the move.
	var may_change := is_host and _move == null
	var sizes := [0, 0]
	var own := 0
	for slot: Dictionary in lobby.slots:
		sizes[slot.team] += 1
		if slot.is_me:
			own = slot.team
	for team in 2:
		_show_side(team, team == own, sizes[team])
		for child in _teams[team].get_children():
			_teams[team].remove_child(child)
			child.queue_free()
	for i: int in lobby.slots.size():
		var slot: Dictionary = lobby.slots[i]
		_teams[slot.team].add_child(_place(i, slot, may_change, slot.team == own))
	for team in 2:
		for i in MAX_PER_TEAM - sizes[team]:
			_teams[team].add_child(_free_place(team, may_change))
	_map_name.text = session.map_names()[lobby.map]
	_options.display(lobby, may_change)
	_about.text = "%s   ·   %s" % [tr("%d vs %d") % sizes, tr("Fog of war") if lobby.fog else tr("Everybody sees everything")]
	_show_access(lobby)
	_show_notice(lobby)
	_fill.visible = is_host
	_fill.disabled = not may_change or sizes[0] == sizes[1] and sizes[0] > 0
	_start.disabled = not may_change or not lobby.can_start or updater.blocks_playing()
	_start.text = "Start" if is_host else "The host starts"
	if is_host and updater.blocks_playing():
		_hint.text = tr("Version %s is out. Install it before you start a match.") % updater.version
	elif not lobby.can_start:
		_hint.text = "Both sides need at least one player. Bots count."
	elif is_host:
		_hint.text = "After the start, everybody chooses a commander."
	else:
		_hint.text = "Waiting for the host. After the start, everybody chooses a commander."


## Own is blue and enemy is red, as in the match.
static func side_color(is_own: bool) -> Color:
	return WorldView.TEAM_COLORS[GameSim.OWN if is_own else GameSim.ENEMY]


func _show_side(team: int, is_own: bool, count: int) -> void:
	var color := side_color(is_own)
	var plate := _plate(Color(color.darkened(0.82), 0.86), Color(color, 0.85), 1, 14)
	plate.border_width_top = 5
	_side_frames[team].add_theme_stylebox_override("panel", plate)
	_side_titles[team].text = SIDES[team]
	_side_titles[team].add_theme_color_override("font_color", color.lerp(Style.BONE, 0.55))
	_side_counts[team].text = "%d / %d" % [count, MAX_PER_TEAM]


func _place(index: int, slot: Dictionary, may_change: bool, is_own: bool) -> Control:
	var color := side_color(is_own)
	var plate := PanelContainer.new()
	plate.custom_minimum_size = Vector2(0, PLACE_HEIGHT)
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := _plate(Color(Style.IRON, 0.85), Style.WHITE_HEAT if slot.is_me else Color(color, 0.45), 1, 8)
	box.content_margin_left = 12
	plate.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	plate.add_child(row)
	row.add_child(_sign(slot.is_bot, color))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", -3)
	row.add_child(texts)
	texts.add_child(Style.name(slot.name, 22, Style.WHITE_HEAT if slot.is_me else Style.BONE))
	var about := "Player"
	if slot.is_bot:
		about = SKILLS[slot.skill]
	elif slot.is_host:
		about = "Host"
	if slot.is_bot and may_change:
		var skill := _tool(SKILLS[slot.skill], _change_skill.bind(index, (slot.skill + 1) % SKILLS.size()), SKILL_TIP)
		skill.custom_minimum_size.x = 76
		row.add_child(skill)
	else:
		texts.add_child(Style.label(about, 15, Style.BRASS.lightened(0.15) if slot.is_host else Style.DIM))
	if may_change or slot.is_me and _move == null:
		row.add_child(_tool(">" if slot.team == 0 else "<", session.set_team.bind(index, 1 - slot.team), "Switch sides"))
	if may_change and not slot.is_me:
		row.add_child(_tool("x", session.remove.bind(index), "Remove"))
	return plate


func _tool(text: String, action: Callable, tip: String) -> Button:
	var button := Style.button(text, action)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(36, 36)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 15)
	return button


func _free_place(team: int, may_change: bool) -> Control:
	var text := "+  Add a bot" if may_change else "Free"
	var button := Style.button(text, _add_bot.bind(team))
	button.custom_minimum_size = Vector2(0, PLACE_HEIGHT)
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.disabled = not may_change
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(Style.BONE, 0.5))
	var plain := _plate(Color(Style.SOOT, 0.35), Color(Style.BONE, 0.14), 1, 8)
	button.add_theme_stylebox_override("normal", plain)
	button.add_theme_stylebox_override("disabled", plain)
	button.add_theme_stylebox_override("hover", _plate(Color(Style.IRON, 0.7), Style.BRASS, 1, 8))
	return button


## A mask for a person, a cog for a bot.
func _sign(is_bot: bool, color: Color) -> Control:
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(40, 40)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.draw.connect(func() -> void:
		var middle := picture.size / 2.0
		if is_bot:
			for i in 8:
				var way := Vector2.from_angle(TAU * i / 8.0)
				picture.draw_line(middle + way * 9.0, middle + way * 17.0, Style.DIM, 6.0)
			picture.draw_circle(middle, 12.0, Style.DIM)
			picture.draw_circle(middle, 5.0, Style.SOOT)
			return
		var mask: PackedVector2Array = [Vector2(-13, -11), Vector2(0, -18), Vector2(13, -11), Vector2(11, 6), Vector2(0, 19), Vector2(-11, 6)]
		for i in mask.size():
			mask[i] += middle
		picture.draw_colored_polygon(mask, color)
		for side: float in [-1.0, 1.0]:
			picture.draw_colored_polygon([middle + Vector2(side * 2, -1), middle + Vector2(side * 10, -6), middle + Vector2(side * 8, 1)], Style.WHITE_HEAT)
	)
	return picture


static func _plate(fill: Color, border: Color, width: int, margin: float) -> StyleBoxFlat:
	var box := Style.box(fill, border, width, 8)
	# Cut corners, as all panels have them.
	box.corner_detail = 1
	box.set_content_margin_all(margin)
	return box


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


func _show_access(lobby: Dictionary) -> void:
	var is_lan: bool = lobby.code == ""
	var is_host: bool = lobby.is_host
	_kind.visible = not lobby.is_alone
	_kind.display(is_lan, is_host and _move == null, "" if is_host else "Only the host can change this.")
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
	if not is_lan and String(server.call()) != OnlinePage.SERVER:
		_access_hint.text = tr(_access_hint.text) + " " + tr("Friends must also enter the server %s.") % String(server.call())


func _own_address() -> String:
	var port := session.port()
	var suffix := "" if port == Session.PORT else ":%d" % port
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or address.begins_with("172."):
			return address + suffix
	return tr("your IP address") + suffix


# ------------------------------------------------- moving between online and LAN


func _ask_move(is_lan: bool) -> void:
	var lobby := session.lobby()
	if lobby.is_empty() or is_lan == (lobby.code == ""):
		return
	_move_error = ""
	_is_asking = LobbyMove.count_others(lobby) > 0
	if _is_asking:
		_shown = {}
	else:
		_start_move()


func _start_move() -> void:
	var lobby := session.lobby()
	_is_asking = false
	_shown = {}
	_move = LobbyMove.create(lobby, lobby.code != "", server.call(), Settings.read("player/name"))


## The lobby stays as it is.
func stop_move() -> void:
	_is_asking = false
	_move = null
	_move_error = ""
	_shown = {}


func _follow_move() -> void:
	if _move == null:
		return
	match _move.state():
		LobbyMove.State.FAILED:
			var error := _move.error()
			stop_move()
			_move_error = error
		LobbyMove.State.READY:
			var move := _move
			var others := LobbyMove.count_others(session.lobby())
			stop_move()
			if others > move.left_behind:
				# Another person joined during the move.
				_is_asking = true
				return
			move.finish(session)
			Settings.write("online/is_lan", move.is_lan)
			moved.emit()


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
