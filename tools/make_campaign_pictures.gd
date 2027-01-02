extends "res://tools/make_intro_pictures.gd"
## Takes the pictures of the campaign from the game's own models, like those of the opening:
##   godot --path . --script tools/make_campaign_pictures.gd [-- name ...]
## They go to `game/ui`.


func _prefix() -> String:
	return "story"


func _scenes() -> Array[Callable]:
	var all: Array[Callable] = [_feed, _line, _shut, _torn, _city, _children, _two, _host, _failing, _ford, _faithful, _silent, _brood, _cradle, _foundry, _four, _bell]
	var wanted := OS.get_cmdline_user_args()
	return all.filter(func(scene: Callable) -> bool: return wanted.is_empty() or scene.get_method().trim_prefix("_") in wanted)


## Kiln before the open mouth of the furnace, small against it.
func _feed() -> void:
	_look(Vector3(0, 4.5, 24), Vector3(0, 13, -40), 48)
	_sky(Color("7a240c"), Color("0a0605"), Vector3(0, 18, -120), 120)
	_glow(Vector3(0, 16, -70), 58, Color(1.0, 0.36, 0.07), 1.0)
	_disc(Vector3(0, 16, -68), 17, Color(1.0, 0.74, 0.36))
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 16, -56)), 20, Color(0.09, 0.055, 0.035), 0.0, 0.0)
	_ground(Color(0.11, 0.07, 0.06))
	_light(Vector3(-10, 180, 0), Color(1.0, 0.45, 0.15), 3.6)
	_light(Vector3(-35, 20, 0), Color(0.9, 0.5, 0.35), 0.5)
	_unit(GameSim.KILN, Vector3(0, 0, 4), 90, 1.4)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			_unit(GameSim.TANK, Vector3(side * (10.0 + i * 1.5), 0, 6.0 - i * 9.0), 90 + side * 12, 1.3)
	_sparks(Vector3(0, 10, -8), Vector3(26, 12, 20), 130)


## The load of one night: ten thousand children, in line before the door.
func _line() -> void:
	_look(Vector3(7.5, 5.6, 25), Vector3(-1, 9, -40), 46)
	_sky(Color("7a240c"), Color("0a0605"), Vector3(0, 18, -140), 120)
	_glow(Vector3(0, 14, -84), 50, Color(1.0, 0.36, 0.07), 1.0)
	_disc(Vector3(0, 14, -82), 15, Color(1.0, 0.74, 0.36))
	_ground(Color(0.11, 0.07, 0.06))
	_light(Vector3(-10, 180, 0), Color(1.0, 0.45, 0.15), 3.4)
	_light(Vector3(-35, 20, 0), Color(0.9, 0.5, 0.35), 0.6)
	var iron := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		iron.box(LowPoly.at(Vector3(side * 33, 20, -74)), Vector3(28, 44, 4))
		for k in 4:
			iron.box(LowPoly.at(Vector3(side * 33, 4 + k * 11, -71.5)), Vector3(28.6, 1.8, 1.6))
	_mesh_at(iron.commit(), Transform3D.IDENTITY, _matte(Color(0.09, 0.07, 0.065)))
	_rows(GameSim.BOT, 7, 27, 2.9, Vector2(0, 11), 90)
	_unit(GameSim.PARAGON, Vector3(-15, 0, -8), -20, 1.35)
	_unit(GameSim.BROOD, Vector3(15.5, 0, -2), 200, 1.25)
	_sparks(Vector3(0, 10, -8), Vector3(26, 12, 20), 110)


## The door is shut. Kiln stands before it, and a last light comes through the gap.
func _shut() -> void:
	_look(Vector3(0, 4.6, 25), Vector3(0, 11, -20), 48)
	_sky(Color("2b1712"), Color("070607"), Vector3(0, 18, -90), 70)
	_ground(Color(0.065, 0.055, 0.058))
	_light(Vector3(-24, 170, 0), Color(1.0, 0.5, 0.22), 2.0)
	_light(Vector3(-34, 30, 0), Color(0.85, 0.62, 0.52), 1.9)
	var iron := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		iron.box(LowPoly.at(Vector3(side * 14.3, 18, -20)), Vector3(28, 40, 3))
		for k in 5:
			iron.box(LowPoly.at(Vector3(side * 14.3, 2 + k * 8.6, -18)), Vector3(28.4, 1.5, 1.6))
		iron.box(LowPoly.at(Vector3(side * 7, 18, -18)), Vector3(1.4, 40, 1.4))
	_mesh_at(iron.commit(), Transform3D.IDENTITY, _matte(Color(0.20, 0.145, 0.125)))
	var gap := LowPoly.new()
	gap.box(LowPoly.at(Vector3(0, 18, -19.2)), Vector3(0.5, 40, 0.4))
	_mesh_at(gap.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.52, 0.16)))
	_glow(Vector3(0, 10, -17.5), 16, Color(1.0, 0.34, 0.06), 0.8)
	_unit(GameSim.KILN, Vector3(0, 0, 3), 90, 1.4)
	_sparks(Vector3(0, 8, -10), Vector3(8, 9, 8), 40, 0.6)


## Lastlight: walls, chimneys, and one light in the middle.
func _city() -> void:
	_look(Vector3(0, 15, 46), Vector3(0, 10, -16), 46)
	_sky(Color("241a20"), Color("060508"), Vector3(0, 10, -120), 100)
	_ground(Color(0.06, 0.05, 0.055))
	_light(Vector3(-32, 165, 0), Color(0.45, 0.52, 0.78), 1.7)
	_light(Vector3(-28, 15, 0), Color(0.9, 0.5, 0.3), 0.45)
	var wall := LowPoly.new()
	var windows := LowPoly.new()
	for i in 23:
		var angle := PI * (0.06 + 0.88 * i / 22.0)
		var at := Vector3(cos(angle) * 36, 0, -12 - sin(angle) * 30)
		var height := 11.0 + 15.0 * absf(sin(i * 2.1))
		wall.prism(LowPoly.at(at + Vector3(0, -1, 0)), 6, 4.4, 3.6, height)
		wall.prism(LowPoly.at(at + Vector3(0, height - 1, 0)), 6, 3.9, 0.0, height * 0.55)
		for k in 2:
			windows.box(LowPoly.at(at.move_toward(Vector3(0, 0, -12), 3.9) + Vector3(0, height * (0.35 + k * 0.28), 0), Vector3(0, 90 - rad_to_deg(angle) + 180, 0)), Vector3(0.8, 1.9, 0.5))
	_mesh_at(wall.commit(), Transform3D.IDENTITY, _matte(Color(0.10, 0.09, 0.10)))
	_mesh_at(windows.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.5, 0.14)))
	_mesh_at(UnitLook.mesh(GameSim.CORE), Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(0, 0, -14)), _matte(Color(0.20, 0.15, 0.12)))
	_ember_at(Vector3(0, 17, -14), 1.0, 62.0)
	_ring(GameSim.BOT, Vector3(0, 0, -14), 14.0, 7, 2.9)
	_sparks(Vector3(0, 16, -12), Vector3(20, 10, 14), 70)


## Oda, Bram and Ilse, and the one they follow.
func _children() -> void:
	_look(Vector3(1.2, 2.5, 15.5), Vector3(0.2, 4.4, -2), 44)
	_sky(Color("5a200e"), Color("080506"), Vector3(0, 7, -70), 56)
	_glow(Vector3(0, 6, -24), 20, Color(1.0, 0.34, 0.06), 0.5)
	_ground(Color(0.08, 0.06, 0.06))
	_light(Vector3(-16, 160, 0), Color(1.0, 0.5, 0.2), 2.8)
	_light(Vector3(-30, 25, 0), Color(0.95, 0.75, 0.62), 1.1)
	_unit(GameSim.KILN, Vector3(3.9, 0, -3.5), -112, 1.2)
	_unit(GameSim.TANK, Vector3(-4.8, 0, 2.6), -62, 1.45)
	_unit(GameSim.BOT, Vector3(-0.9, 0, 5.2), -74, 1.75)
	_unit(GameSim.WASP, Vector3(-3.2, 6.1, 1.5), -58, 1.7)
	_sparks(Vector3(0, 6, 0), Vector3(9, 5, 6), 50, 0.4)


## Paragon burns on inside Kiln.
func _two() -> void:
	_look(Vector3(0, 2.4, 17), Vector3(0, 6.2, 0), 46)
	_sky(Color("4a2410"), Color("070506"), Vector3(0, 9, -60), 52)
	_glow(Vector3(-4, 8, -14), 14, Color(1.0, 0.62, 0.22), 0.5)
	_halo(Transform3D(Basis.IDENTITY, Vector3(-4, 9, -11)), 5.6, Color(0.5, 0.33, 0.12), 0.25)
	_ground(Color(0.07, 0.055, 0.055))
	_light(Vector3(-18, 160, 0), Color(1.0, 0.56, 0.24), 2.4)
	_light(Vector3(-30, 30, 0), Color(0.75, 0.66, 0.7), 0.7)
	_unit(GameSim.PARAGON, Vector3(-4.2, 0.6, -6.5), -76, 1.35)
	_unit(GameSim.KILN, Vector3(3.2, 0, 2), -104, 1.3)
	_sparks(Vector3(0, 7, 0), Vector3(9, 6, 6), 50, 0.4)


## Kiln carries the ember out, and the furnace falls in behind.
func _torn() -> void:
	_look(Vector3(0, 2.2, 16.5), Vector3(0, 5.6, 0), 46)
	_sky(Color("2a2f3d"), Color("070709"), Vector3(0, 9, -60), 60)
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-8), 0, deg_to_rad(24)))
	_halo(Transform3D(tilt, Vector3(-1, 8, -16)), 11, Color(0.12, 0.105, 0.10), 0.0, 0.22)
	_ground(Color(0.06, 0.055, 0.06))
	_light(Vector3(-28, 160, 0), Color(0.5, 0.58, 0.8), 1.6)
	_light(Vector3(-20, 12, 0), Color(1.0, 0.55, 0.3), 0.7)
	_unit(GameSim.KILN, Vector3(0, 0, 0), -90, 1.25)
	_ember_at(Vector3(0, 7.9, 3.4), 0.42, 7.0)
	_sparks(Vector3(0, 7, 2), Vector3(6, 4, 3), 60, 0.35)


## All who live by one small fire.
func _host() -> void:
	_look(Vector3(0, 13, 30), Vector3(0, 3.0, -6), 46)
	_sky(Color("1a0d0a"), Color("050405"), Vector3(0, 4, -80), 80)
	_ground(Color(0.07, 0.055, 0.055))
	_light(Vector3(-40, 170, 0), Color(0.42, 0.5, 0.75), 1.9)
	_light(Vector3(-24, 0, 0), Color(1.0, 0.5, 0.25), 0.5)
	_ember_at(Vector3(0, 5.4, -6), 0.7, 44.0)
	_glow(Vector3(0, 6.2, -8), 4.6, Color(1.0, 0.34, 0.06), 0.8)
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 5.2, -7.5)), 3.4, Color(0.5, 0.29, 0.09), 0.0)
	_ring(GameSim.BOT, Vector3(0, 0, -6), 7.5, 13, 2.6)
	_sparks(Vector3(0, 6, -6), Vector3(9, 5, 7), 40, 0.6)


## Nobody else sees how small it has become.
func _failing() -> void:
	_look(Vector3(5.5, 4.4, 13.0), Vector3(-1.2, 4.0, 0), 40)
	_sky(Color("120909"), Color("030303"), Vector3(0, 4, -40), 30)
	_ground(Color(0.045, 0.04, 0.045))
	_light(Vector3(-30, 200, 0), Color(0.36, 0.42, 0.62), 0.55)
	_unit(GameSim.KILN, Vector3(2.4, 0, 0.5), 172, 1.0)
	_ember_at(Vector3(-4.2, 3.0, 0.8), 0.2, 5.0)
	_glow(Vector3(-4.2, 3.0, 0.2), 2.4, Color(1.0, 0.32, 0.05), 0.7)
	_sparks(Vector3(-4.2, 4, 0.8), Vector3(1.4, 1.8, 1), 9, 0.25)


## Two hosts, and burning iron flows between them.
func _ford() -> void:
	_look(Vector3(0, 8.5, 31), Vector3(0, 6.5, -20), 46)
	_sky(Color("8a2a0c"), Color("080506"), Vector3(0, 8, -160), 130)
	_glow(Vector3(0, 4, -90), 60, Color(1.0, 0.32, 0.05), 0.8)
	_ground(Color(0.075, 0.055, 0.055))
	_light(Vector3(-14, 170, 0), Color(1.0, 0.42, 0.12), 2.8)
	_light(Vector3(-32, 25, 0), Color(0.8, 0.62, 0.6), 0.7)
	var river := LowPoly.new()
	for i in 34:
		var z := 16.0 - i * 5.0
		river.box(LowPoly.at(Vector3(sin(i * 0.5) * 2.2, 0.06, z), Vector3(0, sin(i * 0.9) * 14.0, 0)), Vector3(7.5 + sin(i * 1.7) * 1.4, 0.12, 6.4))
	_mesh_at(river.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.44, 0.1)))
	_unit(GameSim.KILN, Vector3(-11.5, 0, 9), -12, 1.35)
	_unit(GameSim.PARAGON, Vector3(11.5, 0, 9), 192, 1.35)
	for side: float in [-1.0, 1.0]:
		_crowd(GameSim.BOT, 0.6, 9, 16, 3.0, Vector2(side * 25.0, 3.0), 0.0 if side < 0.0 else 180.0)
	_sparks(Vector3(0, 8, -4), Vector3(20, 9, 22), 130)


## They believe, and they do not move.
func _faithful() -> void:
	_look(Vector3(0, 3.0, 22), Vector3(0, 8.5, -20), 46)
	_sky(Color("5c3a16"), Color("0a0807"), Vector3(0, 14, -160), 130)
	_glow(Vector3(0, 16, -120), 60, Color(1.0, 0.56, 0.18), 0.65)
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 17, -70)), 14, Color(0.42, 0.27, 0.10), 0.12, 0.0)
	_ground(Color(0.085, 0.07, 0.06))
	_light(Vector3(-16, 168, 0), Color(1.0, 0.66, 0.3), 2.8)
	_light(Vector3(-30, 20, 0), Color(0.95, 0.8, 0.65), 0.8)
	_rows(GameSim.BOT, 26, 16, 3.2, Vector2(0, -5), -90)
	_unit(GameSim.PARAGON, Vector3(0, 0, 6), -90, 1.45)
	_sparks(Vector3(0, 12, -8), Vector3(30, 12, 20), 50)


## The same ranks. The fire is gone, and they still stand.
func _silent() -> void:
	_look(Vector3(0, 3.0, 22), Vector3(0, 8.5, -20), 46)
	_sky(Color("333a4a"), Color("08090c"), Vector3(0, 14, -160), 130)
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-10), 0, deg_to_rad(-20)))
	_halo(Transform3D(tilt, Vector3(0, 13, -70)), 14, Color(0.10, 0.095, 0.10), 0.0, 0.2)
	_ground(Color(0.055, 0.058, 0.066))
	_light(Vector3(-22, 165, 0), Color(0.55, 0.64, 0.86), 2.4)
	_light(Vector3(-30, 20, 0), Color(0.5, 0.56, 0.75), 0.4)
	for row in 16:
		for column in 26:
			var place := Vector3((column - 12.5) * 3.2, 0, -5.0 - row * 3.2)
			_mesh_at(UnitLook.mesh(GameSim.BOT), Transform3D(Basis(Vector3.UP, deg_to_rad(-90)), place), _dark())


## Out of the dark, with all her children.
func _brood() -> void:
	_look(Vector3(0, 2.6, 19), Vector3(0, 6.6, -10), 48)
	_sky(Color("33200c"), Color("050404"), Vector3(0, 6, -90), 80)
	_glow(Vector3(0, 6, -40), 30, Color(0.95, 0.5, 0.12), 0.5)
	_ground(Color(0.06, 0.05, 0.05))
	_light(Vector3(-16, 165, 0), Color(1.0, 0.6, 0.22), 2.4)
	_light(Vector3(-28, 24, 0), Color(0.75, 0.62, 0.55), 0.8)
	_unit(GameSim.BROOD, Vector3(0, 0, 1), -66, 1.42)
	_crowd(GameSim.BOT, 0.7, 26, 14, 2.9, Vector2(0, -8), -90)
	var swarm: Array[Transform3D] = []
	for i in 150:
		var place := Vector3(_random.randf_range(-34, 34), _random.randf_range(6, 26), _random.randf_range(-46, 4))
		if absf(place.x) < 6.0 and place.z > -6.0:
			continue
		swarm.append(Transform3D(Basis(Vector3.UP, deg_to_rad(_random.randf_range(-115, -65))).scaled(Vector3.ONE * 1.3), place))
	_units(GameSim.WASP, swarm, 1.0)
	_sparks(Vector3(0, 10, -8), Vector3(26, 10, 16), 60)


## What was left of the fire of ten thousand.
func _cradle() -> void:
	_look(Vector3(0, 5.5, 19), Vector3(0, 3.0, -4), 44)
	_sky(Color("20242f"), Color("060608"), Vector3(0, 8, -90), 80)
	_ground(Color(0.05, 0.05, 0.057))
	_light(Vector3(-30, 160, 0), Color(0.5, 0.58, 0.82), 2.4)
	_light(Vector3(-35, 30, 0), Color(0.5, 0.56, 0.8), 0.8)
	_mesh_at(UnitLook.mesh(GameSim.BROOD), Transform3D(Basis.from_euler(Vector3(0.15, deg_to_rad(-80), 0.35)).scaled(Vector3.ONE * 1.7), Vector3(-1, -0.6, -4)), _dark())
	for i in 120:
		var place := Vector3(_random.randf_range(-30, 30), 0.35, _random.randf_range(-50, 9))
		if place.length() < 6.5:
			continue
		var fallen := Basis.from_euler(Vector3(_random.randf_range(-0.4, 0.4), _random.randf_range(0, TAU), _random.randf_range(1.1, 1.8)))
		_mesh_at(UnitLook.mesh(GameSim.WASP if i % 3 == 0 else GameSim.BOT), Transform3D(fallen, place), _dark())
	_ember_at(Vector3(0.8, 1.7, 4.2), 0.2, 6.0)
	_glow(Vector3(0.8, 2.1, 3.6), 1.5, Color(1.0, 0.32, 0.05), 0.7)
	_sparks(Vector3(0.8, 3, 4), Vector3(2, 2.2, 1.4), 14, 0.3)


## Barrow among the dead, and the old foundry behind.
func _foundry() -> void:
	_look(Vector3(0, 4.0, 24), Vector3(0, 11, -30), 48)
	_sky(Color("3a1a10"), Color("070606"), Vector3(0, 12, -150), 130)
	_glow(Vector3(0, 9, -62), 24, Color(1.0, 0.36, 0.06), 0.9)
	_ground(Color(0.065, 0.055, 0.055))
	_light(Vector3(-16, 168, 0), Color(1.0, 0.46, 0.16), 2.4)
	_light(Vector3(-30, 25, 0), Color(0.62, 0.62, 0.72), 0.8)
	var iron := LowPoly.new()
	var fire := LowPoly.new()
	iron.prism(LowPoly.at(Vector3(0, -1, -78)), 8, 25, 19, 20)
	iron.prism(LowPoly.at(Vector3(0, 19, -78)), 8, 19, 8, 13)
	for i in 6:
		var x := (i - 2.5) * 13.0
		var height := 30.0 + 13.0 * absf(sin(i * 2.3))
		iron.prism(LowPoly.at(Vector3(x, -1, -88)), 7, 3.6, 2.6, height)
		fire.prism(LowPoly.at(Vector3(x, height - 1.2, -88)), 7, 2.2, 2.2, 0.8)
	for i in 5:
		fire.box(LowPoly.at(Vector3((i - 2) * 6.6, 6.5, -54.8 - absf(i - 2.0) * 1.2)), Vector3(2.8, 9.0 - absf(i - 2.0) * 1.6, 0.8))
	_mesh_at(iron.commit(), Transform3D.IDENTITY, _matte(Color(0.10, 0.085, 0.085)))
	_mesh_at(fire.commit(), Transform3D.IDENTITY, _shining(Color(1.0, 0.5, 0.14)))
	for i in 170:
		var place := Vector3(_random.randf_range(-40, 40), 0.3, _random.randf_range(-50, 13))
		if Vector2(place.x + 8.0, place.z - 5.0).length() < 6.0:
			continue
		var fallen := Basis.from_euler(Vector3(_random.randf_range(-0.5, 0.5), _random.randf_range(0, TAU), _random.randf_range(1.0, 1.9)))
		_mesh_at(UnitLook.mesh([GameSim.BOT, GameSim.TANK, GameSim.ANTI_ARMOR][i % 3]), Transform3D(fallen, place), _dark())
	_unit(GameSim.BARROW, Vector3(-8, 0, 5), -66, 1.6)
	_sparks(Vector3(0, 12, -16), Vector3(26, 12, 24), 80)


## Kiln, and those who burn within.
func _four() -> void:
	_look(Vector3(0, 1.6, 17.5), Vector3(0, 6.2, 0), 48)
	_sky(Color("8a2a0c"), Color("0a0605"), Vector3(0, 8, -60), 50)
	_glow(Vector3(0, 7, -17), 23, Color(1.0, 0.34, 0.06), 0.8)
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 7.4, -9)), 8.6, Color(0.5, 0.29, 0.09), 0.2)
	_ground(Color(0.09, 0.06, 0.055))
	_light(Vector3(-14, 165, 0), Color(1.0, 0.46, 0.14), 3.6)
	_light(Vector3(-30, 32, 0), Color(1.0, 0.7, 0.55), 0.9)
	_unit(GameSim.PARAGON, Vector3(-8.2, 0, -4.5), -70, 1.1)
	_unit(GameSim.BROOD, Vector3(8.6, 0, -4.5), -110, 1.1)
	_unit(GameSim.BARROW, Vector3(0, 0.4, -7.5), -90, 1.15)
	_unit(GameSim.KILN, Vector3(0, 0, 3), -90, 1.3)
	for i in 4:
		_ember_at(Vector3((i - 1.5) * 2.9, 10.4 - absf(i - 1.5) * 1.1, 2.6), 0.24, 3.0)
	_sparks(Vector3(0, 7, 0), Vector3(12, 6.5, 7), 90, 0.4)


## The next one.
func _bell() -> void:
	_look(Vector3(0, 1.6, 22), Vector3(0, 10, 0), 48)
	_sky(Color("3c4456"), Color("07080b"), Vector3(0, 10, -120), 110)
	_glow(Vector3(0, 9, -60), 26, Color(0.5, 0.6, 0.85), 0.35)
	_halo(Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(12))), Vector3(0, 14, -40)), 16, Color(0.09, 0.09, 0.10), 0.0, 0.16)
	_ground(Color(0.055, 0.057, 0.066))
	_light(Vector3(-18, 160, 0), Color(0.6, 0.7, 0.95), 2.8)
	_light(Vector3(-26, 28, 0), Color(0.55, 0.58, 0.7), 0.6)
	_spires(false)
	_unit(GameSim.TOLL, Vector3(0, 0, 4), -90, 2.0)
	_crowd(GameSim.ARTILLERY, 0.0, 9, 4, 7.0, Vector2(0, -10), -90)


# ----------------------------------------------------------------------------- parts


## A crystal of fire that lights up what is around it.
func _ember_at(place: Vector3, size_: float, reach: float) -> void:
	for part: Array in [[1.0, Color(1.0, 0.5, 0.14), 0.0], [0.6, Color(1.0, 0.88, 0.62), size_ * 0.75]]:
		var ember := LowPoly.new()
		ember.prism(LowPoly.at(Vector3.ZERO), 5, part[0] * size_, 0.0, part[0] * size_ * 2.2)
		ember.prism(LowPoly.at(Vector3.ZERO, Vector3(180, 0, 0)), 5, part[0] * size_, 0.0, part[0] * size_ * 1.5)
		_mesh_at(ember.commit(), Transform3D(Basis.IDENTITY, place + Vector3(0, 0, part[2])), _shining(part[1]))
	_glow(place - Vector3(0, 0, 0.4), minf(size_ * 6.0, place.y / 1.35), Color(1.0, 0.36, 0.06), 0.8)
	var fire := OmniLight3D.new()
	fire.position = place + Vector3(0, 0, 0.6)
	fire.light_color = Color(1.0, 0.46, 0.15)
	fire.light_energy = 5.0
	fire.omni_range = reach
	_view.add_child(fire)


## Circles around a place; everyone looks at it.
func _ring(kind: int, middle: Vector3, inner: float, rings: int, gap: float) -> void:
	var places: Array[Transform3D] = []
	for ring in rings:
		var radius := inner + ring * gap
		var count := int(TAU * radius / gap)
		for i in count:
			var angle := TAU * (i + ring * 0.5) / count + _random.randf_range(-0.03, 0.03)
			var out := Vector3(cos(angle), 0, sin(angle))
			places.append(Transform3D(Basis(Vector3.UP, PI - angle), middle + out * radius))
	_units(kind, places, 0.0)


## Like a crowd, but perfectly in line.
func _rows(kind: int, columns: int, rows: int, gap: float, front: Vector2, yaw: float) -> void:
	var places: Array[Transform3D] = []
	for row in rows:
		for column in columns:
			places.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3((column - (columns - 1) * 0.5) * gap + front.x, 0, front.y - row * gap)))
	_units(kind, places, 0.0)
