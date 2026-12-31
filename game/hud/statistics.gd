class_name Statistics
extends Control
## What everyone did in this match, and with which ability. Every finished match is also
## added to a table that a spreadsheet can open, to compare commanders over many matches.

const LOG := "user://matches.csv"
const ROW := 30.0
const HEAD := 46.0
## Title, width, and whether a bar shows how large it is compared to the others.
const COLUMNS := [
	["", 34], ["", 128], ["Level", 44], ["K / D / A", 76], ["Units", 48], ["Towers", 52], ["Sleeper", 54], ["Metal", 54], ["Works", 48],
	["Q", 58], ["W", 58], ["E", 58], ["R", 58], ["Attack", 62], ["Drones", 58], ["Army", 58], ["Damage", 70],
	["Duels", 66], ["Buildings", 68], ["Taken", 62], ["Healed", 62],
]
const FIRST_DAMAGE := 9
## Left out as long as nobody has any.
const OPTIONAL: Array[int] = [14, 15]

var _rows: Array = []
var _shown: Array[int] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func display(sim: GameSim) -> void:
	_rows = sim.statistics()
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.side < b.side)
	_shown.clear()
	var width := 28.0
	for i in COLUMNS.size():
		if i not in OPTIONAL or _rows.any(func(row: Dictionary) -> bool: return row.damage[i - FIRST_DAMAGE] > 0.0):
			_shown.append(i)
			width += COLUMNS[i][1]
	custom_minimum_size = Vector2(width, HEAD + ROW * _rows.size() + 48.0)
	if not get_parent() is Container:
		size = custom_minimum_size
		position = ((get_parent_area_size() - size) * 0.5).max(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	draw_style_box(Style.panel(8), Rect2(Vector2.ZERO, size))
	var x := 14.0
	for i in _shown:
		_text(tr(COLUMNS[i][0]), x, 30.0, COLUMNS[i][1], Style.BRASS.lightened(0.2), 13)
		x += COLUMNS[i][1]
	var most := 1.0
	for row: Dictionary in _rows:
		for part: float in row.damage:
			most = maxf(most, part)
	var y := HEAD
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		if i > 0 and row.side != _rows[i - 1].side:
			y += 12.0
		_draw_row(row, y, most)
		y += ROW
	_text(tr("Every finished match is saved in matches.csv."), 14.0, size.y - 12.0, size.x - 28.0, Color(Style.BONE, 0.6), 13)


func _draw_row(row: Dictionary, y: float, most: float) -> void:
	var color: Color = WorldView.TEAM_COLORS[row.side]
	draw_rect(Rect2(10, y, size.x - 20, ROW - 3), Color(color, 0.22 if row.is_me else 0.09))
	draw_texture_rect(Commanders.of(row.commander).crest, Rect2(17, y + 1, 21, 25), false)
	var damage: PackedFloat32Array = row.damage
	var total := 0.0
	for part in damage:
		total += part
	var cells := [
		"", tr("%s (bot)") % Commanders.of(row.commander).name if row.is_bot else row.name, str(row.level), "%d / %d / %d" % [row.kills, row.deaths, row.assists], str(row.units), str(row.bastions), str(row.sleepers), short(row.reclaimed), str(row.works),
	]
	for part in damage:
		cells.append(short(part) if part > 0.0 else "-")
	cells.append_array([short(total), short(row.to_commanders), short(row.to_buildings), short(row.taken), short(row.healed)])
	var x := 14.0
	for i in _shown:
		var width: float = COLUMNS[i][1]
		var part := i - FIRST_DAMAGE
		if part >= 0 and part < damage.size():
			draw_rect(Rect2(x + 4, y + ROW - 8, (width - 8) * damage[part] / most, 3), Style.EMBER)
		_text(cells[i], x, y + 18.0, width, Style.WHITE_HEAT if row.is_me else Style.BONE, 15, HORIZONTAL_ALIGNMENT_LEFT if i == 1 else HORIZONTAL_ALIGNMENT_CENTER)
		x += width


func _text(text: String, x: float, y: float, width: float, color: Color, font_size: int, alignment := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(Style.TEXT_FONT, Vector2(x, y), text, alignment, width, font_size, color)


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
			"units", "bastions", "sleepers", "metal", "works", "casts_q", "casts_w", "casts_e", "casts_r", "damage_q", "damage_w", "damage_e", "damage_r",
			"damage_attack", "damage_drones", "damage_army", "to_commanders", "to_buildings", "taken", "healed",
		])
	for row: Dictionary in rows:
		var line: PackedStringArray = [
			Time.get_datetime_string_from_system(), Updater.current_version(), "lanes" if sim.has_works() else "factories", str(roundi(sim.map_size().x)),
			"%.1f" % (sim.seconds() / 60.0), str(int((sim.result() > 0) == (row.side == 0))), row.name, str(int(row.is_bot)), Commanders.of(row.commander).name,
			str(row.level), str(row.kills), str(row.deaths), str(row.assists), str(row.units), str(row.bastions), str(row.sleepers), str(roundi(row.reclaimed)), str(row.works),
		]
		for count: int in row.casts:
			line.append(str(count))
		for part: float in row.damage:
			line.append(str(roundi(part)))
		for value: float in [row.to_commanders, row.to_buildings, row.taken, row.healed]:
			line.append(str(roundi(value)))
		file.store_csv_line(line)
	file.close()
