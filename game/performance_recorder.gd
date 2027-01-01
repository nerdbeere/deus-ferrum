class_name PerformanceRecorder
extends Node
## Measures how well a match runs, and shares it with our server if the player has agreed.
## The server gets a new summary now and then, and saves the last one after the match. So it
## also has one if the game crashes.

const SEND_INTERVAL := 30.0
## Width of a step of the histogram in milliseconds. The last step has all that is longer.
const STEP := 0.1
const STEPS := 2500
## Longer pictures are felt as a jerk.
const HITCH := 50.0

var sim: GameSim
## Only on the server of the game. Other servers belong to somebody else.
var is_ours := false

var _histogram := PackedInt32Array()
var _pictures := 0
var _seconds := 0.0
var _hitches := 0
var _buffer_sum := 0.0
var _next_send := SEND_INTERVAL
var _has_shared := false
## In microseconds, or 0 if the time since then does not count.
var _last := 0
## The system slows a game down that is in the background.
var _is_away := false


func _ready() -> void:
	_start_again()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_is_away = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_is_away = false


func _process(_delta: float) -> void:
	if not is_ours or not Settings.read("online/share_performance"):
		if _has_shared:
			sim.take_back_performance()
			_start_again()
		_last = 0
		return
	if sim.result() != 0:
		if _seconds >= SEND_INTERVAL:
			_send()
		set_process(false)
		return
	if _is_away or sim.countdown() > 0.0:
		_last = 0
		return
	var now := Time.get_ticks_usec()
	if _last > 0:
		_add((now - _last) / 1000.0)
	_last = now
	if _seconds >= _next_send:
		_next_send = _seconds + SEND_INTERVAL
		_send()


func _start_again() -> void:
	_histogram.resize(STEPS)
	_histogram.fill(0)
	_pictures = 0
	_seconds = 0.0
	_hitches = 0
	_buffer_sum = 0.0
	_next_send = SEND_INTERVAL
	_has_shared = false


func _add(milliseconds: float) -> void:
	_histogram[mini(int(milliseconds / STEP), STEPS - 1)] += 1
	_pictures += 1
	_seconds += milliseconds / 1000.0
	_buffer_sum += sim.delay_milliseconds()
	if milliseconds > HITCH:
		_hitches += 1


## So many milliseconds are enough for this share of the pictures.
func _time_for(share: float) -> float:
	var left := ceili(_pictures * share)
	for i in STEPS:
		left -= _histogram[i]
		if left <= 0:
			return (i + 1) * STEP
	return STEPS * STEP


func _send() -> void:
	_has_shared = true
	var window := get_window()
	sim.share_performance({
		"seconds": _seconds,
		"frame_usual": _time_for(0.5),
		"frame_slow": _time_for(0.99),
		"hitches": _hitches,
		"buffer": _buffer_sum / _pictures,
		"processor": OS.get_processor_name(),
		"graphics": RenderingServer.get_video_adapter_name(),
		"memory": int(OS.get_memory_info().physical / 1048576.0),
		"system": "%s %s" % [OS.get_name(), OS.get_version()],
		"width": window.size.x,
		"height": window.size.y,
		"is_fullscreen": window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN],
		"render_scale": Settings.read("display/render_scale"),
		"antialiasing": Settings.read("display/antialiasing"),
		"shadows": Settings.read("display/shadows"),
		"frame_limit": Settings.read("display/max_fps"),
		"has_vsync": Settings.read("display/vsync"),
	})
