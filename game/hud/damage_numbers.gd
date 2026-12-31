class_name DamageNumbers
extends Control
## The damage that the own commander does, as numbers that jump out of the victim.

const SECONDS := 0.75
## Hits of the same ability within this time become one number that grows.
const MERGE := 0.35
const MOST := 40
const SIZE := 26
## A hit with this much damage has a number of the usual size.
const USUAL := 300.0
const ATTACK_COLOR := Color(1.0, 0.93, 0.80)
const ABILITY_COLOR := Color(1.0, 0.70, 0.30)
const OUTLINE := Color(0.05, 0.02, 0.01, 0.9)

var _numbers: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## See `GameSim.hits`.
func add(hits: PackedFloat32Array) -> void:
	for i in range(0, hits.size(), 6):
		var unit := int(hits[i])
		var place := Vector3(hits[i + 1], hits[i + 2], hits[i + 3])
		var is_attack := hits[i + 5] > 0.5
		if not is_attack and _merge(unit, place, hits[i + 4]):
			continue
		if _numbers.size() >= MOST:
			_numbers.pop_front()
		_numbers.append({
			"unit": unit, "place": place, "amount": hits[i + 4], "is_attack": is_attack,
			"age": 0.0, "side": randf_range(-1.0, 1.0),
		})


func _merge(unit: int, place: Vector3, amount: float) -> bool:
	for number in _numbers:
		if number.unit == unit and not number.is_attack and number.age < MERGE:
			number.amount += amount
			number.place = place
			number.age = minf(number.age, 0.08)
			return true
	return false


func update(camera: Camera3D, delta: float) -> void:
	if _numbers.is_empty():
		return
	for number in _numbers:
		number.age += delta
		number.at = camera.unproject_position(number.place) if not camera.is_position_behind(number.place) else Vector2.INF
	_numbers = _numbers.filter(func(number: Dictionary) -> bool: return number.age < SECONDS)
	queue_redraw()


func _draw() -> void:
	for number in _numbers:
		var at: Vector2 = number.get("at", Vector2.INF)
		if at == Vector2.INF:
			continue
		var t: float = number.age / SECONDS
		# Large at first, then at once its real size. It flies in a small arc.
		var weight := clampf(sqrt(number.amount / USUAL), 0.75, 1.7)
		var pop := 1.0 + 0.7 * maxf(1.0 - number.age / 0.09, 0.0)
		var font_size := roundi(SIZE * weight * pop)
		var text := str(roundi(number.amount))
		var width := Style.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		at += Vector2(number.side * 34.0 * t - width / 2.0, -14.0 - 46.0 * t * (1.6 - t))
		var fade := 1.0 - smoothstep(0.6, 1.0, t)
		var color := ATTACK_COLOR if number.is_attack else ABILITY_COLOR
		draw_string_outline(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(OUTLINE, OUTLINE.a * fade))
		draw_string(Style.BOLD_FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, fade))
