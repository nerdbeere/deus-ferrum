extends Node
## Switches between the menu and a running match.

var session := Session.new()

var _menu: Menu
var _match: Match
var _updater := Updater.new()


func _ready() -> void:
	_menu = Menu.new()
	_menu.session = session
	_menu.updater = _updater
	add_child(_menu)
	add_child(_updater)


func _process(_delta: float) -> void:
	var sim := session.game()
	if _match and _match.sim != sim:
		_match.queue_free()
		_match = null
		_menu.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if sim and not _match:
		_match = preload("res://game/match.tscn").instantiate()
		_match.sim = sim
		_match.session = session
		add_child(_match)
		_menu.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		var windowed := get_window().mode == Window.MODE_WINDOWED
		get_window().mode = Window.MODE_FULLSCREEN if windowed else Window.MODE_WINDOWED
