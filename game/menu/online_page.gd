class_name OnlinePage
extends VBoxContainer
## The matches on the internet server: join one of them or open a new one.

signal create(server: String, is_open: bool)
signal join(server: String, code: String)

## The server everybody uses. `online/own_server` in the settings replaces it.
const SERVER := "play.deusferrum.dev"
const CODE_LENGTH := 5
const PICTURE_SIZE := Vector2(74, 46)

var session: Session

var _play := Style.button("Play now", _play_now)
var _hint := Style.label("", 15, Color(Style.BONE, 0.65))
var _public := Style.button("New public match", func() -> void: create.emit(_address(), true))
var _private := Style.button("New private match", func() -> void: create.emit(_address(), false))
var _code := LineEdit.new()
var _join := Style.button("Join", _join_code)
var _list := VBoxContainer.new()
var _light := Panel.new()
var _status := Style.label("", 15, Color(Style.BONE, 0.65))
var _server := LineEdit.new()
var _other := CheckBox.new()

var _rooms: Array = []
## What the list shows now.
var _shown := []
var _wait := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(660, 0)
	add_theme_constant_override("separation", 12)

	var row := _row(14)
	_play.custom_minimum_size = Vector2(190, 52)
	_play.add_theme_font_size_override("font_size", 24)
	_play.add_theme_color_override("font_color", Style.SOOT)
	_play.add_theme_color_override("font_hover_color", Style.SOOT)
	for state: String in ["normal", "hover", "pressed"]:
		var fill := Style.EMBER if state == "normal" else Style.WHITE_HEAT
		_play.add_theme_stylebox_override(state, Style.box(fill, Style.WHITE_HEAT, 1, 2))
	row.add_child(_play)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_hint)

	row = _row(8)
	_public.tooltip_text = "Everybody finds it in the list below."
	row.add_child(_public)
	_private.tooltip_text = "Only friends who have the code get in."
	row.add_child(_private)
	row.add_child(_space())
	row.add_child(Style.label("Code from a friend", 15, Color(Style.BONE, 0.65)))
	_code.placeholder_text = "ABCDE"
	# Somebody may paste it with spaces.
	_code.max_length = CODE_LENGTH + 3
	_code.custom_minimum_size = Vector2(92, 0)
	_code.text_submitted.connect(func(_text: String) -> void: _join_code())
	row.add_child(_code)
	row.add_child(_join)

	add_child(Style.heading("Public matches"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 270)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)

	row = _row(8)
	_light.custom_minimum_size = Vector2(9, 9)
	_light.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_light)
	row.add_child(_status)
	row.add_child(_space())
	_server.text = Settings.read("online/own_server")
	_server.placeholder_text = "Address"
	_server.custom_minimum_size = Vector2(190, 0)
	_server.text_changed.connect(func(text: String) -> void: Settings.write("online/own_server", text.strip_edges()))
	_other.text = "Another server"
	_other.tooltip_text = "For those who run their own."
	_other.button_pressed = _server.text != ""
	_other.toggled.connect(func(on: bool) -> void:
		_server.visible = on
		if on:
			_server.grab_focus()
		else:
			_server.text = ""
			Settings.write("online/own_server", "")
	)
	_server.visible = _other.button_pressed
	row.add_child(_other)
	row.add_child(_server)


func _process(delta: float) -> void:
	_wait -= delta
	if is_visible_in_tree() and _wait <= 0.0:
		_wait = 0.25
		MatchOptions.prepare(session)
		_update()


func _address() -> String:
	var own := _server.text.strip_edges()
	return own if own != "" else SERVER


func _join_code() -> void:
	if _code.text.strip_edges() != "":
		join.emit(_address(), _code.text)


## Wherever most people wait, or else a new match where others can join.
func _play_now() -> void:
	for room: Dictionary in _rooms:
		if _can_join(room):
			join.emit(_address(), room.code)
			return
	create.emit(_address(), true)


## The server puts those with most people first.
static func _can_join(room: Dictionary) -> bool:
	return not room.is_playing and not room.is_full


func _update() -> void:
	var answer := session.rooms(_address())
	_rooms = answer.rooms
	var is_busy := session.phase() == Session.CONNECTING
	for button: Button in [_play, _public, _private]:
		button.disabled = is_busy or not answer.is_known
	_join.disabled = is_busy

	var color := Color("7fae5a")
	if answer.error != "":
		color = Style.EMBER
		_status.text = "Not connected"
	elif not answer.is_known:
		color = Style.DIM
		_status.text = "Connecting ..."
	else:
		_status.text = tr("%s online   %d ms") % [_people(answer.people), answer.ping]
	_light.add_theme_stylebox_override("panel", Style.box(color, Color.TRANSPARENT, 0, 5))

	var joinable := _rooms.filter(_can_join)
	if joinable.is_empty():
		_hint.text = "Opens a public match that others can join. Add bots if you do not want to wait."
	else:
		_hint.text = tr("Joins the match of %s.") % joinable[0].host

	# Rebuilding the list in the middle of a click would swallow it.
	var pictures := MatchOptions.pictures().size()
	var wanted := [_rooms, answer.is_known, answer.error, pictures, is_busy, TranslationServer.get_locale()]
	if wanted == _shown or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_shown = wanted
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for room: Dictionary in _rooms:
		_list.add_child(_entry(room, is_busy))
	if _rooms.is_empty():
		var text := "No public matches right now. Open one, and others will find it here."
		if answer.error != "":
			text = Language.from_server(answer.error)
		elif not answer.is_known:
			text = "Asking the server ..."
		var label := Style.label(text, 17, Color(Style.BONE, 0.6))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(0, 250)
		_list.add_child(label)


func _entry(room: Dictionary, is_busy: bool) -> Control:
	var panel := PanelContainer.new()
	var box := Style.box(Color(Style.IRON, 0.55), Color(Style.BRASS, 0.35), 1, 6)
	box.corner_detail = 1
	box.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var picture := TextureRect.new()
	picture.custom_minimum_size = PICTURE_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if room.map < MatchOptions.pictures().size():
		picture.texture = MatchOptions.pictures()[room.map]
	row.add_child(picture)

	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", 0)
	about.alignment = BoxContainer.ALIGNMENT_CENTER
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(about)
	about.add_child(Style.name(room.host, 20))
	about.add_child(Style.label(session.map_names()[room.map], 15, Color(Style.BONE, 0.6)))

	var people := VBoxContainer.new()
	people.add_theme_constant_override("separation", 0)
	people.alignment = BoxContainer.ALIGNMENT_CENTER
	people.custom_minimum_size = Vector2(100, 0)
	row.add_child(people)
	people.add_child(Style.label(_people(room.people), 17))
	if room.bots > 0:
		people.add_child(Style.label(tr_n("and %d bot", "and %d bots", room.bots) % room.bots, 15, Color(Style.BONE, 0.6)))

	var last: Control
	if room.is_playing:
		var minutes: String = tr("just started") if room.minutes == 0 else tr("for %d min") % room.minutes
		last = Style.label(tr("Fighting") + "\n" + minutes, 15, Color(Style.BONE, 0.6))
	elif room.is_full:
		last = Style.label("Full", 17, Color(Style.BONE, 0.6))
	else:
		var button := Style.button("Join", func() -> void: join.emit(_address(), room.code))
		button.disabled = is_busy
		last = button
	last.custom_minimum_size = Vector2(96, 0)
	last.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if last is Label:
		last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(last)
	if room.is_playing:
		panel.modulate.a = 0.7
	return panel


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	add_child(row)
	return row


static func _space() -> Control:
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return space


func _people(number: int) -> String:
	return tr_n("%d player", "%d players", number) % number
