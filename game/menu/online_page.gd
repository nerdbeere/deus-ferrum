class_name OnlinePage
extends VBoxContainer
## The games on the internet server: join one of them or open a new one.

signal create(server: String, is_open: bool)
signal join(server: String, code: String)

## The server everybody uses. `online/own_server` in the settings replaces it.
const SERVER := "play.deusferrum.dev"
const CODE_LENGTH := 5
const PICTURE_SIZE := Vector2(74, 46)

var session: Session

var _create := Style.primary("Create online game", func() -> void: create.emit(address(), _public.button_pressed))
var _public := ToggleSwitch.new()
var _public_hint := Style.label("", 15, Color(Style.BONE, 0.65))
var _play := Style.button("Quick play", _play_now)
var _hint := Style.label("", 15, Color(Style.BONE, 0.65))
var _code := LineEdit.new()
var _join := Style.button("Join", _join_code)
var _list := GameList.new()
var _light := Panel.new()
var _light_box := Style.box(Style.DIM, Color.TRANSPARENT, 0, 5)
var _status := Style.label("", 15, Color(Style.BONE, 0.65))
var _server := LineEdit.new()
var _other := ToggleSwitch.new()

var _rooms: Array = []
## What the list shows now.
var _shown := []
var _wait := 0.0
var _is_chosen := visible


func _ready() -> void:
	add_theme_constant_override("separation", 12)

	var row := _row(14)
	row.add_child(_create)
	var openness := VBoxContainer.new()
	openness.add_theme_constant_override("separation", 0)
	openness.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(openness)
	_public.text = "Public game"
	_public.toggled.connect(_show_openness)
	openness.add_child(_public)
	openness.add_child(_public_hint)
	_show_openness(false)

	row = _row(8)
	_play.custom_minimum_size = Vector2(110, 0)
	row.add_child(_play)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_hint)
	row.add_child(Style.label("Code from a friend", 15, Color(Style.BONE, 0.65)))
	_code.placeholder_text = "ABCDE"
	# Somebody may paste it with spaces.
	_code.max_length = CODE_LENGTH + 3
	_code.custom_minimum_size = Vector2(92, 0)
	_code.text_submitted.connect(func(_text: String) -> void: _join_code())
	row.add_child(_code)
	row.add_child(_join)

	add_child(Style.heading("Public games"))
	add_child(_list)

	row = _row(8)
	_light.custom_minimum_size = Vector2(9, 9)
	_light_box.corner_detail = 1
	_light.add_theme_stylebox_override("panel", _light_box)
	_light.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_light)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status)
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


## The other side of the switch was visible before: this one glides in.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible != _is_chosen:
		_is_chosen = visible
		if is_visible_in_tree():
			Motion.enter(self, Motion.FROM_LEFT, 0.0, Motion.SHORT)


func _process(delta: float) -> void:
	_wait -= delta
	if is_visible_in_tree() and _wait <= 0.0:
		_wait = 0.25
		MatchOptions.prepare(session)
		_update()


## The server that the player wants to use.
func address() -> String:
	var own := _server.text.strip_edges()
	return own if own != "" else SERVER


func _show_openness(is_public: bool) -> void:
	_public_hint.text = "All players see the game in the list." if is_public else "Only friends with the code can join."


func _join_code() -> void:
	if _code.text.strip_edges() != "":
		join.emit(address(), _code.text)


## Wherever most people wait, or else a new game where others can join.
func _play_now() -> void:
	for room: Dictionary in _rooms:
		if _can_join(room):
			join.emit(address(), room.code)
			return
	create.emit(address(), true)


## The server puts those with most people first.
static func _can_join(room: Dictionary) -> bool:
	return not room.is_playing and not room.is_full


func _update() -> void:
	var answer := session.rooms(address())
	var is_busy := session.phase() == Session.CONNECTING
	var around := [is_busy, MatchOptions.pictures().size(), TranslationServer.get_locale()]
	var wanted := [answer, around]
	# A new list during a click would ignore the click.
	if wanted == _shown or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_shown = wanted
	_rooms = answer.rooms
	for button: Button in [_play, _create]:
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
	_light_box.bg_color = color

	var joinable := _rooms.filter(_can_join)
	_hint.text = "Opens a new public game." if joinable.is_empty() else tr("Joins the game of %s.") % joinable[0].host

	_list.show_games(_rooms, "code", around, _panel.bind(is_busy))
	if answer.error != "":
		_list.say(tr(Language.from_server(answer.error)) + "\n" + tr("LAN games work without the internet."), false)
	elif not answer.is_known:
		_list.say("Wait for the server ...", true)
	else:
		_list.say("There are no public games now. If you create one, other players see it here.", true)


func _panel(room: Dictionary, is_busy: bool) -> Control:
	var picture := TextureRect.new()
	picture.custom_minimum_size = PICTURE_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if room.map < MatchOptions.pictures().size():
		picture.texture = MatchOptions.pictures()[room.map]
	var bots := tr_n("and %d bot", "and %d bots", room.bots) % room.bots if room.bots > 0 else ""
	var people := GameList.texts(Style.label(_people(room.people), 17), bots)
	people.custom_minimum_size = Vector2(100, 0)

	var end: Control
	if room.is_playing:
		var minutes: String = tr("just started") if room.minutes == 0 else tr("for %d min") % room.minutes
		end = Style.label(tr("Fighting") + "\n" + minutes, 15, Color(Style.BONE, 0.6))
	elif room.is_full:
		end = Style.label("Full", 17, Color(Style.BONE, 0.6))
	else:
		var button := Style.button("Join", func() -> void: join.emit(address(), room.code))
		button.disabled = is_busy
		end = button
	return GameList.panel([picture, GameList.host(room.host, session.map_names()[room.map]), people], end, room.is_playing)


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	add_child(row)
	return row


func _people(number: int) -> String:
	return tr_n("%d player", "%d players", number) % number
