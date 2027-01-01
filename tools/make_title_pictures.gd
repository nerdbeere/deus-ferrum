extends "res://tools/make_intro_pictures.gd"
## Takes the title pictures from the game's own models, with Kiln in the middle:
##   godot --path . --script tools/make_title_pictures.gd
## `brand/key-art.png` is for the README, and `site/images/share.jpg` is what other websites
## show for a link to ours.


func _run() -> void:
	_start()
	_title()
	for i in 6:
		await process_frame
	var picture := _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	_write_name(picture)
	var art: Image = picture.duplicate()
	art.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	art.save_png("res://brand/key-art.png")
	# Wider, so it loses a little sky.
	var height := roundi(SIZE.x * 630.0 / 1200.0)
	var share := picture.get_region(Rect2i(0, SIZE.y - height, SIZE.x, height))
	share.resize(1200, 630, Image.INTERPOLATE_LANCZOS)
	share.save_jpg("res://site/images/share.jpg", 0.9)
	quit()


## The saints before the burning halo, and their host behind them. Below them is the name.
func _title() -> void:
	_look(Vector3(0, 3.2, 34), Vector3(0, 3.1, 0), 43.5)
	_sky(Color("7a1f08"), Color("070506"), Vector3(0, 22, -200), 150)
	_glow(Vector3(0, 30, -120), 84, Color(1.0, 0.32, 0.05), 0.95)
	_disc(Vector3(0, 27, -100), 21, Color(1.0, 0.68, 0.3))
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 21.5, -76)), 23, Color(0.10, 0.06, 0.035), 0.0)
	_spires()
	_ground(Color(0.075, 0.055, 0.055))
	_light(Vector3(-12, 165, 0), Color(1.0, 0.38, 0.1), 3.4)
	_light(Vector3(-32, 28, 0), Color(0.95, 0.7, 0.62), 1.15)
	_crowd(GameSim.BOT, 0.8, 44, 24, 3.0, Vector2(0, -10), -90)
	for x: float in [-36.0, -19.0, 19.0, 36.0]:
		_unit(GameSim.COLOSSUS, Vector3(x, 0, -26), -90 + x * 0.4, 2.1)
	_unit(GameSim.KILN, Vector3(0, 0, 6), -82, 1.75)
	_unit(GameSim.PARAGON, Vector3(-8.0, 0, 1.2), -76, 1.42)
	_unit(GameSim.SHRIKE, Vector3(8.0, 0, 1.4), -106, 1.5)
	_unit(GameSim.BARROW, Vector3(-15.2, 0, 0.2), -66, 1.5)
	_unit(GameSim.TEMPEST, Vector3(14.0, 0, -0.6), -110, 1.5)
	_unit(GameSim.BROOD, Vector3(-23.0, 0, -3), -58, 1.4)
	_unit(GameSim.TOLL, Vector3(20.8, 0, -3), -118, 1.4)
	_sparks(Vector3(0, 9, 0), Vector3(28, 9, 10), 130, 0.55)


## It gets dark towards the lower edge, and there the name glows.
func _write_name(picture: Image) -> void:
	var width := roundi(SIZE.x * 0.56)
	var layers: Array[Image] = []
	for texture in Forged.NAME:
		var layer := texture.get_image()
		layer.clear_mipmaps()
		layer.convert(Image.FORMAT_RGBA8)
		layer.resize(width, roundi(width * float(layer.get_height()) / layer.get_width()), Image.INTERPOLATE_LANCZOS)
		layers.append(layer)
	var size := layers[0].get_size()
	var corner := Vector2i((SIZE.x - size.x) / 2, roundi(SIZE.y * 0.955) - size.y)
	for y in SIZE.y:
		var light := 1.0 - 0.96 * smoothstep(0.68, 0.84, y / float(SIZE.y))
		for x in SIZE.x:
			var color := picture.get_pixel(x, y).lerp(Style.SOOT, 1.0 - light)
			# A little noise hides the steps in the dark gradients.
			color += Color(1, 1, 1) * (_random.randf() - 0.5) * 0.012
			var at := Vector2i(x, y) - corner
			if Rect2i(Vector2i.ZERO, size).has_point(at):
				var iron := layers[0].get_pixelv(at)
				var ember := layers[1].get_pixelv(at)
				color = color.lerp(iron, iron.a) + ember * ember.a * 1.1
			picture.set_pixel(x, y, Color(color.clamp(), 1.0))
