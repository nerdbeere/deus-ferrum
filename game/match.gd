class_name Match
extends Node3D
## A running match: turns mouse and keyboard into orders and shows what the player sees.

enum Mode { NONE, AIM, ATTACK, BUILD }

## Shorter drags count as a click.
const MIN_AREA := 1.5
const DRAG_THRESHOLD := 6.0
const CLICK_REACH := 26.0
## Holding the right button keeps steering the commander at this interval.
const STEER_INTERVAL := 1.0 / 30.0
const STEER_DELAY := 0.15
## Pressing a group again this soon jumps to it.
const JUMP_SECONDS := 0.4
## Between these camera distances, unit models give way to icons.
const ICONS_FROM := 95.0
const ICONS_ONLY := 115.0
## Up to this camera distance, common units show all their detail.
const DETAIL_UNTIL := 62.0
const FIRE := Color(1.0, 0.55, 0.15)
const ATTACK_RED := Color(1.0, 0.25, 0.15)
const GOOD := Color(0.35, 1.0, 0.45)
const BAD := Color(1.0, 0.2, 0.15)
## Dim, because it is there in most fights.
const SALVAGE := Color(0.5, 0.3, 0.12)
const MOVE_GREEN := Color(0.45, 1.0, 0.5)
## Seconds between warnings about the same thing.
const ALARM_PAUSE := 25.0
const RECLAIM_CLINK := 0.3
const ULTIMATE := 3
## Part of the health in one tick that hurts, and the health at which the heart is heard.
const HEAVY_HIT := 0.025
const WEAK := 0.25
## Half of the thickness of a wall in the preview.
const WALL_WIDTH := 0.9
const HEARTBEAT := 1.1
## Only abilities that take longer than this tell when they are ready.
const LONG_COOLDOWN := 15.0

var sim: GameSim
var session: Session
var selection: PackedInt32Array:
	set(value):
		selection = value
		sim.set_selection(selection)

var _mode := Mode.NONE
var _ability := -1
var _structure := -1
var _groups: Dictionary[int, PackedInt32Array] = {}
var _drag_start := Vector2.INF
var _is_double_click := false
var _last_number := -1
var _last_number_time := 0.0
## Where an area attack was started, in map coordinates.
var _area_start := Vector2.INF
var _line_from := Vector2.INF
var _line: PackedVector2Array
## Spots along the line, recomputed only when the line changes.
var _line_is_new := false
var _line_mesh := ImmediateMesh.new()
var _steer_wait := INF
var _follow := false
var _has_ended := false
var _commander_was_alive := true
## What was true in the last tick, to notice changes.
var _bastions := [0, 0]
var _core_health := 1.0
var _core_level := 1
## Whether the own and the enemy Core were protected.
var _guarded := [true, true]
var _broken := [false, false]
var _factory_count := 0
var _army_size := 0
var _next_wave := -1.0
var _was_melting := false
var _was_returning := false
var _auto_attack := false
var _hunters := 0
var _kills := 0
var _ultimate_wait := 0.0
var _level := 1
var _sleeper := { "wait": 1.0, "claim": 0.0, "side": 0 }
var _is_burning_out := false
var _has_begun := false
var _has_looked := false
var _core_alarm := 0.0
var _clink := 0.0
var _health := 0.0
var _heart := 0.0
var _was_ready := [true, true, true, true]
var _marker_tween: Tween
var _fog_image: Image
var _fog_texture: ImageTexture
var _places: MultiMesh

@onready var _camera: RtsCamera = $Camera
@onready var _view: WorldView = $View
@onready var _scenery: SceneryView = $Scenery
@onready var _sun: DirectionalLight3D = $Sun
@onready var _furnace_light: OmniLight3D = $FurnaceLight
@onready var _marker: MeshInstance3D = $Marker
@onready var _hud: Hud = $Hud


func _ready() -> void:
	var fog_size := sim.fog_size()
	_fog_image = Image.create_empty(fog_size.x, fog_size.y, false, Image.FORMAT_RG8)
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	_scenery.build(sim, _fog_texture, Vector2(fog_size) * sim.map_size().x / fog_size.x)
	_scenery.share_heights(_view.on_ground, sim)
	for material in _view.lit:
		_scenery.land.share(material)
	_places = _make_place_markers()

	_hud.ability_clicked.connect(_aim)
	_hud.attack_clicked.connect(_arm_attack)
	_hud.learn_clicked.connect(_learn)
	_hud.recall_clicked.connect(_recall)
	_hud.upgrade_clicked.connect(_upgrade)
	_hud.pause_clicked.connect(_toggle_pause)
	_hud.specialization_picked.connect(_specialize)
	_hud.choice_taken.connect(_choose)
	_hud.stop_clicked.connect(func() -> void: sim.order_stop(selection))
	_hud.build_menu_clicked.connect(_toggle_build_menu)

	_hud.item_clicked.connect(_use_item)
	_hud.repeat_clicked.connect(func() -> void: _hud.toggle_repeat(sim))
	_hud.minimap_clicked.connect(_click_minimap)
	_hud.minimap_ordered.connect(_order_to)
	_hud.factory_clicked.connect(func(id: int) -> void: selection = [id])
	_hud.leave_clicked.connect(session.leave)
	_hud.end_clicked.connect(session.back_to_lobby)
	_hud.build(sim, session.is_host())
	var recorder := PerformanceRecorder.new()
	recorder.sim = sim
	recorder.is_ours = session.internet_server() == OnlinePage.SERVER
	add_child(recorder)

	if sim.commander() >= 0:
		selection = [sim.commander()]
	_camera.bounds = sim.map_size()
	_camera.jump_to(sim.base() if sim.commander() < 0 else _commander_place(1.0))
	_update_mouse_mode()
	_bastions = [sim.bastions(0), sim.bastions(1)]
	_guarded = [sim.is_core_guarded(0), sim.is_core_guarded(1)]
	_broken = [sim.is_broken(0), sim.is_broken(1)]
	_kills = sim.kill_count()
	_ultimate_wait = sim.cooldown(ULTIMATE)
	if sim.countdown() <= 0.0:
		_begin()


## The countdown is over.
func _begin() -> void:
	_has_begun = true
	if sim.mission() >= 0:
		Sounds.play("horn")
	elif sim.has_cores():
		_hud.announce("Burn, and be counted", "Break the bastions, then the enemy Core." if _guarded[1] else "Destroy the enemy Core. Protect your own.", "horn")
	# After the horn.
	_speak("begin", 2.5)


func _process(delta: float) -> void:
	if not _has_begun and sim.countdown() <= 0.0:
		_begin()
	_steer_commander(delta)
	# Nobody has seen the first one yet, and the next one may come after the countdown.
	var is_new_tick := sim.poll() or not _has_looked
	_has_looked = true
	if is_new_tick:
		_after_tick()
	var alpha := sim.alpha()
	if _follow and sim.commander() >= 0:
		_camera.jump_to(_commander_place(alpha))
	_camera.update(delta)
	var corners := _visible_ground()
	var seen := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		seen = seen.expand(corner)
	_view.upload(sim, is_new_tick, seen)

	var distance := _camera.distance
	var models := distance < ICONS_ONLY
	sim.set_view(models, distance > ICONS_FROM)
	_view.show_detail(distance < DETAIL_UNTIL)
	_sun.shadow_enabled = models and Settings.read("display/shadows") > 0
	_scenery.use_shadows(_sun.shadow_enabled)
	# Shadows only as far as the view reaches, which keeps them sharp when zoomed in.
	_sun.directional_shadow_max_distance = distance * 1.7
	_view.update_frame(
		alpha,
		smoothstep(ICONS_FROM, ICONS_ONLY, distance),
		maxf(get_window().size.y / 1080.0, 0.75),
	)
	_update_furnace_light(alpha)
	_update_aim(alpha)
	_hud.update(sim, selection, _ability if _mode == Mode.AIM else -1, _mode == Mode.ATTACK, _structure if _mode == Mode.BUILD else -1, delta)
	_hud.show_names(sim.commander_names(alpha) + _friend_names(alpha), _camera)
	_hud.show_moment(sim, alpha, _camera, delta)
	_hud.show_view(corners)
	Sounds.listen_from(_camera)
	_update_cursor()
	_core_alarm -= delta
	_clink -= delta
	if sim.is_reclaiming() and _clink <= 0.0:
		_clink = RECLAIM_CLINK
		Sounds.play_at("reclaim", sim.unit_position(sim.commander(), alpha), 0.5)


## Oda, Bram and Ilse, in the campaign.
func _friend_names(alpha: float) -> Array:
	var names := []
	if sim.mission() >= 0:
		var places := sim.friends(alpha)
		for i in places.size():
			if places[i].is_finite():
				names.append({ "position": places[i], "name": Campaign.CHILDREN[i].capitalize(), "side": 0, "color": Style.WHITE_HEAT, "height": 3.6 })
	return names


func _after_tick() -> void:
	_scenery.update_cores(sim)
	_scenery.update_sleeper(sim)
	_scenery.land.lamps.update(sim)
	_fog_image.set_data(_fog_image.get_width(), _fog_image.get_height(), false, Image.FORMAT_RG8, sim.fog_data())
	_fog_texture.update(_fog_image)

	var living := sim.living(selection)
	if living.size() != selection.size():
		selection = living
	var is_alive := sim.commander() >= 0
	if is_alive and not _commander_was_alive and selection.is_empty():
		selection = [sim.commander()]
	if is_alive != _commander_was_alive:
		if is_alive:
			_hud.announce("Your commander has risen", "", "triumph")
			_speak("rise", 0.5)
		else:
			_speak("fall")
	_commander_was_alive = is_alive
	Sounds.hear(sim.heard(), _camera.focus, sim.unit_position(sim.commander(), 1.0) if is_alive else Vector3.INF)
	if Settings.read("display/damage_numbers"):
		_hud.show_hits(sim.hits())
	if Settings.read("display/wounds"):
		_hud.show_wounds(sim.wounds())
	_listen_to_body()
	_report_changes()
	_hud.watch()
	_hud.set_host(session.is_host())
	if sim.result() != 0 and not _has_ended:
		_has_ended = true
		_show_fallen_core()


## Everybody sees how the match ends. A mission can end in another way.
func _show_fallen_core() -> void:
	_follow = false
	if sim.has_cores() and sim.mission() < 0:
		_camera.jump_to(sim.core(1 if sim.result() > 0 else 0))


## The last word is about the result, which the interface shows.
func _speak(moment: String, delay := 0.0) -> void:
	if sim.result() == 0:
		_hud.speak(sim, moment, delay)


## The own commander: heavy hits, little health, an ability that is ready again.
func _listen_to_body() -> void:
	var health := sim.commander_health() if sim.commander() >= 0 else 0.0
	if sim.commander() >= 0 and _health - health > HEAVY_HIT:
		Sounds.play("hurt")
	_health = health
	_heart -= 1.0 / 30.0
	if health > 0.0 and health < WEAK and _heart <= 0.0:
		_heart = HEARTBEAT
		Sounds.play("heartbeat")
	for i in 4:
		var is_ready := sim.cooldown(i) <= 0.0
		if is_ready and not _was_ready[i] and sim.full_cooldown(i) > LONG_COOLDOWN and sim.commander() >= 0:
			Sounds.play("cooled")
		_was_ready[i] = is_ready


## Tell the player about everything important that is different now.
func _report_changes() -> void:
	if sim.bastions(1) < _bastions[1]:
		_hud.announce("An enemy bastion falls", "The way is open.", "fall", Style.WHITE_HEAT)
	if sim.bastions(0) < _bastions[0]:
		_hud.announce("We have lost a bastion", "Hold the next one.", "fall", Style.EMBER)
	_bastions = [sim.bastions(0), sim.bastions(1)]

	for side in 2:
		if _broken[side] or not sim.is_broken(side):
			continue
		_broken[side] = true
		if side == 1:
			_hud.announce("Their line is broken", "A Colossus marches with every wave. Finish it.", "triumph", Style.WHITE_HEAT)
		else:
			_hud.announce("Our line is broken", "Bastions that fall now stay down. Win soon, or burn.", "alarm", Style.EMBER)

	for side in 2:
		var is_guarded := sim.is_core_guarded(side)
		if is_guarded == _guarded[side]:
			continue
		_guarded[side] = is_guarded
		if sim.result() != 0:
			continue
		if not is_guarded:
			var left := ceili(sim.guard_return(side))
			var text := tr("Its bastions return in %d") % left if left >= 0 else "Nothing protects it any more."
			if side == 1:
				_hud.announce("The enemy Core lies open", text, "triumph", Style.WHITE_HEAT)
			else:
				_hud.announce("Your Core lies open", text, "alarm", Style.EMBER)
			_hud.alarm(sim.core(side))
		elif side == 1:
			_hud.announce("The enemy Core is safe again", "A bastion has returned.", "toll")
		else:
			_hud.announce("Your Core is safe again", "A bastion has returned.", "triumph")

	var health := sim.core_health(0)
	if health < _core_health and _core_alarm <= 0.0 and sim.result() == 0:
		_core_alarm = ALARM_PAUSE
		_hud.announce("Your Core is under attack", "", "alarm", Style.EMBER)
		_hud.alarm(sim.core(0))
	_core_health = health

	if sim.core_level() > _core_level:
		_hud.announce("The Core burns brighter", tr("%d metal per second for everyone.") % roundi(sim.income()), "triumph", Style.WHITE_HEAT)
	_core_level = sim.core_level()

	var factories := sim.factories().size()
	if factories < _factory_count:
		_hud.announce("A factory is lost", "", "toll", Style.EMBER)
	elif factories > _factory_count:
		Sounds.play("place")
	_factory_count = factories
	if factories > 0 and sim.army_size() > _army_size:
		Sounds.play_at("ready", Vector3(_camera.focus.x, 0, _camera.focus.y), 0.35)
	_army_size = sim.army_size()

	# The countdown starts again when a wave sets out. In a match with rounds it ends.
	var wave := sim.next_wave()
	if _next_wave >= 0.0 and (wave > _next_wave + 5.0 or wave < 0.0 and sim.round() > 0):
		Sounds.play("horn")
	_next_wave = wave

	if sim.is_melting_down() and not _was_melting:
		Sounds.play_at("meltdown", sim.unit_position(sim.commander(), 1.0))
	_was_melting = sim.is_melting_down()

	var is_returning := sim.recall_left() > 0.0
	if _was_returning and not is_returning and sim.commander() >= 0 and _commander_place(1.0).distance_to(sim.fountain(0)) < sim.fountain_radius():
		_camera.jump_to(_commander_place(1.0))
		Sounds.play_at("home", sim.unit_position(sim.commander(), 1.0))
	_was_returning = is_returning
	# It may be changed in the middle of a match.
	if Settings.read("controls/auto_attack") != _auto_attack:
		_auto_attack = Settings.read("controls/auto_attack")
		sim.set_auto_attack(_auto_attack)

	var hunters := sim.hunters()
	if hunters > _hunters:
		Sounds.play("hunted")
	_hunters = hunters

	# The wait only gets longer when the ability was really used.
	if sim.cooldown(ULTIMATE) > _ultimate_wait:
		_speak("ultimate")
	_ultimate_wait = sim.cooldown(ULTIMATE)
	if sim.kill_count() > _kills:
		for kill in sim.kills(_kills):
			_hud.report_kill(sim, kill)
			if kill.slayer.side == GameSim.OWN and kill.slayer.kind == "commander" and kill.victim.kind == "commander":
				_speak("kill", 0.4)
		_kills = sim.kill_count()

	if sim.commander_level() > _level:
		_level = sim.commander_level()
		_hud.say(tr("Level %d: learn or improve an ability") % _level, "level_up")
	if sim.has_works():
		_report_sleeper()
		if not _is_burning_out and sim.seconds() >= sim.burnout_minute() * 60.0:
			_is_burning_out = true
			_hud.announce("The fires go out", "Both Cores burn down. Faster for whoever lost more bastions.", "alarm", Style.EMBER)


## The giant away from the lanes: when it can be woken, and who does so.
func _report_sleeper() -> void:
	var sleeper := sim.sleeper()
	if sleeper.is_empty():
		return
	var is_awake: bool = sleeper.wait <= 0.0
	var is_claimed: bool = sleeper.claim > 0.0 and sleeper.side == 1
	if is_awake and _sleeper.wait > 0.0:
		_hud.announce("The Sleeper stirs", "Stand next to it for 8 seconds, and it marches for you.", "horn")
		_hud.alarm(sleeper.place)
	elif is_claimed and not (_sleeper.claim > 0.0 and _sleeper.side == 1):
		_hud.announce("The enemy wakes the Sleeper", "Your commander has to stop them.", "alarm", Style.EMBER)
		_hud.alarm(sleeper.place)
	elif not is_awake and _sleeper.wait <= 0.0:
		if _sleeper.side == 0:
			_hud.announce("The Sleeper marches for us", "", "triumph", Style.WHITE_HEAT)
		else:
			_hud.announce("The Sleeper marches against us", "", "toll", Style.EMBER)
	_sleeper = sleeper


# ----------------------------------------------------------------------- input


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_is_double_click = event.double_click
				_press_left(event.position)
			else:
				_release_left(event.position, event.shift_pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_press_right(event.position, event.shift_pressed)
			else:
				_release_right(event.shift_pressed)
	elif event is InputEventMouseMotion:
		_drag(event.position)
	elif event is InputEventKey and not event.echo:
		var action := Settings.action_of(event)
		if action.begins_with("ability_") and event.ctrl_pressed:
			if event.pressed:
				_learn(action.trim_prefix("ability_").to_int() - 1)
		elif action.begins_with("ability_"):
			_press_ability(action.trim_prefix("ability_").to_int() - 1, event.pressed)
		elif action == "statistics":
			_hud.show_statistics(event.pressed)
		elif event.pressed and action != "":
			_do(action)
		elif event.pressed and event.keycode == KEY_ESCAPE:
			_go_back()
		elif event.pressed:
			_handle_number(event.keycode - KEY_0, event.ctrl_pressed or event.meta_pressed)


## The lobby knows who is here now. People can leave and come back.
func _open_chat(wants_all: bool) -> void:
	var people: Array = session.lobby().get("slots", []).filter(func(slot: Dictionary) -> bool: return not slot.is_bot)
	var mine := people.filter(func(slot: Dictionary) -> bool: return slot.is_me)
	if mine.is_empty():
		return
	var team := people.filter(func(slot: Dictionary) -> bool: return slot.team == mine[0].team)
	_hud.open_chat(wants_all, team.size() - 1, people.size() - 1)


## Anyone may stop the match for a moment, and anyone may let it go on.
func _toggle_pause() -> void:
	sim.set_pause(sim.pause().is_empty())


func _specialize(specialization: int) -> void:
	sim.specialize(specialization)
	Sounds.play("ready")


func _choose(fork: int, option: int) -> void:
	sim.choose(fork, option)
	Sounds.play("ready")


## The tree. In other matches, the selected buildings, or the Core.
func _upgrade() -> void:
	if sim.has_works():
		_hud.toggle_tree()
		return
	if not _is_building_selected():
		if sim.upgrade_seconds() > 0.0:
			sim.cancel_upgrade()
		else:
			sim.upgrade_core()
		return
	_upgrade_buildings(selection)


func _upgrade_buildings(ids: PackedInt32Array) -> void:
	var metal := sim.metal()
	for id in ids:
		var building := sim.building(id)
		if building.is_empty() or building.built < 1.0 or building.price < 0.0:
			continue
		if building.price > metal:
			_hud.say("Not enough metal")
			return
		metal -= building.price
		sim.upgrade_building(id)
		Sounds.play("place")


## One of the own buildings that can be upgraded.
func _is_building_selected() -> bool:
	return not selection.is_empty() and not sim.building(selection[0]).is_empty()


func _recall() -> void:
	if sim.commander() >= 0 and sim.has_cores():
		_cancel()
		sim.recall()
		Sounds.play("order")


func _learn(ability: int) -> void:
	if sim.can_learn(ability):
		sim.learn(ability)
		Sounds.play("place")
	elif sim.has_works():
		_explain_lock(ability)


func _explain_lock(ability: int) -> void:
	var level := sim.learn_level(ability)
	if level == 0:
		_hud.say("This ability has its highest rank")
	elif level > sim.commander_level():
		_hud.say(tr("You can learn this from level %d") % level)
	else:
		_hud.say("You get a point with the next level")


func _press_ability(ability: int, is_pressed: bool) -> void:
	if is_pressed:
		_aim(ability)
	if _mode == Mode.AIM and _ability == ability and is_pressed != Settings.read("controls/hold_to_aim"):
		_cast()


func _do(action: String) -> void:
	match action:
		"attack":
			_arm_attack()
		"stop":
			sim.order_stop(selection)
		"recall":
			_recall()
		"build":
			_toggle_build_menu()
		"jump":
			if sim.commander() >= 0:
				selection = [sim.commander()]
				_camera.jump_to(_commander_place(sim.alpha()))
		"follow":
			_follow = not _follow
		"upgrade":
			_upgrade()
		"pause":
			_toggle_pause()
		"repeat":
			_hud.toggle_repeat(sim)
		"help":
			_hud.toggle_help()
		"chat":
			_open_chat(Input.is_key_pressed(KEY_SHIFT))
		_:
			var item := action.trim_prefix("item_").to_int() - 1
			if item > 2 or not _hud.take_choice(item):
				_hud.use_item(item)


## Escape: whatever is open or armed comes first, then the menu.
func _go_back() -> void:
	if _hud.go_back():
		return
	if _mode == Mode.NONE and _line_from == Vector2.INF and not _hud.is_build_menu_open():
		_hud.toggle_menu()
	_cancel()
	_hud.show_build_menu(false)


func _click_minimap(place: Vector2) -> void:
	_follow = false
	if _mode == Mode.ATTACK:
		sim.order_move(selection, place, Input.is_key_pressed(KEY_SHIFT), true)
		Sounds.play("order")
		_cancel()
	else:
		_camera.jump_to(place)


func _order_to(place: Vector2) -> void:
	if _are_factories_selected():
		sim.set_rally(selection, place, false)
	else:
		sim.order_move(selection, place, Input.is_key_pressed(KEY_SHIFT), false)
	Sounds.play("order")


## 1 is always the commander; the other numbers are free for groups.
func _handle_number(number: int, assign: bool) -> void:
	if number < 1 or number > 9:
		return
	if number == 1:
		if sim.commander() < 0:
			return
		selection = [sim.commander()]
	elif assign:
		_groups[number] = selection
		return
	elif _groups.has(number):
		selection = sim.living(_groups[number])
	else:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if number == _last_number and now - _last_number_time < JUMP_SECONDS and not selection.is_empty():
		var at := sim.unit_position(selection[0], 1.0)
		_camera.jump_to(Vector2(at.x, at.z))
	_last_number = number
	_last_number_time = now


## A unit to queue or a building to place, from the panel or its key.
func _use_item(kind: int, count: int) -> void:
	if sim.has_works():
		return
	if _hud.is_build_menu_open():
		_choose_structure(kind)
	elif sim.factories().is_empty():
		_hud.say(tr("Build a factory first (%s)") % Settings.key_label("build"))
	else:
		sim.produce(_selected_factory(), kind, count)


func _selected_factory() -> int:
	return selection[0] if _are_factories_selected() else -1


func _are_factories_selected() -> bool:
	return not selection.is_empty() and sim.unit_kind(selection[0]) == GameSim.FACTORY


func _why_not_there() -> String:
	if _structure == GameSim.FACTORY and _ground_at(_mouse()).distance_to(sim.core(0)) > sim.base_radius():
		return "Factories have to be near your Core"
	return "No room here"


func _press_left(point: Vector2) -> void:
	match _mode:
		Mode.AIM:
			_cast()
		Mode.ATTACK:
			_area_start = _ground_at(point)
		Mode.BUILD:
			var at := _ground_at(point)
			if sim.can_build(_structure, at):
				sim.build(_structure, at)
				if _structure != GameSim.FACTORY:
					Sounds.play("place")
				if not Input.is_key_pressed(KEY_SHIFT):
					_cancel()
					_hud.show_build_menu(false)
			else:
				_hud.say("Not enough metal" if sim.metal() < sim.cost(_structure) else _why_not_there())
		Mode.NONE:
			_drag_start = point


func _release_left(point: Vector2, shift: bool) -> void:
	if _area_start != Vector2.INF:
		var radius := _area_start.distance_to(_ground_at(point))
		if _are_factories_selected():
			sim.set_rally(selection, _area_start, true)
		elif radius > MIN_AREA:
			sim.order_attack_area(selection, _area_start, radius)
		else:
			var screen := get_viewport().get_visible_rect().size
			var enemy := sim.unit_at(_camera.view_projection(), screen, point, CLICK_REACH, GameSim.ENEMY)
			if enemy >= 0 and not shift and not (sim.unit_kind(enemy) == GameSim.CORE and sim.is_core_guarded(1)):
				sim.order_attack(selection, enemy)
			else:
				sim.order_move(selection, _area_start, shift, true)
		_show_marker(_area_start, true)
		_cancel()
	elif _drag_start != Vector2.INF:
		_finish_selection(point, shift)


func _press_right(point: Vector2, shift: bool) -> void:
	if _mode != Mode.NONE:
		_cancel()
		return
	if _is_commander_selected_alone() or selection.size() < 2 or _are_factories_selected():
		_right_click(point, shift)
	else:
		# Could become a line; decided when the button is released.
		_line_from = point


func _release_right(shift: bool) -> void:
	_steer_wait = INF
	if _line.size() > 1:
		sim.order_line(selection, _line, shift, Input.is_key_pressed(KEY_ALT))
	elif _line_from != Vector2.INF:
		_right_click(_line_from, shift)
	_drop_line()


func _drop_line() -> void:
	_line_from = Vector2.INF
	_line.clear()
	_line_is_new = true


func _drag(point: Vector2) -> void:
	if _drag_start != Vector2.INF:
		var rect := Rect2(_drag_start, point - _drag_start).abs()
		if rect.size.length() > DRAG_THRESHOLD:
			_hud.show_drag_box(rect)
	if _line_from != Vector2.INF and (not _line.is_empty() or point.distance_to(_line_from) > DRAG_THRESHOLD):
		if _line.is_empty():
			_line.append(_ground_at(_line_from))
		var at := _ground_at(point)
		if _line[-1].distance_to(at) > 0.6:
			_line.append(at)
			_line_is_new = true


func _cancel() -> void:
	_mode = Mode.NONE
	_area_start = Vector2.INF
	_drop_line()


## In fullscreen the pointer must not slip onto a second monitor while panning.
func _update_mouse_mode() -> void:
	var is_free: bool = get_window().mode == Window.MODE_WINDOWED or not Settings.read("controls/edge_pan")
	var mode := Input.MOUSE_MODE_VISIBLE if is_free else Input.MOUSE_MODE_CONFINED
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


## A crosshair over everything that can be attacked.
func _update_cursor() -> void:
	_update_mouse_mode()
	var is_attack := _mode == Mode.ATTACK
	if _mode == Mode.NONE and not selection.is_empty():
		var screen := get_viewport().get_visible_rect().size
		is_attack = sim.unit_at(_camera.view_projection(), screen, _mouse(), CLICK_REACH, GameSim.ENEMY) >= 0
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if is_attack else Input.CURSOR_ARROW)


## The ground at the corners of the screen, clockwise.
func _visible_ground() -> PackedVector2Array:
	var screen := get_viewport().get_visible_rect().size
	return [_ground_at(Vector2.ZERO), _ground_at(Vector2(screen.x, 0)), _ground_at(screen), _ground_at(Vector2(0, screen.y))]


# ------------------------------------------------------------ abilities, building


## Show where an ability would go. Releasing the key or clicking casts it.
func _aim(ability: int) -> void:
	if sim.commander() < 0:
		return
	if sim.rank(ability) == 0:
		# The player wants this one, so the point goes here.
		_learn(ability)
		return
	if sim.cooldown(ability) > 0.0:
		Sounds.play("deny")
		return
	_cancel()
	_ability = ability
	if sim.has_second_use(ability):
		_cast()
		return
	_mode = Mode.AIM


func _cast() -> void:
	sim.cast(_ability, _aim_point())
	Sounds.play_commander(sim.commander_kind(), str(_ability + 1), sim.unit_position(sim.commander(), 1.0), true)
	# Follow-up steering would walk back out of a dash.
	if sim.ability_aim(_ability) in [GameSim.AIM_DASH, GameSim.AIM_LEAP]:
		_steer_wait = maxf(_steer_wait, 0.35) if _steer_wait != INF else INF
	_cancel()


func _arm_attack() -> void:
	_cancel()
	_mode = Mode.ATTACK


func _toggle_build_menu() -> void:
	if sim.has_works():
		return
	_cancel()
	_hud.show_build_menu(not _hud.is_build_menu_open())


func _choose_structure(kind: int) -> void:
	_cancel()
	_mode = Mode.BUILD
	_structure = kind


## Draw the preview for whatever the player is about to do onto the ground.
func _update_aim(alpha: float) -> void:
	var circles: Array[Vector4] = []
	var color := FIRE
	var line_width := 0.0
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var mouse := _ground_at(_mouse())
	if sim.commander() >= 0:
		from = _commander_place(alpha)
	elif _mode == Mode.AIM or _mode == Mode.BUILD and _structure != GameSim.FACTORY:
		_cancel()
	match _mode:
		Mode.AIM:
			mouse = _aim_point()
			color = Commanders.of(sim.commander_kind()).charge_colors[1]
			var reach := sim.ability_range(_ability)
			var radius := sim.ability_radius(_ability)
			var aim := sim.ability_aim(_ability)
			match aim:
				GameSim.AIM_LINE, GameSim.AIM_DASH:
					var way := mouse - from
					var length := reach if aim == GameSim.AIM_LINE else clampf(way.length(), 5.0, reach)
					to = from + way.normalized() * length
					line_width = radius
				GameSim.AIM_AROUND:
					circles.append(Vector4(from.x, from.y, radius, 2))
				GameSim.AIM_AREA when sim.needs_victim(_ability):
					# Show who is going to be the victim.
					circles.append(Vector4(from.x, from.y, reach, 1))
					var at := from + (mouse - from).limit_length(reach)
					circles.append(Vector4(at.x, at.y, radius, 1))
					var victim := sim.victim(_ability, mouse)
					if victim != Vector3.ZERO:
						circles.append(Vector4(victim.x, victim.y, victim.z + 1.2, 2))
				GameSim.AIM_WALL:
					# Show how the wall will stand.
					var way := (mouse - from).normalized()
					var at := from + (mouse - from).limit_length(reach)
					circles.append(Vector4(from.x, from.y, reach, 1))
					from = at - way.orthogonal() * radius
					to = at + way.orthogonal() * radius
					line_width = WALL_WIDTH
				GameSim.AIM_AREA, GameSim.AIM_LEAP:
					var at := from + (mouse - from).limit_length(reach)
					circles.append(Vector4(from.x, from.y, reach, 1))
					circles.append(Vector4(at.x, at.y, radius, 2))
		Mode.ATTACK:
			color = ATTACK_RED
			if _area_start != Vector2.INF:
				var radius := _area_start.distance_to(mouse)
				if radius > MIN_AREA:
					circles.append(Vector4(_area_start.x, _area_start.y, radius, 2))
			else:
				circles.append(Vector4(mouse.x, mouse.y, 1.6 * _marker_scale(), 1))
				if selection.has(sim.commander()):
					circles.append(Vector4(from.x, from.y, sim.reach(sim.commander_kind()), 1))
		Mode.BUILD:
			color = GOOD if sim.can_build(_structure, mouse) else BAD
			circles.append(Vector4(mouse.x, mouse.y, sim.unit_radius(_structure) + 0.4, 2))
			if _structure == GameSim.FACTORY:
				var core := sim.core(0)
				circles.append(Vector4(core.x, core.y, sim.base_radius(), 1))
			else:
				circles.append(Vector4(mouse.x, mouse.y, sim.reach(_structure), 1))
				circles.append(Vector4(from.x, from.y, sim.build_range(), 1))
		Mode.NONE:
			if _is_building_selected() and not _are_factories_selected():
				color = GOOD
				var place := sim.unit_position(selection[0], 1.0)
				var reach := sim.reach(sim.unit_kind(selection[0]))
				if reach > 0.0:
					circles.append(Vector4(place.x, place.z, reach, 1))
			elif _are_factories_selected():
				color = GOOD
				for factory in sim.factories():
					if factory.id == selection[0]:
						from = Vector2(sim.unit_position(factory.id, 1.0).x, sim.unit_position(factory.id, 1.0).z)
						to = factory.rally
						line_width = 0.5 * _marker_scale()
			elif sim.commander() >= 0 and sim.is_wreck_near():
				color = SALVAGE
				circles.append(Vector4(from.x, from.y, sim.own_reclaim_radius(), 1))
	_scenery.aim_line(from, to, line_width, line_width == WALL_WIDTH)
	_scenery.aim_circles(circles, color)
	_show_places()


# ------------------------------------------------------------- selection, orders


func _finish_selection(end: Vector2, add: bool) -> void:
	var rect := Rect2(_drag_start, end - _drag_start).abs()
	_drag_start = Vector2.INF
	_hud.hide_drag_box()
	var view := _camera.view_projection()
	var screen := get_viewport().get_visible_rect().size
	var found: PackedInt32Array
	if rect.size.length() > DRAG_THRESHOLD:
		found = sim.units_in_rect(view, screen, rect, -1)
		# A box around the army means the army. The commander only comes along when
		# clicked, or when nothing else is in the box.
		if found.size() > 1:
			found.erase(sim.commander())
	else:
		var id := sim.unit_at(view, screen, end, CLICK_REACH, GameSim.OWN)
		if id >= 0 and _is_double_click:
			# Everything of this type that is on the screen.
			found = sim.units_in_rect(view, screen, Rect2(Vector2.ZERO, screen), sim.unit_kind(id))
		elif id >= 0:
			found.append(id)
		elif sim.has_factories():
			var ally := sim.unit_at(view, screen, end, CLICK_REACH, GameSim.ALLY)
			if ally >= 0 and sim.unit_kind(ally) == GameSim.CORE:
				found.append(ally)
	if found.is_empty():
		return
	if add:
		var known := {}
		for id in found:
			known[id] = true
		for id in selection:
			if not known.has(id):
				found.append(id)
	selection = found


func _right_click(point: Vector2, queue: bool) -> void:
	if _are_factories_selected():
		sim.set_rally(selection, _ground_at(point), false)
		_show_marker(_ground_at(point), false)
		return
	# Buildings cannot go anywhere, so this is meant for the commander.
	var is_core := not selection.is_empty() and sim.unit_kind(selection[0]) == GameSim.CORE
	if (is_core or _is_building_selected()) and sim.commander() >= 0:
		selection = [sim.commander()]
	var screen := get_viewport().get_visible_rect().size
	var enemy := sim.unit_at(_camera.view_projection(), screen, point, CLICK_REACH, GameSim.ENEMY)
	if enemy >= 0 and sim.unit_kind(enemy) == GameSim.CORE and sim.is_core_guarded(1):
		_hud.say("Its bastions protect it")
	elif enemy >= 0 and not queue:
		sim.order_attack(selection, enemy)
		var at := sim.unit_position(enemy, 1.0)
		_show_marker(Vector2(at.x, at.z), true)
		return
	var target := _ground_at(point)
	sim.order_move(selection, target, queue, false)
	_show_marker(target, false)
	if not queue and _is_commander_selected_alone():
		_steer_wait = STEER_DELAY


func _steer_commander(delta: float) -> void:
	_steer_wait -= delta
	if _steer_wait <= 0.0:
		_steer_wait = STEER_INTERVAL
		if _is_commander_selected_alone():
			sim.order_move(selection, _ground_at(_mouse()), false, false)


func _is_commander_selected_alone() -> bool:
	return selection.size() == 1 and selection[0] == sim.commander()


func _commander_place(alpha: float) -> Vector2:
	var at := sim.unit_position(sim.commander(), alpha)
	return Vector2(at.x, at.z)


func _mouse() -> Vector2:
	return get_viewport().get_mouse_position()


## Where the mouse points, also next to the map. So an ability always goes in the right direction,
## and as far as it can.
func _aim_point() -> Vector2:
	return sim.raycast(_camera.project_ray_origin(_mouse()), _camera.project_ray_normal(_mouse()))


func _ground_at(screen_point: Vector2) -> Vector2:
	return sim.raycast_ground(
		_camera.project_ray_origin(screen_point),
		_camera.project_ray_normal(screen_point),
	)


# --------------------------------------------------------------------- feedback


## Things on the ground grow with the distance, to stay visible from far away.
func _marker_scale() -> float:
	return maxf(1.0, _camera.distance / 45.0)


func _show_marker(at: Vector2, attack: bool) -> void:
	if _steer_wait == INF:
		Sounds.play("order")
	if _marker_tween:
		_marker_tween.kill()
	var material: StandardMaterial3D = _marker.mesh.surface_get_material(0)
	material.albedo_color = ATTACK_RED if attack else MOVE_GREEN
	var size := _marker_scale()
	_marker.position = Vector3(at.x, sim.ground_height(at) + 0.15, at.y)
	_marker.scale = Vector3.ONE * 1.6 * size
	_marker.show()
	_marker_tween = create_tween()
	_marker_tween.tween_property(_marker, "scale", Vector3.ONE * 0.3 * size, 0.3)
	_marker_tween.tween_callback(_marker.hide)


## The commander lights up the ground around it; Kiln more so when it is hot.
func _update_furnace_light(alpha: float) -> void:
	_furnace_light.visible = sim.commander() >= 0 and _camera.distance < ICONS_ONLY
	if _furnace_light.visible:
		_furnace_light.position = sim.unit_position(sim.commander(), alpha) + Vector3(0, 2.6, 0)
		_furnace_light.light_energy = 0.7 + (sim.charge() * 3.0 if sim.commander_kind() == GameSim.KILN else 0.0)


func _make_place_markers() -> MultiMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.albedo_color = MOVE_GREEN
	var line := MeshInstance3D.new()
	line.mesh = _line_mesh
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = EffectMeshes.spot()
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return multimesh


## The line that is being drawn, and where each unit will stand and look.
func _show_places() -> void:
	if not _line_is_new:
		return
	_line_is_new = false
	var spots: PackedFloat32Array
	if _line.size() > 1:
		spots = sim.preview_line(selection, _line)
	@warning_ignore("integer_division")
	_places.instance_count = spots.size() / 12
	if not spots.is_empty():
		_places.buffer = spots
	_line_mesh.clear_surfaces()
	if _line.size() < 2:
		return
	var half := 0.12 * _marker_scale()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _line.size():
		var way := _line[mini(i + 1, _line.size() - 1)] - _line[maxi(i - 1, 0)]
		var side := way.orthogonal().normalized() * half
		for at: Vector2 in [_line[i] - side, _line[i] + side]:
			_line_mesh.surface_add_vertex(Vector3(at.x, sim.ground_height(at) + 0.12, at.y))
	_line_mesh.surface_end()
