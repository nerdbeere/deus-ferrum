class_name WorksCard
extends SkillButton
## One of the works as a wide button: what it is, what its next level brings, and the price.

const SIZE := Vector2(286, 54)

var title := ""
var effect := ""
var max_level := 6
## Whether the next level is on its way.
var is_busy := false


static func create_card(kind: int, action_: String) -> WorksCard:
	var card := WorksCard.new()
	card.symbol = Symbol.PICTURE
	card.picture = kind
	card.action = action_
	card.custom_minimum_size = SIZE
	card.level = 0
	return card


func _draw() -> void:
	var is_ready := not is_disabled and not is_busy
	var area := Rect2(Vector2.ZERO, size)
	var back := Color("33200f") if is_ready else Color("1d1c21")
	draw_plate(area, back.lightened(0.08) if _hovered else back, Style.WHITE_HEAT if is_ready else Color(Style.BONE, 0.22), 2.0 if is_ready else 1.0)
	if is_busy:
		# The level that is being built, from left to right.
		draw_rect(Rect2(2, size.y - 5, (size.x - 4) * (1.0 - cooldown), 3), Style.EMBER)

	var ink := INK if is_ready else Color(INK, 0.6)
	draw_set_transform(Vector2(28, 25), 0.0, Vector2.ONE * 0.64)
	_draw_symbol(ink, accent)
	draw_set_transform(Vector2.ZERO)
	_draw_key(Vector2(4, size.y - 19))

	var right := size.x - 62.0
	draw_string(Style.BOLD_FONT, Vector2(54, 19), title, HORIZONTAL_ALIGNMENT_LEFT, right - 58, 16, ink)
	for i in max_level:
		var step := Rect2(54 + i * 14, 25, 11, 5)
		draw_rect(step, Style.WHITE_HEAT if i < level else Color(1, 1, 1, 0.13))
	draw_string(Style.TEXT_FONT, Vector2(54, 46), effect, HORIZONTAL_ALIGNMENT_LEFT, right - 58, 14, Color(Style.BONE, 0.95 if is_ready else 0.75))
	if caption != "":
		draw_line(Vector2(right, 8), Vector2(right, size.y - 8), Color(Style.BONE, 0.15), 1.0)
		var color := Style.WHITE_HEAT if is_ready else Color(Style.BONE, 0.6)
		draw_ingot(self, Vector2(right + 31, 16), 0.8, color)
		draw_string(Style.BOLD_FONT, Vector2(right, 43), caption, HORIZONTAL_ALIGNMENT_CENTER, 62, 19, color)
