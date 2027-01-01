class_name WorksCard
extends SkillButton
## One of the works as a wide button: what it is, what its next level brings, and the price.

const SIZE := Vector2(292, 58)
## Where the text begins, and how wide the place for the price is.
const TEXT := 56.0
const PRICE := 62.0

## While it is under construction, this is already the new level.
var level := 0:
	set(value):
		if value != level:
			queue_redraw()
		level = value
var max_level := 4
var saint := GameSim.KILN


static func create_card(kind: int, action_: String) -> WorksCard:
	var card := WorksCard.new()
	card.symbol = Symbol.PICTURE
	card.picture = kind
	card.action = action_
	card.custom_minimum_size = SIZE
	return card


## The new level is there, whether or not the player can pay for the next one.
func _finish() -> void:
	Motion.pulse(self, 0.03)
	flash(Style.WHITE_HEAT)


func _draw() -> void:
	var is_busy := cooldown > 0.0
	var is_ready := not is_disabled and not is_busy
	var area := Rect2(Vector2.ZERO, size)
	var back := Color("33200f") if is_ready else Color("1d1c21")
	var border := Style.WHITE_HEAT if is_ready else Color("4a4745")
	draw_plate(area, back.lightened(0.08) if _hovered else back, border.lightened(0.35) if _hovered else border, 2.0)
	_draw_light(area)

	var ink := INK if is_ready else Color(INK, 0.62)
	draw_set_transform(Vector2(30, 25), 0.0, Vector2.ONE * 0.72)
	_draw_symbol(ink, accent)
	draw_set_transform(Vector2.ZERO)
	_draw_key(Vector2(4, size.y - 20))

	var width := size.x - PRICE - TEXT - 6.0
	var effect := tr("Under construction") if is_busy else tr("Highest level") if level >= max_level or caption == "" else tr(Techs.name_of(saint, picture, level + 1)) if Techs.has_name(level + 1) else tr(Hud.UPGRADES[picture])
	draw_string(Style.BOLD_FONT, Vector2(TEXT, 20), tr(Hud.TIPS[picture]).get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, width, 17, ink)
	draw_string(Style.TEXT_FONT, Vector2(TEXT, 37), effect, HORIZONTAL_ALIGNMENT_LEFT, width, 15, Color(Style.BONE, 0.95 if is_ready else 0.72))
	var step := width / max_level
	for i in max_level:
		var place := Rect2(TEXT + i * step, 45, step - 3.0, 5)
		var is_new := is_busy and i == level - 1
		if Techs.has_name(i + 1):
			# A step of the saint.
			place = place.grow_individual(0, 2, 0, 2)
		draw_rect(place, Style.WHITE_HEAT if i < level and not is_new else Color(1, 1, 1, 0.13))
		if is_new:
			draw_rect(Rect2(place.position, Vector2(place.size.x * (1.0 - cooldown), place.size.y)), Style.EMBER)
	if caption != "":
		var right := size.x - PRICE
		draw_line(Vector2(right, 9), Vector2(right, size.y - 9), Color(Style.BONE, 0.15), 1.0)
		var color := Style.WHITE_HEAT if is_ready else Color(Style.BONE, 0.6)
		draw_ingot(self, Vector2(right + PRICE * 0.5 - 2.0, 18), 0.8, color)
		draw_string(Style.BOLD_FONT, Vector2(right, 46), caption, HORIZONTAL_ALIGNMENT_CENTER, PRICE, 20, color)
