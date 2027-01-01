extends Node
## Switches between the menu and a running match, behind a curtain.

const CURTAIN_DOWN := 0.3
const CURTAIN_UP := 0.9

var session := Session.new()

var _menu: Menu
var _match: Match
var _walk: Walk
var _updater := Updater.new()
var _curtain := ColorRect.new()
var _curtain_material := ShaderMaterial.new()
var _curtain_tween: Tween
var _is_switching := false
var _status := DiscordStatus.new()


func _ready() -> void:
	add_child(Sounds.new())
	Settings.apply()
	_menu = Menu.new()
	_menu.session = session
	_menu.updater = _updater
	_menu.walk_started.connect(_start_walk)
	add_child(_menu)
	add_child(_updater)
	# Tests run in a window, and nobody has to see them in a profile.
	if DisplayServer.get_name() != "headless" and "--windowed" not in OS.get_cmdline_user_args():
		_status.session = session
		add_child(_status)

	var front := CanvasLayer.new()
	front.layer = 10
	add_child(front)
	_curtain_material.shader = preload("res://game/shaders/curtain.gdshader")
	_curtain_material.set_shader_parameter("soot", Style.SOOT)
	_curtain_material.set_shader_parameter("blood", Style.DRIED_BLOOD)
	_curtain_material.set_shader_parameter("ember", Style.EMBER)
	_curtain_material.set_shader_parameter("white_heat", Style.WHITE_HEAT)
	_curtain_material.set_shader_parameter("closed", 0.0)
	_curtain.material = _curtain_material
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(_curtain)
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.hide()
	var splash := Splash.create(session, _menu.logo())
	splash.left.connect(_menu.arrive.bind(0.2))
	splash.left.connect(_menu.ask_to_share)
	front.add_child(splash)


func _process(_delta: float) -> void:
	if _is_switching:
		return
	var is_playing := session.phase() == Session.PLAYING
	if is_playing and not _match:
		_start_match()
	elif _match and (not is_playing or session.game() != _match.sim):
		_end_match()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_F11:
		Settings.write("display/fullscreen", not Settings.read("display/fullscreen"))


func _start_match() -> void:
	_is_switching = true
	await _move_curtain(1.0, CURTAIN_DOWN).finished
	# This builds the map and takes a moment.
	var sim := session.game()
	if sim:
		_match = preload("res://game/match.tscn").instantiate()
		_match.sim = sim
		_match.session = session
		add_child(_match)
		_status.game = sim
		_menu.hide()
		Sounds.music("battle")
		# The first frames compile shaders.
		for i in 3:
			await get_tree().process_frame
	_move_curtain(0.0, CURTAIN_UP)
	_is_switching = false


func _end_match() -> void:
	_is_switching = true
	await _move_curtain(1.0, CURTAIN_DOWN).finished
	_status.game = null
	_match.queue_free()
	_match = null
	_menu.show()
	# The curtain opens from the middle, and the entries are at the edge.
	_menu.arrive(0.3)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Sounds.music("hymn")
	_move_curtain(0.0, CURTAIN_UP)
	_is_switching = false


## A level without a match.
func _start_walk() -> void:
	if _is_switching or _walk or _match:
		return
	_is_switching = true
	await _move_curtain(1.0, CURTAIN_DOWN).finished
	_walk = Walk.new()
	add_child(_walk)
	_walk.ended.connect(_end_walk)
	_menu.hide()
	for i in 3:
		await get_tree().process_frame
	_move_curtain(0.0, CURTAIN_UP)
	_is_switching = false


func _end_walk(is_done: bool) -> void:
	if _is_switching:
		return
	_is_switching = true
	await _move_curtain(1.0, CURTAIN_DOWN).finished
	_walk.queue_free()
	_walk = null
	if is_done:
		Campaign.next = ["walked", 0]
	_menu.show()
	_menu.arrive(0.3)
	Sounds.music("hymn")
	_move_curtain(0.0, CURTAIN_UP)
	_is_switching = false


func _move_curtain(closed: float, seconds: float) -> Tween:
	if _curtain_tween:
		_curtain_tween.kill()
	_curtain.show()
	_curtain_tween = create_tween()
	_curtain_tween.tween_property(_curtain_material, "shader_parameter/closed", closed, seconds)
	if closed == 0.0:
		_curtain_tween.tween_callback(_curtain.hide)
	return _curtain_tween
