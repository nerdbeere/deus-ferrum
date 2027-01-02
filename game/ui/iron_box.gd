class_name IronBox
extends StyleBox
## A plate of burnt iron: the background of everything in the interface. Its corners are cut, one of
## them has burst, and its edge is worn. It is made like the saints, see `docs/identity.md`.

const SURFACE: Texture2D = preload("res://game/ui/iron.webp")
const EMBERS: Texture2D = preload("res://game/ui/iron_embers.webp")
## Pixels of the interface that the texture covers.
const SPAN := 1400.0
## The surface is not white, so the color has to make up for it.
const ASH := 0.80
## The embers are finer.
const EMBER_SPAN := 620.0
## Smaller plates have no burst corner and no texture, because one could not see what it is.
const SMALL := 26.0

## These have the names of `StyleBoxFlat`.
var bg_color := Color.BLACK
var border_color := Color.WHITE
var border_width_left := 0
var border_width_top := 0
var border_width_right := 0
var border_width_bottom := 0
var shadow_color := Color(0, 0, 0, 0.4)
var shadow_size := 0
var expand_margin_left := 0.0
var expand_margin_top := 0.0
var expand_margin_right := 0.0
var expand_margin_bottom := 0.0
## How far the corners are cut.
var cut := 0.0
## How much glows in the cracks at the burst corner, from 0 to 1. It says: chosen, or important.
var heat := 0.0
var ember := Color(1.0, 0.62, 0.34)


func set_border_width_all(width: int) -> void:
	border_width_left = width
	border_width_top = width
	border_width_right = width
	border_width_bottom = width


func _get_draw_rect(rect: Rect2) -> Rect2:
	return _place(rect).grow(shadow_size)


func _place(rect: Rect2) -> Rect2:
	return rect.grow_individual(expand_margin_left, expand_margin_top, expand_margin_right, expand_margin_bottom)


func _draw(item: RID, rect: Rect2) -> void:
	var place := _place(rect)
	if place.size.x < 2.0 or place.size.y < 2.0:
		return
	var is_small := minf(place.size.x, place.size.y) < SMALL
	var points := outline(place, cut)
	if shadow_size > 0:
		for k in 3:
			var grown := outline(place.grow(shadow_size * (k + 1) / 3.0), cut + shadow_size * 0.5)
			RenderingServer.canvas_item_add_polygon(item, grown, [Color(shadow_color, shadow_color.a * 0.4)])
	if bg_color.a > 0.0:
		if is_small:
			RenderingServer.canvas_item_add_polygon(item, points, [bg_color])
		else:
			_draw_surface(item, place, points)
	if heat > 0.0 and not is_small:
		_draw_embers(item, place, points)
	_draw_edge(item, place, points, is_small)


func _draw_surface(item: RID, place: Rect2, points: PackedVector2Array) -> void:
	var span := maxf(SPAN, maxf(place.size.x, place.size.y))
	# No two plates next to each other are the same.
	var start := _somewhere(item, place.size / span)
	var where := PackedVector2Array()
	var colors := PackedColorArray()
	var bright := Color(bg_color.r / ASH, bg_color.g / ASH, bg_color.b / ASH, bg_color.a)
	for point in points:
		where.append(start + (point - place.position) / span)
		# The light comes from above.
		var down := (point.y - place.position.y) / place.size.y
		colors.append(Color(bright * lerpf(1.10, 0.84, down), bg_color.a))
	RenderingServer.canvas_item_add_polygon(item, points, colors, where, SURFACE.get_rid())


## It glows at the burst corner below on the left, and fades away from there.
func _draw_embers(item: RID, place: Rect2, points: PackedVector2Array) -> void:
	var source := Vector2(place.position.x, place.end.y)
	var reach := Vector2(minf(place.size.x, 320.0), minf(place.size.y, 210.0))
	var start := _somewhere(item, reach / EMBER_SPAN)
	var corner: PackedVector2Array = [source, source - Vector2(0, reach.y), source + Vector2(reach.x, 0)]
	for part in Geometry2D.intersect_polygons(points, corner):
		var where := PackedVector2Array()
		var colors := PackedColorArray()
		for point in part:
			var away := ((point - source).abs() / reach)
			where.append(start + (point - source + Vector2(0, reach.y)) / EMBER_SPAN)
			colors.append(Color(ember, ember.a * heat * clampf(1.0 - away.x - away.y, 0.0, 1.0)))
		RenderingServer.canvas_item_add_polygon(item, part, colors, where, EMBERS.get_rid())
		# The glow itself, without cracks.
		for i in colors.size():
			colors[i].a *= 0.20
		RenderingServer.canvas_item_add_polygon(item, part, colors)


func _draw_edge(item: RID, place: Rect2, points: PackedVector2Array, is_small: bool) -> void:
	var width := maxi(maxi(border_width_left, border_width_right), maxi(border_width_top, border_width_bottom))
	var thin := mini(mini(border_width_left, border_width_right), mini(border_width_top, border_width_bottom))
	if width == 0 or border_color.a <= 0.0:
		return
	if thin > 0:
		var line := PackedVector2Array()
		var colors := PackedColorArray()
		for i in points.size():
			var from := points[i]
			var to := points[(i + 1) % points.size()]
			# Long edges are worn here and there.
			var count := 1 if is_small else clampi(int(from.distance_to(to) / 46.0), 1, 14)
			for k in count:
				line.append(from.lerp(to, float(k) / count))
				var worn := 1.0 if is_small or k == 0 else 0.62 + 0.38 * _chance(i * 17 + k)
				colors.append(Color(border_color * worn, border_color.a))
		line.append(line[0])
		colors.append(colors[0])
		RenderingServer.canvas_item_add_polyline(item, line, colors, thin, true)
	if not is_small:
		# Light on the upper edge.
		var high := place.position.y + thin + 0.5
		RenderingServer.canvas_item_add_line(item, Vector2(place.position.x + cut + 2, high), Vector2(place.end.x - cut - 2, high), Color(1, 0.9, 0.8, 0.07), 1.0)
	# One thick side.
	var inset := cut * 0.6
	if border_width_left > thin:
		_bar(item, Rect2(place.position + Vector2(0, inset), Vector2(border_width_left, place.size.y - inset * 2.0)))
	if border_width_top > thin:
		_bar(item, Rect2(place.position + Vector2(inset, 0), Vector2(place.size.x - inset * 2.0, border_width_top)))
	if border_width_bottom > thin:
		_bar(item, Rect2(Vector2(place.position.x + inset, place.end.y - border_width_bottom), Vector2(place.size.x - inset * 2.0, border_width_bottom)))


func _bar(item: RID, bar: Rect2) -> void:
	RenderingServer.canvas_item_add_rect(item, bar, border_color)


## Cut corners, and a burst one below on the left.
static func outline(place: Rect2, cut_: float) -> PackedVector2Array:
	var a := place.position
	var b := place.end
	var c := minf(cut_, minf(place.size.x, place.size.y) * 0.4)
	if c < 0.5:
		return [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	var points: PackedVector2Array = [
		Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y),
	]
	if minf(place.size.x, place.size.y) < SMALL or c < 3.0:
		points.append_array([Vector2(a.x + c, b.y), Vector2(a.x, b.y - c)])
	else:
		# In shares of the cut, from below to the left.
		var d := minf(c, place.size.y * 0.14)
		for point: Vector2 in [Vector2(2.7, 0), Vector2(2.1, 0.35), Vector2(1.25, 0.3), Vector2(0.95, 0.95), Vector2(0.3, 1.25), Vector2(0.42, 2.0), Vector2(0, 2.7)]:
			points.append(Vector2(a.x + point.x * d, b.y - point.y * d))
	points.append(Vector2(a.x, a.y + c))
	return points


## Where in the texture a plate starts that needs this share of it.
static func _somewhere(item: RID, share: Vector2) -> Vector2:
	var number := item.get_id() % 9973
	return Vector2(_chance(number), _chance(number + 31)) * (Vector2.ONE - share).max(Vector2.ZERO)


static func _chance(number: int) -> float:
	return fposmod(sin(number * 12.9898 + 4.1) * 43758.5453, 1.0)
