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
## How unlikely it is that somebody left or joined, compared with a change of side or level.
const LEFT_OR_JOINED := 3

var session: Session
var updater: Updater
## Gives the address of the online server that the player uses.
var server: Callable

var _about := Style.label("", 19, Style.BRASS.lightened(0.25))
var _kind := KindSwitch.new()
var _options: MatchOptions
## The second one is the map before, while it fades.
var _map_pictures: Array[TextureRect] = [TextureRect.new(), TextureRect.new()]
var _map_name := Style.title("", 34)
var _side_titles: Array[Label] = []
var _side_counts: Array[Label] = []
var _side_frames: Array[PanelContainer] = []
var _field: Control
## The free places of both sides. Each has a frame, in which a `LobbyPlace` covers it.
var _free: Array[Array] = [[], []]
## Who is in the lobby, in the order of the server.
var _people: Array[LobbyPlace] = []
## Where the host clicked to add a bot, until the bot comes.
var _asked_seats: Array[Array] = [[], []]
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
var _copied: Tween
var _public := ToggleSwitch.new()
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
## Map and own team of the picture.
var _map := Vector2i.ZERO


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
	_field = _build_field()
	row.add_child(_field)
	row.add_child(_build_side(1))
	page.add_child(_build_foot())
	for part: Control in [_kind, _access, _notice]:
		part.hide()


## The next lobby has nothing to do with the one that was here.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and is_node_ready():
		_shown = {}
		for person in _people:
			person.queue_free()
		_people.clear()
		for team in 2:
			_asked_seats[team].clear()
			for free: Button in _free[team]:
				Motion.settle(free)
				free.show()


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
	for i in MAX_PER_TEAM:
		places.add_child(_build_seat(team, i))
	return frame


func _build_seat(team: int, seat: int) -> Control:
	var frame := MarginContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var free := Style.button("", _add_bot.bind(team, seat))
	free.custom_minimum_size = Vector2(0, LobbyPlace.HEIGHT)
	free.add_theme_font_size_override("font_size", 17)
	for color: String in ["font_color", "font_disabled_color"]:
		free.add_theme_color_override(color, Color(Style.BONE, 0.42))
	var plain := _plate(Color(Style.SOOT, 0.25), Color(Style.BONE, 0.1), 1, 8)
	free.add_theme_stylebox_override("normal", plain)
	free.add_theme_stylebox_override("disabled", plain)
	free.add_theme_stylebox_override("hover", _plate(Color(Style.IRON, 0.7), Style.BRASS, 1, 8))
	frame.add_child(free)
	_free[team].append(free)
	return frame


## What they fight for.
func _build_field() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", _plate(Color(Style.SOOT, 0.82), Color(Style.BRASS, 0.8), 1, 4))
	column.add_child(frame)
	var pictures := MarginContainer.new()
	pictures.custom_minimum_size = Vector2(0, 170)
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var living := ShaderMaterial.new()
	living.shader = preload("res://game/shaders/map_picture.gdshader")
	living.set_shader_parameter("clouds", Land.clouds())
	for map_picture in _map_pictures:
		map_picture.material = living
		map_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		map_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		map_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		map_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pictures.add_child(map_picture)
	var picture := VBoxContainer.new()
	# The name begins on the dark edge of the picture.
	picture.add_theme_constant_override("separation", -14)
	frame.add_child(picture)
	picture.add_child(pictures)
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
	# Next to the button that it is about.
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	_start.gui_input.connect(_refuse_start)
	foot.add_child(_start)
	return foot


func _build_access() -> Control:
	_access.custom_minimum_size = Vector2(0, 46)
	_access.add_theme_constant_override("separation", 14)
	_access.add_child(_access_title)
	_access.add_child(_access_key)
	_copy = Style.button("Copy", _copy_access)
	_copy.custom_minimum_size = Vector2(100, 36)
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
	if lobby == _shown:
		_show_picture()
		return
	var is_new := _people.is_empty()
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
	_show_map(Vector2i(lobby.map, own), is_new)
	for team in 2:
		_show_side(team, team == own, sizes[team])
	_show_people(lobby.slots, is_new)
	for i in _people.size():
		var slot: Dictionary = lobby.slots[i]
		_people[i].index = i
		_people[i].display(slot, may_change, _move == null and sizes[1 - slot.team] < MAX_PER_TEAM, slot.team == own)
	for free: Button in _free[0] + _free[1]:
		free.text = "+  Add a bot" if may_change else "Free"
		free.disabled = not may_change
	_options.display(lobby, may_change, own)
	_about.text = "%s   ·   %s" % [tr("%d vs %d") % sizes, tr("Fog of war") if lobby.fog else tr("Everybody sees everything")]
	_show_access(lobby)
	_show_notice(lobby)
	_fill.visible = is_host
	_fill.disabled = not may_change or sizes[0] == sizes[1] and sizes[0] > 0
	var could_start := not _start.disabled
	_start.disabled = not may_change or not lobby.can_start or updater.blocks_playing()
	if not is_new and not _start.disabled and not could_start:
		Motion.pulse(_start, 0.05)
	_start.text = "Start" if is_host else "The host starts"
	_hint.add_theme_color_override("font_color", Style.WHITE_HEAT if _start.disabled and is_host else Color(Style.BONE, 0.8))
	if is_host and updater.blocks_playing():
		_hint.text = tr("Version %s is out. Install it before you start a match.") % updater.version
	elif not lobby.can_start:
		_hint.text = "Both sides need at least one player. Bots count."
	elif is_host:
		_hint.text = "After the start, everybody chooses a commander."
	else:
		_hint.text = "Waiting for the host. After the start, everybody chooses a commander."
	if is_new:
		Motion.enter(_side_frames[0], Motion.FROM_LEFT)
		Motion.enter(_side_frames[1], Motion.FROM_RIGHT)
		Motion.enter(_field, Motion.FROM_BELOW)


func _show_map(map: Vector2i, is_new: bool) -> void:
	if map.x != _map.x and not is_new:
		Motion.enter(_map_name, Motion.FROM_BELOW * 0.5, 0.0, Motion.SHORT)
	_map = map
	_map_name.text = session.map_names()[map.x]
	_show_picture()


## Until the picture is ready, the one before stays.
func _show_picture() -> void:
	var picture := MapPictures.of(_map.x, _map.y)
	if picture and picture != _map_pictures[0].texture:
		_map_pictures.reverse()
		_map_pictures[0].texture = picture
		Motion.leave(_map_pictures[1], Vector2.ZERO, Motion.LONG)
		Motion.enter(_map_pictures[0], Vector2.ZERO)


## Give each person and bot a place. Only those move for whom something is different.
func _show_people(slots: Array, is_new: bool) -> void:
	var next := _find_again(slots)
	for person in _people:
		if person not in next:
			person.retire()
			_set_free(person)
	# Those who change sides first make room for each other.
	var movers := range(slots.size()).filter(func(i: int) -> bool: return next[i] and next[i].slot.team != slots[i].team)
	for i: int in movers:
		_set_free(next[i])
	for i: int in movers:
		var before := next[i].get_parent_control().global_position
		_take_seat(next[i], slots[i].team)
		next[i].travel(before, next[i].get_parent_control().global_position)
	for i in slots.size():
		if not next[i]:
			next[i] = LobbyPlace.create(session)
			next[i].slot = slots[i]
			_take_seat(next[i], slots[i].team)
			if not is_new:
				next[i].arrive()
	_people = next


## Who of the last lobby has which slot now, or null for somebody new. The server only sends
## the list, and all bots have the same name. The explanation with the fewest changes is right.
func _find_again(slots: Array) -> Array[LobbyPlace]:
	# The effort to explain everything from a person and a slot on.
	var efforts: Array[PackedInt32Array] = []
	efforts.resize(_people.size() + 1)
	for i in range(_people.size(), -1, -1):
		efforts[i].resize(slots.size() + 1)
		for k in range(slots.size(), -1, -1):
			var effort := 0 if i == _people.size() and k == slots.size() else 1000
			if i < _people.size():
				effort = mini(effort, efforts[i + 1][k] + (1 if _people[i].is_dismissed else LEFT_OR_JOINED))
			if k < slots.size():
				effort = mini(effort, efforts[i][k + 1] + LEFT_OR_JOINED)
			if i < _people.size() and k < slots.size():
				effort = mini(effort, efforts[i + 1][k + 1] + _difference(_people[i].slot, slots[k]))
			efforts[i][k] = effort
	var result: Array[LobbyPlace] = []
	var i := 0
	while result.size() < slots.size():
		var k := result.size()
		if i < _people.size() and efforts[i][k] == efforts[i + 1][k + 1] + _difference(_people[i].slot, slots[k]):
			result.append(_people[i])
			i += 1
		elif efforts[i][k] == efforts[i][k + 1] + LEFT_OR_JOINED:
			result.append(null)
		else:
			i += 1
	return result


static func _difference(before: Dictionary, now: Dictionary) -> int:
	if before.name != now.name or before.is_bot != now.is_bot or before.is_me != now.is_me:
		return 1000
	return int(before.team != now.team) + int(before.skill != now.skill)


func _set_free(place: LobbyPlace) -> void:
	Motion.enter(_free[place.slot.team][place.seat], Vector2.ZERO, 0.0, Motion.SHORT)


## The place where the host clicked, or else the first free one.
func _take_seat(place: LobbyPlace, team: int) -> void:
	var is_free := func(seat: int) -> bool: return _free[team][seat].visible
	var seats: Array = (_asked_seats[team] + range(MAX_PER_TEAM)).filter(is_free)
	place.seat = seats[0]
	_asked_seats[team].erase(place.seat)
	var free: Button = _free[team][place.seat]
	free.hide()
	if place.is_inside_tree():
		place.reparent(free.get_parent())
	else:
		free.get_parent().add_child(place)


## Says again why the match cannot start.
func _refuse_start(event: InputEvent) -> void:
	if _start.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Sounds.play("deny")
		Motion.refuse(_hint)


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
	var text := "%d / %d" % [count, MAX_PER_TEAM]
	if _side_counts[team].text != text:
		_side_counts[team].text = text
		Motion.pulse(_side_counts[team])
	# A side without anybody is the reason why nobody can start.
	_side_counts[team].add_theme_color_override("font_color", Style.WHITE_HEAT if count == 0 else Style.DIM)


static func _plate(fill: Color, border: Color, width: int, margin: float) -> StyleBoxFlat:
	var box := Style.box(fill, border, width, 8)
	# Cut corners, as all panels have them.
	box.corner_detail = 1
	box.set_content_margin_all(margin)
	return box


func _add_bot(team: int, seat: int) -> void:
	_asked_seats[team].append(seat)
	session.add_bot(team, Settings.read("player/bot_skill"))


## As many on both sides, and at least one.
func _fill_with_bots() -> void:
	var sizes := [0, 0]
	for slot: Dictionary in session.lobby().slots:
		sizes[slot.team] += 1
	for team in 2:
		for i in maxi(sizes.max(), 1) - sizes[team]:
			session.add_bot(team, Settings.read("player/bot_skill"))


func _copy_access() -> void:
	DisplayServer.clipboard_set(_access_key.text)
	_copy.text = "Copied"
	_copy.add_theme_color_override("font_color", Style.WHITE_HEAT)
	Motion.pulse(_access_key, 0.08)
	if _copied:
		_copied.kill()
	_copied = create_tween()
	_copied.tween_interval(1.5)
	_copied.tween_callback(func() -> void:
		_copy.text = "Copy"
		_copy.remove_theme_color_override("font_color")
	)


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
	var was_quiet := not _notice.visible
	_notice.visible = _is_asking or _move != null or _move_error != ""
	_access.visible = not _notice.visible and not lobby.is_alone
	if was_quiet and _notice.visible:
		Motion.enter(_notice, Motion.FROM_LEFT, 0.0, Motion.SHORT)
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
