class_name PauseSign
extends PanelContainer
## The match stands still: who wanted that, how long, and the way to go on.

signal resumed

var _title: Label
var _text: Label


func _init() -> void:
	theme = Style.theme()
	add_theme_stylebox_override("panel", Style.box(Color(Style.SOOT, 0.9), Style.BRASS, 2, 0))
	hide()


func _ready() -> void:
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)
	_title = Style.title("Pause", 54)
	_text = Style.label("", 20, Color(Style.BONE, 0.85))
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	var button := Style.button("Go on", resumed.emit)
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_top = 236
	grow_horizontal = Control.GROW_DIRECTION_BOTH


func update(sim: GameSim) -> void:
	var pause := sim.pause()
	if pause.is_empty():
		if visible:
			hide()
			Sounds.play("count")
		return
	if not visible:
		show()
		Motion.enter(self, Motion.FROM_ABOVE * 0.5, 0.0, Motion.SHORT)
		Sounds.play("count")
	var key := Settings.key_label("pause")
	if pause.seconds < 0.0:
		_text.text = tr("The match waits for you. %s: go on") % key
	else:
		_text.text = tr("%s stopped the match. It goes on in %d seconds.\nAnyone can end the pause: %s") % [pause.name, ceili(pause.seconds), key]
