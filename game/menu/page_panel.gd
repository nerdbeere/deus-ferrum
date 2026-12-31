class_name PagePanel
extends PanelContainer
## The plate of a page in the menu, with its head. If it replaces another page, it takes over
## the frame of that page and brings it to its own size. So the screen does not flash.

signal closed

const MARGIN := 24.0
## Above and below there is less room, so that a page still fits if the interface is large.
const MARGIN_ABOVE := 16.0
const GAP := 12

var _plate := Style.panel(MARGIN)
var _column := VBoxContainer.new()
var _head := HBoxContainer.new()
var _content: Control
var _tween: Tween
## The frame of the page before, and how far this one is on the way to its own frame.
var _from := Rect2()
var _way := 1.0:
	set(value):
		_way = value
		_fit()


static func create(title: String, content: Control, can_close: bool) -> PagePanel:
	var panel := PagePanel.new()
	panel._content = content
	var name_ := Style.title(title, 42)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel._head.add_child(name_)
	if can_close:
		var close := Style.button("x", panel.closed.emit)
		close.custom_minimum_size = Vector2(36, 36)
		close.add_theme_font_size_override("font_size", 20)
		close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		panel._head.add_child(close)
	return panel


func _ready() -> void:
	_plate.bg_color.a = 0.95
	_plate.content_margin_top = MARGIN_ABOVE
	_plate.content_margin_bottom = MARGIN_ABOVE
	_plate.set_corner_radius_all(14)
	_plate.shadow_color = Color(0, 0, 0, 0.45)
	_plate.shadow_size = 14
	add_theme_stylebox_override("panel", _plate)
	_column.add_theme_constant_override("separation", GAP)
	add_child(_column)
	_column.add_child(_head)
	_column.add_child(_content)
	item_rect_changed.connect(_fit)
	minimum_size_changed.connect(_place)
	_place()


## `before` is the page that this one replaces, or null.
func open(before: PagePanel) -> void:
	if not before:
		arrive()
		return
	_from = Rect2(before.position, before.size).grow_individual(before._plate.expand_margin_left, before._plate.expand_margin_top, before._plate.expand_margin_right, before._plate.expand_margin_bottom)
	Motion.settle(before)
	before.hide()
	Motion.settle(self)
	show()
	_stop()
	_way = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "_way", 1.0, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_bring_content(0.0)


func arrive(delay := 0.0) -> void:
	_stop()
	_way = 1.0
	Motion.enter(self, Vector2(64, 0), delay, 0.3)
	_bring_content(delay)


## At the right edge, and never larger than its content.
func _place() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 44)


func _bring_content(delay: float) -> void:
	Motion.enter(_head, Motion.FROM_RIGHT, delay, 0.24)
	Motion.enter(_content, Motion.FROM_RIGHT, delay + 0.03, 0.24)


func _stop() -> void:
	if _tween:
		_tween.kill()


func _fit() -> void:
	var rest := 1.0 - _way
	_plate.expand_margin_left = (position.x - _from.position.x) * rest
	_plate.expand_margin_top = (position.y - _from.position.y) * rest
	_plate.expand_margin_right = (_from.end.x - position.x - size.x) * rest
	_plate.expand_margin_bottom = (_from.end.y - position.y - size.y) * rest


func _draw() -> void:
	var from := -Vector2(_plate.expand_margin_left, _plate.expand_margin_top)
	var to := size + Vector2(_plate.expand_margin_right, _plate.expand_margin_bottom)
	for rivet: Vector2 in [from + Vector2(12, 12), Vector2(to.x - 12, from.y + 12), Vector2(from.x + 12, to.y - 12), to - Vector2(12, 12)]:
		draw_circle(rivet, 3.5, Style.SOOT)
		draw_circle(rivet, 2.4, Style.BRASS)
	# The line below the head.
	var y := from.y + MARGIN_ABOVE + _head.size.y + GAP * 0.5
	draw_polyline_colors([Vector2(from.x + MARGIN, y), Vector2(to.x - MARGIN, y)], [Style.BRASS, Color(Style.BRASS, 0.15)], 2.0)
