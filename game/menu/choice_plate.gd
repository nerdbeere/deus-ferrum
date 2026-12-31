class_name ChoicePlate
extends PanelContainer
## A player at the bottom of the selection: the crest of the commander and the name. It lights
## up when the choice is final.

## The host gives a bot another commander.
signal pressed

var _color: Color
var _may_change := false
var _slot := {}
var _box := Style.box(Style.IRON, Style.BRASS, 1, 6)
var _crest := Commanders.picture(GameSim.KILN, 34)
var _name := Style.name("", 13)


static func create(is_own: bool, may_change: bool) -> ChoicePlate:
	var plate := ChoicePlate.new()
	plate._color = LobbyPage.side_color(is_own)
	plate._may_change = may_change
	return plate


func _ready() -> void:
	_box.corner_detail = 1
	_box.set_content_margin_all(5)
	add_theme_stylebox_override("panel", _box)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.add_child(_crest)
	_name.custom_minimum_size = Vector2(62, 0)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_name)
	if _may_change:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: self_modulate = Color(1.5, 1.45, 1.4))
		mouse_exited.connect(func() -> void: self_modulate = Color.WHITE)


func display(slot: Dictionary) -> void:
	if slot == _slot:
		return
	var is_new := _slot.is_empty()
	var was_locked: bool = not is_new and _slot.is_locked
	var is_other: bool = not is_new and slot.commander != _slot.commander
	_slot = slot
	_crest.texture = Commanders.of(slot.commander).crest
	_name.text = slot.name
	tooltip_text = "%s: %s" % [slot.name, tr(Commanders.of(slot.commander).title)]
	if _may_change:
		tooltip_text += "\n" + tr("Click for another commander")
	# The plate says whether the choice is final.
	var is_final: bool = slot.is_locked or slot.is_bot
	_box.bg_color = Color(_color.darkened(0.55 if slot.is_locked else 0.75), 0.9)
	_box.border_color = Color(_color, 1.0 if is_final else 0.3)
	_box.set_border_width_all(2 if is_final else 1)
	# Under a person who has decided, it burns.
	_box.border_width_bottom = 5 if slot.is_locked else 2
	_crest.modulate.a = 1.0 if is_final else 0.65
	_name.add_theme_color_override("font_color", Style.WHITE_HEAT if slot.is_me else Style.BONE)
	if slot.is_locked and not was_locked and not is_new:
		_light_up()
	elif is_other:
		Motion.pulse(_crest, 0.25)


func _light_up() -> void:
	Motion.strike(self, 1.45)
	self_modulate = Color(3.4, 2.9, 2.3)
	create_tween().tween_property(self, "self_modulate", Color.WHITE, 0.7).set_delay(Motion.SHORT)
	if not _slot.is_me:
		Sounds.play("place", 0.9)


func _gui_input(event: InputEvent) -> void:
	if _may_change and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
