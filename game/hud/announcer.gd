class_name Announcer
extends VBoxContainer
## Important news at the top of the screen, one after the other. Kills show the crests of
## both commanders. They never take the turn of other news.

const SHOWN := 3.0
## A kill between others is only worth a glance.
const SHOWN_KILL := 1.8
## If more news wait, nothing stays longer than this.
const HURRY := 1.3
const FADE := 0.3
const CREST := 74.0

var _queue: Array[Dictionary] = []
var _now := {}
var _age := 0.0
var _banner := Banner.new()
var _slayer := Medal.create({}, CREST)
var _victim := Medal.create({}, CREST)
var _title := Style.title("", 34)
var _text := Style.label("", 17, Color(Style.BONE, 0.85))
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_BEGIN
	_banner.modulate.a = 0.0
	add_child(_banner)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 22)
	_banner.add_child(row)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	for part: Control in [_slayer, column, _victim]:
		row.add_child(part)
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)


func announce(title: String, text: String, sound: String, color := Style.BONE) -> void:
	_add({ "title": title, "text": text, "sound": sound, "color": color })


## `news` comes from `describe` of the feed.
func announce_kill(news: Dictionary) -> void:
	_add(news)


func _add(news: Dictionary) -> void:
	# In a hurry, older news lose their turn: first the kills of others.
	while _queue.size() >= 2:
		var kill := _queue.find_custom(func(waiting: Dictionary) -> bool: return waiting.has("kill") and not waiting.is_mine)
		_queue.remove_at(maxi(kill, 0))
	# What the player did, or suffered, cannot wait.
	if news.get("is_mine", false):
		_queue.push_front(news)
	else:
		_queue.append(news)


func _process(delta: float) -> void:
	_age += delta
	if not _now.is_empty():
		var shown := SHOWN if not _now.has("kill") or _now.is_great or _now.is_mine else SHOWN_KILL
		if _age < (shown if _queue.is_empty() else minf(shown, HURRY)):
			return
		_now = {}
		_age = 0.0
		_restart_tween().tween_property(_banner, "modulate:a", 0.0, FADE)
	if not _queue.is_empty() and _banner.modulate.a <= 0.0:
		_show(_queue.pop_front())


func _restart_tween() -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	return _tween


func _show(news: Dictionary) -> void:
	_now = news
	_age = 0.0
	var is_kill := news.has("kill")
	var is_great: bool = is_kill and news.is_great
	_title.text = news.title
	_title.add_theme_color_override("font_color", news.color)
	_title.add_theme_font_size_override("font_size", 46 if is_great else 34)
	_text.text = news.text
	_text.visible = news.text != ""
	# Kills are put together from names, so they are translated already.
	for label: Label in [_title, _text]:
		label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED if is_kill else AUTO_TRANSLATE_MODE_INHERIT
	for medal: Medal in [_slayer, _victim]:
		medal.visible = is_kill
	if is_kill:
		_slayer.show_who(news.kill.slayer)
		_victim.show_who(news.kill.victim, true)
	if news.sound != "":
		Sounds.play(news.sound, news.get("pitch", 1.0))
	_banner.present(is_kill, WorldView.TEAM_COLORS[news.kill.slayer.side] if is_kill else Style.BRASS)

	var tween := _restart_tween()
	if not is_kill:
		_banner.scale = Vector2.ONE
		_banner.modulate = Color(1, 1, 1, 0)
		tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
		return
	# It strikes like a hammer, and glows for a moment.
	_banner.scale = Vector2.ONE * (1.5 if is_great else 1.25)
	_banner.modulate = Color(2.6, 2.1, 1.5, 0.01)
	tween.tween_property(_banner, "modulate:a", 1.0, 0.08)
	tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_banner, "sweep", 1.0, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner, "modulate", Color.WHITE, 0.35)


## A plate for news, or a band of light that runs out to both sides for kills.
class Banner extends PanelContainer:
	## How far the light has run, from 0 to 1.
	var sweep := 1.0:
		set(value):
			sweep = value
			queue_redraw()
	var _color := Style.BRASS
	var _is_band := false

	func _init() -> void:
		theme = Style.theme()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		resized.connect(func() -> void: pivot_offset = size * 0.5)

	func present(is_band: bool, color: Color) -> void:
		_is_band = is_band
		_color = color
		sweep = 0.0 if is_band else 1.0
		var box: StyleBox = StyleBoxEmpty.new() if is_band else Style.panel(10)
		box.content_margin_left = 34
		box.content_margin_right = 34
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		add_theme_stylebox_override("panel", box)
		reset_size()

	func _draw() -> void:
		if not _is_band:
			return
		var middle := size.x * 0.5
		var reach := (middle + 130.0) * sweep
		var dark := Style.SOOT.lerp(_color, 0.14)
		for way: float in [-1.0, 1.0]:
			_fade(middle, way * reach, 4.0, size.y - 4.0, Color(dark, 0.93))
			for y: float in [4.0, size.y - 6.0]:
				_fade(middle, way * reach, y, y + 2.0, _color.lightened(0.25))

	## Full up to the last part, where it gets transparent.
	func _fade(from: float, reach: float, top: float, bottom: float, color: Color) -> void:
		var clear := Color(color, 0.0)
		var edge := from + reach * 0.62
		var end := from + reach
		draw_polygon([Vector2(from, top), Vector2(edge, top), Vector2(edge, bottom), Vector2(from, bottom)], [color])
		draw_polygon([Vector2(edge, top), Vector2(end, top), Vector2(end, bottom), Vector2(edge, bottom)], [color, clear, clear, color])
