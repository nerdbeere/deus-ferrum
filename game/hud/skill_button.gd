class_name SkillButton
extends Control
## A square button with a drawn symbol, its key, and a cooldown that wipes around it.

signal pressed
## With the right mouse button.
signal taken_back

enum Symbol { HEAT, SLAG, STOKE, DASH, ERUPTION, ATTACK, AREA, STOP, BUILD, RADAR, TURRET, REPAIR, HOPPER, HOOK, DEVOUR, STAMPEDE, AVALANCHE, PATIENCE, LANCE, CLOAK, POUNCE, VERDICT, DEVOTION, DECREE, SHIELD_WALL, ADVANCE, MIRACLE, CURRENT, BALL_LIGHTNING, STATIC_FIELD, FLICKER, STORM, FOOTING, KNELL, PEAL, SIEGE, LAST_HOUR, DRONES, SWARM, CLUTCH, SKITTER, HIVE, RECALL, UPGRADE, BREATH, HAMMER, SCRAP_WALL, MAW, TRAP, LIGHT_WALL, BANNER, CHAIN, WEB, INFEST, PICTURE }

const INK := Color(0.96, 0.90, 0.82)
const FLASH := 0.5
const GLINT := 0.45

var symbol: Symbol
## Action in `Settings` that does the same, or empty.
var action := ""
var accent := Color(1.0, 0.55, 0.15)
# The button is drawn again only when one of these changes, and shows what the change means.
var caption := "":
	set(value):
		if value != caption:
			queue_redraw()
		caption = value
var is_active := false:
	set(value):
		if value != is_active:
			queue_redraw()
		is_active = value
## 0 when ready, 1 right after use.
var cooldown := 0.0:
	set(value):
		if value == cooldown:
			return
		var was_ready := cooldown <= 0.0
		cooldown = value
		queue_redraw()
		if was_ready:
			_sink()
			flash(accent)
		elif value <= 0.0:
			_finish()
var seconds_left := 0.0:
	set(value):
		if value != seconds_left:
			queue_redraw()
		seconds_left = value
## How far an ability is improved; nothing is shown for a highest rank of 0.
var rank := 0:
	set(value):
		if value == rank:
			return
		if value > rank:
			Motion.pulse(self)
			flash(Style.WHITE_HEAT)
		rank = value
		queue_redraw()
var max_rank := 0:
	set(value):
		if value != max_rank:
			queue_redraw()
		max_rank = value
var is_disabled := false:
	set(value):
		if value == is_disabled:
			return
		is_disabled = value
		queue_redraw()
		if not value and cooldown <= 0.0 and not is_locked:
			glint()
## Not learned yet.
var is_locked := false:
	set(value):
		if value != is_locked:
			queue_redraw()
		is_locked = value
## A point can be spent on it now.
var is_learnable := false:
	set(value):
		if value != is_learnable:
			queue_redraw()
		is_learnable = value
## Gives the values for the tooltip, see `GameSim.ability_facts`, and its last line.
var facts := Callable()
var note := Callable()
## Level of the commander from which it can be learned, or 0.
var needed_level := 0:
	set(value):
		if value != needed_level:
			queue_redraw()
		needed_level = value
## Which picture of the strategic icons to show, for `Symbol.PICTURE`.
var picture := 0:
	set(value):
		if value != picture:
			queue_redraw()
		picture = value

var _hovered := false
## Light that cools down, from 1 to 0.
var _flash := 0.0
var _flash_color := Color.WHITE
var _flash_tween: Tween
## How far a band of light has run across the button, from 0 to 1.
var _glint := 1.0


static func create(symbol_: Symbol, action_: String, tip: String, size_ := 64.0) -> SkillButton:
	var button := SkillButton.new()
	button.symbol = symbol_
	button.action = action_
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2.ONE * size_
	return button


## A button with the strategic icon of a unit or building.
static func create_for(kind: int, action_: String, tip: String, size_: float) -> SkillButton:
	var button := create(Symbol.PICTURE, action_, tip, size_)
	button.picture = kind
	return button


func _ready() -> void:
	mouse_entered.connect(func() -> void:
		_hovered = true
		queue_redraw()
		Sounds.play("hover")
	)
	mouse_exited.connect(func() -> void:
		_hovered = false
		queue_redraw()
	)


## The name of a key can depend on the language.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


## The answer to a click and to the key: the button sinks, or it refuses.
func push() -> void:
	var can_learn := is_locked and is_learnable
	if not can_learn and (is_disabled or is_locked or cooldown > 0.0):
		Motion.refuse(self)
		flash(Style.EMBER)
	else:
		_sink()


## With the values, if there are some.
func _make_custom_tooltip(text: String) -> Object:
	if not facts.is_valid():
		return null
	return FactTip.create(tr(text), facts.call(), note.call() if note.is_valid() else "")


## The button stands for something else now, so nothing has changed.
func calm() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash = 0.0
	_glint = 1.0
	Motion.settle(self)
	queue_redraw()


## As deep for a wide button as for a small one.
func _sink() -> void:
	Motion.pulse(self, -7.0 / size.x)


## The cooldown is over.
func _finish() -> void:
	if not is_disabled and not is_locked:
		glint()


## Light for something that has just changed.
func flash(color: Color) -> void:
	_flash_color = color
	_glint = 1.0
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(value: float) -> void:
		_flash = value
		queue_redraw()
	, 1.0, 0.0, FLASH).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## It can be used again: light runs across it once.
func glint() -> void:
	flash(Style.WHITE_HEAT)
	_flash_tween.parallel().tween_method(func(value: float) -> void: _glint = value, 0.0, 1.0, GLINT).set_trans(Tween.TRANS_SINE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			push()
			pressed.emit()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			taken_back.emit()
			accept_event()


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var ready := cooldown <= 0.0 and not is_disabled and not is_locked
	# What can be learned now keeps its colors, but not the bright frame.
	var is_offered := is_locked and is_learnable
	var back := accent.darkened(0.68) if ready else accent.darkened(0.82) if is_offered else Color("1d1c21")
	draw_plate(area, back.lightened(0.10) if _hovered else back, Color.TRANSPARENT, 0.0)
	draw_set_transform(size * 0.5, 0.0, size / 68.0)
	if ready:
		_draw_symbol(INK, accent)
	elif is_offered:
		_draw_symbol(INK.darkened(0.12), accent.darkened(0.12))
	else:
		_draw_symbol(Color(0.5, 0.5, 0.52), Color(0.4, 0.4, 0.42))
	draw_set_transform(Vector2.ZERO)
	if cooldown > 0.0:
		_draw_wipe()
	var border := Style.WHITE_HEAT if is_active else accent if ready else Color(0.32, 0.31, 0.34)
	if _hovered and not is_active:
		border = border.lightened(0.35)
	draw_plate(area, Color.TRANSPARENT, border, 3.0 if is_active else 2.0)
	_draw_light(area)
	var font := Style.BOLD_FONT
	_draw_key(Vector2(3, size.y - 19))
	if is_locked:
		_draw_lock()
	else:
		for i in max_rank:
			var place := Rect2(size.x - 10.0 - 8.0 * (max_rank - 1 - i), size.y - 11.0, 6.0, 6.0)
			draw_rect(place.grow(1.0), Color(0, 0, 0, 0.7))
			draw_rect(place, Style.WHITE_HEAT if i < rank else Color(0.3, 0.29, 0.3))
	var note := tr("Level %d") % needed_level if needed_level > 0 else caption
	if note != "":
		draw_string_outline(font, Vector2(0, 16), note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5, 14, 5, Color.BLACK)
		draw_string(font, Vector2(0, 16), note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5, 14, INK)
	if seconds_left > 0.05:
		var text := "%.1f" % seconds_left if seconds_left < 1.0 else str(ceili(seconds_left))
		draw_string_outline(font, Vector2(0, size.y * 0.5 + 9), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, 6, Color.BLACK)
		draw_string(font, Vector2(0, size.y * 0.5 + 9), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color.WHITE)


## The key that does the same, like a key cap.
func _draw_key(at: Vector2) -> void:
	if action == "":
		return
	var key := Settings.key_label(action)
	var width := maxf(17.0, Style.BOLD_FONT.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8.0)
	draw_rect(Rect2(at, Vector2(width, 16)), Color(0, 0, 0, 0.82))
	draw_string(Style.BOLD_FONT, at + Vector2(0, 13), key, HORIZONTAL_ALIGNMENT_CENTER, width, 13, Color.WHITE)


## In the corner, so that one sees what it locks.
func _draw_lock() -> void:
	var middle := size - Vector2(13, 12)
	draw_rect(Rect2(middle - Vector2(10, 11), Vector2(20, 20)), Color(0, 0, 0, 0.82))
	draw_arc(middle + Vector2(0, -2), 3.8, PI, TAU, 10, Style.BONE, 2.0)
	draw_rect(Rect2(middle + Vector2(-6, -2), Vector2(12, 8)), Style.BONE)


func _draw_light(area: Rect2) -> void:
	if _flash <= 0.0:
		return
	draw_plate(area, Color(_flash_color, 0.4 * _flash), Color(_flash_color, _flash), 3.0)
	if _glint < 1.0:
		const LEAN := 14.0
		var x := lerpf(-LEAN * 2.0, area.size.x + LEAN, _glint)
		var band: PackedVector2Array = [Vector2(x + LEAN, 0), Vector2(x + LEAN * 2.0, 0), Vector2(x, area.size.y), Vector2(x - LEAN, area.size.y)]
		for part in Geometry2D.intersect_polygons(band, _outline(area.grow(-2.0))):
			draw_colored_polygon(part, Color(1.0, 0.95, 0.85, 0.55))


## Iron with cut corners.
func draw_plate(area: Rect2, fill: Color, border: Color, width: float) -> void:
	var points := _outline(area.grow(-width * 0.5))
	if fill.a > 0.0:
		draw_colored_polygon(points, fill)
	if width > 0.0:
		points.append(points[0])
		draw_polyline(points, border, width, true)


static func _outline(area: Rect2) -> PackedVector2Array:
	const CUT := 6.0
	var a := area.position
	var b := area.end
	return [
		Vector2(a.x + CUT, a.y), Vector2(b.x - CUT, a.y), Vector2(b.x, a.y + CUT), Vector2(b.x, b.y - CUT),
		Vector2(b.x - CUT, b.y), Vector2(a.x + CUT, b.y), Vector2(a.x, b.y - CUT), Vector2(a.x, a.y + CUT),
	]


## A bar of metal: its sign everywhere.
static func draw_ingot(on: CanvasItem, middle: Vector2, scale_: float, color: Color) -> void:
	var shape := func(points: Array[Vector2], tone: Color) -> void:
		var placed := PackedVector2Array()
		for point in points:
			placed.append(middle + point * scale_)
		on.draw_colored_polygon(placed, tone)
	shape.call([Vector2(-13, 7), Vector2(-9, -2), Vector2(9, -2), Vector2(13, 7)] as Array[Vector2], color)
	shape.call([Vector2(-9, -3.5), Vector2(-4, -8), Vector2(14, -8), Vector2(9, -3.5)] as Array[Vector2], color.lightened(0.35))
	shape.call([Vector2(10.4, -2), Vector2(15, -7), Vector2(18, 1), Vector2(14.4, 7)] as Array[Vector2], color.darkened(0.3))


## Dark sector that shrinks clockwise.
func _draw_wipe() -> void:
	var middle := size * 0.5
	var points: PackedVector2Array = [middle]
	var steps := maxi(2, ceili(cooldown * 32))
	for i in steps + 1:
		var angle := -PI / 2.0 + TAU * (1.0 - cooldown * (1.0 - float(i) / steps))
		var way := Vector2.from_angle(angle)
		points.append(middle + way * (middle.x - 3.0) / maxf(absf(way.x), absf(way.y)))
	draw_colored_polygon(points, Color(0, 0, 0, 0.62))
	draw_line(middle, points[1], Color(Style.BONE, 0.6), 1.5, true)


func _shape(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)


## In a square from -32 to 32.
func _draw_symbol(ink: Color, hot: Color) -> void:
	match symbol:
		Symbol.PICTURE:
			@warning_ignore("integer_division")
			var cell := Rect2(picture % 4 * 128, picture / 4 * 128, 128, 128)
			draw_texture_rect_region(preload("res://game/icons.svg"), Rect2(-26, -26, 52, 52), cell, ink)
		Symbol.HEAT:
			_shape([Vector2(0, -22), Vector2(15, 2), Vector2(11, 17), Vector2(0, 22), Vector2(-11, 17), Vector2(-15, 4), Vector2(-7, -4)], hot)
			_shape([Vector2(1, -4), Vector2(7, 8), Vector2(4, 17), Vector2(-4, 17), Vector2(-7, 9)], ink)
		Symbol.SLAG:
			_shape([Vector2(-24, 6), Vector2(-4, -4), Vector2(-4, 16)], hot.darkened(0.25))
			_shape([Vector2(-20, -10), Vector2(2, -9), Vector2(0, 2)], hot.darkened(0.25))
			_shape([Vector2(4, -14), Vector2(18, -11), Vector2(24, 2), Vector2(16, 14), Vector2(2, 14), Vector2(-6, 2)], hot)
			_shape([Vector2(8, -6), Vector2(16, -3), Vector2(15, 6), Vector2(6, 7)], ink)
		Symbol.STOKE:
			_shape([Vector2(0, -23), Vector2(19, -14), Vector2(16, 10), Vector2(0, 23), Vector2(-16, 10), Vector2(-19, -14)], ink)
			_shape([Vector2(0, -12), Vector2(9, 2), Vector2(5, 12), Vector2(-5, 12), Vector2(-9, 3)], hot)
		Symbol.DASH:
			for i in 3:
				var x := -22.0 + i * 14.0
				var color := hot.darkened(0.45 - i * 0.22)
				_shape([Vector2(x, -16), Vector2(x + 9, -16), Vector2(x + 21, 0), Vector2(x + 9, 16), Vector2(x, 16), Vector2(x + 11, 0)], ink if i == 2 else color)
		Symbol.ERUPTION:
			_shape([Vector2(-24, 21), Vector2(-9, 0), Vector2(9, 0), Vector2(24, 21)], ink.darkened(0.3))
			_shape([Vector2(-7, 0), Vector2(-11, -22), Vector2(-2, -13), Vector2(1, -25), Vector2(5, -12), Vector2(12, -20), Vector2(7, 0)], hot)
			_shape([Vector2(-5, 2), Vector2(5, 2), Vector2(9, 21), Vector2(-3, 21)], hot)
		Symbol.HOPPER:
			_shape([Vector2(-22, -4), Vector2(22, -4), Vector2(15, 21), Vector2(-15, 21)], ink)
			_shape([Vector2(-17, -7), Vector2(-15, -17), Vector2(-5, -14), Vector2(-3, -7)], hot)
			_shape([Vector2(-1, -7), Vector2(3, -23), Vector2(12, -19), Vector2(10, -7)], hot.darkened(0.25))
			_shape([Vector2(12, -7), Vector2(15, -14), Vector2(20, -7)], hot)
		Symbol.HOOK:
			for i in 3:
				_shape([Vector2(-25 + i * 9, 18 - i * 9), Vector2(-19 + i * 9, 12 - i * 9), Vector2(-15 + i * 9, 16 - i * 9), Vector2(-21 + i * 9, 22 - i * 9)], ink)
			_shape([Vector2(0, -2), Vector2(4, -20), Vector2(22, -24), Vector2(12, -15), Vector2(10, -4)], hot)
			_shape([Vector2(4, 4), Vector2(12, 2), Vector2(17, -4), Vector2(25, -14), Vector2(22, 4), Vector2(10, 12)], hot)
		Symbol.DEVOUR:
			_shape([Vector2(-23, -4), Vector2(-15, -20), Vector2(15, -20), Vector2(23, -4)], ink)
			_shape([Vector2(-19, 14), Vector2(19, 14), Vector2(11, 23), Vector2(-11, 23)], ink)
			for i in 4:
				var x := -20.0 + i * 10.0
				_shape([Vector2(x, -4), Vector2(x + 10, -4), Vector2(x + 5, 7)], ink)
				if i < 3:
					_shape([Vector2(x + 5, 14), Vector2(x + 15, 14), Vector2(x + 10, 3)], hot)
		Symbol.STAMPEDE:
			_shape([Vector2(-6, -16), Vector2(14, -14), Vector2(24, 0), Vector2(14, 8), Vector2(-6, 8)], ink)
			for i in 3:
				_shape([Vector2(-4 + i * 9, 8), Vector2(2 + i * 9, 8), Vector2(-4 + i * 9, 22)], ink)
				_shape([Vector2(-26, -14 + i * 10), Vector2(-10, -13 + i * 10), Vector2(-26, -9 + i * 10)], hot)
		Symbol.AVALANCHE:
			_shape([Vector2(-10, -24), Vector2(6, -21), Vector2(4, -8), Vector2(-11, -10)], hot)
			_shape([Vector2(8, -13), Vector2(20, -16), Vector2(23, -3), Vector2(11, -1)], hot.darkened(0.25))
			_shape([Vector2(-23, -10), Vector2(-14, -7), Vector2(-14, 2), Vector2(-24, 1)], hot.darkened(0.25))
			_shape([Vector2(-26, 22), Vector2(-15, 8), Vector2(-6, 14), Vector2(3, 4), Vector2(13, 13), Vector2(20, 9), Vector2(27, 22)], ink)
		Symbol.PATIENCE:
			_shape([Vector2(-25, 0), Vector2(-10, -12), Vector2(10, -12), Vector2(25, 0), Vector2(10, 12), Vector2(-10, 12)], ink)
			_shape([Vector2(0, -11), Vector2(6, 0), Vector2(0, 11), Vector2(-6, 0)], hot.darkened(0.3))
			_shape([Vector2(-3, -24), Vector2(3, -24), Vector2(1, -15), Vector2(-1, -15)], hot)
			_shape([Vector2(-1, 15), Vector2(1, 15), Vector2(3, 24), Vector2(-3, 24)], hot)
		Symbol.LANCE:
			_shape([Vector2(25, -25), Vector2(17, -5), Vector2(5, -17)], hot)
			_shape([Vector2(7, -13), Vector2(13, -7), Vector2(-20, 24), Vector2(-24, 20)], ink)
			_shape([Vector2(-20, -9), Vector2(-9, -20), Vector2(-3, -14), Vector2(-14, -3)], hot.darkened(0.3))
			_shape([Vector2(9, 20), Vector2(20, 9), Vector2(14, 3), Vector2(3, 14)], hot.darkened(0.3))
		Symbol.CLOAK:
			_shape([Vector2(0, -24), Vector2(11, -14), Vector2(13, 0), Vector2(22, 22), Vector2(0, 17), Vector2(-22, 22), Vector2(-13, 0), Vector2(-11, -14)], hot.darkened(0.25))
			_shape([Vector2(0, -14), Vector2(8, -6), Vector2(6, 6), Vector2(0, 11), Vector2(-6, 6), Vector2(-8, -6)], Color(0.05, 0.04, 0.06))
			_shape([Vector2(-6, -3), Vector2(-1, 0), Vector2(-5, 1)], ink)
			_shape([Vector2(6, -3), Vector2(5, 1), Vector2(1, 0)], ink)
		Symbol.POUNCE:
			for i in 3:
				var x := -14.0 + i * 14.0
				_shape([Vector2(x - 6, -20 + i * 3), Vector2(x + 5, -22 + i * 3), Vector2(x + 5, 2), Vector2(x - 4, 21)], hot if i == 1 else ink)
		Symbol.VERDICT:
			_shape([Vector2(-5, -25), Vector2(5, -25), Vector2(5, -2), Vector2(0, 12), Vector2(-5, -2)], ink)
			_shape([Vector2(-13, -17), Vector2(13, -17), Vector2(13, -12), Vector2(-13, -12)], ink)
			_shape([Vector2(-25, 7), Vector2(-11, 7), Vector2(-7, 14), Vector2(-16, 15)], hot)
			_shape([Vector2(25, 7), Vector2(11, 7), Vector2(7, 14), Vector2(16, 15)], hot)
			_shape([Vector2(-10, 19), Vector2(10, 19), Vector2(0, 25)], hot)
		Symbol.DEVOTION:
			_shape([Vector2(-3, -25), Vector2(3, -25), Vector2(3, 25), Vector2(-3, 25)], ink)
			_shape([Vector2(-17, -19), Vector2(17, -19), Vector2(17, 6), Vector2(0, 15), Vector2(-17, 6)], hot)
			_shape([Vector2(0, -14), Vector2(7, -4), Vector2(0, 7), Vector2(-7, -4)], ink)
		Symbol.DECREE:
			_shape([Vector2(-24, 18), Vector2(-18, 24), Vector2(10, -4), Vector2(4, -10)], ink)
			_shape([Vector2(24, -24), Vector2(20, -2), Vector2(9, 3), Vector2(-3, -9), Vector2(2, -20)], hot)
			_shape([Vector2(16, -16), Vector2(13, -5), Vector2(5, -13)], ink)
		Symbol.SHIELD_WALL:
			for x: float in [-15.0, 15.0]:
				_shape([Vector2(x - 9, -14), Vector2(x + 9, -14), Vector2(x + 8, 8), Vector2(x, 18), Vector2(x - 8, 8)], hot.darkened(0.3))
			_shape([Vector2(-13, -21), Vector2(13, -21), Vector2(12, 9), Vector2(0, 23), Vector2(-12, 9)], ink)
			_shape([Vector2(-2, -15), Vector2(2, -15), Vector2(2, 14), Vector2(-2, 14)], hot)
		Symbol.ADVANCE:
			_shape([Vector2(-10, -22), Vector2(12, -22), Vector2(24, 0), Vector2(12, 22), Vector2(-10, 22), Vector2(2, 0)], ink)
			for i in 3:
				_shape([Vector2(-26, -14 + i * 12), Vector2(-8, -14 + i * 12), Vector2(-5, -9 + i * 12), Vector2(-26, -9 + i * 12)], hot)
		Symbol.MIRACLE:
			_shape([Vector2(-20, 22), Vector2(-12, 13), Vector2(12, 13), Vector2(20, 22)], ink)
			_shape([Vector2(0, -25), Vector2(11, -9), Vector2(4, -9), Vector2(4, 9), Vector2(-4, 9), Vector2(-4, -9), Vector2(-11, -9)], ink)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(side * 9, 8), Vector2(side * 18, -14), Vector2(side * 21, -12), Vector2(side * 15, 9)], hot)
		Symbol.CURRENT:
			_shape([Vector2(5, -25), Vector2(-15, 4), Vector2(-2, 4), Vector2(1, -4)], ink)
			_shape([Vector2(-5, 25), Vector2(15, -4), Vector2(2, -4), Vector2(-1, 4)], hot)
		Symbol.BALL_LIGHTNING:
			draw_circle(Vector2(5, 0), 14, hot)
			draw_circle(Vector2(5, 0), 7, ink)
			for i in 5:
				var way := Vector2.from_angle(i * TAU / 5.0 + 0.4)
				_shape([Vector2(5, 0) + way * 13 + way.orthogonal() * 3, Vector2(5, 0) + way * 22, Vector2(5, 0) + way * 13 - way.orthogonal() * 3], ink)
			_shape([Vector2(-27, -5), Vector2(-15, -4), Vector2(-15, 4), Vector2(-27, 5)], hot.darkened(0.3))
		Symbol.STATIC_FIELD:
			draw_arc(Vector2.ZERO, 22, 0, TAU, 32, hot, 4.0)
			draw_arc(Vector2.ZERO, 13, 0, TAU, 24, hot.darkened(0.3), 3.0)
			_shape([Vector2(3, -13), Vector2(-8, 2), Vector2(-1, 2), Vector2(0, -2)], ink)
			_shape([Vector2(-3, 13), Vector2(8, -2), Vector2(1, -2), Vector2(0, 2)], ink)
		Symbol.FLICKER:
			_shape([Vector2(-22, -14), Vector2(-14, 0), Vector2(-22, 14), Vector2(-27, 0)], hot.darkened(0.4))
			_shape([Vector2(-9, -17), Vector2(0, 0), Vector2(-9, 17), Vector2(-15, 0)], hot.darkened(0.15))
			_shape([Vector2(13, -23), Vector2(25, 0), Vector2(13, 23), Vector2(4, 0)], ink)
		Symbol.STORM:
			_shape([Vector2(-24, -6), Vector2(-18, -18), Vector2(-4, -23), Vector2(12, -20), Vector2(24, -8), Vector2(20, -2), Vector2(-20, -2)], ink)
			for i in 3:
				var x := -14.0 + i * 13.0
				_shape([Vector2(x + 4, 1), Vector2(x - 4, 12), Vector2(x + 1, 12), Vector2(x - 2, 24), Vector2(x + 7, 8), Vector2(x + 2, 8)], hot)
		Symbol.FOOTING:
			_shape([Vector2(-3, -20), Vector2(3, -20), Vector2(3, 20), Vector2(-3, 20)], ink)
			_shape([Vector2(-12, -12), Vector2(12, -12), Vector2(12, -7), Vector2(-12, -7)], ink)
			draw_arc(Vector2(0, -21), 4, 0, TAU, 16, ink, 3.0)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(0, 24), Vector2(side * 14, 17), Vector2(side * 23, 2), Vector2(side * 12, 9), Vector2(0, 15)], hot)
		Symbol.KNELL:
			draw_arc(Vector2(-4, 16), 26, PI * 1.05, PI * 1.6, 16, hot.darkened(0.2), 3.0)
			_shape([Vector2(6, -14), Vector2(20, -14), Vector2(20, 2), Vector2(13, 13), Vector2(6, 2)], ink)
			_shape([Vector2(3, -22), Vector2(23, -22), Vector2(20, -15), Vector2(6, -15)], hot)
			_shape([Vector2(-4, 23), Vector2(4, 16), Vector2(24, 16), Vector2(27, 23)], hot)
		Symbol.PEAL:
			_shape([Vector2(-6, -20), Vector2(6, -20), Vector2(11, -4), Vector2(15, 11), Vector2(-15, 11), Vector2(-11, -4)], ink)
			draw_circle(Vector2(0, 16), 5, hot)
			for side: float in [-1.0, 1.0]:
				var facing := 0.0 if side > 0.0 else PI
				draw_arc(Vector2(side * 9, -2), 11, facing - 0.7, facing + 0.7, 10, hot, 3.0)
				draw_arc(Vector2(side * 9, -2), 18, facing - 0.6, facing + 0.6, 10, hot, 3.0)
		Symbol.SIEGE:
			# A long gun on spread spades.
			_shape([Vector2(-9, 6), Vector2(-5, -3), Vector2(24, -21), Vector2(28, -14), Vector2(1, 6)], hot)
			_shape([Vector2(-13, 2), Vector2(8, 2), Vector2(12, 12), Vector2(-16, 12)], ink)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(-2 + side * 9, 11), Vector2(-2 + side * 23, 22), Vector2(-2 + side * 27, 17), Vector2(-2 + side * 15, 8)], ink)
				draw_line(Vector2(-2 + side * 19, 24), Vector2(-2 + side * 29, 24), hot, 3.0)
		Symbol.LAST_HOUR:
			draw_arc(Vector2(0, 0), 22, 0, TAU, 32, ink, 4.0)
			_shape([Vector2(-2, 2), Vector2(-2, -17), Vector2(2, -17), Vector2(2, 2)], hot)
			_shape([Vector2(-2, -2), Vector2(12, 7), Vector2(10, 11), Vector2(-2, 2)], hot)
			for i in 4:
				var way := Vector2.from_angle(i * PI / 2.0)
				_shape([way * 14 + way.orthogonal() * 2, way * 19, way * 14 - way.orthogonal() * 2], ink)
		Symbol.DRONES:
			for at: Vector2 in [Vector2(0, -12), Vector2(-14, 10), Vector2(14, 10)]:
				_shape([at + Vector2(0, -11), at + Vector2(5, 3), at + Vector2(0, 0), at + Vector2(-5, 3)], ink)
				_shape([at + Vector2(-4, 1), at + Vector2(-12, 10), at + Vector2(-2, 5)], hot)
				_shape([at + Vector2(4, 1), at + Vector2(12, 10), at + Vector2(2, 5)], hot)
		Symbol.SWARM:
			for i in 3:
				var at := Vector2(-15 + i * 13, 13 - i * 12)
				_shape([at + Vector2(13, -9), at + Vector2(3, 6), at + Vector2(1, 0), at + Vector2(-5, -3)], ink if i == 2 else hot.darkened(0.35 - i * 0.2))
			_shape([Vector2(-26, 0), Vector2(-10, -14), Vector2(-8, -11), Vector2(-24, 3)], hot)
			_shape([Vector2(0, 26), Vector2(14, 10), Vector2(17, 12), Vector2(3, 28)], hot)
		Symbol.CLUTCH:
			for at: Vector2 in [Vector2(-13, 6), Vector2(13, 6), Vector2(0, -8)]:
				_shape([at + Vector2(0, -14), at + Vector2(9, -2), at + Vector2(8, 9), at + Vector2(0, 14), at + Vector2(-8, 9), at + Vector2(-9, -2)], ink)
				_shape([at + Vector2(0, -7), at + Vector2(4, 1), at + Vector2(0, 8), at + Vector2(-4, 1)], hot)
		Symbol.SKITTER:
			draw_arc(Vector2(0, 14), 20, PI * 1.08, PI * 1.86, 16, hot, 4.0)
			_shape([Vector2(24, 12), Vector2(12, 7), Vector2(21, -2)], hot)
			_shape([Vector2(-8, -20), Vector2(8, -20), Vector2(11, -10), Vector2(0, -2), Vector2(-11, -10)], ink)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(side * 9, -15), Vector2(side * 22, -20), Vector2(side * 24, -4), Vector2(side * 19, -14), Vector2(side * 9, -10)], ink)
		Symbol.HIVE:
			for at: Vector2 in [Vector2(0, -14), Vector2(-13, 7), Vector2(13, 7)]:
				var cell := PackedVector2Array()
				var core := PackedVector2Array()
				for i in 6:
					cell.append(at + Vector2.from_angle(i * PI / 3.0 + PI / 6.0) * 13)
					core.append(at + Vector2.from_angle(i * PI / 3.0 + PI / 6.0) * 7)
				_shape(cell, ink)
				_shape(core, hot)
		Symbol.ATTACK:
			_shape([Vector2(20, -22), Vector2(22, -13), Vector2(-6, 13), Vector2(-13, 6)], ink)
			_shape([Vector2(-15, 0), Vector2(-1, 14), Vector2(-5, 18), Vector2(-19, 4)], hot)
			_shape([Vector2(-13, 10), Vector2(-9, 14), Vector2(-19, 23), Vector2(-23, 19)], ink)
		Symbol.AREA:
			draw_arc(Vector2.ZERO, 21, 0, TAU, 32, ink, 3.5)
			for i in 4:
				var way := Vector2.from_angle(i * PI / 2.0)
				_shape([way * 6 + way.orthogonal() * 5, way * 14, way * 6 - way.orthogonal() * 5], hot)
		Symbol.STOP:
			_shape([Vector2(-8, -20), Vector2(8, -20), Vector2(20, -8), Vector2(20, 8), Vector2(8, 20), Vector2(-8, 20), Vector2(-20, 8), Vector2(-20, -8)], hot)
			draw_rect(Rect2(-11, -4, 22, 8), ink)
		Symbol.UPGRADE:
			_shape([Vector2(0, -24), Vector2(20, -4), Vector2(9, -4), Vector2(9, 6), Vector2(-9, 6), Vector2(-9, -4), Vector2(-20, -4)], hot)
			_shape([Vector2(-14, 11), Vector2(14, 11), Vector2(14, 20), Vector2(-14, 20)], ink)
		Symbol.RECALL:
			draw_arc(Vector2(0, 6), 17, PI * 0.95, PI * 2.05, 24, ink, 5.0)
			_shape([Vector2(-22, 12), Vector2(22, 12), Vector2(17, 20), Vector2(-17, 20)], ink)
			_shape([Vector2(0, 8), Vector2(-9, -4), Vector2(-3.5, -4), Vector2(-3.5, -22), Vector2(3.5, -22), Vector2(3.5, -4), Vector2(9, -4)], hot)
		Symbol.BUILD:
			_shape([Vector2(-18, -20), Vector2(12, -20), Vector2(20, -12), Vector2(20, -6), Vector2(-18, -6)], ink)
			_shape([Vector2(-5, -6), Vector2(5, -6), Vector2(5, 22), Vector2(-5, 22)], hot)
		Symbol.RADAR:
			draw_arc(Vector2(0, 2), 19, PI * 1.15, PI * 1.85, 16, ink, 5.0)
			draw_circle(Vector2(0, 0), 5, hot)
			_shape([Vector2(-3, 5), Vector2(3, 5), Vector2(10, 22), Vector2(-10, 22)], ink)
		Symbol.TURRET:
			_shape([Vector2(-20, 20), Vector2(-13, 6), Vector2(13, 6), Vector2(20, 20)], ink)
			_shape([Vector2(-10, 4), Vector2(-7, -8), Vector2(7, -8), Vector2(10, 4)], hot)
			_shape([Vector2(2, -9), Vector2(20, -21), Vector2(24, -15), Vector2(6, -3)], ink)
		Symbol.REPAIR:
			_shape([Vector2(-7, -21), Vector2(7, -21), Vector2(7, -7), Vector2(21, -7), Vector2(21, 7), Vector2(7, 7), Vector2(7, 21), Vector2(-7, 21), Vector2(-7, 7), Vector2(-21, 7), Vector2(-21, -7), Vector2(-7, -7)], hot)
		Symbol.BREATH:
			_shape([Vector2(-30, -14), Vector2(-22, -24), Vector2(-8, -22), Vector2(3, -11), Vector2(1, -5), Vector2(-5, -9), Vector2(-9, -3), Vector2(-13, -8), Vector2(-18, -1), Vector2(-18, 8), Vector2(-12, 14), Vector2(-9, 9), Vector2(-5, 14), Vector2(2, 12), Vector2(-2, 20), Vector2(-13, 25), Vector2(-25, 20), Vector2(-30, 9)], ink)
			_shape([Vector2(-22, -18), Vector2(-11, -15), Vector2(-19, -12)], hot)
			_shape([Vector2(-14, 3), Vector2(5, -6), Vector2(23, -22), Vector2(19, -10), Vector2(30, -8), Vector2(23, 2), Vector2(30, 11), Vector2(19, 14), Vector2(23, 25), Vector2(5, 11)], hot)
			_shape([Vector2(-3, 3), Vector2(9, -2), Vector2(18, 3), Vector2(9, 7)], ink)
		Symbol.HAMMER:
			_shape([Vector2(-30, -17), Vector2(-28, -24), Vector2(2, -14), Vector2(0, -7)], ink)
			_shape([Vector2(-7, -28), Vector2(20, -28), Vector2(22, -17), Vector2(-9, -17)], ink)
			_shape([Vector2(-3, -17), Vector2(16, -17), Vector2(16, -5), Vector2(-3, -5)], hot)
			_shape([Vector2(-9, -5), Vector2(22, -5), Vector2(22, 9), Vector2(-9, 9)], ink)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(7 + side * 4, 12), Vector2(7 + side * 11, 17), Vector2(7 + side * 16, 13), Vector2(7 + side * 22, 25), Vector2(7 + side * 14, 20), Vector2(7 + side * 9, 24)], hot)
			_shape([Vector2(3, 12), Vector2(11, 12), Vector2(9, 19), Vector2(12, 22), Vector2(5, 31), Vector2(6, 23), Vector2(2, 19)], hot)
		Symbol.SCRAP_WALL:
			_shape([Vector2(-28, 24), Vector2(-27, 7), Vector2(-11, 9), Vector2(-10, 24)], ink)
			_shape([Vector2(-7, 24), Vector2(-8, 9), Vector2(9, 6), Vector2(10, 24)], hot.darkened(0.3))
			_shape([Vector2(13, 24), Vector2(12, 7), Vector2(28, 9), Vector2(28, 24)], ink)
			_shape([Vector2(-26, 4), Vector2(-24, -11), Vector2(-15, -9), Vector2(-14, 6)], hot.darkened(0.3))
			_shape([Vector2(-11, 6), Vector2(-12, -13), Vector2(6, -16), Vector2(7, 3)], ink)
			_shape([Vector2(10, 4), Vector2(9, -9), Vector2(25, -6), Vector2(26, 6)], hot.darkened(0.3))
			# Sharp ends, and the fire that is still inside.
			_shape([Vector2(-25, -14), Vector2(-20, -28), Vector2(-15, -12)], ink)
			_shape([Vector2(-7, -17), Vector2(1, -30), Vector2(5, -28), Vector2(2, -19)], hot)
			_shape([Vector2(10, -12), Vector2(21, -25), Vector2(23, -9)], ink)
			_shape([Vector2(-4, -14), Vector2(1, -5), Vector2(-3, -3), Vector2(0, 4), Vector2(-8, -4), Vector2(-4, -6)], hot)
		Symbol.MAW:
			draw_arc(Vector2(-3, 8), 23, PI * 0.98, PI * 1.28, 10, hot, 4.0)
			draw_arc(Vector2(-3, 8), 23, PI * 1.66, PI * 1.9, 10, hot, 4.0)
			_shape([Vector2(-32, 7), Vector2(-19, 7), Vector2(-26, 19)], hot)
			# The one that flies.
			draw_circle(Vector2(6, -25), 4, ink)
			_shape([Vector2(-1, -25), Vector2(-6, -29), Vector2(-9, -27), Vector2(-5, -22), Vector2(-8, -18), Vector2(-17, -15), Vector2(-14, -12), Vector2(-7, -15), Vector2(-11, -8), Vector2(-8, -6), Vector2(-4, -12), Vector2(0, -15), Vector2(4, -10), Vector2(7, -12), Vector2(4, -18)], ink)
			_shape([Vector2(-14, 27), Vector2(-15, 11), Vector2(-10, -1), Vector2(2, 0), Vector2(-4, 5), Vector2(4, 8), Vector2(-4, 11), Vector2(0, 17), Vector2(6, 16), Vector2(8, 7), Vector2(13, 16), Vector2(18, 15), Vector2(20, 6), Vector2(25, 14), Vector2(30, 3), Vector2(30, 19), Vector2(21, 27)], ink)
		Symbol.TRAP:
			for side: float in [-1.0, 1.0]:
				var hinge := Vector2(side * 5, -1)
				for i in 3:
					var way := Vector2(side, 1) * Vector2.from_angle(PI * (0.22 - i * 0.24))
					var edge := hinge + way * 20
					_shape([edge + way.orthogonal() * 4, edge - way * (10 + i * 2), edge - way.orthogonal() * 4], ink)
				var middle := PI * 0.5 - side * PI * 0.46
				draw_arc(hinge, 21, middle - PI * 0.38, middle + PI * 0.38, 20, ink, 5.0)
			_shape([Vector2(-20, 21), Vector2(20, 21), Vector2(24, 28), Vector2(-24, 28)], ink)
			_shape([Vector2(-9, 18), Vector2(0, 8), Vector2(9, 18)], hot)
		Symbol.LIGHT_WALL:
			_shape([Vector2(4, -20), Vector2(13, -30), Vector2(22, -20), Vector2(22, 26), Vector2(4, 26)], hot)
			_shape([Vector2(9, -17), Vector2(13, -22), Vector2(17, -17), Vector2(17, 21), Vector2(9, 21)], ink)
			_shape([Vector2(-24, -2), Vector2(-11, -2), Vector2(-14, -8), Vector2(2, 0), Vector2(-14, 8), Vector2(-11, 2), Vector2(-24, 2)], ink)
			_shape([Vector2(-30, -8), Vector2(-24, -8), Vector2(-18, 0), Vector2(-24, 8), Vector2(-30, 8), Vector2(-25, 0)], ink)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(1, side * 6), Vector2(-10, side * 21), Vector2(1, side * 13)], hot)
				_shape([Vector2(25, side * 6), Vector2(31, side * 9), Vector2(25, side * 12)], hot)
		Symbol.BANNER:
			_shape([Vector2(-15, -27), Vector2(-10, -27), Vector2(-10, 18), Vector2(-15, 18)], ink)
			_shape([Vector2(-10, -23), Vector2(4, -19), Vector2(26, -23), Vector2(18, -10), Vector2(26, 3), Vector2(4, 7), Vector2(-10, 3)], hot)
			_shape([Vector2(3, -17), Vector2(9, -8), Vector2(3, 2), Vector2(-3, -8)], ink)
			_shape([Vector2(-28, 24), Vector2(-20, 15), Vector2(-5, 15), Vector2(5, 24)], ink)
		Symbol.CHAIN:
			draw_polyline([Vector2(-19, -18), Vector2(5, -15), Vector2(-7, -2), Vector2(7, 2), Vector2(-5, 15), Vector2(19, 18)], ink, 5.0)
			for side: float in [-1.0, 1.0]:
				draw_circle(Vector2(side * 20, side * 18), 9, hot)
				draw_circle(Vector2(side * 20, side * 18), 4, ink)
		Symbol.WEB:
			for ring: float in [12.0, 22.0]:
				for i in 6:
					var from := Vector2.from_angle(i * PI / 3.0) * ring
					var to := Vector2.from_angle((i + 1) * PI / 3.0) * ring
					draw_polyline([from, (from + to) * 0.42, to], hot, 3.0)
			for i in 6:
				var way := Vector2.from_angle(i * PI / 3.0)
				_shape([way.orthogonal() * 2, way * 28, way.orthogonal() * -2], ink)
			draw_circle(Vector2.ZERO, 5, ink)
		Symbol.INFEST:
			for side: float in [-1.0, 1.0]:
				for i in 3:
					var y := -8.0 + i * 10.0
					_shape([Vector2(side * 10, y - 2), Vector2(side * 21, y - 7 + i * 4), Vector2(side * 27, y + 3 + i * 3), Vector2(side * 20, y - 2 + i * 4), Vector2(side * 10, y + 3)], ink)
				_shape([Vector2(side * 2, -19), Vector2(side * 9, -28), Vector2(side * 7, -17)], ink)
			_shape([Vector2(-7, -20), Vector2(7, -20), Vector2(15, -7), Vector2(16, 9), Vector2(9, 22), Vector2(0, 27), Vector2(-9, 22), Vector2(-16, 9), Vector2(-15, -7)], ink)
			_shape([Vector2(0, -13), Vector2(8, -1), Vector2(9, 9), Vector2(0, 19), Vector2(-9, 9), Vector2(-8, -1)], hot.darkened(0.45))
			_shape([Vector2(0, -8), Vector2(5, 2), Vector2(5, 9), Vector2(0, 14), Vector2(-5, 9), Vector2(-5, 2)], hot)
