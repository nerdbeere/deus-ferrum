extends SceneTree
## Takes the pictures and films for the website, in the real game. `tools/media.py` calls it:
##   godot --path . --script tools/film.gd -- pictures <folder>
##   godot --path . --script tools/film.gd -- cards <folder>
##   godot --path . --write-movie x.avi --script tools/film.gd -- commander Kiln x.json
##   godot --path . --write-movie x.avi --script tools/film.gd -- march x.json
##   godot --path . --write-movie x.avi --script tools/film.gd -- battle x.json
##
## The server runs in real time, but a movie counts frames. So every frame waits until its
## time has come. The JSON file lists the good parts: their names, first and last frames.

const FPS := 30.0
const FLOATS := 20
const MOBILE: Array[int] = [
	GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK, GameSim.ARTILLERY, GameSim.COLOSSUS,
	GameSim.KILN, GameSim.BARROW, GameSim.SHRIKE, GameSim.PARAGON, GameSim.TEMPEST, GameSim.TOLL, GameSim.BROOD,
]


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
		"commander":
			root.add_child(CommanderFilm.new(Commanders.find(words[1]), words[2]))
		"march":
			root.add_child(MarchFilm.new(words[1]))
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
	var _start := 0
	var _frame := 0

	func _ready() -> void:
		process_priority = -10
		add_child(Sounds.new())
		for bus: String in ["Interface", "Music"]:
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), 0.0)
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("World"), 0.8)
		session.host("Film", false, mode)
		_start = Time.get_ticks_usec()

	## Waits until it is time for this frame.
	func keep_time() -> void:
		_frame += 1
		var early := _start + int(_frame * 1e6 / FPS) - Time.get_ticks_usec()
		if early > 0:
			OS.delay_usec(early)
		else:
			# Loading took longer; that is no reason to hurry afterwards.
			_start -= early

	func set_up() -> void:
		var lobby := session.lobby()
		if session.phase() == Session.IN_LOBBY and not lobby.is_empty():
			_prepare(lobby)
		elif session.phase() == Session.PLAYING and not game:
			sim = session.game()
			game = preload("res://game/match.tscn").instantiate()
			game.sim = sim
			game.session = session
			add_child(game)
			game._hud.hide()

	## One step for each answer of the server.
	func _prepare(lobby: Dictionary) -> void:
		var slots: Array = lobby.slots
		var counts := [0, 0]
		for slot: Dictionary in slots:
			counts[slot.team] += 1
		if lobby.map != map:
			session.set_map(map)
			return
		if lobby.fog:
			session.set_fog(false)
			return
		for team: int in [1, 0]:
			if counts[team] < per_team:
				session.add_bot(team)
				return
		var bot := 0
		for i in slots.size():
			var wanted := own
			if slots[i].is_bot:
				wanted = others[bot % others.size()]
				bot += 1
			if slots[i].commander != wanted:
				session.set_commander(i, wanted)
				return
		session.start()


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
		keep_time()
		set_up()
		if game and _last < 0:
			play(delta)
			# After the match has moved its own camera.
			aim.call_deferred()

	func begin() -> void:
		first = _frame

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
				if int(data[at + 12]) & 1 == side:
					found.append(Vector2(data[at + 3], data[at + 11]))
		return found


## A commander in the middle of a lane, with a friend against two others. Every ability is a take of its own, and
## is repeated if the commander dies in it.
class CommanderFilm extends Film:
	const BEFORE := 0.7
	const AFTER := 2.9
	## The rain of Last Hour, a Hive and the like need longer.
	const AFTER_ULTIMATE := 4.2
	var _wait := 0.0
	var _next := 0
	var _has_cast := false
	## On the way home, or back to full health there.
	var _is_hurt := false
	var _enemies := PackedVector2Array()
	var _side := 1.0

	func _init(kind: int, path: String) -> void:
		super(path)
		mode = Session.MODE_LANES
		map = 0
		per_team = 2
		own = kind
		others.clear()
		# Those whose abilities do not cover half of the picture.
		for other: int in [GameSim.BARROW, GameSim.BROOD, GameSim.SHRIKE]:
			if other != kind:
				others.append(other)

	func play(delta: float) -> void:
		var id := sim.commander()
		if id < 0:
			_drop_take()
			_enemies.clear()
			_is_hurt = false
			return
		var p := game._commander_place(sim.alpha())
		var ability := _order()[_next]
		var health := sim.commander_health()
		_is_hurt = first < 0 and health < (0.9 if _is_hurt else 0.5)
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.3
			_enemies = units(1, MOBILE)
			_move(id, p)
		if first < 0:
			var close := 0
			for place in _enemies:
				close += int(place.distance_to(p) < 24.0)
			# Further on, a bastion of the enemy gets in the way.
			var is_free := p.x < sim.map_size().x * 0.5 + 4.0
			for bastion in units(0, [GameSim.BASTION]):
				is_free = is_free and bastion.distance_to(p) > 16.0
			# Better a hidden film than none.
			is_free = is_free or sim.seconds() > 150.0
			if is_free and close > 7 and not _is_hurt and _is_ready(ability):
				begin()
			return
		if not _has_cast and seconds() >= BEFORE:
			_has_cast = true
			var sound: String = Commanders.of(own).abilities[ability].sound
			sim.cast(ability, _best_target(p, ability))
			if sound != "":
				Sounds.play_at(sound, sim.unit_position(id, 1.0))
			# Dashes must not be walked back at once.
			_wait = 1.0
		if _has_cast and seconds() > BEFORE + 0.6 and sim.cooldown(ability) <= 0.0:
			# There was nobody to use it on.
			_drop_take()
			return
		if seconds() > BEFORE + (AFTER_ULTIMATE if ability == 3 else AFTER):
			takes.append({ "name": str(ability), "first": first, "last": _frame })
			first = -1
			_has_cast = false
			_next += 1
			if _next == 4:
				finish()

	func _drop_take() -> void:
		first = -1
		_has_cast = false

	func aim() -> void:
		if not sim or sim.commander() < 0:
			return
		var p := game._commander_place(sim.alpha())
		var ahead := Vector2(8.0, 0)
		focus = focus.lerp(p + ahead, 0.08) if focus.distance_to(p) < 40.0 else p + ahead
		look(focus, 31.0 if own != GameSim.TOLL else 40.0, deg_to_rad(-46))

	## Brood sends the drones that it made just before; everyone else goes from Q to R.
	func _order() -> Array[int]:
		return [1, 0, 2, 3] if own == GameSim.BROOD else [0, 1, 2, 3]

	func _is_ready(ability: int) -> bool:
		# Without drones or a load, these have nothing to show.
		var needs_charge := own == GameSim.BROOD and ability == 0 or own == GameSim.BARROW and ability == 3
		return sim.cooldown(ability) <= 0.0 and (sim.charge() > 0.4 or not needs_charge)

	## Stay a little behind the own front, and fight.
	func _move(id: int, p: Vector2) -> void:
		if _is_hurt:
			sim.order_move([id], sim.fountain(0), false, false)
			return
		var middle := sim.map_size() * 0.5
		var nearest := Vector2.INF
		for place in _enemies:
			if place.distance_to(p) < nearest.distance_to(p):
				nearest = place
		# The bastions of the enemy are none of its business.
		if nearest == Vector2.INF or nearest.x > middle.x + 22.0:
			sim.order_move([id], middle - Vector2(8.0, 4.0), false, false)
			return
		if p.y > middle.y + 3.0:
			# The cliff would hide it.
			sim.order_move([id], Vector2(p.x, middle.y - 4.0), false, false)
			return
		var wanted := 14.0 if own != GameSim.TOLL else 24.0
		var gap := p.distance_to(nearest)
		if gap > wanted + 3.0:
			sim.order_move([id], nearest, false, false)
		elif gap < wanted - 4.0 and own != GameSim.TOLL:
			sim.order_move([id], p + (p - nearest).normalized() * 6.0, false, false)
		elif own == GameSim.TEMPEST:
			_side = -_side
			sim.order_move([id], p + Vector2(0, 4.0 * _side), false, true)
		elif own == GameSim.SHRIKE and _next == 1 and _has_cast:
			# Cloaked, it holds back.
			sim.order_move([id], p + (p - nearest).orthogonal().normalized() * 8.0, false, false)
		else:
			sim.order_stop([id])
			sim.order_move([id], p, false, true)

	## The place in reach with the most enemies around it.
	func _best_target(p: Vector2, ability: int) -> Vector2:
		var reach := sim.ability_range(ability)
		var radius := maxf(sim.ability_radius(ability), 3.0)
		if reach <= 0.0:
			return p + Vector2(5, 0)
		if own == GameSim.PARAGON and ability == 3:
			# There, its own units fell.
			return p + Vector2(9, 0)
		if own == GameSim.SHRIKE and ability != 2:
			# It is after the great ones.
			for place in units(1, others):
				if place.distance_to(p) < minf(reach, 28.0):
					return place
		if sim.ability_aim(ability) in [GameSim.AIM_DASH, GameSim.AIM_LEAP]:
			# Along the lane, where nothing hides it.
			return p + Vector2(minf(reach, 13.0), 0)
		# No further than the picture shows.
		reach = minf(reach, 20.0 if own != GameSim.TOLL else 28.0)
		var best := p + Vector2(minf(reach, 14.0), 0)
		var most := -1
		for i in range(0, _enemies.size(), 3):
			var place := _enemies[i]
			if place.distance_to(p) > reach or place.distance_to(p) < 6.0:
				continue
			var count := 0
			for k in range(0, _enemies.size(), 2):
				count += int(_enemies[k].distance_to(place) < radius)
			if count > most:
				most = count
				best = place
		return best


## A wave leaves the base with the commander, seen from low above the ground.
class MarchFilm extends Film:
	func _init(path: String) -> void:
		super(path)
		mode = Session.MODE_LANES
		map = 0
		per_team = 5
		own = GameSim.PARAGON
		others = [GameSim.KILN, GameSim.BARROW, GameSim.SHRIKE, GameSim.TEMPEST, GameSim.TOLL, GameSim.TEMPEST, GameSim.KILN, GameSim.BROOD, GameSim.BARROW]

	func play(_delta: float) -> void:
		var id := sim.commander()
		if id < 0:
			return
		if first < 0:
			# It starts far behind the Core.
			sim.order_move([id], sim.base(), false, false)
			# The second wave is larger, and the first one is out of the way.
			var wave := units(0, [GameSim.BOT])
			var fresh := 0
			for place in wave:
				fresh += int(place.distance_to(sim.base()) < 26.0)
			if sim.seconds() > 25.0 and fresh > 6:
				begin()
				focus = sim.base()
			return
		sim.order_move([id], focus + Vector2(5, 1.5), false, false)
		if seconds() > 7.0:
			finish()

	func aim() -> void:
		if first < 0:
			return
		var wave := units(0, [GameSim.BOT, GameSim.ANTI_ARMOR])
		var sum := Vector2.ZERO
		var count := 0
		for place in wave:
			if place.distance_to(focus) < 22.0:
				sum += place
				count += 1
		if count > 0:
			focus = focus.lerp(sum / count, 0.12)
		look(focus + Vector2(2, 0), 21.0 + seconds() * 0.9, deg_to_rad(-21), deg_to_rad(52 - seconds() * 5.0))


## The front of the endless battle: first from above, then closer and closer.
class BattleFilm extends Film:
	func play(_delta: float) -> void:
		if first < 0 and sim.seconds() > 24.0:
			begin()
			focus = _front()
		if seconds() > 12.0:
			finish()

	func aim() -> void:
		if first < 0:
			return
		focus = focus.lerp(_front(), 0.01)
		var t := smoothstep(0.0, 11.0, seconds())
		look(focus, lerpf(88.0, 42.0, t), deg_to_rad(lerpf(-58.0, -33.0, t)), deg_to_rad(lerpf(-14.0, 20.0, t)))

	## The middle of all enemies that stand close to the upper choke.
	func _front() -> Vector2:
		var middle := sim.map_size() * 0.5
		return middle + Vector2(0, -58)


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

		var material := ShaderMaterial.new()
		material.shader = preload("res://game/shaders/unit.gdshader")
		material.set_shader_parameter("team_colors", WorldView.TEAM_COLORS)
		for kind in WorldView.UNIT_KINDS:
			var node := _model(UnitMeshes.build(kind), material)
			await _take(node, node.multimesh.mesh.get_aabb(), kind)
		var core := game._scenery._cores[0].duplicate() as MeshInstance3D
		core.position = Vector3.ZERO
		_view.add_child(core)
		await _take(core, core.mesh.get_aabb(), GameSim.CORE)
		session.leave()
		get_tree().quit()

	func _add_light(angles: Vector3, color: Color, energy: float) -> void:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_color = color
		light.light_energy = energy
		_view.add_child(light)

	func _model(mesh: ArrayMesh, material: ShaderMaterial) -> MultiMeshInstance3D:
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.use_colors = true
		one.use_custom_data = true
		one.mesh = mesh
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D.IDENTITY)
		# See `unit.gdshader`: full size, a slow step, and some heat.
		one.set_instance_color(0, Color(15 << 5 | 12 << 9 | 16 << 14, 0.9, 0, 0))
		one.set_instance_custom_data(0, Color(0, 0, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = one
		node.material_override = material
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
		"1": "God was a furnace. It went out.",
		"2": "Everyone fights over what is still warm.",
		"3": "Lead thousands of machines,",
		"4": "and fight among them.",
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
