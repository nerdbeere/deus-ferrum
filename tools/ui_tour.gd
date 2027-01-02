extends SceneTree
## Opens the screens of the real game one after another and saves a picture of each:
##   godot --path . --windowed --audio-driver Dummy --script tools/ui_tour.gd -- --windowed <folder> [screens] [language] [size]
##
## `screens` is a list with commas from: home, campaign, solo, multiplayer, settings, licenses, name,
## lobby, select, match, pause, table, victory, defeat. Without it, all screens are shown.
## `language` is `en` or `de`, `size` is like `1920x1080`.
##
## A name with `~`, for example `~solo`, saves the first second of the screen as a strip of
## pictures, from left to right and from top to bottom. It shows the animation.

const ALL := "home,campaign,solo,multiplayer,settings,licenses,name,lobby,select,match,pause,table,victory,defeat"
## Times of the pictures of a strip in seconds.
const STRIP: Array[float] = [0.0, 0.05, 0.1, 0.16, 0.23, 0.32, 0.45, 0.7, 1.0]

var _folder := ""
var _main: Node
var _menu: Menu
var _session: Session
## A screen is only on the way to another one.
var _is_quiet := false


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	words.remove_at(words.find("--windowed"))
	_folder = words[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var screens := (words[1] if words.size() > 1 else ALL).split(",")
	var size := (words[3] if words.size() > 3 else "1920x1080").split("x")
	root.unfocusable = true
	root.mouse_passthrough = true
	# Only here, never saved.
	Settings.read("player/name")
	Settings._values["player/name"] = "Wanderer"
	Settings._values["display/story"] = false
	Settings._values["controls/edge_pan"] = false
	Settings._values["online/is_lan"] = true
	Settings._values["experiments/campaign"] = true
	if words.size() > 2:
		Settings._values["display/language"] = words[2]
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	if words.size() > 2:
		TranslationServer.set_locale(words[2])
	await _wait(0.2)
	for splash in root.find_children("*", "Splash", true, false):
		splash.queue_free()
	# The game has set its own size at the start.
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(int(size[0]), int(size[1]))
	_menu = _main._menu
	_session = _main.session
	await _wait(1.5)
	for screen in screens:
		await _show(screen.trim_prefix("~"), screen.begins_with("~"))
	quit()


func _show(screen: String, is_strip: bool) -> void:
	match screen:
		"home":
			await _leave()
			_menu._open("")
		"campaign":
			await _leave()
			_menu._open_campaign()
		"solo", "multiplayer", "settings", "licenses":
			await _leave()
			_menu._open("")
			await _wait(0.3)
			_menu._open(screen)
		"name":
			await _leave()
			_menu.add_child(NamePrompt.new())
		"lobby":
			await _leave()
			# Only the lobby itself is open to the network, because there is only one port for that.
			_session.host("Wanderer", not _is_quiet, Session.MODE_LANES)
			while _session.phase() != Session.IN_LOBBY:
				await process_frame
			for team: int in [1, 0, 1]:
				_session.add_bot(team, 1)
				await _wait(0.1)
		"select":
			await _show_quietly("lobby")
			_session.start()
			while not _menu._select.visible:
				await process_frame
		"match":
			await _start_match()
		"pause":
			await _start_match()
			_main._match._hud.toggle_menu()
		"table":
			await _start_match()
			_main._match._hud.show_statistics(true)
		"victory", "defeat":
			await _start_match()
			var hud: Hud = _main._match._hud
			var overlay := Overlay.create_result(true, screen == "victory", [["Time", "12:34"]], hud._statistics)
			hud._result = overlay
			hud._add_overlay(overlay)
	if _is_quiet:
		return
	if is_strip:
		await _save_strip(screen)
	else:
		# The end of a match takes its time.
		await _wait(4.5 if screen in ["victory", "defeat"] else 1.2)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_folder.path_join(screen + ".png"))
	print("saved ", screen, " ", root.size)
	if screen == "name":
		_menu.get_child(-1).queue_free()
	elif screen == "campaign":
		_menu._campaign.hide()
	elif screen == "pause":
		_main._match._hud.toggle_menu()
	elif screen == "table":
		_main._match._hud.show_statistics(false)
	elif screen in ["victory", "defeat"]:
		await _leave()


func _show_quietly(screen: String) -> void:
	if _session.phase() != Session.IN_LOBBY:
		_is_quiet = true
		await _show(screen, false)
		_is_quiet = false


## A match that has run for some seconds, so that all parts of the interface have something to show.
func _start_match() -> void:
	if _main._match:
		return
	if _menu._select.visible:
		_session.lock_commander()
	else:
		await _show_quietly("lobby")
		_session.start_now()
	while not _main._match or _main._is_switching or _main._match.sim.seconds() < 25.0:
		await process_frame


func _leave() -> void:
	if _session.phase() != Session.OFFLINE:
		_session.leave()
	while _main._match or _main._is_switching or _session.phase() != Session.OFFLINE:
		await process_frame
	await _wait(0.4)


func _save_strip(screen: String) -> void:
	var pictures: Array[Image] = []
	var start := Time.get_ticks_msec()
	for time in STRIP:
		while (Time.get_ticks_msec() - start) * 0.001 < time:
			await process_frame
		await RenderingServer.frame_post_draw
		pictures.append(root.get_texture().get_image())
	var part := Vector2i(pictures[0].get_size() / 3)
	var strip := Image.create(part.x * 3, part.y * 3, false, pictures[0].get_format())
	for i in pictures.size():
		pictures[i].resize(part.x, part.y, Image.INTERPOLATE_BILINEAR)
		strip.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, part), Vector2i(i % 3, i / 3) * part)
	strip.save_png(_folder.path_join(screen + "_strip.png"))


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
