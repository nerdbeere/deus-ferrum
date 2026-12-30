class_name Style
## Colors, fonts and boxes of the interface. See `docs/identity.md`.

const SOOT := Color("0b0a0c")
const IRON := Color("2a292e")
const BONE := Color("d9cdb8")
const BRASS := Color("a9792f")
const EMBER := Color("ff6a1a")
const WHITE_HEAT := Color("ffc46b")
const DRIED_BLOOD := Color("6e1414")

const TITLE_FONT: Font = preload("res://game/ui/PirataOne-Regular.ttf")
const TEXT_FONT: Font = preload("res://game/ui/BarlowCondensed-Medium.ttf")
const BOLD_FONT: Font = preload("res://game/ui/BarlowCondensed-SemiBold.ttf")

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = TEXT_FONT
	_theme.default_font_size = 16
	_theme.set_color("font_color", "Label", BONE)
	_theme.set_stylebox("panel", "PanelContainer", panel(12))
	for type: String in ["Button", "OptionButton"]:
		_theme.set_font("font", type, BOLD_FONT)
		_theme.set_color("font_color", type, BONE)
		_theme.set_color("font_hover_color", type, WHITE_HEAT)
		_theme.set_color("font_pressed_color", type, SOOT)
		_theme.set_color("font_hover_pressed_color", type, SOOT)
		_theme.set_color("font_disabled_color", type, Color(BONE, 0.35))
		_theme.set_stylebox("normal", type, _button(IRON, Color(BRASS, 0.6)))
		_theme.set_stylebox("hover", type, _button(IRON.lightened(0.08), BRASS))
		_theme.set_stylebox("pressed", type, _button(BRASS, WHITE_HEAT))
		_theme.set_stylebox("disabled", type, _button(Color(IRON, 0.5), Color(BRASS, 0.2)))
		_theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	_theme.set_stylebox("normal", "LineEdit", _button(SOOT, Color(BRASS, 0.6)))
	_theme.set_stylebox("focus", "LineEdit", _button(Color.TRANSPARENT, WHITE_HEAT))
	_theme.set_color("font_color", "LineEdit", BONE)
	_theme.set_color("font_color", "CheckBox", BONE)
	_theme.set_color("font_pressed_color", "CheckBox", BONE)
	_theme.set_color("font_hover_pressed_color", "CheckBox", WHITE_HEAT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_theme.set_stylebox("panel", "TooltipPanel", panel(8))
	_theme.set_color("font_color", "TooltipLabel", BONE)
	return _theme


static func panel(margin: float) -> StyleBoxFlat:
	var style := box(Color(SOOT, 0.88), Color(BRASS, 0.75), 1, 2)
	style.set_content_margin_all(margin)
	return style


static func box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style


static func _button(fill: Color, border: Color) -> StyleBoxFlat:
	var style := box(fill, border, 1, 2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


static func label(text: String, size: int, color := BONE) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func title(text: String, size: int, color := BONE) -> Label:
	var result := label(text, size, color)
	result.add_theme_font_override("font", TITLE_FONT)
	return result


static func button(text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.pressed.connect(action)
	return result
