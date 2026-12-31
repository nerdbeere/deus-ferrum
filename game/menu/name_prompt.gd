class_name NamePrompt
extends Control
## Asks for the name of the player at the first start. Covers the menu until there is one.

signal finished

## The server cuts off the rest.
const MAX_LENGTH := 20
const FROM := Vector3(1.12, 0.5, 0.7)
const TO := Vector3(1.22, 0.5, 0.8)

var _name := field()
var _confirm := Style.primary("Continue", _finish)
var _picture := Splash.Picture.new()
var _column := VBoxContainer.new()
var _camera: Tween


## A name can only be changed to another one, never removed.
static func field() -> LineEdit:
	var result := LineEdit.new()
	result.max_length = MAX_LENGTH
	return result


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# The last picture of the opening: the one who rises gets a name.
	_picture.texture = preload("res://game/ui/intro_rise.webp")
	add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_shade()
	_column.add_theme_constant_override("separation", 10)
	add_child(_column)
	var title := Style.title("Who goes to war?", 68)
	var about := Style.label("Other players see this name. You can change it in the settings.", 20, Color(Style.BONE, 0.85))
	for text: Label in [title, about]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(text)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_child(row)
	_column.add_child(margin)
	_name.placeholder_text = "Your name"
	_name.custom_minimum_size = Vector2(380, 56)
	_name.add_theme_font_size_override("font_size", 26)
	_name.text_changed.connect(_check)
	_name.text_submitted.connect(func(_text: String) -> void: _finish())
	row.add_child(_name)
	_confirm.custom_minimum_size = Vector2(180, 56)
	_confirm.disabled = true
	row.add_child(_confirm)
	_column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 64)
	_column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# The menu behind it must not get the focus.
	for pair: Array in [[_name, _confirm], [_confirm, _name]]:
		pair[0].focus_next = pair[0].get_path_to(pair[1])
		pair[0].focus_previous = pair[0].focus_next
	# Enter and Escape end the editing, but there is nothing else to do here.
	_name.editing_toggled.connect(func(_on: bool) -> void: _keep_editing.call_deferred())
	_name.edit()
	arrive()


func arrive() -> void:
	_picture.view = FROM
	if _camera:
		_camera.kill()
	_camera = create_tween()
	_camera.tween_property(_picture, "view", TO, 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Motion.enter_all(_column.get_children(), Motion.FROM_BELOW, 0.1, 0.07)


## The texts stand on soot.
func _add_shade() -> void:
	var gradient := Gradient.new()
	gradient.colors = [Color(Style.SOOT, 0.0), Color(Style.SOOT, 0.85), Style.SOOT]
	gradient.offsets = [0.42, 0.7, 0.9]
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _check(text: String) -> void:
	var is_empty := text.strip_edges() == ""
	if _confirm.disabled and not is_empty:
		Motion.pulse(_confirm, 0.05)
	_confirm.disabled = is_empty


func _keep_editing() -> void:
	if _name.has_focus() and not _name.is_editing():
		_name.edit()


func _finish() -> void:
	var text := _name.text.strip_edges()
	if text == "":
		return
	Settings.write("player/name", text)
	# The menu gets the input at once.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.release_focus()
	_name.editable = false
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.disabled = true
	_confirm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit()
	Motion.leave(self, Vector2.ZERO, Motion.LONG).finished.connect(queue_free)
