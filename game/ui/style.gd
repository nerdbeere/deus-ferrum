class_name Style
## Colors, fonts and boxes of the interface. See `docs/identity.md`.

const SOOT := Color("0c0a0a")
const IRON := Color("2d2827")
const BONE := Color("d9cdb8")
const BRASS := Color("a9792f")
const EMBER := Color("ff6a1a")
const WHITE_HEAT := Color("ffc46b")
const DRIED_BLOOD := Color("6e1414")
## Fired clay and beaten copper: what is chosen, and what is important. The same as on Kiln.
const CLAY := Color("672617")
const COPPER := Color("c87a46")
const DIM := Color("a3937a")

## Teko sits high in its line, so the resource moves it down a little.
const TITLE_FONT: Font = preload("res://game/ui/title_font.tres")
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
		_theme.set_color("font_pressed_color", type, WHITE_HEAT)
		_theme.set_color("font_hover_pressed_color", type, WHITE_HEAT)
		_theme.set_color("font_disabled_color", type, Color(BONE, 0.35))
		_theme.set_stylebox("normal", type, _button(IRON, Color(BRASS, 0.6)))
		_theme.set_stylebox("hover", type, _button(IRON.lightened(0.08), BRASS))
		_theme.set_stylebox("pressed", type, _chosen_button())
		_theme.set_stylebox("disabled", type, _button(Color(IRON, 0.5), Color(BRASS, 0.2)))
		_theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	_theme.set_stylebox("normal", "LineEdit", _button(SOOT, Color(BRASS, 0.6)))
	_theme.set_stylebox("focus", "LineEdit", _button(Color.TRANSPARENT, WHITE_HEAT))
	_theme.set_color("font_color", "LineEdit", BONE)
	_theme.set_color("font_color", "CheckBox", BONE)
	_theme.set_color("checkbox_unchecked_color", "CheckBox", Color(3, 2.8, 2.5))
	_theme.set_color("font_pressed_color", "CheckBox", BONE)
	_theme.set_color("font_hover_pressed_color", "CheckBox", WHITE_HEAT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	for type: String in ["HSlider"]:
		_theme.set_stylebox("slider", type, _track(Color(SOOT, 0.9)))
		_theme.set_stylebox("grabber_area", type, _track(BRASS))
		_theme.set_stylebox("grabber_area_highlight", type, _track(EMBER))
	_theme.set_stylebox("background", "ProgressBar", _track(Color(SOOT, 0.9)))
	_theme.set_stylebox("fill", "ProgressBar", _track(EMBER))
	# A narrow bar, and a shadow where the content goes on.
	for state: String in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		var color := Color(BONE, 0.08) if state.begins_with("scroll") else (Color(BRASS, 0.8) if state == "grabber" else WHITE_HEAT)
		var bar := box(color, Color.TRANSPARENT, 0, 0)
		bar.content_margin_left = 3
		bar.content_margin_right = 3
		_theme.set_stylebox(state, "VScrollBar", bar)
	_theme.set_color("scroll_hint_vertical_color", "ScrollContainer", SOOT)
	_theme.set_stylebox("panel", "PopupMenu", panel(6))
	_theme.set_color("font_color", "PopupMenu", BONE)
	_theme.set_color("font_hover_color", "PopupMenu", WHITE_HEAT)
	_theme.set_stylebox("hover", "PopupMenu", box(Color(BRASS, 0.35), Color.TRANSPARENT, 0, 0))
	# It lies on top of other texts.
	var tip := panel(10)
	tip.bg_color = Color(SOOT, 0.98)
	_theme.set_stylebox("panel", "TooltipPanel", tip)
	_theme.set_color("font_color", "TooltipLabel", BONE)
	return _theme


static func panel(margin: float) -> IronBox:
	var style := box(Color(Color("171312"), 0.93), Color(BRASS, 0.8), 1, 9)
	style.heat = 0.55
	style.set_content_margin_all(margin)
	return style


static func _track(color: Color) -> IronBox:
	var style := box(color, Color(BRASS, 0.5), 1, 2)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


## `cut` is how far the corners are cut.
static func box(fill: Color, border: Color, width: int, cut: float) -> IronBox:
	var style := IronBox.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.cut = cut
	return style


## For what is chosen: clay with a frame of copper, and embers in its cracks.
static func chosen(cut: float, width := 2) -> IronBox:
	var style := box(Color(CLAY, 0.94), COPPER.lightened(0.15), width, cut)
	style.heat = 1.0
	return style


static func _button(fill: Color, border: Color) -> IronBox:
	return _with_room(box(fill, border, 1, 5))


static func _chosen_button() -> IronBox:
	return _with_room(chosen(5, 1))


static func _with_room(style: IronBox) -> IronBox:
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


static var _channel: IronBox


## The groove of a bar, for what flows in it. See `draw_flow`.
static func draw_channel(on: CanvasItem, place: Rect2, frame := Color(BRASS, 0.7), width := 1) -> void:
	if not _channel:
		_channel = box(Color("080606"), BRASS, 1, 4)
	_channel.border_color = frame
	_channel.set_border_width_all(width)
	on.draw_style_box(_channel, place)


## What is in a bar: metal that is still hot where it ends. `way` is 1 if it ends on the right.
static func draw_flow(on: CanvasItem, place: Rect2, color: Color, way := 1.0) -> void:
	if place.size.x < 0.5:
		return
	var high := place.size.y
	on.draw_rect(place, color)
	on.draw_texture_rect_region(IronBox.SURFACE, place, Rect2(Vector2(60, 300), place.size * 0.9), Color(color.lightened(0.25), 0.55))
	on.draw_rect(Rect2(place.position, Vector2(place.size.x, high * 0.34)), Color(1, 1, 1, 0.20))
	on.draw_rect(Rect2(place.position + Vector2(0, high * 0.74), Vector2(place.size.x, high * 0.26)), Color(0, 0, 0, 0.26))
	var end := minf(3.0, place.size.x)
	on.draw_rect(Rect2(place.end.x - end if way > 0.0 else place.position.x, place.position.y, end, high), color.lerp(Color(1.0, 0.95, 0.82), 0.6))


static func label(text: String, size: int, color := BONE) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## A name that somebody has given to themselves: never translated.
static func name(text: String, size: int, color := BONE) -> Label:
	var result := label(text, size, color)
	result.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	result.clip_text = true
	return result


static func title(text: String, size: int, color := BONE) -> Label:
	var result := label(text, size, color)
	result.add_theme_font_override("font", TITLE_FONT)
	return result


static func button(text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	if action.is_valid():
		result.pressed.connect(action)
	_bring_to_life(result)
	return result


## The most important button of a page.
static func primary(text: String, action: Callable) -> Button:
	var result := button(text, action)
	result.custom_minimum_size = Vector2(240, 52)
	result.add_theme_font_size_override("font_size", 24)
	make_primary(result)
	return result


## The hottest plate on the page.
static func make_primary(button_: Button) -> void:
	button_.add_theme_color_override("font_color", Color("ffe2b0"))
	for state: String in ["font_hover_color", "font_pressed_color"]:
		button_.add_theme_color_override(state, Color.WHITE)
	for state: String in ["normal", "hover", "pressed"]:
		var plate := chosen(8)
		plate.bg_color = Color("a8401c") if state == "normal" else Color("d4581f")
		plate.border_color = WHITE_HEAT if state != "normal" else Color("f0a160")
		button_.add_theme_stylebox_override(state, plate)


static func _bring_to_life(button: BaseButton) -> void:
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			Sounds.play("hover")
	)
	button.pressed.connect(Sounds.play.bind("click"))
	Motion.press(button)


## Large entry of a menu: no box, it glows when the mouse is over it.
static func entry(text: String, size: int, action: Callable) -> Button:
	var result := button(text, action)
	result.flat = true
	result.alignment = HORIZONTAL_ALIGNMENT_LEFT
	result.add_theme_font_override("font", TITLE_FONT)
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", DIM)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, EMBER)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var empty := StyleBoxEmpty.new()
		# The entry under the mouse steps forward.
		empty.content_margin_left = 0.0 if state in ["normal", "disabled"] else 10.0
		# All states have the same width, or the button would cut off the last letter.
		empty.content_margin_right = 10.0 - empty.content_margin_left
		result.add_theme_stylebox_override(state, empty)
	return result


## Text in capitals above a group of things.
static func heading(text: String) -> Label:
	var result := label(text, 15, BRASS)
	result.uppercase = true
	result.add_theme_font_override("font", BOLD_FONT)
	return result
