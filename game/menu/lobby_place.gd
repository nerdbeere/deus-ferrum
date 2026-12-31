class_name LobbyPlace
extends PanelContainer
## A person or a bot in the lobby. It stays the same control while it changes sides or level.

const HEIGHT := 66.0

## The place in the list of the server. It changes when somebody before it leaves.
var index: int
var slot: Dictionary
## Which of the places of its side it has.
var seat: int
## The host has clicked on "Remove".
var is_dismissed := false

var _session: Session
var _box := Style.box(Color(Style.IRON, 0.92), Style.BRASS, 1, 8)
var _sign := Control.new()
var _color := Style.DIM
var _name := Style.name("", 22)
var _about := Style.label("", 15)
var _skill: Button
var _switch: Button
var _remove: Button


static func create(session: Session) -> LobbyPlace:
	var place := LobbyPlace.new()
	place._session = session
	return place


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	# Cut corners, as all panels have them.
	_box.corner_detail = 1
	_box.set_content_margin_all(8)
	_box.content_margin_left = 12
	add_theme_stylebox_override("panel", _box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_sign.custom_minimum_size = Vector2(44, 40)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sign.draw.connect(_draw_sign)
	row.add_child(_sign)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", -3)
	row.add_child(texts)
	texts.add_child(_name)
	texts.add_child(_about)
	_skill = _tool(_change_skill, LobbyPage.SKILL_TIP)
	_skill.custom_minimum_size.x = 80
	row.add_child(_skill)
	_switch = _tool(func() -> void: _session.set_team(index, 1 - slot.team), "Switch sides")
	_switch.draw.connect(_draw_arrow)
	row.add_child(_switch)
	_remove = _tool(_dismiss, "Remove")
	_remove.draw.connect(_draw_cross)
	row.add_child(_remove)


func display(new_slot: Dictionary, may_change: bool, may_switch: bool, is_own: bool) -> void:
	if new_slot.skill != slot.get("skill", new_slot.skill):
		Motion.pulse(_skill, 0.08)
	slot = new_slot
	_color = LobbyPage.side_color(is_own)
	_box.border_color = Style.WHITE_HEAT if slot.is_me else Color(_color, 0.55)
	_sign.queue_redraw()
	_name.text = slot.name
	_name.add_theme_color_override("font_color", Style.WHITE_HEAT if slot.is_me else Style.BONE)
	_skill.visible = slot.is_bot and may_change
	_skill.text = LobbyPage.SKILLS[slot.skill]
	_about.visible = not _skill.visible
	_about.text = "Player"
	if slot.is_bot:
		_about.text = LobbyPage.SKILLS[slot.skill]
	elif slot.is_host:
		_about.text = "Host"
	_about.add_theme_color_override("font_color", Style.BRASS.lightened(0.15) if slot.is_host else Style.DIM)
	_switch.visible = may_change or may_switch and slot.is_me
	_switch.disabled = not may_switch
	_switch.queue_redraw()
	_remove.visible = may_change and not slot.is_me


## Goes away, and does not react to the mouse any more.
func retire() -> void:
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	Motion.leave(self, _outside() * 0.5).finished.connect(queue_free)


func arrive() -> void:
	Motion.enter(self, _outside())


## From another place, over everything that is between them.
func travel(from: Vector2, to: Vector2) -> void:
	z_index = 1
	var tween := Motion.enter(self, from - to)
	modulate.a = 1.0
	tween.finished.connect(func() -> void: z_index = 0)


## Towards the edge of the screen that is next to its side.
func _outside() -> Vector2:
	return Vector2(-60 if slot.team == 0 else 60, 0)


func _dismiss() -> void:
	is_dismissed = true
	_session.remove(index)


## The next level for this bot, and for those that come after it.
func _change_skill() -> void:
	var skill: int = (slot.skill + 1) % LobbyPage.SKILLS.size()
	Settings.write("player/bot_skill", skill)
	_session.set_skill(index, skill)


## Quiet until the mouse comes, because there are up to 27 of them.
func _tool(action: Callable, tip: String) -> Button:
	var button := Style.button("", action)
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(36, 36)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_color_override("font_color", Style.DIM)
	for state: String in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, Style.box(Color(Style.SOOT, 0.35), Color(Style.BONE, 0.16), 1, 2))
	return button


static func _line_color(button: Button) -> Color:
	if button.disabled:
		return Color(Style.DIM, 0.35)
	if button.is_pressed():
		return Style.SOOT
	return Style.WHITE_HEAT if button.is_hovered() else Style.DIM


func _draw_arrow() -> void:
	var middle := _switch.size * 0.5
	var way := 1.0 if slot.team == 0 else -1.0
	var points: PackedVector2Array = [middle + Vector2(-3 * way, -6), middle + Vector2(4 * way, 0), middle + Vector2(-3 * way, 6)]
	_switch.draw_polyline(points, _line_color(_switch), 2.5, true)


func _draw_cross() -> void:
	var middle := _remove.size * 0.5
	for way: float in [-1.0, 1.0]:
		_remove.draw_line(middle + Vector2(-5 * way, -5), middle + Vector2(5 * way, 5), _line_color(_remove), 2.5, true)


## A mask for a person, a cog for a bot.
func _draw_sign() -> void:
	var middle := Vector2(20, _sign.size.y * 0.5)
	if slot.is_bot:
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0)
			_sign.draw_line(middle + way * 9.0, middle + way * 17.0, Style.DIM, 6.0)
		_sign.draw_circle(middle, 12.0, Style.DIM)
		_sign.draw_circle(middle, 5.0, Style.SOOT)
		return
	var mask: PackedVector2Array = [Vector2(-13, -11), Vector2(0, -18), Vector2(13, -11), Vector2(11, 6), Vector2(0, 19), Vector2(-11, 6)]
	for i in mask.size():
		mask[i] += middle
	_sign.draw_colored_polygon(mask, _color)
	for side: float in [-1.0, 1.0]:
		_sign.draw_colored_polygon([middle + Vector2(side * 2, -1), middle + Vector2(side * 10, -6), middle + Vector2(side * 8, 1)], Style.WHITE_HEAT)
