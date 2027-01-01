class_name StatusSigns
extends Control
## Says what holds or weakens a commander, above its head. For the own commander, a bar shows
## how long it lasts.

## By `Condition` in `view.rs`: text and color.
const SIGNS := {
	3: ["Weakened", Color(1.0, 0.36, 0.20)],
	4: ["Slowed", Color(0.45, 0.78, 1.0)],
	5: ["Rooted", Color(0.45, 1.0, 0.55)],
	6: ["Stunned", Color(1.0, 0.85, 0.30)],
	7: ["Infested", Color(1.0, 0.66, 0.16)],
}
const OUTLINE := Color(0.03, 0.02, 0.02, 0.95)
const POP := 0.18

## By the id of the unit: `condition`, `since` and `longest`.
var _shown := {}
var _signs: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## See `GameSim.conditions`.
func update(signs: Array, camera: Camera3D, delta: float) -> void:
	if signs.is_empty() and _signs.is_empty():
		return
	_signs.clear()
	var still := {}
	for sign_: Dictionary in signs:
		if sign_.condition not in SIGNS or camera.is_position_behind(sign_.position):
			continue
		var known: Dictionary = _shown.get(sign_.id, {})
		if known.get("condition", -1) != sign_.condition:
			known = { "condition": sign_.condition, "since": 0.0, "longest": 0.01 }
		known.since += delta
		# It can become longer meanwhile.
		known.longest = maxf(known.longest, sign_.seconds)
		still[sign_.id] = known
		sign_.at = camera.unproject_position(sign_.position + Vector3(0, 8.4, 0)) - Vector2(0, 24)
		_signs.append(sign_)
	_shown = still
	queue_redraw()


func _draw() -> void:
	for sign_ in _signs:
		var known: Dictionary = _shown[sign_.id]
		var entry: Array = SIGNS[sign_.condition]
		var text := tr(entry[0]).to_upper()
		var font_size := 26 if sign_.is_own else 20
		var width := Style.BOLD_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var pop := 1.0 + 0.7 * pow(maxf(1.0 - known.since / POP, 0.0), 2.0)
		draw_set_transform(sign_.at, 0.0, Vector2.ONE * pop)
		draw_string_outline(Style.BOLD_FONT, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, OUTLINE)
		draw_string(Style.BOLD_FONT, Vector2(-width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, entry[1])
		if sign_.is_own and sign_.seconds > 0.0:
			var bar := Rect2(-44, 6, 88, 6)
			draw_rect(bar.grow(2.0), OUTLINE)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(sign_.seconds / known.longest, 0.0, 1.0), bar.size.y)), entry[1])
	draw_set_transform(Vector2.ZERO)
