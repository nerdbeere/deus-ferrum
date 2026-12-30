extends SceneTree
## Makes game/ui/boot.png, which the engine shows while the game loads:
## godot --headless --path . --script tools/make_boot_picture.gd


func _initialize() -> void:
	var picture := Image.create_empty(int(Splash.BOOT_SIZE.x), int(Splash.BOOT_SIZE.y), false, Image.FORMAT_RGBA8)
	picture.fill(Style.SOOT)
	var emblem := Image.new()
	var source := FileAccess.get_file_as_string("res://game/ui/emblem.svg")
	emblem.load_svg_from_string(source, Splash.EMBLEM_SIZE / 512.0)
	emblem.convert(Image.FORMAT_RGBA8)
	for y in emblem.get_height():
		for x in emblem.get_width():
			emblem.set_pixel(x, y, emblem.get_pixel(x, y) * Color(Splash.COLD, 1.0))
	var middle := Vector2i(Vector2(Splash.BOOT_SIZE.x * 0.5, Splash.BOOT_SIZE.y * Splash.EMBLEM_Y))
	picture.blend_rect(emblem, Rect2i(Vector2i.ZERO, emblem.get_size()), middle - emblem.get_size() / 2)
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png("res://game/ui/boot.png")
	quit()
