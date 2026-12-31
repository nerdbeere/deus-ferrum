extends "res://tools/make_intro_pictures.gd"
## Takes the layers of the moving pictures on the website, from the game's own models:
##   godot --path . --script tools/make_website_pictures.gd
## Every layer is transparent, and all layers of a scene have the same camera. So they fit
## together when `site/site.js` moves them. `site/style.css` paints sky and sun. The layers
## go to `site/images/layers`, and the portraits of the commanders to `site/images`.

const FOLDER := "res://site/images/layers"
const WIDTH := 2048
const PORTRAITS := {
	GameSim.KILN: "kiln",
	GameSim.BARROW: "barrow",
	GameSim.SHRIKE: "shrike",
	GameSim.PARAGON: "paragon",
	GameSim.TEMPEST: "tempest",
	GameSim.TOLL: "toll",
	GameSim.BROOD: "brood",
}


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var layers: Array[Callable] = [
		_ring, _broken_ring, _towers, _dead_towers, _blades, _host, _saints,
		_faithful, _fallen, _keeper, _hunter, _army, _leaders, _risen,
	]
	for layer in layers:
		_start()
		_view.transparent_bg = true
		_env.background_mode = Environment.BG_CLEAR_COLOR
		layer.call()
		for i in 6:
			await process_frame
		var picture := _view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		if layer in [_ring, _broken_ring]:
			picture = picture.get_region(Rect2i((SIZE.x - SIZE.y) / 2, 0, SIZE.y, SIZE.y))
			picture.resize(1200, 1200, Image.INTERPOLATE_LANCZOS)
		else:
			picture.resize(WIDTH, WIDTH * SIZE.y / SIZE.x, Image.INTERPOLATE_LANCZOS)
		var name := layer.get_method().trim_prefix("_")
		picture.save_webp("%s/%s.webp" % [FOLDER, name], true, 0.82)
		_view.queue_free()
		await process_frame
	for kind: int in PORTRAITS:
		_start()
		_view.transparent_bg = true
		_env.background_mode = Environment.BG_CLEAR_COLOR
		_portrait(kind)
		for i in 6:
			await process_frame
		var picture := _view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture = picture.get_region(picture.get_used_rect().grow(4).intersection(Rect2i(Vector2i.ZERO, SIZE)))
		picture.resize(roundi(900.0 * picture.get_width() / picture.get_height()), 900, Image.INTERPOLATE_LANCZOS)
		picture.save_webp("res://site/images/%s.webp" % PORTRAITS[kind], true, 0.86)
		_view.queue_free()
		await process_frame
	quit()


## From the front and a little above, with the fire behind.
func _portrait(kind: int) -> void:
	var box := UnitLook.mesh(kind).get_aabb()
	var middle := box.get_center()
	_look(middle + Vector3(9.4, 2.9, 6.0).normalized() * box.size.length() * 2.6, middle, 24)
	_env.ambient_light_energy = 0.5
	_light(Vector3(-34, 40, 0), Color(1.0, 0.9, 0.8), 1.35)
	_light(Vector3(-14, 215, 0), Color(1.0, 0.42, 0.12), 3.2)
	_light(Vector3(-8, 100, 0), Color(1.0, 0.36, 0.1), 1.2)
	_unit(kind, Vector3.ZERO, 0, 1.0)


# ----------------------------------------------------------------------------- halos


## Alone and in the middle, so that the website can turn it.
func _ring() -> void:
	_look(Vector3(0, 0, 40), Vector3.ZERO, 46)
	_light(Vector3(-14, 165, 0), Color(1.0, 0.46, 0.14), 4.0)
	_light(Vector3(-30, 32, 0), Color(1.0, 0.72, 0.6), 1.0)
	_halo(Transform3D(Basis.IDENTITY, Vector3.ZERO), 9.6, Color(0.55, 0.32, 0.1), 0.2)


func _broken_ring() -> void:
	_look(Vector3(0, 0, 40), Vector3.ZERO, 46)
	_light(Vector3(-20, 162, 0), Color(0.55, 0.63, 0.85), 2.6)
	_light(Vector3(-40, 25, 0), Color(0.5, 0.56, 0.75), 0.8)
	_halo(Transform3D(Basis.IDENTITY, Vector3.ZERO), 9.6, Color(0.16, 0.15, 0.16), 0.0, 0.2)


# ------------------------------------------------------------------------- landscapes


func _far_look() -> void:
	_look(Vector3(0, 5.2, 26), Vector3(0, 19, -60), 46)


func _towers() -> void:
	_far_look()
	_light(Vector3(-13, 180, 0), Color(1.0, 0.45, 0.15), 3.4)
	_light(Vector3(-20, 60, 0), Color(1.0, 0.35, 0.12), 0.9)
	_spires()


func _dead_towers() -> void:
	_far_look()
	_light(Vector3(-20, 162, 0), Color(0.55, 0.63, 0.85), 2.6)
	_light(Vector3(-40, 25, 0), Color(0.5, 0.56, 0.75), 0.5)
	_spires(false)


## Slag glass close to the camera, black against the fire. It stays free in the middle.
func _blades() -> void:
	_look(Vector3(0, 4, 20), Vector3(0, 4, 0), 46)
	_light(Vector3(-14, 165, 0), Color(1.0, 0.42, 0.12), 2.2)
	_light(Vector3(-40, 30, 0), Color(0.5, 0.45, 0.6), 0.35)
	var glass := LowPoly.new()
	for i in 90:
		var side := 1.0 if i % 2 == 0 else -1.0
		var away := _random.randf()
		var x := side * lerpf(7.0, 17.5, away)
		var height := lerpf(1.2, 8.2, away * away) * _random.randf_range(0.6, 1.25)
		var width := _random.randf_range(0.55, 1.15)
		var place := LowPoly.at(Vector3(x, -5.2, _random.randf_range(-2.0, 3.0)), Vector3(_random.randf_range(-8, 8), _random.randf_range(0, 72), side * _random.randf_range(-22, 4)))
		glass.prism(place, 5, width, width * 0.8, height * 0.6 + 1.0)
		glass.prism(place * Transform3D(Basis.IDENTITY, Vector3(0, height * 0.6 + 1.0, 0)), 5, width * 0.8, 0.0, height * 0.5)
	_mesh_at(glass.commit(), Transform3D.IDENTITY, _matte(Color(0.10, 0.09, 0.105)))


# ------------------------------------------------------------------------- home page


## The feet are above the middle of the lower half: below them is the name of the game.
func _home_look() -> void:
	_look(Vector3(0, 3.6, 34), Vector3(0, 2.0, 0), 44)


func _host() -> void:
	_home_look()
	_fire_light()
	_ground(Color(0.075, 0.055, 0.055))
	_crowd(GameSim.BOT, 0.8, 44, 24, 3.0, Vector2(0, -8), -90)
	for x: float in [-34.0, -15.0, 15.0, 34.0]:
		_unit(GameSim.COLOSSUS, Vector3(x, 0, -24), -90 + x * 0.4, 2.1)


func _saints() -> void:
	_home_look()
	_fire_light()
	_unit(GameSim.PARAGON, Vector3(0, 0, 4), -90, 1.42)
	_unit(GameSim.KILN, Vector3(-6.6, 0, 1.6), -78, 1.5)
	_unit(GameSim.SHRIKE, Vector3(6.4, 0, 1.6), -104, 1.5)
	_unit(GameSim.BARROW, Vector3(-14.4, 0, 0.4), -66, 1.5)
	_unit(GameSim.TEMPEST, Vector3(12.6, 0, -0.6), -108, 1.5)
	_unit(GameSim.BROOD, Vector3(-22.5, 0, -3), -58, 1.5)
	_unit(GameSim.TOLL, Vector3(19.4, 0, -3), -116, 1.5)


func _fire_light() -> void:
	_light(Vector3(-12, 165, 0), Color(1.0, 0.38, 0.1), 3.4)
	_light(Vector3(-32, 28, 0), Color(0.95, 0.7, 0.62), 0.95)


## The last picture: one stands up again.
func _risen() -> void:
	_look(Vector3(0, 1.3, 15.0), Vector3(0, 5.5, 0), 48)
	_light(Vector3(-14, 165, 0), Color(1.0, 0.46, 0.14), 4.0)
	_light(Vector3(-30, 32, 0), Color(1.0, 0.72, 0.6), 1.0)
	_ground(Color(0.09, 0.06, 0.055))
	_unit(GameSim.KILN, Vector3(0, 0, 1), -82, 1.15)


# ------------------------------------------------------------------------- page of the lore


func _faithful() -> void:
	_far_look()
	_light(Vector3(-13, 180, 0), Color(1.0, 0.45, 0.15), 3.4)
	_ground(Color(0.11, 0.075, 0.07))
	_crowd(GameSim.BOT, 0.0, 30, 24, 3.4, Vector2(0, 14), 90)
	_unit(GameSim.COLOSSUS, Vector3(-27, 0, -22), 90, 1.25)
	_unit(GameSim.COLOSSUS, Vector3(27, 0, -22), 90, 1.25)


func _fallen() -> void:
	_far_look()
	_light(Vector3(-20, 162, 0), Color(0.55, 0.63, 0.85), 2.6)
	_light(Vector3(-40, 25, 0), Color(0.5, 0.56, 0.75), 0.5)
	_ground(Color(0.05, 0.05, 0.058))
	for i in 150:
		var place := Vector3(_random.randf_range(-40, 40), 0.4, _random.randf_range(-66, 15))
		var turned := Basis.from_euler(Vector3(_random.randf_range(-0.4, 0.4), _random.randf_range(0, TAU), _random.randf_range(1.1, 1.8)))
		_mesh_at(UnitMeshes.build(GameSim.BOT), Transform3D(turned, place), _dark())
	for side: float in [-1.0, 1.0]:
		var turned := Basis.from_euler(Vector3(0.25, 0.6 * side, 1.25 * side)).scaled(Vector3.ONE * 1.25)
		_mesh_at(UnitMeshes.build(GameSim.COLOSSUS), Transform3D(turned, Vector3(25 * side, 2.2, -20)), _dark())


## Two saints and the last ember between them, which the website paints.
func _keeper() -> void:
	_ember_look()
	_unit(GameSim.KILN, Vector3(-5.4, 0, 0.0), -30, 1.0)


func _hunter() -> void:
	_ember_look()
	_unit(GameSim.SHRIKE, Vector3(5.2, 0, 0.2), -150, 1.0)


func _ember_look() -> void:
	_look(Vector3(0, 5.6, 15.5), Vector3(0, 4.8, 0), 40)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 5.2, 3.6)
	fire.light_color = Color(1.0, 0.46, 0.15)
	fire.light_energy = 6.5
	fire.omni_range = 12.0
	_view.add_child(fire)
	_light(Vector3(-25, 200, 0), Color(0.4, 0.46, 0.7), 0.4)


func _army() -> void:
	_look(Vector3(0, 3.4, 21), Vector3(0, 9.4, -20), 46)
	_fire_light()
	_ground(Color(0.075, 0.055, 0.055))
	_crowd(GameSim.TANK, 0.0, 13, 3, 6.4, Vector2(0, -5), -90)
	_crowd(GameSim.BOT, 0.8, 34, 16, 3.2, Vector2(0, -25), -90)
	_unit(GameSim.COLOSSUS, Vector3(-21, 0, -20), -82, 1.35)
	_unit(GameSim.COLOSSUS, Vector3(21, 0, -20), -98, 1.35)


func _leaders() -> void:
	_look(Vector3(0, 3.4, 21), Vector3(0, 9.4, -20), 46)
	_fire_light()
	_unit(GameSim.PARAGON, Vector3(0, 0, 4), -90, 1.25)
	_unit(GameSim.BARROW, Vector3(-9.5, 0, 0), -78, 1.15)
	_unit(GameSim.TOLL, Vector3(9.8, 0, 0), -102, 1.15)
