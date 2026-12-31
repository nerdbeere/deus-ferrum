class_name AbilityRow
extends PanelContainer
## An ability in the selection: its sign, its name and what it does. While the mouse is over it,
## the commander shows it.

const MARKS := { "helps": ["Strengthens allies", Color(0.45, 0.80, 0.52)], "clears": ["Clears waves", Color(1.0, 0.62, 0.25)] }

var _picture: SkillButton
var _title := Style.label("", 19, Style.WHITE_HEAT)
var _text := Style.label("", 16, Color(Style.BONE, 0.82))
var _marks: Dictionary[String, Label] = {}
var _plain := Style.box(Color(Style.SOOT, 0.35), Color(Style.BRASS, 0.16), 1, 6)
var _lit := Style.box(Color(Style.IRON, 0.9), Style.BRASS, 1, 6)


## `action` is the key for it, or empty.
static func create(action: String) -> AbilityRow:
	var row := AbilityRow.new()
	row._picture = SkillButton.create(SkillButton.Symbol.HEAT, action, "", 56.0)
	return row


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for box: StyleBoxFlat in [_plain, _lit]:
		box.corner_detail = 1
		box.content_margin_left = 10
		box.content_margin_right = 8
		box.content_margin_top = 3
		box.content_margin_bottom = 4
	_light_up(false)
	mouse_entered.connect(_light_up.bind(true))
	mouse_exited.connect(_light_up.bind(false))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_picture)
	# It never changes on its own.
	_picture.set_process(false)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	_title.add_theme_font_override("font", Style.BOLD_FONT)
	head.add_child(_title)
	for mark: String in MARKS:
		_marks[mark] = Style.label(MARKS[mark][0], 15, MARKS[mark][1])
		head.add_child(_marks[mark])
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("line_spacing", 0)
	column.add_child(_text)


func display(ability: Dictionary, marks: Array[String]) -> void:
	_picture.symbol = ability.symbol
	_picture.accent = ability.get("accent", Style.BRASS)
	_picture.queue_redraw()
	var lines := tr(ability.tip).split("\n")
	_title.text = lines[0]
	# The tooltips break their lines for a narrower place.
	_text.text = " ".join(lines.slice(1))
	for mark in _marks:
		_marks[mark].visible = mark in marks


func _light_up(on: bool) -> void:
	add_theme_stylebox_override("panel", _lit if on else _plain)
