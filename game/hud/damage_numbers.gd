class_name DamageNumbers
extends Control
## The damage that the own commander does, as numbers that jump out of the victim.

const SECONDS := 0.75
## Hits of the same ability within this time become one number that grows.
const MERGE := 0.35
## With this many numbers, hits so close to each other (in meters) share one. Its number is the
## damage to all of them.
const CROWD := 8
const NEAR := 5.0
## A number grows for this long. Then the next hits start a new one.
const GROWS := 1.0
const MOST := 24
const SIZE := 26
## A hit with this much damage has a number of the usual size.
const USUAL := 300.0
const LARGE := 1.4
const POP := 0.1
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
		var number := _find(unit, place, hits[i + 4], is_attack)
		if number.is_empty():
			if _numbers.size() >= MOST:
				_numbers.pop_front()
			# Attacks fly to the sides and abilities up, so that they do not cover each other.
			var side := randf_range(0.6, 1.0) * (1 if randf() < 0.5 else -1) if is_attack else randf_range(-0.3, 0.3)
			number = { "unit": unit, "amount": 0.0, "is_attack": is_attack, "age": 0.0, "seconds": 0.0, "side": side, "at": Vector2.INF, "is_shared": false }
			_numbers.append(number)
		number.is_shared = number.is_shared or number.unit != unit
		number.place = place
		number.age = minf(number.age, 0.05)
		number.amount += hits[i + 4]
		number.text = str(roundi(number.amount))
		# Many small hits are not a large one.
		number.weight = minf(_weight(number.amount), LARGE - 0.1 if number.is_shared else 2.1)


static func _weight(amount: float) -> float:
	return maxf(0.62 + 0.4 * sqrt(amount / USUAL), 0.8)


## A number that this hit adds to, or an empty one. Large hits do not share.
func _find(unit: int, place: Vector3, amount: float, is_attack: bool) -> Dictionary:
	var can_share := _numbers.size() >= CROWD and _weight(amount) < LARGE
	for number in _numbers:
		if number.is_attack != is_attack or number.age >= MERGE or number.seconds >= GROWS:
			continue
		if number.unit == unit and not is_attack or can_share and number.weight < LARGE and place.distance_squared_to(number.place) < NEAR * NEAR:
			return number
	return {}


func update(camera: Camera3D, delta: float) -> void:
	if _numbers.is_empty():
		return
	for number in _numbers:
		number.seconds += delta
		# A large hit stays longer.
		number.age += delta / maxf(number.weight * 0.85, 1.0)
		number.at = camera.unproject_position(number.place) if not camera.is_position_behind(number.place) else Vector2.INF
	_numbers = _numbers.filter(func(number: Dictionary) -> bool: return number.age < SECONDS)
	queue_redraw()


func _draw() -> void:
	# Large ones are in front.
	for number in _numbers:
		if number.weight < LARGE:
			_draw_number(number)
	for number in _numbers:
		if number.weight >= LARGE:
			_draw_number(number)


func _draw_number(number: Dictionary) -> void:
	if number.at == Vector2.INF:
		return
	var t: float = number.age / SECONDS
	# Only even sizes, because the font keeps the letters of each size.
	var font_size := roundi(SIZE * number.weight * 0.5) * 2
	var width := Style.BOLD_FONT.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Large at first, then at once its real size. It flies in a small arc.
	var pop: float = 1.0 + (1.0 if number.weight >= LARGE else 0.6) * maxf(1.0 - number.age / POP, 0.0)
	var at: Vector2 = number.at + Vector2(number.side * (44.0 + 36.0 * sqrt(t)), -14.0 - 46.0 * t * (1.6 - t))
	draw_set_transform(at, 0.0, Vector2.ONE * pop)
	var fade := 1.0 - smoothstep(0.6, 1.0, t)
	var color := ATTACK_COLOR if number.is_attack else ABILITY_COLOR
	# White-hot when it strikes.
	color = color.lerp(Color.WHITE, maxf(1.0 - number.age / 0.15, 0.0))
	var from := Vector2(-width / 2.0, font_size * 0.3)
	draw_string_outline(Style.BOLD_FONT, from, number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8 if number.weight < LARGE else 12, Color(OUTLINE, OUTLINE.a * fade))
	draw_string(Style.BOLD_FONT, from, number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, fade))
