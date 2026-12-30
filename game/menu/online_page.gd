class_name OnlinePage
extends VBoxContainer
## Create a room on the internet server, or join one by its code or from the list.

signal create(server: String, is_open: bool)
signal join(server: String, code: String)

## The server everybody uses. `online/server` in the settings replaces it.
const SERVER := ""
const CODE_LENGTH := 5

var session: Session

var _open := CheckBox.new()
var _code := LineEdit.new()
var _server := LineEdit.new()
var _list := VBoxContainer.new()
var _shown := {}
var _wait := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(480, 0)
	add_theme_constant_override("separation", 10)
	add_child(Style.heading("New room"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	var button := Style.button("Create a room", func() -> void: create.emit(_address(), _open.button_pressed))
	button.custom_minimum_size = Vector2(190, 0)
	row.add_child(button)
	_open.text = "Anybody may join"
	_open.tooltip_text = "Shows your room in the list below. Otherwise only friends with the code get in."
	row.add_child(_open)

	add_child(Style.heading("With a code"))
	row = HBoxContainer.new()
	add_child(row)
	_code.placeholder_text = "ABCDE"
	_code.max_length = CODE_LENGTH + 3
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.text_submitted.connect(func(_text: String) -> void: _join_code())
	row.add_child(_code)
	row.add_child(Style.button("Join", _join_code))

	add_child(Style.heading("Open rooms"))
	_list.custom_minimum_size = Vector2(0, 150)
	add_child(_list)

	add_child(Style.heading("Server"))
	_server.text = Settings.read("online/server")
	_server.placeholder_text = SERVER if SERVER != "" else "Address of a server"
	_server.text_changed.connect(func(text: String) -> void:
		Settings.write("online/server", text.strip_edges())
		_shown = {}
	)
	add_child(_server)


func _process(delta: float) -> void:
	_wait -= delta
	if is_visible_in_tree() and _wait <= 0.0:
		_wait = 0.25
		_update_list()


func _address() -> String:
	var own := _server.text.strip_edges()
	return own if own != "" else SERVER


func _join_code() -> void:
	if _code.text.strip_edges() != "":
		join.emit(_address(), _code.text)


func _update_list() -> void:
	var answer: Dictionary = session.rooms(_address()) if _address() != "" else { "rooms": [], "is_known": true, "error": "Enter the address of a server below." }
	if answer == _shown:
		return
	_shown = answer
	for child in _list.get_children():
		child.queue_free()
	for room: Dictionary in answer.rooms:
		var mode: String = MatchOptions.MODES[room.mode][0] if MatchOptions.MODES.has(room.mode) else "Battle"
		var text := "%s   %s   %d %s" % [room.host, mode, room.players, "player" if room.players == 1 else "players"]
		var button := Style.button(text, func() -> void: join.emit(_address(), room.code))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.add_child(button)
	if answer.rooms.is_empty():
		var text := "Nobody waits for others right now."
		if answer.error != "":
			text = answer.error
		elif not answer.is_known:
			text = "Asking the server ..."
		var label := Style.label(text, 16, Color(Style.BONE, 0.5))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(460, 0)
		_list.add_child(label)
