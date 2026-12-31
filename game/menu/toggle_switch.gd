class_name ToggleSwitch
extends Button
## A switch for something that is on or off. If it has a text, the text is to the right of it.

const TRACK := Vector2(46, 22)
const BLOCK := 20.0

## Where the block is: 0 is off and 1 is on.
var _at := 0.0
## From 1 to 0 after each change: the metal glows for a moment.
var _heat := 0.0
var _is_on := false
var _is_drawn := false
var _movement: Tween
var _track_box := _box()
var _block_box := _box()


func _init() -> void:
	toggle_mode = true
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = TRACK.x + 10.0
		empty.content_margin_top = 4.0
		empty.content_margin_bottom = 4.0
		add_theme_stylebox_override(state, empty)
	add_theme_color_override("font_pressed_color", Style.BONE)
	add_theme_color_override("font_hover_pressed_color", Style.WHITE_HEAT)
	mouse_entered.connect(func() -> void:
		if not disabled:
			Sounds.play("hover")
	)
	pressed.connect(Sounds.play.bind("click"))


func _draw() -> void:
	# All changes come here, also those of `set_pressed_no_signal`.
	if not _is_drawn:
		_is_drawn = true
		_is_on = button_pressed
		_at = float(_is_on)
	elif _is_on != button_pressed:
		_is_on = button_pressed
		_slide()
	var strength := 0.45 if disabled else 1.0
	var place := Rect2(Vector2(0, (size.y - TRACK.y) * 0.5), TRACK)
	_track_box.bg_color = Color(Style.SOOT.lerp(Style.BRASS.darkened(0.25), _at).lerp(Style.WHITE_HEAT, _heat * _at * 0.7), strength)
	_track_box.border_color = Color(Style.WHITE_HEAT if is_hovered() and not disabled else Style.BRASS, strength)
	draw_style_box(_track_box, place)
	_block_box.bg_color = Color(Style.IRON.lightened(0.3).lerp(Style.WHITE_HEAT, _at), strength)
	_block_box.border_color = Color(Style.SOOT, strength)
	var way := TRACK.x - BLOCK - 4.0
	draw_style_box(_block_box, Rect2(place.position + Vector2(2.0 + way * _at, 2.0), Vector2(BLOCK, TRACK.y - 4.0)))


func _slide() -> void:
	if _movement:
		_movement.kill()
	_movement = create_tween()
	_movement.tween_method(_move, _at, float(_is_on), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_movement.tween_method(_cool, 1.0, 0.0, Motion.LONG)


func _move(at: float) -> void:
	_at = at
	queue_redraw()


func _cool(heat: float) -> void:
	_heat = heat
	queue_redraw()


static func _box() -> StyleBoxFlat:
	var box := Style.box(Style.SOOT, Style.BRASS, 1, 4)
	box.corner_detail = 1
	return box
