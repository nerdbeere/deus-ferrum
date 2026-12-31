class_name Announcer
extends VBoxContainer
## Important news at the top of the screen, one after the other. Kills show the crests of
## both commanders. They never take the turn of other news.

const SHOWN := 3.0
## A kill between others is only worth a glance.
const SHOWN_KILL := 1.8
## If more news wait, nothing stays longer than this.
const HURRY := 1.3
const FADE := 0.18
## A kill falls into its place in this time.
const FALL := 0.12
const CREST := 74.0

var _queue: Array[Dictionary] = []
var _now := {}
var _age := 0.0
var _banner := Banner.new()
var _slayer := Medal.create({}, CREST)
var _victim := Medal.create({}, CREST)
var _title := Style.title("", 34)
var _text := Style.label("", 18, Color(Style.BONE, 0.9))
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
	# A longer combo says everything about the shorter one, so it takes its place.
	if news.has("kill") and news.kill.combo > 1:
		# News about the player stay, for example their own death.
		var is_shorter := func(other: Dictionary) -> bool:
			return other.has("kill") and other.kill.slayer == news.kill.slayer and (news.is_mine or not other.is_mine)
		_queue = _queue.filter(func(other: Dictionary) -> bool: return not is_shorter.call(other))
		if is_shorter.call(_now):
			_show(news)
			return
	# In a hurry, older news lose their turn: first the kills of others.
	while _queue.size() >= 2:
		var least := _queue.find_custom(func(waiting: Dictionary) -> bool: return waiting.has("kill") and not waiting.is_mine)
		if least < 0:
			least = _queue.find_custom(_is_about_others)
		_queue.remove_at(maxi(least, 0))
	# What the player did, or suffered, cannot wait.
	var place := -1 if _is_about_others(news) else _queue.find_custom(_is_about_others)
	_queue.insert(place if place >= 0 else _queue.size(), news)


static func _is_about_others(news: Dictionary) -> bool:
	return not news.get("is_mine", false)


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
	_banner.present(is_kill, WorldView.TEAM_COLORS[news.kill.slayer.side] if is_kill else Style.BRASS if news.color == Style.BONE else news.color)

	_banner.modulate = Color(Color.WHITE, _banner.modulate.a)
	if not is_kill:
		if _tween:
			_tween.kill()
		_banner.scale = Vector2.ONE
		Motion.enter(_banner, Motion.FROM_ABOVE, 0.0, 0.3)
		return
	# It falls like a hammer. The blow throws the light to both sides and glows for a moment.
	var alpha := _banner.modulate.a
	Motion.settle(_banner)
	_banner.scale = Vector2.ONE * (1.7 if is_great else 1.35)
	# It stays visible if one kill takes the place of another.
	_banner.modulate.a = maxf(alpha, 0.01)
	var tween := _restart_tween()
	tween.tween_property(_banner, "modulate:a", 1.0, FALL)
	tween.parallel().tween_property(_banner, "scale", Vector2.ONE, FALL).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(_banner, "modulate", Color.WHITE, 0.4).from(Color(2.6, 2.1, 1.5))
	tween.parallel().tween_property(_banner, "sweep", 1.0, 0.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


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
		# The light stays if one kill takes the place of another.
		if not _is_band or modulate.a < 0.5:
			sweep = 0.0
		_is_band = is_band
		_color = color
		var box: StyleBox = StyleBoxEmpty.new() if is_band else _plate()
		box.content_margin_left = 34
		box.content_margin_right = 34
		box.content_margin_top = 10
		box.content_margin_bottom = 10
		add_theme_stylebox_override("panel", box)
		reset_size()

	func _plate() -> StyleBox:
		var plate := Style.panel(10)
		plate.bg_color.a = 0.94
		plate.border_color = _color
		plate.shadow_color = Color(0, 0, 0, 0.35)
		plate.shadow_size = 8
		return plate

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
