class_name LanPage
extends VBoxContainer
## The games in the local network. The player joins one of them or creates a new one.

signal create
signal join(address: String)

var session: Session

var _create := Style.primary("Create LAN game", create.emit)
var _address := LineEdit.new()
var _join := Style.button("Join", _join_address)
var _list := GameList.new()

## What the list shows now.
var _shown := []
var _wait := 0.0
var _is_chosen := visible


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	row.add_child(_create)
	var hint := Style.label("Other players in your network see the game in their list.", 15, Color(Style.BONE, 0.65))
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)

	add_child(Style.heading("Games in your network"))
	add_child(_list)
	_list.say("There are no games in your network yet. The search continues.", true)

	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var question := Style.label("If the game is not in the list, enter the address from the host.", 15, Color(Style.BONE, 0.65))
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(question)
	_address.placeholder_text = "192.168.0.10"
	_address.custom_minimum_size = Vector2(170, 0)
	_address.text_submitted.connect(func(_text: String) -> void: _join_address())
	row.add_child(_address)
	row.add_child(_join)


## The other side of the switch was visible before: this one glides in.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible != _is_chosen:
		_is_chosen = visible
		if is_visible_in_tree():
			Motion.enter(self, Motion.FROM_RIGHT, 0.0, Motion.SHORT)


func _process(delta: float) -> void:
	_wait -= delta
	if is_visible_in_tree() and _wait <= 0.0:
		_wait = 0.25
		_update()


func _join_address() -> void:
	if _address.text.strip_edges() != "":
		join.emit(_address.text)


func _update() -> void:
	var is_busy := session.phase() == Session.CONNECTING
	var games := session.search()
	# A new list during a click would ignore the click.
	var around := [is_busy, TranslationServer.get_locale()]
	var wanted := [games, around]
	if wanted == _shown or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_shown = wanted
	_create.disabled = is_busy
	_join.disabled = is_busy
	_list.show_games(games, "address", around, _panel.bind(is_busy))


func _panel(game: Dictionary, is_busy: bool) -> Control:
	var end: Control
	if game.is_playing:
		end = Style.label("Fighting", 17, Color(Style.BONE, 0.6))
	elif not game.fits:
		end = Style.label("Other version", 17, Color(Style.BONE, 0.6))
	else:
		var button := Style.button("Join", func() -> void: join.emit(game.address))
		button.disabled = is_busy
		end = button
	var people := Style.label(tr_n("%d player", "%d players", game.players) % game.players, 17)
	var address: String = game.address.trim_suffix(":%d" % Session.PORT)
	return GameList.panel([GameList.host(game.host, address), people], end, end is Label)
