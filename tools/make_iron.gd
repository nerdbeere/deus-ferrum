extends SceneTree
## Makes the iron of the interface and of the website, from the patterns of the crust:
##   godot --headless --path . --script tools/make_iron.gd
## `iron.webp` is the surface. It is multiplied with a color, so it is mostly bright.
## `iron_embers.webp` is what glows in its cracks. See `game/ui/iron_box.gd`.

const SIZE := 1024
const ASH := 0.80


func _initialize() -> void:
	var plates := _pattern(GameSim.plates_data())
	var clouds := _pattern(GameSim.clouds_data())
	var iron := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var embers := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var at := Vector2(x, y) / SIZE
			var wide := _read(clouds, at)
			var fine := _read(clouds, at * 4.0)
			# The cracks are not straight.
			var plate := _read(plates, at * 0.25 + Vector2(wide.r - 0.5, wide.g - 0.5) * 0.02 + Vector2(0.31, 0.12))
			var crack := 1.0 - smoothstep(0.010, 0.055, plate.r)
			var around := 1.0 - smoothstep(0.0, 0.45, plate.r)
			# Only some of them are open.
			var is_open := smoothstep(0.42, 0.58, wide.b)
			var tone := ASH + (wide.r - 0.5) * 0.34 + (fine.g - 0.5) * 0.20 + (plate.g - 0.5) * 0.10
			# Strokes of the file, all in one direction.
			tone += (_read(clouds, Vector2(at.x * 1.0 + at.y * 0.6, at.y * 17.0)).a - 0.5) * 0.10
			tone *= 1.0 - 0.42 * crack * lerpf(0.35, 1.0, is_open) - 0.10 * around
			var warm := 0.03 * (fine.r - 0.3)
			iron.set_pixel(x, y, Color(clampf(tone + warm, 0, 1), clampf(tone, 0, 1), clampf(tone - warm, 0, 1)))
			# The embers branch into finer cracks.
			var shard := _read(plates, at * 0.72 + Vector2(fine.r - 0.5, fine.g - 0.5) * 0.012 + Vector2(0.57, 0.23)).r
			var twig := 1.0 - smoothstep(0.012, 0.075, shard)
			var line := maxf(crack, twig * smoothstep(0.34, 0.60, fine.a + wide.g - 0.5))
			var glow := maxf(pow(around, 5.0), pow(1.0 - smoothstep(0.0, 0.34, shard), 3.0) * 0.7)
			var heat := line * lerpf(0.6, 1.0, fine.r) + 0.28 * glow
			embers.set_pixel(x, y, Color(1, lerpf(0.40, 0.84, line * line), lerpf(0.08, 0.42, line * line), clampf(heat, 0, 1)))
	iron.save_webp("res://game/ui/iron.webp", true, 0.86)
	embers.save_webp("res://game/ui/iron_embers.webp", true, 0.86)
	iron.save_webp("res://site/images/iron.webp", true, 0.72)
	embers.resize(SIZE / 2, SIZE / 2, Image.INTERPOLATE_LANCZOS)
	embers.save_webp("res://site/images/iron_embers.webp", true, 0.7)
	quit()


func _pattern(bytes: PackedByteArray) -> Image:
	var side := int(sqrt(bytes.size() / 4.0))
	return Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, bytes)


## Both patterns repeat.
func _read(image: Image, at: Vector2) -> Color:
	var side := image.get_width()
	var p := Vector2(fposmod(at.x, 1.0), fposmod(at.y, 1.0)) * side
	var a := Vector2i(p)
	var f := p - Vector2(a)
	var b := Vector2i((a.x + 1) % side, (a.y + 1) % side)
	var upper := image.get_pixel(a.x, a.y).lerp(image.get_pixel(b.x, a.y), f.x)
	var lower := image.get_pixel(a.x, b.y).lerp(image.get_pixel(b.x, b.y), f.x)
	return upper.lerp(lower, f.y)
