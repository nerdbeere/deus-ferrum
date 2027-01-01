extends SceneTree
## Takes the pictures and films for the website, in the real game. `tools/media.py` calls it:
##   godot --path . --script tools/film.gd -- pictures <folder>
##   godot --path . --script tools/film.gd -- cards <folder>
##   godot --path . --write-movie x.avi --script tools/film.gd -- battle x.json
##   godot --path . --write-movie x.avi --script tools/film.gd -- core x.json
##   godot --path . --write-movie x.avi --script tools/film.gd -- sleeper x.json
## `tools/cinema.gd` films the staged scenes.
##
## In a film, the match does not follow the clock: each tick lasts for two pictures, however long
## they take. Before the good part, time runs fast. The JSON file lists the good parts: their
## names, first and last frames, and after how many seconds the film may start again.

const FPS := 60.0
const FLOATS := 20
## At the start, so that the commanders have their ultimate ability.
const LEVEL := 6
## Ticks for one picture before the good part.
const HURRY := 10


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	# Only here, never saved: what the player chose must not change the films.
	Settings.read("player/name")
	for setting: String in ["controls/edge_pan", "display/show_stats", "sound/quiet_in_background"]:
		Settings._values[setting] = false
	Settings._values["display/shadows"] = 2
	root.msaa_3d = Viewport.MSAA_4X
	process_frame.connect(func() -> void: _draw_covered.call_deferred(true))
	match words[0]:
		"pictures":
			root.add_child(Studio.new(words[1]))
		"cards":
			root.add_child(Cards.new(words[1]))
		"core", "sleeper", "base", "bastion":
			root.add_child(PlaceFilm.new(words[0], words[1]))
		"battle":
			root.add_child(BattleFilm.new(words[1]))


## Godot does not draw a window that others cover completely, and the film would stand still.
func _draw_covered(is_early: bool) -> void:
	if is_early:
		# After everything else that was put off, such as moving the camera.
		_draw_covered.call_deferred(false)
	elif not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, 1.0 / FPS)


## Hosts a match and starts it as soon as everything is set up.
class Stage extends Node:
	var session := Session.new()
	var game: Match
	var sim: GameSim
	var mode := Session.MODE_BATTLE
	var map := 2
	var own := GameSim.KILN
	## Commanders of everyone else, the enemies first.
	var others: Array[int] = [GameSim.BARROW]
	var per_team := 1
	var bot_level := 2
	var start_level := LEVEL
	## Somebody who only stands there, instead of a bot as the enemy.
	var guest: Session
	var _has_guest := false
	var _frame := 0
	## Ticks that the film has asked for. The first one comes on its own.
	var _tick := 1
	var _is_new_tick := false

	func _ready() -> void:
		process_priority = -10
		add_child(Sounds.new())
		for bus: String in ["Interface", "Voices", "Music"]:
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), 0.0)
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("World"), 0.8)
		session.host("Film", false, mode)

	## Takes the match on by half a tick, or by many if the film `hurries`.
	func step(hurries: bool) -> void:
		_frame += 1
		if not sim:
			return
		_is_new_tick = hurries or not _is_new_tick
		sim.set_alpha(0.5 if _is_new_tick and not hurries else 1.0)
		if not _is_new_tick:
			return
		var count := HURRY if hurries else 1
		session.step(count)
		_tick += count
		var patience := Time.get_ticks_msec() + 5000
		while sim.latest_tick() < _tick and Time.get_ticks_msec() < patience:
			OS.delay_usec(100)

	func set_up() -> void:
		var lobby := session.lobby()
		if guest and not _has_guest and session.phase() == Session.IN_LOBBY:
			_has_guest = true
			guest.join("127.0.0.1:%d" % session.port(), "Guest")
			return
		if session.phase() == Session.IN_LOBBY and not lobby.is_empty():
			_prepare(lobby)
		elif session.phase() == Session.PLAYING and not game:
			sim = session.game()
			game = preload("res://game/match.tscn").instantiate()
			game.sim = sim
			game.session = session
			add_child(game)
			game._hud.hide()
			# The films move the camera after the match has uploaded the units.
			game._view.shows_all = true

	## One step for each answer of the server.
	func _prepare(lobby: Dictionary) -> void:
		var slots: Array = lobby.slots
		var counts := [0, 0]
		for slot: Dictionary in slots:
			counts[slot.team] += 1
		if lobby.map != map:
			session.set_map(map)
			return
		if lobby.start_level != start_level:
			session.set_start_level(start_level)
			return
		if lobby.fog:
			session.set_fog(false)
			return
		if guest and counts[1] == 0:
			# Not here yet.
			return
		for team: int in [1, 0]:
			if counts[team] < per_team:
				session.add_bot(team, bot_level)
				return
		var bot := 0
		for i in slots.size():
			var wanted := own
			if slots[i].is_bot:
				wanted = others[bot % others.size()]
				bot += 1
			elif i > 0:
				continue
			if slots[i].commander != wanted:
				session.set_commander(i, wanted)
				return
		session.start_stepped()


## A film of a match.
class Film extends Stage:
	var file: String
	var first := -1
	## The good parts: name, first and last frame.
	var takes: Array[Dictionary] = []
	var focus := Vector2.ZERO
	var _last := -1

	func _init(path: String) -> void:
		file = path

	func _process(delta: float) -> void:
		step(first < 0 and hurries())
		set_up()
		if game and _last < 0:
			play(delta)
			# After the match has moved its own camera and shown its circles.
			_direct.call_deferred()

	func _direct() -> void:
		if first >= 0:
			var none: Array[Vector4] = []
			game._scenery.aim_circles(none, Color.WHITE)
		aim()

	## Whether the good part is still far away.
	func hurries() -> bool:
		return false

	func begin() -> void:
		first = _frame

	## Without health bars, circles and icons.
	func hide_marks(also: Array[int] = []) -> void:
		for buffer: int in [GameSim.BARS, GameSim.RINGS, GameSim.ICONS] + also:
			for child in game._view.get_children():
				if child is MultiMeshInstance3D and child.multimesh == game._view._layers[buffer]:
					child.hide()

	func seconds() -> float:
		return (_frame - first) / FPS if first >= 0 else -1.0

	func finish() -> void:
		_last = _frame
		if takes.is_empty():
			takes.append({ "name": "all", "first": first, "last": _last })
		var out := FileAccess.open(file, FileAccess.WRITE)
		out.store_string(JSON.stringify(takes))
		out.close()
		session.leave()
		get_tree().quit()

	func play(_delta: float) -> void:
		pass

	func aim() -> void:
		pass

	func look(at: Vector2, distance: float, pitch: float, yaw := 0.0) -> void:
		var camera: RtsCamera = game._camera
		camera.distance = distance
		camera._wanted_distance = distance
		camera.focus = at
		camera.rotation = Vector3(pitch, yaw, 0)
		camera.position = Vector3(at.x, sim.ground_height(at) * 0.5, at.y) + camera.basis.z * distance

	## Where the units of a side are: 0 for the own one, 1 for the enemy.
	func units(side: int, kinds: Array[int]) -> PackedVector2Array:
		var found := PackedVector2Array()
		for kind in kinds:
			var count := sim.buffer_size(kind)
			var data := sim.buffer(kind, count)
			for i in count:
				var at := i * FLOATS
				# The color of its player, see `shade` in `snapshot.rs`. The last ones are of the enemy.
				var shade := int(data[at + 13] / 32000.0)
				if int(shade == GameSim.ENEMY or shade >= 8) == side:
					found.append(Vector2(data[at + 3], data[at + 11]))
		return found


## The front of the endless battle: from above, then closer and closer. After that, the
## camera only slides along, and the action is right of the middle: for text on the left.
class BattleFilm extends Film:
	const DIVE := 12.0
	const SLIDE := 10.0
	## The camera is back where it was, so that the film can start again.
	const ROUND := 8.0

	func hurries() -> bool:
		return sim != null and sim.seconds() < 22.0

	func play(_delta: float) -> void:
		if first < 0 and sim.seconds() > 24.0:
			hide_marks()
			begin()
			focus = _front()
		if seconds() > DIVE + SLIDE:
			takes.append({ "name": "dive", "first": first, "last": first + int(DIVE * FPS) })
			takes.append({ "name": "slide", "first": first + int(DIVE * FPS) + 1, "last": _frame, "round": ROUND })
			finish()

	func aim() -> void:
		if first < 0:
			return
		var past := seconds() - DIVE
		if past < 0.0:
			var t := smoothstep(0.0, DIVE - 1.0, seconds())
			look(focus, lerpf(88.0, 44.0, t), deg_to_rad(lerpf(-60.0, -47.0, t)), deg_to_rad(lerpf(-14.0, 14.0, t)))
		else:
			var swing := cos(TAU * past / ROUND)
			look(focus + Vector2(-25.5 - 1.4 * swing, 1.0), 62.0, deg_to_rad(-54), deg_to_rad(-3.5 - 1.8 * swing))

	## The upper choke.
	func _front() -> Vector2:
		return sim.map_size() * 0.5 + Vector2(0, -58)


## The camera goes around a place in a Lanes match: "core", "sleeper", "base" from above, or
## "bastion", where a commander comes alone and is shot at.
class PlaceFilm extends Film:
	const LENGTH := 10.0
	## Half the length and half the width of the way in front of the bastion.
	const OVAL := Vector2(10.0, 5.5)
	var place: String
	## Seconds after which the camera is back where it was.
	var round_time := 8.0
	var _bastion := Vector2.INF
	## From the bastion to the commander, and the middle of its way.
	var _ahead := Vector2.ZERO
	var _middle := Vector2.ZERO
	var _is_there := false
	var _last_angle := 0.0
	var _way := 0.0
	## The frame in which the filmed round is complete.
	var _lap_at := -1

	func _init(name: String, path: String) -> void:
		super(path)
		place = name
		mode = Session.MODE_LANES
		map = 0
		per_team = 1
		own = GameSim.TEMPEST if name == "bastion" else GameSim.PARAGON
		# A bot would win before the giant comes to rest.
		guest = Session.new()
		if name == "bastion":
			# It has to live long enough.
			start_level = 12

	func hurries() -> bool:
		if not sim or place == "bastion":
			return false
		return sim.seconds() < 46.0 if place != "sleeper" else sim.seconds() < 5.0 or sim.sleeper().wait > 2.0

	func play(_delta: float) -> void:
		if place == "bastion":
			_approach()
			return
		# The third wave leaves the base, or the giant has come to rest. That takes 3 minutes.
		var is_ready: bool = sim.seconds() > 48.0 if place != "sleeper" else sim.seconds() > 5.0 and sim.sleeper().wait <= 0.0
		if first < 0 and is_ready:
			hide_marks()
			begin()
		if seconds() > LENGTH:
			takes = [{ "name": "all", "first": first, "last": _frame, "round": round_time }]
			finish()

	func aim() -> void:
		if first < 0:
			return
		# From one side to the other and back.
		var swing := cos(TAU * seconds() / round_time)
		if place == "bastion":
			# In step with the commander, so both are back at the same time.
			swing = cos(_way)
			# The commander runs through the picture, the tower behind.
			look(_middle.lerp(_bastion, 0.35), 35.0 + swing, deg_to_rad(-43), deg_to_rad(-10.0 - 4.0 * swing))
		elif place == "base":
			look(sim.core(0).lerp(sim.fountain(0), 0.3) + Vector2(4, 0), 62.0, deg_to_rad(-57))
		elif place == "core":
			look(sim.core(0) + Vector2(0, -3), 47.0 + 1.5 * swing, deg_to_rad(-24), deg_to_rad(-23.0 - 5.0 * swing))
		else:
			look(sim.sleeper().place, 23.0 + swing, deg_to_rad(-50), deg_to_rad(-11.0 - 6.0 * swing))

	## To the first bastion of the enemy, and round and round under its fire. The goal is always a
	## little ahead on an oval, so the commander never stops and never turns at once. The
	## film is as long as a round, and ends where it began.
	func _approach() -> void:
		var id := sim.commander()
		if id < 0:
			return
		var p := sim.unit_position(id, sim.alpha())
		var at := Vector2(p.x, p.z)
		if _bastion == Vector2.INF:
			for found in units(1, [GameSim.BASTION]):
				if _bastion == Vector2.INF or found.distance_to(at) < _bastion.distance_to(at):
					_bastion = found
			if _bastion == Vector2.INF:
				return
			_ahead = (at - _bastion).normalized()
			_middle = _bastion + _ahead * 19.0
		var from := at - _middle
		var angle := atan2(from.dot(_ahead) / OVAL.y, from.dot(_ahead.orthogonal()) / OVAL.x)
		if _is_new_tick:
			var goal := angle + 0.55
			sim.order_move([id], _middle + _ahead.orthogonal() * cos(goal) * OVAL.x + _ahead * sin(goal) * OVAL.y, false, false)
		if not _is_there:
			_is_there = from.length() < OVAL.x + 1.0
			_last_angle = angle
			return
		_way += angle_difference(_last_angle, angle)
		_last_angle = angle
		var laps := _way / TAU
		if laps >= 0.7 and first < 0:
			# And without the reach of the bastion.
			hide_marks([GameSim.ZONES])
			begin()
			_way = 0.0
		if first >= 0 and _lap_at < 0 and _way >= TAU:
			_lap_at = _frame
		if first >= 0 and _lap_at >= 0 and _frame - _lap_at > 1.2 * FPS:
			takes = [{ "name": "all", "first": first, "last": _frame, "round": (_lap_at - first) / FPS }]
			finish()


## Pictures of all units without a background, seen from the front.
class Studio extends Stage:
	const SIZE := 720
	var folder: String
	var _view := SubViewport.new()
	var _camera := Camera3D.new()
	var _is_busy := false

	func _init(path: String) -> void:
		folder = path
		mode = Session.MODE_LANES
		map = 0

	func _process(_delta: float) -> void:
		set_up()
		# The Core belongs to the scenery of a match.
		if game and not _is_busy:
			_is_busy = true
			_shoot()

	func _shoot() -> void:
		_view.size = Vector2i(SIZE, SIZE)
		_view.transparent_bg = true
		_view.own_world_3d = true
		_view.msaa_3d = Viewport.MSAA_8X
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_view)
		var sky := WorldEnvironment.new()
		sky.environment = Environment.new()
		sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		sky.environment.ambient_light_color = Color(0.72, 0.72, 0.82)
		sky.environment.ambient_light_energy = 0.55
		sky.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_view.add_child(sky)
		_add_light(Vector3(-38, 25, 0), Color(1.0, 0.94, 0.88), 1.15)
		_add_light(Vector3(-12, 200, 0), Color(1.0, 0.45, 0.15), 0.9)
		_camera.fov = 24.0
		_view.add_child(_camera)
		_camera.make_current()

		for kind: int in WorldView.UNIT_KINDS + [GameSim.CORE]:
			var node := _model(kind)
			await _take(node, node.multimesh.mesh.get_aabb(), kind)
		session.leave()
		get_tree().quit()

	func _add_light(angles: Vector3, color: Color, energy: float) -> void:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_color = color
		light.light_energy = energy
		_view.add_child(light)

	func _model(kind: int) -> MultiMeshInstance3D:
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.use_colors = true
		one.use_custom_data = true
		one.mesh = UnitLook.mesh(kind)
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D.IDENTITY)
		# See `unit.gdshader`: full size, a slow step, and some heat. The Core is undamaged.
		var heat := 31 if kind == GameSim.CORE else 16
		one.set_instance_color(0, Color(15 << 5 | 12 << 9 | heat << 14, 0.9, 0, 0))
		one.set_instance_custom_data(0, Color(0, 0, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = one
		node.material_override = UnitLook.material(kind)
		_view.add_child(node)
		return node

	func _take(node: Node3D, box: AABB, kind: int) -> void:
		# Models face +X.
		_camera.rotation_degrees = Vector3(-16, 58, 0)
		var distance := box.size.length() * 0.5 / sin(deg_to_rad(_camera.fov * 0.5)) * 1.08
		_camera.position = box.get_center() + _camera.basis.z * distance
		_camera.far = distance * 3.0
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var picture := _view.get_texture().get_image()
		var used := picture.get_used_rect().grow(6).intersection(Rect2i(0, 0, SIZE, SIZE))
		picture.get_region(used).save_png("%s/%d.png" % [folder, kind])
		node.queue_free()


## Titles of the trailer, on nothing: each is laid over a film.
class Cards extends Node:
	const SIZE := Vector2i(1600, 900)
	const LINES := {
		"1": "You were built to serve a burning god.",
		"2": "The god is dead.",
		"3": "And the fire is almost gone.",
		"4": "Across the ash, they are coming for what is left.",
		"5": "Rise. And take theirs first.",
	}
	var folder: String
	var _view := SubViewport.new()

	func _init(path: String) -> void:
		folder = path

	func _ready() -> void:
		_view.size = SIZE
		_view.transparent_bg = true
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_view)
		for name: String in LINES:
			var line := _text(LINES[name], Style.TITLE_FONT, 84, Style.BONE)
			line.position = Vector2(0, 640)
			await _take([line], "card_" + name)
		for kind: int in Commanders.LIST:
			var about: Dictionary = Commanders.LIST[kind]
			var crest := TextureRect.new()
			crest.texture = about.crest
			crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			crest.position = Vector2(70, 660)
			crest.size = Vector2(130, 180)
			var name := _text(about.name, Style.TITLE_FONT, 104, Style.BONE)
			var role := _text(about.title.get_slice(", ", 1).to_upper(), Style.BOLD_FONT, 34, Style.WHITE_HEAT)
			for label: Label in [name, role]:
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			name.position = Vector2(222, 676)
			role.position = Vector2(226, 790)
			await _take([crest, name, role], "name_%s" % about.name)
		var word := TextureRect.new()
		word.texture = preload("res://game/ui/wordmark.svg")
		word.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		word.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		word.position = Vector2(300, 300)
		word.size = Vector2(1000, 220)
		var free := _text("Free playtest for macOS and Windows", Style.TEXT_FONT, 44, Style.BONE)
		free.position = Vector2(0, 560)
		await _take([word, free], "card_end")
		await _take_icons()
		get_tree().quit()

	## The symbols of all passives and abilities, as they look in the game.
	func _take_icons() -> void:
		_view.size = Vector2i(128, 128)
		for kind: int in Commanders.LIST:
			var about: Dictionary = Commanders.LIST[kind]
			var passive := SkillButton.create(about.passive.symbol, "", "", 128.0)
			passive.accent = about.charge_colors[1]
			var buttons: Array[SkillButton] = [passive]
			for ability: Dictionary in about.abilities:
				var button := SkillButton.create(ability.symbol, "", "", 128.0)
				button.accent = ability.accent
				buttons.append(button)
			for i in buttons.size():
				buttons[i].size = Vector2(128, 128)
				await _take([buttons[i]], "icon_%s_%d" % [about.name.to_lower(), i])

	func _text(words: String, font: Font, size: int, color: Color) -> Label:
		var label := Label.new()
		label.text = words
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", size)
		label.add_theme_color_override("font_color", color)
		label.add_theme_color_override("font_shadow_color", Color(Style.SOOT, 0.9))
		label.add_theme_constant_override("shadow_offset_y", 3)
		label.add_theme_constant_override("shadow_outline_size", 22)
		label.size = Vector2(SIZE.x, 0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return label

	func _take(parts: Array, name: String) -> void:
		for part: Control in parts:
			_view.add_child(part)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png("%s/%s.png" % [folder, name])
		for part: Control in parts:
			part.free()
