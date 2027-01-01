extends SceneTree
## How long the client needs for a frame, in a real match with 5,000 units:
##   godot --path . --windowed --resolution 1920x1080 --audio-driver Dummy --script tools/bench.gd -- --windowed
##
## The camera stays at each distance for a few seconds. "script" is all GDScript of a frame,
## "tick" the same for the frames that show a new tick of the server. "draw" is the time of
## the renderer on the CPU, and "GPU" the time of the graphics card.
##
## With `parts` as the last word, the camera stays, and each view leaves out one part of the
## picture. The difference to the first view is what that part costs.
##
## Each picture is drawn several times. Otherwise the graphics card has little to do, runs
## at a low clock and seems slow.

const FRAME := 1.0 / 60.0
const REPEATS := 3


func _initialize() -> void:
	# Only here, never saved: the result must not depend on what the player chose.
	Settings.read("player/name")
	for setting: String in ["controls/edge_pan", "display/show_stats", "sound/quiet_in_background"]:
		Settings._values[setting] = false
	Settings._values["display/shadows"] = 2
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(func() -> void: _draw_more.call_deferred())
	_print_models()
	var bench := Bench.new()
	if "parts" in OS.get_cmdline_user_args():
		bench.views = Bench.PARTS
	root.add_child(bench)


func _draw_more() -> void:
	for i in REPEATS:
		RenderingServer.force_draw(false, FRAME)


func _print_models() -> void:
	print("Triangles of the models:")
	for kind in WorldView.UNIT_KINDS:
		var mesh := UnitLook.mesh(kind)
		var count := 0
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			count += (indices.size() if indices else arrays[Mesh.ARRAY_VERTEX].size()) / 3
		print("  kind %2d: %d" % [kind, count])


class Bench extends "res://tools/film.gd".Stage:
	## Name and camera distance.
	const VIEWS: Array[Array] = [["close", 40.0], ["usual", 70.0], ["models and icons", 105.0], ["icons", 170.0]]
	const PARTS: Array[Array] = [
		["everything", 70.0], ["no units", 70.0], ["no effects", 70.0], ["no scatter", 70.0], ["no terrain", 70.0],
		["no shadows", 70.0], ["no interface", 70.0], ["no glow", 70.0], ["no antialiasing", 70.0], ["everything again", 70.0],
	]
	## The armies need this long to meet.
	const START := 24.0
	const SETTLE := 1.0
	const LENGTH := 6.0

	var views := VIEWS
	var _view := -1
	var _time := 0.0
	var _began := 0
	var _shown_tick := 0
	var _numbers: Dictionary[String, PackedFloat32Array] = {}
	var _last: Last


	func _ready() -> void:
		super()
		_last = Last.new()
		_last.done = _after_scripts
		add_child(_last)

	## The match follows the clock, as it does for a player.
	func _start_match() -> void:
		session.start_now()

	func _process(delta: float) -> void:
		var had_game := game != null
		set_up()
		if not game:
			return
		if not had_game:
			game._hud.show()
			game._view.shows_all = "all" in OS.get_cmdline_user_args()
		if sim.seconds() < START:
			return
		_time += delta
		if _view < 0 or _time > SETTLE + LENGTH:
			if _view >= 0:
				_report()
			_view += 1
			_time = 0.0
			_numbers.clear()
			if _view < views.size():
				_leave_out(views[_view][0])
			if _view == views.size():
				session.leave()
				get_tree().quit()
				set_process(false)
				return
		var camera: RtsCamera = game._camera
		camera.distance = views[_view][1]
		camera._wanted_distance = views[_view][1]
		# The upper choke, where the armies fight.
		camera.focus = sim.map_size() * 0.5 + Vector2(0, -58)
		if _time > SETTLE:
			_add("frame", delta * 1000.0)
			var viewport := get_tree().root.get_viewport_rid()
			_add("draw", RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
			_add("GPU", RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		_began = Time.get_ticks_usec()

	func _leave_out(part: String) -> void:
		for node in game._view.get_children():
			var is_unit: bool = WorldView.UNIT_KINDS.any(func(kind: int) -> bool: return node.multimesh in [game._view._layers[kind], game._view._shadows.get(kind)])
			node.visible = part != ("no units" if is_unit else "no effects")
		for node in game._scenery.get_children():
			if node is GeometryInstance3D:
				var is_scatter: bool = node is MultiMeshInstance3D
				node.visible = part != ("no scatter" if is_scatter else "no terrain")
		Settings._values["display/shadows"] = 0 if part == "no shadows" else 2
		game._hud.visible = part != "no interface"
		game.get_node("Environment").environment.glow_enabled = part != "no glow"
		get_tree().root.msaa_3d = Viewport.MSAA_DISABLED if part == "no antialiasing" else Viewport.MSAA_4X

	## Everything between `_process` here and in the last node.
	func _after_scripts() -> void:
		if not game or _view < 0 or _view >= views.size() or _time <= SETTLE:
			return
		var spent := (Time.get_ticks_usec() - _began) / 1000.0
		_add("script", spent)
		var tick := roundi(sim.seconds() * 30.0)
		if tick != _shown_tick:
			_add("tick", spent)
		_shown_tick = tick

	func _add(name: String, value: float) -> void:
		if name not in _numbers:
			_numbers[name] = PackedFloat32Array()
		_numbers[name].append(value)

	func _report() -> void:
		var info := RenderingServer.get_rendering_info
		print("%s, %d m: %d frames, %d draw calls, %.2f million triangles" % [
			views[_view][0], views[_view][1], _numbers.frame.size(),
			info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6,
		])
		for name: String in ["frame", "script", "tick", "draw", "GPU"]:
			var sorted := _numbers[name].duplicate()
			sorted.sort()
			var last := sorted.size() - 1
			print("  %-6s median %6.2f  99%% %6.2f  worst %6.2f ms" % [name, sorted[last / 2], sorted[int(last * 0.99)], sorted[last]])


## Runs after all other nodes.
class Last extends Node:
	var done: Callable

	func _ready() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		done.call()
