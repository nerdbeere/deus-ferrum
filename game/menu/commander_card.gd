class_name CommanderCard
extends Button
## The chosen commander, for the pages before a match. A click opens the selection.

var _crest := crest(GameSim.KILN, 52)
var _title := Style.title("", 27)
var _summary := Style.label("", 15, Color(Style.BONE, 0.8))


func _ready() -> void:
	var plain := Style.box(Color(Style.IRON, 0.55), Color(Style.BRASS, 0.45), 1, 6)
	var hover := Style.box(Color(Style.IRON, 0.95), Style.EMBER, 1, 6)
	for state: String in ["normal", "disabled"]:
		add_theme_stylebox_override(state, plain)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, hover)
	custom_minimum_size = Vector2(480, 84)
	mouse_entered.connect(Sounds.play.bind("hover"))
	pressed.connect(Sounds.play.bind("click"))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)
	row.add_child(_crest)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	column.add_child(_title)
	_summary.clip_text = true
	column.add_child(_summary)
	var change := Style.label("Change", 17, Style.WHITE_HEAT)
	change.add_theme_font_override("font", Style.BOLD_FONT)
	row.add_child(change)


func display(kind: int) -> void:
	_crest.texture = Commanders.of(kind).crest
	_title.text = Commanders.of(kind).title
	_summary.text = Commanders.of(kind).summary


static func crest(kind: int, width: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = Commanders.of(kind).crest
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(width, width * 1.25)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
