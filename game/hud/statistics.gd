class_name Statistics
extends Control
## What everyone did in this match, and with which ability. Every finished match is also
## added to a table that a spreadsheet can open, to compare commanders over many matches.

const LOG := "user://matches.csv"
## The server counts once per second.
const PAUSE := 250
const NAME_WIDTH := 204.0
const EDGE := 14.0
const HEAD := 42.0
const FOOT := 32.0
const ROW := 32.0
## With only a few players.
const TALL_ROW := 44.0
const FEW := 4
## Between the teams, and between groups of columns.
const GAP := 12.0
## Title and width. What decides a match comes first, and larger than the rest.
const COLUMNS := [
	["Level", 66], ["K / D / A", 124], ["Units", 74], ["Metal", 82], ["Damage", 92],
	["Q", 54], ["W", 54], ["E", 54], ["R", 54], ["Attack", 60], ["Drones", 60], ["Army", 58],
	["Duels", 60], ["Buildings", 72], ["Taken", 60], ["Healed", 60],
	["Towers", 56], ["Sleeper", 66],
]
const MAIN := 5
## The first columns of the groups after that.
const GROUPS: Array[int] = [5, 12, 16]
const KDA := 1
const PARTS := 5
const LAST_PART := 11
## These are counted, not measured.
const COUNTS: Array[int] = [0, 2, 16, 17]
## Left out as long as nobody has any.
const OPTIONAL: Array[int] = [10, 11]
## Part of the time in which one row counts up, when the table arrives.
const COUNTING := 0.55

## As the server sent it, and ordered by team.
var _answer: Array = []
var _rows: Array = []
## One number for each column, for each row.
var _values: Array[PackedFloat64Array] = []
## The highest number of each column, or -1 if nobody stands out.
var _best: PackedFloat64Array
var _most := 1.0
var _shown: Array[int] = []
var _next_read := 0
var _panel := Style.panel(8)
## How much of the table has arrived, from 0 to 1.
var _arrived := 1.0:
	set(value):
		_arrived = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_panel.bg_color.a = 0.97


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


## Call this as often as you like while the table is visible.
func display(sim: GameSim) -> void:
	if Time.get_ticks_msec() < _next_read:
		return
	_next_read = Time.get_ticks_msec() + PAUSE
	var answer: Array = sim.statistics()
	if answer != _answer:
		_answer = answer
		_read()
	if not get_parent() is Container:
		size = custom_minimum_size
		position = ((get_parent_area_size() - size) * 0.5).max(Vector2.ZERO)


func _read() -> void:
	_rows = _answer.filter(func(row: Dictionary) -> bool: return row.side == 0) + _answer.filter(func(row: Dictionary) -> bool: return row.side != 0)
	_values.clear()
	_most = 1.0
	for row: Dictionary in _rows:
		var values: PackedFloat64Array = [row.level, float(row.kills + row.assists) / maxi(row.deaths, 1), row.units, row.reclaimed, 0.0]
		for part: float in row.damage:
			values.append(part)
			values[MAIN - 1] += part
			_most = maxf(_most, part)
		values.append_array([row.to_commanders, row.to_buildings, row.taken, row.healed, row.bastions, row.sleepers])
		_values.append(values)
	_shown.clear()
	_best.clear()
	var width := EDGE * 2.0 + NAME_WIDTH
	for i in COLUMNS.size():
		var column := _values.map(func(values: PackedFloat64Array) -> float: return values[i])
		_best.append(column.max() if column.max() > column.min() else -1.0)
		if i not in OPTIONAL or column.max() > 0.0:
			_shown.append(i)
			width += COLUMNS[i][1] + (GAP if i in GROUPS else 0.0)
	custom_minimum_size = Vector2(width, HEAD + _row_height() * _rows.size() + GAP + FOOT)
	queue_redraw()


func _row_height() -> float:
	return TALL_ROW if _rows.size() <= FEW else ROW


## The rows arrive one after another, and their numbers count up.
func arrive(delay: float, seconds: float) -> Tween:
	_arrived = 0.0
	var tween := create_tween()
	tween.tween_property(self, "_arrived", 1.0, seconds).set_delay(delay)
	return tween


func _draw() -> void:
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	var x := EDGE + NAME_WIDTH
	for i in _shown:
		if i in GROUPS:
			draw_rect(Rect2(x + GAP * 0.5, 14, 1, size.y - FOOT - 18), Color(Style.BRASS, 0.35))
			x += GAP
		if i < MAIN:
			_text(Style.BOLD_FONT, tr(COLUMNS[i][0]), x, 28.0, COLUMNS[i][1], Style.BONE, 16)
		else:
			_text(Style.TEXT_FONT, tr(COLUMNS[i][0]), x, 28.0, COLUMNS[i][1], Style.DIM, 14)
		x += COLUMNS[i][1]
	var y := HEAD
	for i in _rows.size():
		if i > 0 and _rows[i].side != _rows[i - 1].side:
			y += GAP
		var begins := (1.0 - COUNTING) * i / maxi(_rows.size() - 1, 1)
		var share := clampf((_arrived - begins) / COUNTING, 0.0, 1.0)
		if share > 0.0:
			_draw_row(i, y, 1.0 - pow(1.0 - share, 3.0))
		y += _row_height()
	_text(Style.TEXT_FONT, tr("Every finished match is saved in matches.csv."), EDGE, size.y - 11.0, size.x - EDGE * 2.0, Color(Style.BONE, 0.5), 13)


## `share` is how much of it has arrived.
func _draw_row(index: int, y: float, share: float) -> void:
	var row: Dictionary = _rows[index]
	var height := _row_height() - 3.0
	var alpha := minf(share * 2.0, 1.0)
	var color := Color(WorldView.TEAM_COLORS[row.side], alpha)
	draw_set_transform(Vector2(-24.0 * (1.0 - share), 0))
	var back := Rect2(EDGE - 4.0, y, size.x - EDGE * 2.0 + 8.0, height)
	draw_rect(back, Color(color, 0.1 * alpha))
	if row.is_me:
		draw_rect(back, Color(Style.BONE, 0.16 * alpha))
		draw_rect(back, Color(Style.WHITE_HEAT, 0.8 * alpha), false, 1.5)
	draw_rect(Rect2(back.position, Vector2(5, height)), color)
	var middle := y + height * 0.5
	var crest: Texture2D = Commanders.of(row.commander).crest
	var crest_size := Vector2(crest.get_size()) * (height - 5.0) / crest.get_height()
	draw_texture_rect(crest, Rect2(Vector2(EDGE + 22.0, middle) - crest_size * 0.5, crest_size), false, Color(1, 1, 1, alpha))
	var ink := Color(Style.BONE, alpha * (1.0 if row.is_me else 0.85))
	var name_ := TextLine.new()
	name_.add_string(tr("%s (bot)") % Commanders.of(row.commander).name if row.is_bot else row.name, Style.BOLD_FONT, 19)
	name_.width = NAME_WIDTH - 48.0
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.draw(get_canvas_item(), Vector2(EDGE + 42.0, middle - name_.get_size().y * 0.5), Color(Color.WHITE, alpha) if row.is_me else ink)

	var x := EDGE + NAME_WIDTH
	for i in _shown:
		if i in GROUPS:
			x += GAP
		var width: float = COLUMNS[i][1]
		var value := _values[index][i]
		var is_best := value == _best[i]
		var text := short(value * share)
		if i == KDA:
			text = "%d / %d / %d" % [roundi(row.kills * share), roundi(row.deaths * share), roundi(row.assists * share)]
		elif i in COUNTS:
			text = str(roundi(value * share))
		var shade := Color(Style.WHITE_HEAT, alpha) if is_best else ink
		# Nothing to see here.
		if value == 0.0 and i != KDA:
			shade.a *= 0.35
		if i < MAIN:
			_text(Style.BOLD_FONT, text, x, middle + 8.0, width, shade, 22)
		else:
			_text(Style.BOLD_FONT if is_best else Style.TEXT_FONT, text, x, middle + 5.5, width, shade if is_best else Color(shade, shade.a * 0.85), 16)
		if i >= PARTS and i <= LAST_PART:
			# How large it is compared to all others.
			var bar := (width - 10.0) * value * share / _most
			draw_rect(Rect2(x + (width - bar) * 0.5, y + height - 4.0, bar, 2.0), Color(Style.WHITE_HEAT if is_best else Style.BRASS, alpha))
		elif is_best:
			draw_colored_polygon([Vector2(x + width * 0.5 - 5.0, y), Vector2(x + width * 0.5 + 5.0, y), Vector2(x + width * 0.5, y + 4.5)], Color(Style.WHITE_HEAT, alpha))
		x += width
	draw_set_transform(Vector2.ZERO)


func _text(font: Font, text: String, x: float, y: float, width: float, color: Color, font_size: int) -> void:
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


## What the player did, for the top of the result.
static func own_facts(sim: GameSim) -> Array:
	for row: Dictionary in sim.statistics():
		if row.is_me:
			var damage := 0.0
			for part: float in row.damage:
				damage += part
			return [
				["K / D / A", "%d / %d / %d" % [row.kills, row.deaths, row.assists]], ["Units", str(row.units)],
				["Metal", short(row.reclaimed)], ["Damage", short(damage)],
			]
	return []


## 950, 4.2k, 38k.
static func short(value: float) -> String:
	if value < 1000.0:
		return str(roundi(value))
	return Language.decimal(value / 1000.0) + "k" if value < 9950.0 else "%dk" % roundi(value / 1000.0)


## One line per player.
static func write_log(sim: GameSim) -> void:
	var rows := sim.statistics()
	if rows.is_empty():
		return
	var is_new := not FileAccess.file_exists(LOG)
	var file := FileAccess.open(LOG, FileAccess.WRITE if is_new else FileAccess.READ_WRITE)
	if not file:
		return
	file.seek_end()
	if is_new:
		file.store_csv_line([
			"date", "version", "mode", "map_width", "minutes", "won", "player", "is_bot", "commander", "level", "kills", "deaths", "assists",
			"units", "bastions", "sleepers", "metal", "army", "casts_q", "casts_w", "casts_e", "casts_r", "damage_q", "damage_w", "damage_e", "damage_r",
			"damage_attack", "damage_drones", "damage_army", "to_commanders", "to_buildings", "taken", "healed",
		])
	for row: Dictionary in rows:
		# "army" stays empty: files from older versions have it, and the columns must not move.
		var line: PackedStringArray = [
			Time.get_datetime_string_from_system(), Updater.current_version(), "lanes" if sim.has_works() else "factories", str(roundi(sim.map_size().x)),
			"%.1f" % (sim.seconds() / 60.0), str(int((sim.result() > 0) == (row.side == 0))), row.name, str(int(row.is_bot)), Commanders.of(row.commander).name,
			str(row.level), str(row.kills), str(row.deaths), str(row.assists), str(row.units), str(row.bastions), str(row.sleepers), str(roundi(row.reclaimed)), "",
		]
		for count: int in row.casts:
			line.append(str(count))
		for part: float in row.damage:
			line.append(str(roundi(part)))
		for value: float in [row.to_commanders, row.to_buildings, row.taken, row.healed]:
			line.append(str(roundi(value)))
		file.store_csv_line(line)
	file.close()
