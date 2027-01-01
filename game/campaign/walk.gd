class_name Walk
extends Node3D
## The first level of the campaign: the night God died. Kiln walks past ten thousand children
## who stand in line for the fire, shuts the door, and leads them out with the last ember.
## Nobody fights here, so it needs no server.
##
## On the way out, the ember is light, warmth and clock at once: children wake where its light
## falls and follow, and it burns down faster the more of them there are. Wrecks feed it. When
## it is almost out, one of them steps into it; Nils is the first. Nobody can lose; what counts
## is how many come out.

signal ended(is_done: bool)

enum Part { IN, DOOR, DYING, SEEK, TAKE, OUT, END }
## LINE: on the way into the furnace.
enum Mind { COLD, LINE, WARM, BURNING, GONE }

const SPEED := 7.4
## On the way in, there is time to listen.
const CALM := 0.8
## While somebody speaks, Kiln slows down to listen.
const LISTENING := 0.5
const SIZE := 1.15
const BOT_SIZE := 1.35
## Seconds until a full ember is out, for Kiln alone, and how much each follower adds.
const EMBER_SECONDS := 21.0
const EMBER_SHARE := 0.010
## What a wreck and a follower give, and when the next follower steps in.
const WRECK := 0.45
const BODY := 0.2
const LAST := 0.07
const LIGHT := Vector2(9.0, 27.0)
const FEED_REACH := 6.5
## Followers outside of the light for this long go cold again.
const COLD_SECONDS := 2.2
const STEP := 2.6
## A conversation about a place that is this far behind Kiln is not held any more.
const STALE := 55.0
const NARROW := 7.5
const WIDE := 25.0
const YOUNG_Z := -100.0
const GATE_Z := -158.0

## Where each conversation of the way in and of the way out begins.
const WAY_IN := [[-3.0, "walk_day"], [-54.0, "walk_bell"], [-90.0, "walk_mother"], [-148.0, "walk_order"], [-188.0, "walk_line"], [-224.0, "walk_gate"], [-256.0, "walk_storm"]]
const WAY_OUT := [[-226.0, "walk_shadow"], [-84.0, "walk_where"], [-36.0, "walk_plain"]]
## These are held even if Kiln has walked on.
const NEEDED: Array[String] = ["walk_oda_1", "walk_who_1", "walk_where_1", "walk_plain_1"]
## The wind nearly puts the ember out here, and Nils steps in.
const WIND_Z := -128.0
const WIND_LEFT := 0.03
## Those with a name wake from further away, and do not get lost.
const NAMED_REACH := 14.0
class Engine_:
	var kind := GameSim.BOT
	var at := Vector2.ZERO
	var yaw := 0.0
	var size := BOT_SIZE
	var mind := Mind.COLD
	var phase := 0.0
	var walk := 0.0
	var lost := 0.0
	var height := 0.0
	var burn := 0.0
	var from := Vector3.ZERO
	## Where somebody with a name walks, seen from Kiln: ahead, and to the side.
	var seat := Vector2.ZERO


class Wreck_:
	var at := Vector2.ZERO
	var node: Node3D
	var left := 1.0


var stage := WalkStage.new()
var part := Part.IN
## 1 is a full ember, 0 is out.
var ember := 1.0
var place := Vector2(0, 0)
## Where Kiln walks to; the driver of a test sets it as well.
var target := Vector2.INF
var burned := 0
var drain := EMBER_SECONDS
var wreck := WRECK

var _yaw := PI * 0.5
var _phase := 0.0
var _walk := 0.0
var _step := 0.0
var _heat := 0.0
var _shake := 0.0
var _camera := Camera3D.new()
var _around := 0.0
var _rise := 0.0
## The camera stands this far to the right, so that Kiln does not hide the ember in the ash.
var _aside := 0.0
var _kiln: MultiMeshInstance3D
var _saints: Dictionary[int, MultiMeshInstance3D] = {}
var _engines: Array[Engine_] = []
var _oda: Engine_
var _bram: Engine_
var _ilse: Engine_
var _nils: Engine_
var _has_wind := false
var _warm: Dictionary[int, MultiMeshInstance3D] = {}
var _cold: Dictionary[int, MultiMeshInstance3D] = {}
var _wrecks: Array[Wreck_] = []
var _crystal := Node3D.new()
var _fire := OmniLight3D.new()
var _marker: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _random := RandomNumberGenerator.new()

var _front := CanvasLayer.new()
var _speaker := Style.title("", 26, Style.EMBER)
var _text := Style.label("", 30)
var _hint := Style.label("", 20, Color(Style.BONE, 0.7))
var _title := Style.title("", 84, Style.WHITE_HEAT)
var _menu: Overlay
## Pairs of the lines of a conversation and the place on the road where it was asked for.
var _queue: Array[Array] = []
var _lines: Array[String] = []
var _said := {}
var _pause := 1.5
var _words: Tween
var _heart := 0.0
var _feeding := 0.0
var _is_steering := false
var _wind := AudioStreamPlayer.new()
var _feet := AudioStreamPlayer.new()


func _ready() -> void:
	# The menu works while everything else stands still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.seed = 5
	add_child(stage)
	_kiln = WalkStage.unit(GameSim.KILN)
	add_child(_kiln)
	_place_saints()
	_place_engines()
	_place_wrecks()
	_build_ember()
	_build_marker()
	_build_text()
	_camera.fov = 54.0
	_camera.far = 1100.0
	_camera.current = true
	add_child(_camera)
	for player: AudioStreamPlayer in [_wind, _feet]:
		player.bus = "World"
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(player)
	var wind: AudioStreamOggVorbis = load("res://game/audio/ambience.ogg")
	wind.loop = true
	_wind.stream = wind
	_wind.volume_linear = 0.25
	_wind.play()
	_feet.stream = load("res://game/audio/giant_step.wav")
	_feet.pitch_scale = 0.9
	_feet.volume_linear = 0.2
	Sounds.music("hymn")
	_update_view(1.0)
	_show_title()
	_show_hint("Hold the right mouse button and Kiln walks there. The arrow keys work too.", 9.0)


func _exit_tree() -> void:
	get_tree().paused = false
	Sounds.duck(false)
	Sounds.speak(null)


# --------------------------------------------------------------------- who is there


func _place_saints() -> void:
	for saint: Array in [
		[GameSim.TOLL, Vector3(WalkStage.road(-54) + 11.5, 0, -52), 150.0, 1.3],
		[GameSim.BROOD, Vector3(WalkStage.road(YOUNG_Z) - 13.0, 0, YOUNG_Z), 20.0, 1.3],
		[GameSim.PARAGON, Vector3(WalkStage.road(GATE_Z) + 10.5, 0, GATE_Z), 180.0, 1.3],
		[GameSim.SHRIKE, Vector3(WalkStage.road(-230) - 15.0, 5.6, -230), 10.0, 1.25],
		[GameSim.TEMPEST, Vector3(WalkStage.road(-276) + 17.5, 7.0, -276), 170.0, 1.35],
		[GameSim.BARROW, Vector3(WalkStage.road(-262) + 15.0, 0, -262), 160.0, 1.3],
	]:
		var node := WalkStage.unit(saint[0])
		node.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(saint[2])).scaled(Vector3.ONE * float(saint[3])), saint[1]))
		add_child(node)
		_saints[saint[0]] = node
	# Barrow comes when there are dead to bury.
	_saints[GameSim.BARROW].hide()
	var iron := LowPoly.new()
	var rock: Vector3 = Vector3(WalkStage.road(-230) - 15.0, -1, -230)
	iron.prism(LowPoly.at(rock, Vector3(0, 20, 0)), 6, 6.5, 3.6, 6.6)
	# Chains hold Tempest above the ground.
	var hook := Vector3(WalkStage.road(-276) + 17.5, 0, -276)
	for side: float in [-1.0, 1.0]:
		iron.beam(hook + Vector3(side * 9, -1, -3), hook + Vector3(side * 6.5, 22, -3), Vector2(1.6, 1.6), Vector2(0.6, 0.6))
		for k in 7:
			var from := hook + Vector3(side * 6.5, 21, -3)
			var to := hook + Vector3(side * 1.4, 10.5, 0)
			iron.beam(from.lerp(to, k / 7.0), from.lerp(to, (k + 0.8) / 7.0), Vector2(0.5, 0.22) if k % 2 == 0 else Vector2(0.22, 0.5))
	var node := MeshInstance3D.new()
	node.mesh = iron.commit()
	node.material_override = WalkStage.matte(Color(0.085, 0.075, 0.085))
	add_child(node)


## Those next to the road, who can wake again. The others stand on the plain.
func _place_engines() -> void:
	for row in 37:
		var z := -24.0 - row * 8.2
		for side: float in [-1.0, 1.0]:
			for column in 2:
				var at := Vector2(WalkStage.road(z) + side * (11.0 + column * 4.4), z + _random.randf_range(-1.6, 1.6))
				if not _is_taken(at):
					_add_engine(GameSim.TANK if (row * 2 + column) % 9 == 4 else GameSim.BOT, at, PI * 0.5)
	# The guard of Paragon, in perfect ranks.
	for side: float in [-1.0, 1.0]:
		for row in 5:
			for column in 2:
				_add_engine(GameSim.BOT, Vector2(WalkStage.road(GATE_Z) + side * (17.0 + column * 2.6), GATE_Z + 6 - row * 2.6), PI if side > 0.0 else 0.0)
	# Those with a name. They stand closer to the road than the others.
	_ilse = _add_named(GameSim.BOT, -212.0, 8.6, Vector2(-5.0, -4.5))
	_bram = _add_named(GameSim.TANK, -182.0, -9.4, Vector2(6.0, 4.5))
	_nils = _add_named(GameSim.BOT, -172.0, 8.6, Vector2(-5.0, 4.0))
	_oda = _add_named(GameSim.WASP, -352.0, 8.0, Vector2(3.0, -5.0))
	_oda.size = 1.25
	for kind: int in [GameSim.BOT, GameSim.TANK, GameSim.WASP]:
		var count := _engines.filter(func(engine: Engine_) -> bool: return engine.kind == kind).size()
		_warm[kind] = WalkStage.unit(kind, count)
		_cold[kind] = stage.stand(kind, [])
		_cold[kind].multimesh.instance_count = count
		for i in count:
			_cold[kind].multimesh.set_instance_custom_data(i, Color(_random.randf(), 0, 0, 0))
		add_child(_warm[kind])
		add_child(_cold[kind])


func _add_named(kind: int, z: float, side: float, seat: Vector2) -> Engine_:
	var engine := _add_engine(kind, Vector2(WalkStage.road(z) + side, z), PI * 0.5)
	engine.seat = seat
	return engine


func _add_engine(kind: int, at: Vector2, yaw: float) -> Engine_:
	var engine := Engine_.new()
	engine.kind = kind
	engine.at = at
	engine.yaw = yaw
	engine.phase = _random.randf_range(0, TAU)
	_engines.append(engine)
	return engine


## Whether a saint, the bell or the guard stand here.
func _is_taken(at: Vector2) -> bool:
	for node: MultiMeshInstance3D in _saints.values():
		var saint := node.multimesh.get_instance_transform(0).origin
		if at.distance_to(Vector2(saint.x, saint.z)) < 9.0:
			return true
	return absf(at.y - GATE_Z) < 9.0


## They fall in the night. Some lie on the road, and most of them far from it.
func _place_wrecks() -> void:
	for spot: Array in [[-306, -4], [-272, 9], [-250, -17], [-232, 14], [-206, 5], [-196, -20], [-172, 7], [-140, 19], [-132, -8], [-86, 18], [-74, -19], [-62, 5], [-34, -11]]:
		var wreck := Wreck_.new()
		wreck.at = Vector2(WalkStage.road(spot[0]) + spot[1], spot[0])
		wreck.node = Node3D.new()
		wreck.node.position = Vector3(wreck.at.x, 0, wreck.at.y)
		wreck.node.hide()
		add_child(wreck.node)
		var heap := MeshInstance3D.new()
		heap.mesh = UnitMeshes.build(GameSim.TANK)
		heap.material_override = WalkStage.matte(Color(0.12, 0.115, 0.13))
		heap.transform = Transform3D(Basis.from_euler(Vector3(_random.randf_range(0.5, 0.9), _random.randf_range(0, TAU), 0.5)).scaled(Vector3.ONE * 1.7), Vector3(0, 0.5, 0))
		wreck.node.add_child(heap)
		# A last glow, so that one can find it in the dark.
		var glow := LowPoly.new()
		for k in 5:
			glow.box(LowPoly.at(Vector3(_random.randf_range(-1.4, 1.4), _random.randf_range(0.7, 1.8), _random.randf_range(-1.4, 1.4)), Vector3(30 * k, 20, 45)), Vector3(0.24, 0.5, 0.24))
		var embers := MeshInstance3D.new()
		embers.mesh = glow.commit()
		embers.material_override = WalkStage.shining(Color(1.5, 0.45, 0.08))
		wreck.node.add_child(embers)
		_wrecks.append(wreck)


func _build_ember() -> void:
	for layer: Array in [[1.0, Color(2.0, 0.85, 0.2)], [0.62, Color(2.6, 2.0, 1.2)]]:
		var mesh := LowPoly.new()
		mesh.prism(LowPoly.at(Vector3.ZERO), 5, layer[0], 0.0, layer[0] * 2.2)
		mesh.prism(LowPoly.at(Vector3.ZERO, Vector3(180, 0, 0)), 5, layer[0], 0.0, layer[0] * 1.5)
		var node := MeshInstance3D.new()
		node.mesh = mesh.commit()
		node.material_override = WalkStage.shining(layer[1])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_crystal.add_child(node)
	_crystal.position = WalkStage.HEARTH + Vector3(0, 1.8, 0)
	_crystal.hide()
	add_child(_crystal)
	_fire.light_color = Color(1.0, 0.5, 0.18)
	_fire.omni_attenuation = 0.8
	_fire.shadow_enabled = true
	_fire.hide()
	add_child(_fire)
	# What flies from the wrecks into the ember.
	for i in 14:
		var spark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.22
		spark.mesh = box
		spark.material_override = WalkStage.shining(Color(2.2, 0.8, 0.2))
		spark.hide()
		add_child(spark)
		_sparks.append(spark)


func _build_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75
	ring.outer_radius = 1.0
	ring.rings = 20
	ring.ring_segments = 3
	_marker = MeshInstance3D.new()
	_marker.mesh = ring
	_marker.material_override = WalkStage.shining(Style.EMBER)
	_marker.hide()
	add_child(_marker)


# -------------------------------------------------------------------- each moment


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	delta = minf(delta, 0.1)
	_move(delta)
	match part:
		Part.IN:
			_walk_in()
		Part.DOOR:
			if place.distance_to(Vector2(WalkStage.LEVER.x, WalkStage.LEVER.z)) < 5.5 and not _is_talking():
				_shut()
		Part.SEEK:
			if place.distance_to(Vector2(WalkStage.HEARTH.x, WalkStage.HEARTH.z)) < 4.5:
				_take()
		Part.OUT:
			_carry(delta)
	_move_engines(delta)
	_update_kiln()
	_update_ember(delta)
	_update_view(delta)
	_talk(delta)


func _is_talking() -> bool:
	return not _lines.is_empty() or not _queue.is_empty() or _pause > 0.0


func _can_walk() -> bool:
	return part in [Part.IN, Part.DOOR, Part.SEEK, Part.OUT]


func _move(delta: float) -> void:
	var wish := Vector2.ZERO
	if _can_walk():
		var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if keys != Vector2.ZERO:
			target = Vector2.INF
			# Up is always away from the camera.
			wish = keys.rotated(-_around)
		else:
			if _is_steering:
				target = _under_mouse()
			if target != Vector2.INF:
				var way := target - place
				wish = way.limit_length(1.0) if way.length() > 0.6 else Vector2.ZERO
	# Without fire, there is little strength.
	var speed := SPEED * (lerpf(0.62, 1.0, smoothstep(0.0, 0.2, ember)) if part == Part.OUT else CALM)
	if part == Part.IN and _is_talking():
		speed *= LISTENING
	_walk = lerpf(_walk, wish.length(), 1.0 - exp(-7.0 * delta))
	if wish.length() > 0.05:
		_yaw = lerp_angle(_yaw, -wish.angle(), 1.0 - exp(-7.0 * delta))
	var before := place
	place += wish * speed * delta
	place = _inside(place)
	var way_ := place.distance_to(before)
	_phase = fmod(_phase + way_ * PI / 2.2, TAU)
	_step += way_
	if _step > STEP:
		_step = 0.0
		_feet.pitch_scale = _random.randf_range(0.85, 0.95)
		_feet.play()
		_shake = maxf(_shake, 0.05)


func _inside(at: Vector2) -> Vector2:
	at.y = clampf(at.y, WalkStage.HEARTH.z + 2.0 if part not in [Part.IN, Part.DOOR] else -WalkStage.LENGTH, 0.0)
	var middle := WalkStage.road(at.y)
	var room := WIDE if part == Part.OUT and at.y > -330.0 else NARROW
	at.x = clampf(at.x, middle - room, middle + room)
	return at


## The ground under the mouse, or far away in that direction if it points at the sky.
func _under_mouse() -> Vector2:
	var mouse := get_viewport().get_mouse_position()
	var from := _camera.project_ray_origin(mouse)
	var way := _camera.project_ray_normal(mouse)
	if way.y < -0.03:
		var hit := from - way * from.y / way.y
		return Vector2(hit.x, hit.z)
	return place + Vector2(way.x, way.z).normalized() * 40.0


func _walk_in() -> void:
	for line: Array in WAY_IN:
		if place.y < line[0]:
			_say(line[1])
	if place.y < 26.0 - WalkStage.LENGTH:
		part = Part.DOOR
		_queue.clear()
		_say("walk_door")
		for engine in _engines:
			if engine.at.y < -236.0 and engine.seat == Vector2.ZERO:
				engine.mind = Mind.LINE
		stage.show_lever()
		_show_hint("Go to the lever and shut the door.", 12.0)


## Kiln shuts the door, and God starves behind it.
func _shut() -> void:
	part = Part.DYING
	target = Vector2.INF
	_queue.clear()
	_lines.clear()
	_marker.hide()
	_say("walk_no")
	await _wait(2.6)
	Sounds.play("place")
	_shake = 0.4
	await _wait(0.5)
	Sounds.play("fall")
	_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(stage, "door", 1.0, 2.4)
	await _wait(2.4)
	Sounds.play("explosion_big")
	_shake = 1.3
	_say("walk_shut")
	for engine in _engines:
		if engine.mind == Mind.LINE:
			engine.mind = Mind.COLD
	Sounds.music("")
	# It hammers against the door, and each time with less strength.
	for strength: float in [0.72, 0.55, 0.38]:
		await _wait(1.5)
		Sounds.play("eruption" if strength > 0.7 else "fall")
		_shake = strength * 1.6
		var beat := _tween()
		beat.tween_property(stage, "fire", strength + 0.3, 0.2)
		beat.tween_property(stage, "fire", strength - 0.1, 1.1)
	_tween().tween_property(stage, "reach", -30.0, 5.0).from(400.0)
	await _wait(1.6)
	Sounds.play("explosion_big")
	_shake = 1.8
	_tween().tween_property(stage, "fire", 0.0, 2.6)
	var fall := _tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	fall.tween_property(stage.halo, "rotation", Vector3(-0.22, 0.2, -0.5), 3.2)
	fall.tween_property(stage.halo, "position", WalkStage.HALO + Vector3(8, -30, 10), 3.2)
	_tween().tween_property(_wind, "volume_linear", 0.9, 5.0)
	_say("walk_dead")
	for saint: int in _saints:
		_saints[saint].visible = saint in [GameSim.SHRIKE, GameSim.BARROW]
	for wreck_ in _wrecks:
		wreck_.node.show()
	await _wait(3.2)
	Sounds.play("fall")
	_shake = 1.5
	await _wait(8.6)
	_crystal.show()
	_fire.show()
	Sounds.play("crash")
	_say("walk_ember")
	part = Part.SEEK
	_show_hint("Go to the ember.", 6.0)


func _take() -> void:
	part = Part.TAKE
	target = Vector2.INF
	ember = 1.0
	Sounds.play("meltdown")
	_shake = 0.8
	var lift := _tween()
	lift.tween_method(func(share: float) -> void:
		_crystal.position = (WalkStage.HEARTH + Vector3(0, 1.8, 0)).lerp(_ember_place(), smoothstep(0.0, 1.0, share)), 0.0, 1.0, 1.6)
	await _wait(0.9)
	Sounds.play("hurt")
	_heat = 1.0
	_say("walk_take")
	var swing := _tween().set_trans(Tween.TRANS_SINE)
	swing.tween_property(self, "_around", PI, 5.0)
	_tween().tween_method(func(share: float) -> void: _yaw = lerp_angle(PI * 0.5, -PI * 0.5, share), 0.0, 1.0, 3.2)
	await _wait(5.0)
	Sounds.play("explosion_big")
	_shake = 0.8
	_say("walk_out")
	part = Part.OUT
	_show_hint("The ember burns down. Wrecks feed it.", 9.0)


func _carry(delta: float) -> void:
	for line: Array in WAY_OUT:
		if place.y > line[0]:
			_say(line[1])
	var warm := followers()
	if place.y < -12.0:
		ember -= delta / drain * (1.0 + warm * EMBER_SHARE)
	_feed(delta)
	if place.y > WIND_Z and not _has_wind:
		_has_wind = true
		_blow()
	elif ember < LAST and _has_wind:
		_give()
	# Before the wind, nobody has to step in.
	ember = clampf(ember, WIND_LEFT if _has_wind else LAST * 1.5, 1.0)
	_heart -= delta
	if ember < 0.25 and _heart <= 0.0:
		_heart = 1.1
		Sounds.play("heartbeat")
	if place.y > -1.5 and not _is_talking():
		_arrive()


func _feed(delta: float) -> void:
	var near: Wreck_
	for heap in _wrecks:
		if heap.left > 0.0 and heap.at.distance_to(place) < FEED_REACH and not near:
			near = heap
	for i in _sparks.size():
		_sparks[i].visible = near != null
	_feeding -= delta
	if not near:
		return
	if _feeding <= 0.0:
		_feeding = 0.3
		Sounds.play("reclaim")
	_say("walk_bury")
	var bite := minf(delta / 1.1, near.left)
	near.left -= bite
	ember += bite * wreck
	near.node.scale = Vector3.ONE * maxf(near.left, 0.01)
	near.node.visible = near.left > 0.0
	var from := Vector3(near.at.x, 1.0, near.at.y)
	for i in _sparks.size():
		var share := fposmod(Time.get_ticks_msec() * 0.0016 + i * 0.618, 1.0)
		var side := Vector3(sin(i * 2.4), 0.6, cos(i * 2.4)) * sin(share * PI) * 1.8
		_sparks[i].position = from.lerp(_ember_place(), share) + side


## The wind takes the flame, and Nils gives it back.
func _blow() -> void:
	_queue.clear()
	_say("walk_wind", true)
	_tween().tween_property(_wind, "volume_linear", 2.0, 0.6)
	_shake = 0.5
	_tween().set_trans(Tween.TRANS_QUAD).tween_property(self, "ember", WIND_LEFT, 1.6)
	if _nils.mind != Mind.WARM:
		# He was not far away.
		_nils.mind = Mind.WARM
		_nils.at = place + Vector2(-6, -7)
	await _wait(3.0)
	_say("walk_nils", true)
	await _wait(1.0)
	_step_in(_nils)
	_tween().tween_property(_wind, "volume_linear", 0.9, 3.0)


func _step_in(engine: Engine_) -> void:
	engine.mind = Mind.BURNING
	engine.from = Vector3(engine.at.x, engine.height, engine.at.y)


## The closest one steps into the ember by itself.
func _give() -> void:
	var closest: Engine_
	for engine in _engines:
		if engine.mind == Mind.BURNING:
			return
		if engine.mind == Mind.WARM and engine.seat == Vector2.ZERO and (not closest or engine.at.distance_to(place) < closest.at.distance_to(place)):
			closest = engine
	if closest and burned > 0:
		_step_in(closest)
		_say("walk_fuel")


func followers() -> int:
	var count := 0
	for engine in _engines:
		count += int(engine.mind == Mind.WARM)
	return count


func _move_engines(delta: float) -> void:
	var light := _light_radius()
	var slot := 0
	for engine in _engines:
		match engine.mind:
			Mind.COLD:
				engine.walk = 0.0
				var is_named := engine.seat != Vector2.ZERO
				if part == Part.OUT and engine.at.distance_to(place) < (NAMED_REACH if is_named else light * 0.62):
					engine.mind = Mind.WARM
					engine.lost = 0.0
					if engine == _ilse:
						_say("walk_who")
					elif engine == _bram:
						_say("walk_bram")
					elif engine == _oda:
						_say("walk_oda")
			Mind.LINE:
				# One after the other, without a word.
				engine.walk = 0.45
				engine.at.y -= 2.4 * delta
				engine.phase = fmod(engine.phase + 2.4 * delta * PI / 1.5, TAU)
				engine.at.y = maxf(engine.at.y, -WalkStage.LENGTH - 26.0)
			Mind.WARM:
				var has_seat := engine.seat != Vector2.ZERO
				slot += int(not has_seat)
				# Around Kiln and a little behind, in a loose spiral like seeds in a flower.
				var back := Vector2.from_angle(-_yaw)
				var seat := Vector2.from_angle(slot * 2.4) * (1.3 * sqrt(slot + 4.0))
				var wish := place - back * (1.5 + 0.25 * sqrt(slot)) + seat * 1.35
				if has_seat:
					wish = place + back * engine.seat.x + back.orthogonal() * engine.seat.y
				if part == Part.END:
					wish = place + seat * 1.6
				if wish.distance_to(place) < 4.6:
					wish = place + (wish - place).normalized() * 4.6
				var way := wish - engine.at
				var step := minf(way.length(), minf(way.length() * 2.2, SPEED * 1.18) * delta)
				engine.walk = lerpf(engine.walk, clampf(step / delta / SPEED, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
				if way.length() > 0.4:
					engine.at += way.normalized() * step
					engine.yaw = lerp_angle(engine.yaw, -way.angle(), 1.0 - exp(-8.0 * delta))
					engine.phase = fmod(engine.phase + step * PI / 1.5, TAU)
				engine.height = lerpf(engine.height, 5.2 + sin(Time.get_ticks_msec() * 0.002) * 0.5, 1.0 - exp(-1.5 * delta)) if engine == _oda else 0.0
				engine.lost = engine.lost + delta if engine.at.distance_to(place) > light + 2.0 and not has_seat else 0.0
				if engine.lost > COLD_SECONDS and part == Part.OUT:
					engine.mind = Mind.COLD
					engine.height = 0.0
			Mind.BURNING:
				engine.burn += delta / 1.3
				if engine.burn >= 1.0:
					engine.mind = Mind.GONE
					burned += 1
					ember += 0.75 if engine == _nils else BODY
					_shake = maxf(_shake, 0.25)
					Sounds.play("stoke")
	var used := {}
	for engine in _engines:
		var index: int = used.get(engine.kind, 0)
		used[engine.kind] = index + 1
		var size := engine.size
		var at := Vector3(engine.at.x, engine.height, engine.at.y)
		if engine.mind == Mind.BURNING:
			at = engine.from.lerp(_ember_place(), smoothstep(0.35, 1.0, engine.burn)) if engine.burn > 0.35 else engine.from
			size *= 1.0 - smoothstep(0.55, 1.0, engine.burn)
		var stands := Transform3D(Basis(Vector3.UP, engine.yaw).scaled(Vector3.ONE * maxf(size, 0.001)), at)
		var hidden := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
		var is_cold := engine.mind == Mind.COLD
		_cold[engine.kind].multimesh.set_instance_transform(index, stands if is_cold else hidden)
		var warm := _warm[engine.kind].multimesh
		warm.set_instance_transform(index, hidden if is_cold or engine.mind == Mind.GONE else stands)
		var heat := roundi(clampf(engine.burn * 1.6, 0.0, 1.0) * 31.0) << 14
		warm.set_instance_color(index, Color(15 << 5 | roundi(engine.walk * 31.0) << 9 | heat, engine.phase, 0, 0))


## All ten thousand wake at once, in a wave that starts at the ember.
func _arrive() -> void:
	part = Part.END
	target = Vector2.INF
	_queue.clear()
	_marker.hide()
	for spark in _sparks:
		spark.hide()
	var saved := followers()
	Campaign.finish_walk(saved)
	_say("walk_rise", true)
	_tween().tween_property(self, "ember", 1.0, 2.5)
	_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_rise", 1.0, 9.0)
	await _wait(2.6)
	Sounds.play("horn")
	Sounds.music("hymn")
	_shake = 0.9
	_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(stage, "reach", 330.0, 7.5).from(2.0)
	_tween().tween_property(stage, "dawn", 1.0, 7.0)
	await _wait(4.2)
	_say("walk_end", true)
	await _wait(6.5)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_centered(Style.title("The Last Ember", 92, Style.WHITE_HEAT)))
	column.add_child(_centered(Style.label(count_text(saved, burned), 26)))
	column.theme = Style.theme()
	column.modulate.a = 0.0
	_front.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.anchor_bottom = 0.4
	_tween().tween_property(column, "modulate:a", 1.0, 1.2)
	await _wait(6.5)
	ended.emit(true)


func count_text(saved: int, given: int) -> String:
	var text := tr_n("%d child followed Kiln out of the furnace.", "%d children followed Kiln out of the furnace.", saved) % saved
	return text + "\n" + (tr("Nils gave himself to the ember.") if given < 2 else tr("Nils and %d others gave themselves to the ember.") % (given - 1))


# ------------------------------------------------------------------------ pictures


func _light_radius() -> float:
	return lerpf(LIGHT.x, LIGHT.y, sqrt(clampf(ember, 0.0, 1.0)))


## Above the crucible on the back of Kiln.
func _ember_place() -> Vector3:
	return Vector3(place.x, 8.6 + sin(Time.get_ticks_msec() * 0.0017) * 0.25, place.y)


func _update_kiln() -> void:
	var size := Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * SIZE)
	_kiln.multimesh.set_instance_transform(0, Transform3D(size, Vector3(place.x, 0, place.y)))
	var heat := _heat if part in [Part.TAKE, Part.END] else ember * 0.8 if part == Part.OUT else stage.fire * 0.35
	_kiln.multimesh.set_instance_color(0, Color(15 << 5 | roundi(_walk * 31.0) << 9 | roundi(clampf(heat, 0.0, 1.0) * 31.0) << 14, _phase, 0, 0))


func _update_ember(delta: float) -> void:
	if not _crystal.visible:
		return
	if part in [Part.OUT, Part.END]:
		_crystal.position = _ember_place()
	_crystal.rotate_y(delta * 0.9)
	var flicker := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.013) + 0.05 * sin(Time.get_ticks_msec() * 0.031)
	var is_loose := part == Part.SEEK
	_crystal.scale = Vector3.ONE * (0.75 if is_loose else lerpf(0.16, 0.72, ember)) * flicker
	_fire.position = _crystal.position + Vector3(0, 0.5, 0)
	_fire.omni_range = (20.0 if is_loose else _light_radius() * 1.45 + _rise * 30.0) * flicker
	_fire.light_energy = (6.0 if is_loose else lerpf(1.6, 5.5, ember)) * flicker


func _update_view(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 0.9)
	var out := smoothstep(0.0, PI, _around)
	# The furnace grows, and the camera sinks before it.
	var near := smoothstep(0.0, -WalkStage.LENGTH, place.y) * (1.0 - out)
	var far := lerpf(lerpf(19.0, 23.0, near), 25.0, out) + _rise * 13.0
	var height := lerpf(lerpf(9.5, 5.5, near), 17.0, out) + _rise * 3.0
	var eye := Vector3(place.x + sin(_around) * far, height, place.y + cos(_around) * far)
	var ahead := lerpf(16.0, 7.0, out) + _rise * 30.0
	var look := Vector3(place.x - sin(_around) * ahead, lerpf(lerpf(8.0, 15.0, near), 3.2, out), place.y - cos(_around) * ahead)
	_aside = lerpf(_aside, 8.0 if part == Part.SEEK else 0.0, 1.0 - exp(-0.9 * delta))
	eye.x += _aside
	look.x += _aside
	eye += Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), 0) * _shake * 0.35
	_camera.look_at_from_position(eye, look)
	if _marker.visible and (target == Vector2.INF or place.distance_to(target) < 1.5):
		_marker.hide()


# --------------------------------------------------------------------------- words


func _build_text() -> void:
	add_child(_front)
	var column := VBoxContainer.new()
	column.theme = Style.theme()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 2)
	_front.add_child(column)
	column.anchor_left = 0.14
	column.anchor_right = 0.86
	column.anchor_top = 0.55
	column.anchor_bottom = 0.93
	for label: Label in [_speaker, _text, _hint]:
		_centered(label)
		label.add_theme_constant_override("outline_size", 10)
		label.add_theme_color_override("font_outline_color", Style.SOOT)
		label.modulate.a = 0.0
		column.add_child(label)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(0, 84)
	_front.add_child(_centered(_title))
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.anchor_bottom = 0.5
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	for child: Control in [column, _title]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _show_title() -> void:
	_title.text = Campaign.WALK.title
	var tween := _tween()
	tween.tween_interval(1.0)
	tween.tween_property(_title, "modulate:a", 1.0, 1.2)
	tween.tween_interval(2.4)
	tween.tween_property(_title, "modulate:a", 0.0, 1.2)


func _show_hint(text: String, seconds: float) -> void:
	_hint.text = text
	var tween := _tween()
	tween.tween_property(_hint, "modulate:a", 1.0, 0.6)
	tween.tween_interval(seconds)
	tween.tween_property(_hint, "modulate:a", 0.0, 1.0)


## Each conversation is held once. An urgent one goes before those that wait, and ends the one
## that is held.
func _say(talk: String, is_urgent := false) -> void:
	if _said.has(talk):
		return
	_said[talk] = true
	if is_urgent:
		_lines.clear()
		_queue.push_front([Campaign.talk(talk), place.y])
	else:
		_queue.append([Campaign.talk(talk), place.y])


func _talk(delta: float) -> void:
	_pause -= delta
	if _pause > 0.0 or Sounds.is_speaking():
		return
	if _lines.is_empty():
		if _queue.is_empty():
			return
		var next: Array = _queue.pop_front()
		if part == Part.OUT and absf(place.y - next[1]) > STALE and next[0][0] not in NEEDED:
			return
		_lines = next[0]
	# Here, everybody is still alive.
	var line := Campaign.line(_lines.pop_front(), 7)
	_speaker.text = line.name
	_text.text = line.text
	var voice: AudioStream = line.voice
	Sounds.speak(voice)
	Sounds.duck(true)
	_pause = voice.get_length() + (0.8 if _lines.is_empty() else 0.25)
	if _words:
		_words.kill()
	_words = _tween()
	var tween := _words
	tween.tween_property(_text, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(_speaker, "modulate:a", 1.0, 0.15)
	tween.tween_interval(voice.get_length() + 0.1)
	tween.tween_callback(Sounds.duck.bind(false))
	tween.tween_property(_text, "modulate:a", 0.0, 0.3)
	tween.parallel().tween_property(_speaker, "modulate:a", 0.0, 0.3)


# --------------------------------------------------------------------------- input


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		if event.is_action_pressed("ui_cancel") and _menu:
			_menu.go_back()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]:
		_is_steering = event.pressed
		if not _can_walk():
			return
		target = _under_mouse()
		if event.pressed:
			Sounds.play("order")
			_marker.position = Vector3(target.x, 0.15, target.y)
			_marker.show()
			var tween := _tween()
			tween.tween_property(_marker, "scale", Vector3.ONE * 0.3, 0.35).from(Vector3.ONE * 1.8)
			tween.tween_callback(_marker.hide)
	elif event.is_action_pressed("ui_cancel"):
		_open_menu()
		get_viewport().set_input_as_handled()


func _open_menu() -> void:
	_is_steering = false
	get_tree().paused = true
	_menu = Overlay.create_pause()
	_front.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.closed.connect(_close_menu)
	_menu.left.connect(func() -> void:
		_close_menu()
		ended.emit(false)
	)


func _close_menu() -> void:
	get_tree().paused = false
	_menu.queue_free()
	_menu = null


# --------------------------------------------------------------------------- time


## These stand still together with the game, although this node goes on.
func _tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)


func _wait(seconds: float) -> Signal:
	var tween := _tween()
	tween.tween_interval(seconds)
	return tween.finished
