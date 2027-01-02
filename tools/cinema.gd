extends "res://tools/make_intro_pictures.gd"
## Films staged scenes for the website, picture by picture and not in real time:
##   godot --path . --fixed-fps 60 --script tools/cinema.gd -- <folder> [scene ...]
## Each scene becomes a folder with numbered pictures. `tools/media.py` makes films of them.

## All times in here are in beats of a thirtieth of a second. Each has two pictures.
const FPS := 60
const BEATS := 30.0
const FRAME := Vector2i(1920, 1080)
## Beats of each scene. Those of the opening follow the times of the voice.
const LENGTHS := {
	"god": 130, "dead": 135, "ember": 135, "march": 135, "rise": 135, "host": HOST_ROUND + 33,
}
## These films repeat for ever: after so many beats, everybody stands as at the start, and so does
## the camera. The scenes are a second longer, because the end fades into the start. Thus only
## sparks and fire change in the fade. `tools/media.py` knows the same lengths.
const HOST_ROUND := 237
const SAINT_ROUND := 192
const SAINT_LENGTH := SAINT_ROUND + 33
## A saint gathers its strength from `GESTURE_AT` on, strikes at `STRIKE`, and is at rest again at
## `GESTURE_ENDS`.
const GESTURE_AT := 50
const STRIKE := 90
const GESTURE_ENDS := 158
## The ability that looks best, the color of its light, the size of the model, and how high
## the camera looks.
const SAINTS := {
	"kiln": [GameSim.KILN, 3, Color(1.0, 0.42, 0.1), 1.15, 4.3],
	"barrow": [GameSim.BARROW, 3, Color(0.56, 0.78, 0.16), 1.15, 3.5],
	"shrike": [GameSim.SHRIKE, 3, Color(1.0, 0.16, 0.12), 1.15, 4.3],
	"paragon": [GameSim.PARAGON, 3, Color(1.0, 0.8, 0.4), 1.15, 4.6],
	"tempest": [GameSim.TEMPEST, 3, Color(0.60, 0.40, 1.0), 1.15, 4.4],
	"toll": [GameSim.TOLL, 3, Color(0.20, 0.72, 0.52), 1.05, 4.3],
	"brood": [GameSim.BROOD, 3, Color(1.0, 0.66, 0.16), 1.05, 3.0],
}

## What moves in the current scene. Each gets the number of the picture.
var _movers: Array[Callable] = []
## Where the saint is among the children of the view.
var _saint_at := 0
## Number of the gesture in the color of the saint, see `rig.gdshader`.
var _gesture := 0


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	var folder := words[0]
	var wanted := words.slice(1)
	for name: String in LENGTHS.keys() + SAINTS.keys():
		if not wanted.is_empty() and name not in wanted:
			continue
		_movers.clear()
		_start()
		_view.size = FRAME
		_view.msaa_3d = Viewport.MSAA_4X
		if name in SAINTS:
			_stage_saint(name)
		else:
			call("_film_" + name)
		await _shoot("%s/%s" % [folder, name], LENGTHS.get(name, SAINT_LENGTH))
		_view.queue_free()
		await process_frame
	quit()


func _shoot(folder: String, count: int) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var rigs: Array[ShaderMaterial] = []
	for child in _view.get_children():
		if child is MultiMeshInstance3D and child.material_override.get_shader_parameter("gait") != null:
			rigs.append(child.material_override)
	# The first pictures compile shaders.
	for k in range(-6, count * 2):
		var beat := maxf(k, 0.0) / 2.0
		for rig in rigs:
			# Godot may draw twice for one picture, so its own clock is not even.
			rig.set_shader_parameter("film_clock", beat / BEATS)
		for mover in _movers:
			mover.call(beat)
		await process_frame
		RenderingServer.force_draw(false, 1.0 / FPS)
		if k >= 0:
			_view.get_texture().get_image().save_jpg("%s/%04d.jpg" % [folder, k], 0.94)


# ------------------------------------------------------------------------ opening


func _film_god() -> void:
	_god()
	_dolly(Vector3(0, 0, 0), Vector3(0, 1.6, -9), LENGTHS.god)
	_drift()
	_wait_restless()


func _film_dead() -> void:
	_dead()
	_dolly(Vector3(-7, 0, 0), Vector3(5, 0.6, -3), LENGTHS.dead)


func _film_ember() -> void:
	_ember()
	_dolly(Vector3(0, 0.4, 1.5), Vector3(0, 0, -2.2), LENGTHS.ember)
	_drift(0.4)
	_wait_restless()


func _film_march() -> void:
	_march()
	_dolly(Vector3(0, -0.6, 3), Vector3(0, 0.5, 0), LENGTHS.march)
	_drift()
	_walk(0.8)


func _film_rise() -> void:
	_rise()
	_dolly(Vector3(0, 0, 0), Vector3(0, 0.5, -2.6), LENGTHS.rise)
	_drift(0.5)
	_wait_restless()


## An endless army that walks past the camera, for the background of the front page. After one
## round, each stands where the one before it stood at the start, in the same pose.
func _film_host() -> void:
	_look(Vector3(-9, 2.6, 25), Vector3(7, 6.2, -30), 44)
	_sky(Color("7a1e09"), Color("070506"), Vector3(20, 12, -200), 170)
	_glow(Vector3(20, 14, -150), 105, Color(1.0, 0.28, 0.05), 0.85)
	_halo(Transform3D(Basis.IDENTITY, Vector3(16, 25, -95)), 24, Color(0.07, 0.05, 0.045), 0.0)
	_ground(Color(0.075, 0.055, 0.055))
	_light(Vector3(-12, 165, 0), Color(1.0, 0.38, 0.1), 3.8)
	_light(Vector3(-32, 28, 0), Color(0.95, 0.7, 0.62), 1.1)
	_march_round()
	_sparks(Vector3(0, 9, 4), Vector3(26, 10, 14), 90, 0.7)
	_drift()


## The way of everybody in one round, and how many rows of bots that is.
const ROUND_WAY := 13.8
const ROUND_ROWS := 6
## Where the files of tanks and giants walk. The bots leave room for them.
const TANK_FILES: Array[float] = [-21.0, 5.0, 31.0]
const GIANT_FILES: Array[float] = [-34.0, 18.0, 48.0]


func _march_round() -> void:
	var life := _noise(5)
	var gap := ROUND_WAY / ROUND_ROWS
	var bots: Array[Dictionary] = []
	for column in 52:
		var x := (column - 25.5) * gap + 4.0
		var is_free := true
		for file in TANK_FILES:
			is_free = is_free and absf(x - file) > 2.7
		for file in GIANT_FILES:
			is_free = is_free and absf(x - file) > 5.4
		if not is_free:
			continue
		for place in ROUND_ROWS:
			# All that follow in this place are the same.
			var who := {
				"at": Vector3(x + _random.randf_range(-0.45, 0.45), 0, place * gap + _random.randf_range(-0.5, 0.5)),
				"phase": _random.randf_range(0, TAU), "life": bots.size(), "size": 1.0,
			}
			for row in range(-2, 9):
				var one := who.duplicate()
				one.at = who.at + Vector3(0, 0, 24.0 - row * ROUND_WAY)
				bots.append(one)
	_walk_round(GameSim.BOT, bots, life)
	var tanks: Array[Dictionary] = []
	for file in TANK_FILES:
		for row in range(-1, 14):
			tanks.append({ "at": Vector3(file, 0, 20.0 - row * ROUND_WAY / 2.0), "phase": 0.0, "life": 0, "size": 1.0 })
	_walk_round(GameSim.TANK, tanks, life)
	var giants: Array[Dictionary] = []
	for i in GIANT_FILES.size():
		for row in range(-1, 7):
			giants.append({ "at": Vector3(GIANT_FILES[i], 0, 12.0 + 4.6 * i - row * ROUND_WAY), "phase": 2.1 * i, "life": 1000 + i, "size": 1.7 })
	_walk_round(GameSim.COLOSSUS, giants, life)


func _walk_round(kind: int, all: Array[Dictionary], life: FastNoiseLite) -> void:
	var places: Array[Transform3D] = []
	var phases := PackedFloat32Array()
	for who in all:
		places.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-90)).scaled(Vector3.ONE * float(who.size)), who.at))
		phases.append(who.phase)
	var node := Diorama.units(kind, places, 15 << 5 | 31 << 9, phases)
	_view.add_child(node)
	var units := node.multimesh
	var gait: Variant = node.material_override.get_shader_parameter("gait")
	var stride := 0.0
	if gait != null:
		stride = 4.0 * gait.x
		_round_off(node.material_override, HOST_ROUND)
	else:
		for uv: Vector2 in units.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
			stride = maxf(stride, 4.0 * uv.y)
	var is_rolling := stride == 0.0
	# Whole steps in a round, as many as fit the way best.
	var turns := TAU * (4.0 if is_rolling else maxf(roundf(ROUND_WAY / stride / float(all[0].size)), 1.0))
	_movers.append(func(beat: float) -> void:
		var t := beat / HOST_ROUND
		var circle := Vector2.from_angle(TAU * t) * 20.0
		for k in all.size():
			var who := all[k]
			var seed_: float = who.life * 137.0
			var phase: float = who.phase + turns * t
			var aside := 0.0 if is_rolling else 0.8 * life.get_noise_2d(circle.x + seed_, circle.y)
			var ahead := 0.0 if is_rolling else 0.6 * life.get_noise_2d(circle.x + seed_, circle.y + 5000.0)
			var glance := 0.0 if is_rolling else 0.5 * life.get_noise_2d(circle.x + seed_, circle.y + 9000.0)
			var lean := Basis.IDENTITY if is_rolling or kind == GameSim.COLOSSUS else Basis(Vector3.BACK, 0.035 * sin(phase * 2.0)) * Basis(Vector3.RIGHT, 0.05 * sin(phase))
			var body := Basis(Vector3.UP, glance) * Basis(Vector3.UP, deg_to_rad(-90)) * lean
			units.set_instance_transform(k, Transform3D(body.scaled(Vector3.ONE * float(who.size)), who.at + Vector3(aside, 0, ROUND_WAY * t + ahead)))
			units.set_instance_color(k, Color(15 << 5 | 31 << 9, fposmod(phase, TAU), 0, 0))
	)


## Gives everything that turns, breathes and waves a speed that fits a whole number of times into
## the film.
func _round_off(material: ShaderMaterial, beats: float) -> void:
	material.set_shader_parameter("film_speed", TAU * BEATS / beats)


# ------------------------------------------------------------------------- saints


func _stage_saint(name: String) -> void:
	var about: Array = SAINTS[name]
	var color: Color = about[2]
	_look(Vector3(0, 1.3, 13.0), Vector3(0, 4.3, 0), 42)
	_sky(Color(color * 0.36, 1.0), Color("050405"), Vector3(0, 7, -60), 44)
	_glow(Vector3(0, 6.4, -16), 19, color, 0.6)
	_halo(Transform3D(Basis.IDENTITY, Vector3(0, 6.2, -9)), 7.6, Color(0.17, 0.11, 0.07), 0.03)
	_ground(Color(0.07, 0.055, 0.055))
	_light(Vector3(-14, 165, 0), color.lerp(Color.WHITE, 0.15), 4.6)
	_light(Vector3(-34, 34, 0), Color(1.0, 0.82, 0.72), 0.85)
	_unit(about[0], Vector3.ZERO, -64.0, about[3])
	_saint_at = _view.get_child_count() - 1
	var fire := OmniLight3D.new()
	fire.position = Vector3(1.5, 3.4, 5.0)
	fire.light_color = color
	fire.omni_range = 26.0
	_view.add_child(fire)
	_burst(color)
	if name == "tempest":
		_lightning(color)
	_sparks(Vector3(0, 7, 0), Vector3(11, 6.5, 7), 70, 0.4)
	_drift(0.5)
	var node := _view.get_child(_saint_at) as MultiMeshInstance3D
	var material := node.material_override as ShaderMaterial
	_round_off(material, SAINT_ROUND)
	var life := _noise(name.hash())
	_movers.append(func(beat: float) -> void:
		beat = fposmod(beat, SAINT_ROUND)
		var turn := TAU * beat / SAINT_ROUND
		# A random number that comes back to its start after a round.
		var circle := Vector2.from_angle(turn) * 14.0
		var wander := func(what: float) -> float: return life.get_noise_2d(circle.x + what * 900.0, circle.y)

		# The camera swings to one side and back, and breathes a little, as if somebody held it.
		var after := beat - STRIKE
		var angle := deg_to_rad(-13.0 * cos(turn) + 1.2 * wander.call(1.0))
		var away := 13.3 + 0.9 * cos(turn - 0.6)
		var shake := 0.09 * exp(-after / 9.0) * smoothstep(0.0, 1.5, after) if after > 0.0 else 0.0
		var hand := Vector3(wander.call(2.0), wander.call(3.0), 0) * 0.16
		var from := Vector3(sin(angle) * away, 1.3 + shake * sin(beat * 1.9), cos(angle) * away) + hand
		_camera.look_at_from_position(from, Vector3(shake * sin(beat * 2.3), about[4], 0) + hand * 0.6)

		# It gathers its strength slowly, strikes, and comes to rest without haste.
		var gather := _smoother(GESTURE_AT, STRIKE - 8.0, beat)
		var strike := _smoother(STRIKE - 9.0, STRIKE + 3.0, beat)
		_set_gesture(material, about[1], beat)
		# The body leans back against the blow, goes with it, and swings out.
		var wind := gather * (1.0 - strike)
		var swing := exp(-after / 15.0) * cos(after * 0.2) * _smoother(0.0, 7.0, after) if after > 0.0 else 0.0
		var pitch: float = 0.035 * wander.call(4.0) + 0.075 * wind - 0.085 * swing
		var roll: float = 0.035 * wander.call(5.0) + 0.02 * wind
		var yaw: float = deg_to_rad(-64.0) + 0.12 * wander.call(6.0) - 0.09 * wind + 0.06 * swing
		var breath := 0.008 * sin(turn * 2.0) + 0.012 * sin(turn * 3.0 + 1.0) * smoothstep(STRIKE, STRIKE + 40.0, beat) * (1.0 - smoothstep(170.0, SAINT_ROUND, beat))
		var body := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -pitch) * Basis(Vector3.RIGHT, roll)
		body = body.scaled_local(Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0 - breath * 0.5) * float(about[3]))
		var facing := Vector3(cos(deg_to_rad(-64.0)), 0, -sin(deg_to_rad(-64.0)))
		node.multimesh.set_instance_transform(0, Transform3D(body, facing * (0.14 * swing - 0.12 * wind) - Vector3(0, 0.05 * wind, 0)))

		var charge := smoothstep(8.0, STRIKE, beat) * (1.0 - smoothstep(STRIKE + 20.0, SAINT_ROUND - 8.0, beat))
		_set_charge(material, node.multimesh, charge)
		fire.light_energy = 1.2 + 2.0 * charge + 11.0 * exp(-pow((after - 2.0) / 9.0, 2.0)) + 0.4 * wander.call(7.0)
	)


static func _smoother(from: float, to: float, x: float) -> float:
	var t := clampf((x - from) / (to - from), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


## Shows a gesture of the game, see `gesture` in `rig.gdshader`, in slow motion. Time is slowest
## when the limbs arrive, which is the blow. Otherwise they would stop dead.
func _set_gesture(material: ShaderMaterial, slot: int, beat: float) -> void:
	var seconds := 0.0
	var blow: float = material.get_shader_parameter("temper").x + 0.015
	if beat < STRIKE:
		seconds = _eased(0.0, blow, 0.002, 0.0012, GESTURE_AT, STRIKE, beat)
	else:
		seconds = _eased(blow, 1.0, 0.0012, 0.006, STRIKE, GESTURE_ENDS, beat)
	var ticks := seconds * BEATS
	_gesture = slot * 32 + ceili(ticks) if ticks > 0.0 and ticks < BEATS else 0
	material.set_shader_parameter("alpha", 1.0 - (ceilf(ticks) - ticks) if _gesture > 0 else 1.0)


## From `low` to `high`, with the given speeds at the two ends.
static func _eased(low: float, high: float, speed_low: float, speed_high: float, from: float, to: float, x: float) -> float:
	var t := clampf((x - from) / (to - from), 0.0, 1.0)
	return bezier_interpolate(low, low + speed_low * (to - from) / 3.0, high - speed_high * (to - from) / 3.0, high, t)


## The packed number of a unit has only 32 steps for the charge. The rest goes the other way.
func _set_charge(material: ShaderMaterial, units: MultiMesh, charge: float) -> void:
	var steps := floori(charge * 31.0)
	units.set_instance_color(0, Color(15 << 5 | steps << 14, _gesture * 8.0, 0, 0))
	material.set_shader_parameter("film_charge", charge - steps / 31.0)


static func _noise(seed_: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.02
	return noise


## At the height of the gesture: a ring on the ground, a flash behind, and flying embers.
func _burst(color: Color) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 10
	torus.ring_segments = 4
	var glow := _shining(color)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var ring := _mesh_at(torus, Transform3D.IDENTITY, glow)
	_glow(Vector3(0, 5.5, -7), 17, color, 1.0)
	var flash := _view.get_child(-1) as MeshInstance3D
	var embers: Array[MeshInstance3D] = []
	var ways: Array[Vector3] = []
	var hot := _shining(color.lerp(Color.WHITE, 0.45))
	for k in 70:
		var ember := BoxMesh.new()
		ember.size = Vector3.ONE * _random.randf_range(0.05, 0.2)
		embers.append(_mesh_at(ember, Transform3D.IDENTITY, hot))
		var angle := _random.randf_range(0, TAU)
		ways.append(Vector3(cos(angle) * _random.randf_range(2, 9), _random.randf_range(4, 13), sin(angle) * _random.randf_range(2, 8)))
	_movers.append(func(i: float) -> void:
		var seconds := (fposmod(i, SAINT_ROUND) - STRIKE) / BEATS
		var is_on := seconds > 0.0 and seconds < 2.2
		ring.visible = is_on
		flash.visible = is_on
		if is_on:
			ring.transform = Transform3D(Basis.from_scale(Vector3(1, 0.3, 1) * (1.5 + 15.0 * (1.0 - exp(-seconds * 2.6)))), Vector3(0, 0.1, 0))
			glow.albedo_color = Color(color * smoothstep(0.0, 0.1, seconds) * exp(-seconds * 2.4), 1.0)
			(flash.material_override as StandardMaterial3D).albedo_color = Color.WHITE * 0.5 * smoothstep(0.0, 0.16, seconds) * exp(-seconds * 3.5)
		for k in embers.size():
			var at := Vector3(0, 2.5, 0) + ways[k] * seconds + Vector3(0, -5.5, 0) * seconds * seconds
			embers[k].visible = is_on and at.y > 0.0
			embers[k].position = at
			embers[k].rotation = ways[k] * seconds
			embers[k].scale = Vector3.ONE * clampf(1.6 - seconds * 1.1, 0.05, 1.0)
	)


## Bolts from the sky, new ones every few pictures.
func _lightning(color: Color) -> void:
	var bolts: Array[MeshInstance3D] = []
	var hot := _shining(color.lerp(Color.WHITE, 0.7))
	for k in 18:
		var bolt := LowPoly.new()
		var at := Vector3(_random.randf_range(-9, 9), 17, _random.randf_range(-7, 1))
		while at.y > 0.0:
			var next := at + Vector3(_random.randf_range(-1.3, 1.3), -_random.randf_range(1.0, 2.6), _random.randf_range(-0.6, 0.6))
			bolt.beam(at, next, Vector2(0.13, 0.13))
			at = next
		bolts.append(_mesh_at(bolt.commit(), Transform3D.IDENTITY, hot))
	_movers.append(func(i: float) -> void:
		var tick := floori(fposmod(i, SAINT_ROUND)) - STRIKE + 6
		for k in bolts.size():
			bolts[k].visible = tick >= 0 and tick < 54 and tick / 3 == k and tick % 3 < 2
	)


# ------------------------------------------------------------------------- motion


## Moves the camera on a straight line, relative to where the scene has put it.
func _dolly(from: Vector3, to: Vector3, count: int) -> void:
	var start := _camera.position
	_movers.append(func(i: float) -> void: _camera.position = start + from.lerp(to, float(i) / count))


## Flakes of fire rise and sway. They are the last thing that a scene adds.
func _drift(speed := 1.0) -> void:
	var sparks: MeshInstance3D
	for child in _view.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D and child.material_override.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and child.mesh is ArrayMesh:
			sparks = child
	if sparks == null:
		return
	_movers.append(func(i: float) -> void:
		var seconds := i / BEATS
		sparks.position = Vector3(sin(seconds * 0.8) * 0.5, seconds * 0.55, 0) * speed
	)


## Everyone walks on, but not in step: each one has its own pace and way, sways, and sometimes
## looks around. The steps fit the way, so that no foot slides.
func _walk(amount: float) -> void:
	var life := _noise(5)
	for child in _view.get_children():
		if child is not MultiMeshInstance3D:
			continue
		var units: MultiMesh = child.multimesh
		var gait: Variant = child.material_override.get_shader_parameter("gait")
		var is_rolling := true
		var stride := 1.0
		if gait != null:
			stride = 4.0 * gait.x
			is_rolling = false
		else:
			for uv: Vector2 in units.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				if uv.y > 0.0 and is_rolling:
					# Of common engines: a full cycle is four strides.
					stride = 4.0 * uv.y
					is_rolling = false
		var starts: Array[Transform3D] = []
		var paces := PackedFloat32Array()
		var phases := PackedFloat32Array()
		var is_single := units.instance_count < 5
		for k in units.instance_count:
			var place := units.get_instance_transform(k)
			if not is_single:
				# Loose groups instead of rows.
				place.origin += Vector3(_random.randf_range(-0.9, 0.9), 0, _random.randf_range(-1.1, 1.1))
			starts.append(place)
			paces.append(1.7 * _random.randf_range(0.97, 1.03) if is_single else 1.7 * _random.randf_range(0.84, 1.16))
			phases.append(_random.randf_range(0, TAU))
		_movers.append(func(i: float) -> void:
			var seconds := i / BEATS
			for k in starts.size():
				# Faster and slower for a while: `drift` is the way that it is ahead.
				var drift := 0.55 * life.get_noise_2d(i * 0.55, k * 37.0)
				var way := paces[k] * seconds + (drift if not is_single else drift * 0.4)
				var size_ := starts[k].basis.x.length()
				var phase := phases[k] + way / (stride * size_) * TAU
				var aside := 0.9 * life.get_noise_2d(i * 0.3 + 500.0, k * 37.0)
				var glance := 0.0 if is_rolling else 0.34 * pow(life.get_noise_2d(i * 0.7 + 900.0, k * 37.0) * 1.8, 3.0)
				var bump := 0.03 * life.get_noise_2d(i * 5.0, k * 37.0) if is_rolling else 0.0
				var sway := Basis(Vector3.UP, clampf(glance, -0.5, 0.5) - aside * 0.12)
				var lean := Basis(Vector3.BACK, bump + (0.0 if is_rolling else 0.035 * sin(phase * 2.0))) * Basis(Vector3.RIGHT, 0.0 if is_rolling else 0.05 * sin(phase))
				units.set_instance_transform(k, Transform3D(sway * starts[k].basis * lean, starts[k].origin + Vector3(aside, 0, way)))
				# Those who walk faster lift their feet higher.
				var effort := 0.0 if is_rolling else clampf(amount * paces[k] / 1.7, 0.0, 1.0)
				units.set_instance_color(k, Color(15 << 5 | roundi(effort * 31.0) << 9, fposmod(phase, TAU), 0, 0))
		)


## Those who wait shift their weight and look around.
func _wait_restless() -> void:
	var life := _noise(9)
	for child in _view.get_children():
		if child is not MultiMeshInstance3D:
			continue
		var units: MultiMesh = child.multimesh
		var starts: Array[Transform3D] = []
		for k in units.instance_count:
			starts.append(units.get_instance_transform(k))
		_movers.append(func(i: float) -> void:
			for k in starts.size():
				var turn := 0.5 * life.get_noise_2d(i * 0.5, k * 37.0)
				var roll := 0.1 * life.get_noise_2d(i * 0.8 + 500.0, k * 37.0)
				var nod := 0.12 * life.get_noise_2d(i * 0.6 + 900.0, k * 37.0)
				units.set_instance_transform(k, Transform3D(Basis(Vector3.UP, turn) * starts[k].basis * Basis(Vector3.RIGHT, roll) * Basis(Vector3.BACK, nod), starts[k].origin))
		)
