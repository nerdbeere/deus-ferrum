class_name GameList
extends ScrollContainer
## The list of games, or a text if there are no games.

var _rows := VBoxContainer.new()
var _empty := VBoxContainer.new()
var _sign := SearchSign.new()
var _text := Style.label("", 17, Color(Style.BONE, 0.7))
## What is in the list now: the game, its surroundings and its panel, by the id of the game.
var _shown := {}


func _init() -> void:
	custom_minimum_size = Vector2(0, 230)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_hint_mode = SCROLL_HINT_MODE_ALL
	var well := Style.box(Color(Style.SOOT, 0.55), Color(Style.BRASS, 0.25), 1, 8)
	well.corner_detail = 1
	well.set_content_margin_all(8)
	# The rest of it is between the games and the bar.
	well.content_margin_right = 2
	add_theme_stylebox_override("panel", well)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 6)
	add_child(margin)
	margin.add_child(content)
	_rows.add_theme_constant_override("separation", 6)
	content.add_child(_rows)
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty.add_theme_constant_override("separation", 10)
	content.add_child(_empty)
	_empty.add_child(_sign)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.add_child(_text)


## Say why there are no games. The sign burns while the search goes on.
func say(text: String, is_searching: bool) -> void:
	_text.text = text
	_sign.visible = is_searching


## `id` is the name of the value that is different for each game. `build` makes the panel of a
## game from the game and `around`, which is everything else that the panels depend on.
## Panels that stay the same are kept, and only new games arrive with a movement.
func show_games(games: Array, id: String, around: Array, build: Callable) -> void:
	var before := _shown
	_shown = {}
	var new: Array[Control] = []
	for i in games.size():
		var game: Dictionary = games[i]
		var old: Array = before.get(game[id], [])
		if old.is_empty() or old[0] != game or old[1] != around:
			var panel: Control = build.call(game)
			_rows.add_child(panel)
			if old.is_empty():
				new.append(panel)
			_shown[game[id]] = [game, around, panel]
		else:
			_shown[game[id]] = old
			before.erase(game[id])
		_rows.move_child(_shown[game[id]][2], i)
	for old: Array in before.values():
		_rows.remove_child(old[2])
		old[2].queue_free()
	_empty.visible = games.is_empty()
	Motion.enter_all(new)


## `end` is on the right side: the button to join, or the reason why nobody can join.
static func panel(parts: Array[Control], end: Control, is_dim := false) -> PanelContainer:
	var result := PanelContainer.new()
	var box := Style.box(Color(Style.IRON, 0.75), Color(Style.BRASS, 0.4), 1, 6)
	box.corner_detail = 1
	box.set_content_margin_all(7)
	result.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	result.add_child(row)
	for part in parts:
		row.add_child(part)
	end.custom_minimum_size = Vector2(110, 0)
	end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if end is Label:
		end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(end)
	if is_dim:
		row.modulate.a = 0.65
	return result


## Two lines of text, the second one may be empty.
static func texts(first: Label, second: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(first)
	if second != "":
		column.add_child(Style.label(second, 15, Color(Style.BONE, 0.6)))
	return column


## The name of the host takes all the space that is left.
static func host(name: String, second: String) -> VBoxContainer:
	var column := texts(Style.name(name, 20), second)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return column


## A halo that slowly turns around an ember. A ring goes out from it again and again.
class SearchSign extends Control:
	const RADIUS := 34.0

	var _halo := _part(_draw_halo)
	var _ember := _part(_draw_ember)
	var _wave := _part(_draw_wave)
	var _tweens: Array[Tween] = []

	func _init() -> void:
		custom_minimum_size = Vector2(150, 130)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for part: Control in [_wave, _halo, _ember]:
			add_child(part)

	## Nothing moves while nobody sees it.
	func _notification(what: int) -> void:
		if what != NOTIFICATION_VISIBILITY_CHANGED:
			return
		for tween in _tweens:
			tween.kill()
		_tweens.clear()
		if is_visible_in_tree():
			_burn()

	func _burn() -> void:
		var turn := create_tween().set_loops()
		turn.tween_property(_halo, "rotation", TAU, 48.0).from(0.0)
		var breath := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		breath.tween_property(_ember, "scale", Vector2.ONE, 1.4).from(Vector2.ONE * 0.75)
		breath.tween_property(_ember, "scale", Vector2.ONE * 0.75, 1.4)
		var wave := create_tween().set_loops()
		wave.tween_property(_wave, "scale", Vector2.ONE * 2.4, 2.0).from(Vector2.ONE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		wave.parallel().tween_property(_wave, "modulate:a", 0.0, 2.0).from(0.7)
		wave.tween_interval(0.8)
		_tweens = [turn, breath, wave]

	## Each part has its middle at its own zero.
	func _part(action: Callable) -> Control:
		var part := Control.new()
		part.position = Vector2(75, 65)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.draw.connect(action)
		return part

	func _draw_halo() -> void:
		_halo.draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 48, Style.BRASS, 3.0, true)
		for i in 12:
			var way := Vector2.from_angle(TAU * i / 12.0)
			var side := way.orthogonal() * 3.2
			var length := 17.0 if i % 3 == 0 else 8.0
			_halo.draw_colored_polygon([way * RADIUS + side, way * (RADIUS + length), way * RADIUS - side], Style.BRASS)

	func _draw_ember() -> void:
		_ember.draw_colored_polygon([Vector2(0, -20), Vector2(10, 0), Vector2(0, 20), Vector2(-10, 0)], Style.EMBER)
		_ember.draw_colored_polygon([Vector2(0, -11), Vector2(5, 0), Vector2(0, 11), Vector2(-5, 0)], Style.WHITE_HEAT)

	func _draw_wave() -> void:
		_wave.draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 48, Style.BRASS, 1.5, true)
