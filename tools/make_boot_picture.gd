extends SceneTree
## Makes game/ui/boot.png, which the engine shows while the game loads:
## godot --headless --path . --script tools/make_boot_picture.gd


func _initialize() -> void:
	var picture := Image.create_empty(int(Splash.BOOT_SIZE.x), int(Splash.BOOT_SIZE.y), false, Image.FORMAT_RGBA8)
	picture.fill(Style.SOOT)
	# Cold iron: the fire starts in the opening.
	var emblem := Forged.EMBLEM[0].get_image()
	emblem.clear_mipmaps()
	emblem.convert(Image.FORMAT_RGBA8)
	emblem.resize(int(Splash.EMBLEM_SIZE), int(Splash.EMBLEM_SIZE), Image.INTERPOLATE_LANCZOS)
	for y in emblem.get_height():
		for x in emblem.get_width():
			emblem.set_pixel(x, y, emblem.get_pixel(x, y) * Color(Splash.COLD, 1.0))
	var middle := Vector2i(Vector2(Splash.BOOT_SIZE.x * 0.5, Splash.BOOT_SIZE.y * Splash.EMBLEM_Y))
	picture.blend_rect(emblem, Rect2i(Vector2i.ZERO, emblem.get_size()), middle - emblem.get_size() / 2)
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png("res://game/ui/boot.png")
	quit()
