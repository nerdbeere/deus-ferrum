class_name Wounds
extends Control
## The damage that the own commander takes: a red wedge around the commander points at each
## attacker, and a red number counts it.

## Pixels from the commander to the wedges.
const RADIUS := 92.0
const SECONDS := 0.9
## Hits within this time become one number.
const MERGE := 0.7
## A hit with this part of the full health has the largest wedge.
const GREAT := 0.05
## The number of a hit with this much damage has the usual size.
const USUAL := 300.0
const RED := Color(1.0, 0.16, 0.08)
## Shots of a bastion are hotter.
const BASTION := 1
const HOT := Color(1.0, 0.52, 0.10)
const OUTLINE := Color(0.05, 0.0, 0.0, 0.9)

## Newest last. Each has `way` on the screen, `strength` from 0 to 1, `source` and `age`.
var _wedges: Array[Dictionary] = []
var _amount := 0.0
var _age := INF
var _middle := Vector2.ZERO
## How much it hurts right now, from 0 to 1, for the edges of the screen.
var pain := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## See `GameSim.wounds`.
func add(wounds: PackedFloat32Array, full_health: float) -> void:
	for i in range(0, wounds.size(), 4):
		var amount := wounds[i]
		var way := Vector2(wounds[i + 1], wounds[i + 2])
		var source := int(wounds[i + 3])
		if _age > MERGE:
			_amount = 0.0
		_amount += amount
		_age = 0.0
		var strength := clampf(amount / full_health / GREAT, 0.0, 1.0)
		pain = minf(pain + 0.25 * strength + 0.05, 1.0)
		if way != Vector2.ZERO:
			_point(way, strength, source)


## Hits from about the same side share a wedge.
func _point(way: Vector2, strength: float, source: int) -> void:
	for wedge in _wedges:
		if wedge.source == source and absf(wedge.way.angle_to(way)) < 0.35:
			wedge.way = way
			wedge.strength = clampf(maxf(strength, wedge.strength * (1.0 - wedge.age / SECONDS)) + 0.08, 0.0, 1.0)
			wedge.age = 0.0
			return
	_wedges.append({ "way": way, "strength": strength, "source": source, "age": 0.0 })


## `place` is where the commander is.
func update(camera: Camera3D, place: Vector3, delta: float) -> void:
	pain = move_toward(pain, 0.0, delta * 1.5)
	if _wedges.is_empty() and _age > SECONDS:
		return
	for wedge in _wedges:
		wedge.age += delta
	_wedges = _wedges.filter(func(wedge: Dictionary) -> bool: return wedge.age < SECONDS)
	_age += delta
	# The player can look somewhere else. Then the marks are at the edge, where the commander is.
	if not camera.is_position_behind(place):
		_middle = camera.unproject_position(place)
	_middle = _middle.clamp(Vector2(170, 170), size - Vector2(170, 170))
	queue_redraw()


func _draw() -> void:
	for wedge in _wedges:
		_draw_wedge(wedge)
	if _amount < 1.0 or _age > SECONDS:
		return
	var weight := clampf(0.8 + 0.4 * sqrt(_amount / USUAL), 0.9, 2.0)
	var font_size := roundi(17 * weight * 0.5) * 2
	var fade := 1.0 - smoothstep(0.55, 1.0, _age / SECONDS)
	var pop := 1.0 + 0.3 * maxf(1.0 - _age / 0.1, 0.0)
	var text := "−%d" % roundi(_amount)
	var width := Style.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# It sinks, and the numbers of the own hits rise.
	draw_set_transform(_middle + Vector2(0, 62 + 14.0 * _age), 0.0, Vector2.ONE * pop)
	draw_string_outline(Style.BOLD_FONT, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(OUTLINE, fade))
	draw_string(Style.BOLD_FONT, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(RED.lightened(0.25), fade))
	draw_set_transform(Vector2.ZERO)


func _draw_wedge(wedge: Dictionary) -> void:
	var t: float = wedge.age / SECONDS
	var strength: float = wedge.strength
	var color := HOT if wedge.source == BASTION else RED
	var fade := 1.0 - t * t
	var angle: float = wedge.way.angle()
	var half := lerpf(0.30, 0.62, strength)
	var inner := RADIUS + 10.0 * (1.0 - minf(wedge.age / 0.08, 1.0))
	var thick := lerpf(13.0, 30.0, strength)
	const STEPS := 12
	var outer := PackedVector2Array()
	var back := PackedVector2Array()
	for i in STEPS + 1:
		var part := float(i) / STEPS * 2.0 - 1.0
		var way := Vector2.from_angle(angle + part * half)
		# Thick in the middle, with a tip that points at the attacker.
		var thickness := thick * (1.0 - part * part) + (9.0 if i * 2 == STEPS else 0.0)
		outer.append(_middle + way * (inner + thickness + 1.0))
		back.append(_middle + way * inner)
	back.reverse()
	outer.append_array(back)
	draw_colored_polygon(outer, Color(color, (0.72 + 0.28 * strength) * fade))
	outer.append(outer[0])
	draw_polyline(outer, Color(OUTLINE, 0.6 * fade), 2.0, true)
