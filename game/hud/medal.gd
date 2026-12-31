class_name Medal
extends Control
## The crest of a commander in the color of its side, or a sign for a bastion, an army or a
## sanctuary. A slain one is burnt out and struck through.

var _who: Dictionary
var _is_slain := false


## `who` comes from `GameSim.kills`.
static func create(who: Dictionary, size_: float, is_slain := false) -> Medal:
	var medal := Medal.new()
	medal.custom_minimum_size = Vector2(size_, size_)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	medal.show_who(who, is_slain)
	return medal


func show_who(who: Dictionary, is_slain := false) -> void:
	_who = who
	_is_slain = is_slain
	queue_redraw()


func _draw() -> void:
	if _who.is_empty():
		return
	var middle := size * 0.5
	var radius := size.x * 0.5 - 1.5
	var color := WorldView.TEAM_COLORS[_who.side]
	draw_circle(middle, radius, color.darkened(0.88 if _is_slain else 0.72), true, -1.0, true)
	draw_set_transform(middle, 0.0, Vector2.ONE * radius / 30.0)
	var ink := Color(0.62, 0.58, 0.60) if _is_slain else color.lightened(0.55)
	match _who.kind:
		"commander":
			var crest: Texture2D = Commanders.of(_who.commander).crest
			var height := 48.0
			var width := height * crest.get_width() / crest.get_height()
			draw_texture_rect(crest, Rect2(-width * 0.5, -height * 0.5, width, height), false, Color(0.72, 0.66, 0.68) if _is_slain else Color.WHITE)
		"bastion":
			# The mask with its horns, as beside the health of the Core.
			draw_colored_polygon([Vector2(-20, -18), Vector2(-9, -9), Vector2(9, -9), Vector2(20, -18), Vector2(15, 9), Vector2(0, 21), Vector2(-15, 9)], ink)
			draw_circle(Vector2(0, 2), 5.5, Style.SOOT if _is_slain else Style.EMBER, true, -1.0, true)
		"army":
			# Three in formation.
			for at: Vector2 in [Vector2(0, -10), Vector2(-11, 8), Vector2(11, 8)]:
				draw_colored_polygon([at + Vector2(-8, -7), at + Vector2(8, -7), at + Vector2(8, 3), at + Vector2(0, 9), at + Vector2(-8, 3)], ink)
				draw_rect(Rect2(at + Vector2(-5, -3), Vector2(10, 2.5)), Style.SOOT)
		"sanctuary":
			draw_colored_polygon([Vector2(0, -21), Vector2(14, 2), Vector2(10, 16), Vector2(0, 21), Vector2(-10, 16), Vector2(-14, 4), Vector2(-7, -4)], ink)
	draw_set_transform(Vector2.ZERO)
	draw_arc(middle, radius, 0.0, TAU, 40, color.darkened(0.45) if _is_slain else color, maxf(2.0, size.x / 18.0), true)
	if _is_slain:
		var way := Vector2(radius, -radius) * 0.72
		var width := maxf(1.8, size.x / 20.0)
		draw_line(middle - way, middle + way, Style.SOOT, width * 2.0, true)
		draw_line(middle - way, middle + way, Style.EMBER, width, true)
