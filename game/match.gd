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
const ABILITY_KEYS: Array[Key] = [KEY_Q, KEY_W, KEY_E, KEY_R]
const SLAG_SHOT := 0
const STOKE := 1
const PISTON_DASH := 2
const ERUPTION := 3
const FIRE := Color(1.0, 0.55, 0.15)
const ATTACK_RED := Color(1.0, 0.25, 0.15)
const GOOD := Color(0.35, 1.0, 0.45)
const BAD := Color(1.0, 0.2, 0.15)
const MOVE_GREEN := Color(0.45, 1.0, 0.5)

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
var _commander_was_alive := true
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
	_places = _make_place_markers()

	_hud.ability_clicked.connect(_aim)
	_hud.attack_clicked.connect(_arm_attack)
	_hud.stop_clicked.connect(func() -> void: sim.order_stop(selection))
	_hud.build_menu_clicked.connect(_toggle_build_menu)

	_hud.item_clicked.connect(_use_item)
	_hud.factory_clicked.connect(func(id: int) -> void: selection = [id])
	_hud.leave_clicked.connect(session.leave)
	_hud.end_clicked.connect(session.back_to_lobby)
	_hud.build(sim, session.lobby().get("is_host", false))

	if sim.commander() >= 0:
		selection = [sim.commander()]
	_camera.bounds = sim.map_size()
	_camera.jump_to(sim.base())
	_update_mouse_mode()


func _process(delta: float) -> void:
	_steer_commander(delta)
	if sim.poll():
		_after_tick()
	var alpha := sim.alpha()
	if _follow and sim.commander() >= 0:
		_camera.jump_to(_commander_place(alpha))
	_camera.update(delta)

	var distance := _camera.distance
	var models := distance < ICONS_ONLY
	sim.set_view(models, distance > ICONS_FROM)
	_sun.shadow_enabled = models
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
	_hud.show_names(sim.commander_names(alpha), _camera)


func _after_tick() -> void:
	_view.update_tick(sim)
	_scenery.update_cores(sim)
	_fog_image.set_data(_fog_image.get_width(), _fog_image.get_height(), false, Image.FORMAT_RG8, sim.fog_data())
	_fog_texture.update(_fog_image)

	var living := sim.living(selection)
	if living.size() != selection.size():
		selection = living
	var is_alive := sim.commander() >= 0
	if is_alive and not _commander_was_alive and selection.is_empty():
		selection = [sim.commander()]
	_commander_was_alive = is_alive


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
		var ability := ABILITY_KEYS.find(event.keycode)
		if ability >= 0 and event.pressed:
			_aim(ability)
		elif ability >= 0 and _mode == Mode.AIM and _ability == ability:
			_cast()
		elif event.pressed and _hud.use_item_key(event.physical_keycode):
			pass
		elif event.pressed:
			_handle_key(event)


func _handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_A:
			_arm_attack()
		KEY_S:
			sim.order_stop(selection)
		KEY_B:
			_toggle_build_menu()
		KEY_SPACE:
			if sim.commander() >= 0:
				selection = [sim.commander()]
				_camera.jump_to(_commander_place(sim.alpha()))
		KEY_F:
			_follow = not _follow
		KEY_U:
			if sim.upgrade_seconds() > 0.0:
				sim.cancel_upgrade()
			else:
				sim.upgrade_core()
		KEY_T:
			_hud.toggle_repeat(sim)
		KEY_ESCAPE:
			if _mode == Mode.NONE and _line_from == Vector2.INF and not _hud.is_build_menu_open():
				_hud.toggle_menu()
			_cancel()
			_hud.show_build_menu(false)
		KEY_H:
			_hud.toggle_help()
		_:
			_handle_number(event.keycode - KEY_0, event.ctrl_pressed or event.meta_pressed)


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
	if _hud.is_build_menu_open():
		_choose_structure(kind)
	elif sim.factories().is_empty():
		_hud.say("Build a factory first (B)")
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
	var windowed := get_window().mode == Window.MODE_WINDOWED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if windowed else Input.MOUSE_MODE_CONFINED


# ------------------------------------------------------------ abilities, building


## Show where an ability would go. Releasing the key or clicking casts it.
func _aim(ability: int) -> void:
	if sim.commander() >= 0 and sim.cooldown(ability) <= 0.0:
		_cancel()
		_mode = Mode.AIM
		_ability = ability


func _cast() -> void:
	sim.cast(_ability, _ground_at(_mouse()))
	# Follow-up steering would walk back out of a dash.
	if _ability == PISTON_DASH:
		_steer_wait = maxf(_steer_wait, 0.35) if _steer_wait != INF else INF
	_cancel()


func _arm_attack() -> void:
	_cancel()
	_mode = Mode.ATTACK


func _toggle_build_menu() -> void:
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
			var reach := sim.ability_range(_ability)
			var radius := sim.ability_radius(_ability)
			match _ability:
				SLAG_SHOT, PISTON_DASH:
					var way := mouse - from
					var length := reach if _ability == SLAG_SHOT else clampf(way.length(), 5.0, reach)
					to = from + way.normalized() * length
					line_width = radius
				STOKE:
					circles.append(Vector4(from.x, from.y, radius, 2))
				ERUPTION:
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
					circles.append(Vector4(from.x, from.y, sim.reach(GameSim.COMMANDER), 1))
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
			if _are_factories_selected():
				color = GOOD
				for factory in sim.factories():
					if factory.id == selection[0]:
						from = Vector2(sim.unit_position(factory.id, 1.0).x, sim.unit_position(factory.id, 1.0).z)
						to = factory.rally
						line_width = 0.5 * _marker_scale()
	_scenery.aim_line(from, to, line_width)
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
	var screen := get_viewport().get_visible_rect().size
	var enemy := sim.unit_at(_camera.view_projection(), screen, point, CLICK_REACH, GameSim.ENEMY)
	if enemy >= 0 and not queue:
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


## The commander lights up the ground around it, more so when it is hot.
func _update_furnace_light(alpha: float) -> void:
	_furnace_light.visible = sim.commander() >= 0 and _camera.distance < ICONS_ONLY
	if _furnace_light.visible:
		_furnace_light.position = sim.unit_position(sim.commander(), alpha) + Vector3(0, 2.6, 0)
		_furnace_light.light_energy = 0.7 + sim.heat() * 3.0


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
