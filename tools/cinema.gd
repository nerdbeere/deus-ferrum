extends "res://tools/make_intro_pictures.gd"
## Films staged scenes for the website, picture by picture and not in real time:
##   godot --path . --fixed-fps 30 --script tools/cinema.gd -- <folder> [scene ...]
## Each scene becomes a folder with numbered pictures. `tools/media.py` makes films of them.

const FPS := 30
const FRAME := Vector2i(1920, 1080)
## Pictures of each scene. Those of the opening follow the times of the voice.
const LENGTHS := {
	"god": 130, "dead": 135, "ember": 135, "march": 135, "rise": 135, "host": 270,
}
## A saint has more pictures than its film: the end fades into the start.
const SAINT_LENGTH := 225
## A saint walks in until `ARRIVES`, winds up from `GESTURE_AT` on, and strikes at `STRIKE`.
const ARRIVES := 62
const GESTURE_AT := 74
const STRIKE := 100
const GESTURE_ENDS := 158
## The ability that looks best, the color of its light, the size of the model, and how high
## the camera looks.
const SAINTS := {
	"kiln": [GameSim.KILN, 3, Color(1.0, 0.42, 0.1), 1.15, 4.3],
	"barrow": [GameSim.BARROW, 3, Color(0.95, 0.68, 0.3), 1.15, 3.5],
	"shrike": [GameSim.SHRIKE, 3, Color(1.0, 0.16, 0.12), 1.15, 4.3],
	"paragon": [GameSim.PARAGON, 3, Color(1.0, 0.8, 0.4), 1.15, 4.6],
	"tempest": [GameSim.TEMPEST, 3, Color(0.4, 0.68, 1.0), 1.15, 4.4],
	"toll": [GameSim.TOLL, 3, Color(0.75, 0.86, 1.0), 1.05, 4.3],
	"brood": [GameSim.BROOD, 3, Color(1.0, 0.66, 0.16), 1.05, 3.0],
}

## What moves in the current scene. Each gets the number of the picture.
var _movers: Array[Callable] = []
## Where the saint is among the children of the view.
var _saint_at := 0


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
	# The first pictures compile shaders.
	for i in range(-6, count):
		for mover in _movers:
			mover.call(maxi(i, 0))
		await process_frame
		RenderingServer.force_draw(false, 1.0 / FPS)
		if i >= 0:
			_view.get_texture().get_image().save_jpg("%s/%04d.jpg" % [folder, i], 0.94)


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


## An endless army that walks past the camera, for the background of the front page.
func _film_host() -> void:
	_look(Vector3(-9, 2.6, 25), Vector3(7, 6.2, -30), 44)
	_sky(Color("7a1e09"), Color("070506"), Vector3(20, 12, -200), 170)
	_glow(Vector3(20, 14, -150), 105, Color(1.0, 0.28, 0.05), 0.85)
	_halo(Transform3D(Basis.IDENTITY, Vector3(16, 25, -95)), 24, Color(0.07, 0.05, 0.045), 0.0)
	_ground(Color(0.075, 0.055, 0.055))
	_light(Vector3(-12, 165, 0), Color(1.0, 0.38, 0.1), 3.8)
	_light(Vector3(-32, 28, 0), Color(0.95, 0.7, 0.62), 1.1)
	_crowd(GameSim.BOT, 0.9, 46, 40, 2.3, Vector2(4, 24), -90)
	_crowd(GameSim.TANK, 0.0, 9, 3, 9.0, Vector2(6, -6), -90)
	for place: Vector3 in [Vector3(-17, 0, -12), Vector3(15, 0, -22), Vector3(36, 0, -8), Vector3(-34, 0, -40)]:
		_unit(GameSim.COLOSSUS, place, -90, 1.7, 0.8)
	_walk(0.9)
	_sparks(Vector3(0, 9, 4), Vector3(26, 10, 14), 90, 0.7)
	_drift()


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
	var model := (_view.get_child(-1) as MultiMeshInstance3D).multimesh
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
	var gait: Vector4 = material.get_shader_parameter("gait")
	var facing := Vector3(cos(deg_to_rad(-64.0)), 0, -sin(deg_to_rad(-64.0)))
	var life := _noise(name.hash())
	_movers.append(func(i: int) -> void:
		# The camera breathes a little, as if somebody held it.
		var part := float(i) / SAINT_LENGTH
		var turn := deg_to_rad(lerpf(-15.0, 15.0, part) + 0.5 * life.get_noise_1d(i * 0.9))
		var away := lerpf(14.2, 12.4, part)
		var after := maxf(i - STRIKE, 0.0)
		var shake := 0.17 * exp(-after / 7.0) if i > STRIKE else 0.0
		var hand := Vector3(life.get_noise_1d(i * 0.7 + 400), life.get_noise_1d(i * 0.7 + 800), 0) * 0.14
		var from := Vector3(sin(turn) * away, 1.3 + shake * sin(i * 2.4), cos(turn) * away) + hand
		_camera.look_at_from_position(from, Vector3(shake * sin(i * 3.1), about[4], 0) + hand * 0.6)

		# It walks in, slows down with its whole weight, and stops a little too far.
		var left := 1.0 - clampf(float(i) / ARRIVES, 0.0, 1.0)
		var way := -3.4 * left * left
		var walk := smoothstep(0.02, 0.45, left)
		var phase := way / float(about[3]) / (4.0 * gait.x) * TAU + 60.0 * TAU
		var settle := 0.055 * smoothstep(0.0, 9.0, i - ARRIVES) * exp(-maxf(i - ARRIVES, 0.0) / 9.0) * sin(maxf(i - ARRIVES, 0.0) * 0.42)
		# Wind up slowly, strike at once, and swing out. A blow has no even speed.
		var wind := smoothstep(GESTURE_AT - 8.0, STRIKE - 5.0, i) * (1.0 - smoothstep(STRIKE - 5.0, STRIKE + 1.0, i))
		var swing := exp(-after / 13.0) * cos(after * 0.24) if i >= STRIKE else 0.0
		var pitch := 0.03 * life.get_noise_1d(i * 0.8 + 1200) + settle + 0.085 * wind - 0.12 * swing
		var roll := 0.03 * life.get_noise_1d(i * 0.6 + 1600) + 0.02 * wind
		var yaw := deg_to_rad(-64.0) + 0.09 * life.get_noise_1d(i * 0.45 + 2000) - 0.1 * wind + 0.08 * swing
		# Breath: deeper after the blow.
		var breath := sin(i * TAU / 82.0) * (0.006 + 0.012 * smoothstep(STRIKE, STRIKE + 30.0, i) * (1.0 - smoothstep(190.0, 225.0, i)))
		var basis_ := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -pitch) * Basis(Vector3.RIGHT, roll)
		basis_ = basis_.scaled_local(Vector3(1.0 - breath * 0.5, 1.0 + breath, 1.0 - breath * 0.5) * float(about[3]))
		model.set_instance_transform(0, Transform3D(basis_, facing * (way - 0.12 * wind + 0.18 * maxf(swing, 0.0)) - Vector3(0, 0.05 * wind, 0)))

		var ticks := _warped(i)
		var gesture: int = about[1] * 32 + ceili(ticks) if ticks > 0.0 and ticks < 30.0 else 0
		material.set_shader_parameter("alpha", 1.0 - (ceilf(ticks) - ticks))
		var charge := smoothstep(10.0, STRIKE, i) * (1.0 - smoothstep(STRIKE + 30.0, SAINT_LENGTH - 30.0, i))
		model.set_instance_color(0, Color(15 << 5 | roundi(walk * 31.0) << 9 | roundi(charge * 31.0) << 14, fmod(phase, TAU) + gesture * 8.0, 0, 0))
		fire.light_energy = 1.0 + 2.0 * charge + 14.0 * exp(-pow((i - STRIKE - 1.0) / 8.0, 2.0)) + 0.5 * life.get_noise_1d(i * 6.0)
	)


## Ticks of the gesture, from 0 to 30. The blow of all gestures is at about tick 13: slow until
## just before it, then fast, then slow again.
static func _warped(i: int) -> float:
	if i <= GESTURE_AT:
		return 0.0
	if i < STRIKE - 5:
		return 8.0 * smoothstep(0.0, 1.0, float(i - GESTURE_AT) / (STRIKE - 5 - GESTURE_AT))
	if i < STRIKE:
		return lerpf(8.0, 13.0, float(i - STRIKE + 5) / 5.0)
	var rest := clampf(float(i - STRIKE) / (GESTURE_ENDS - STRIKE), 0.0, 1.0)
	return 13.0 + 17.0 * (1.0 - pow(1.0 - rest, 1.6))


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
	_movers.append(func(i: int) -> void:
		var seconds := float(i - STRIKE) / FPS
		var is_on := seconds > 0.0 and seconds < 2.2
		ring.visible = is_on
		flash.visible = is_on
		if is_on:
			ring.transform = Transform3D(Basis.from_scale(Vector3(1, 0.3, 1) * (1.5 + 15.0 * (1.0 - exp(-seconds * 2.6)))), Vector3(0, 0.1, 0))
			glow.albedo_color = Color(color * exp(-seconds * 2.4), 1.0)
			(flash.material_override as StandardMaterial3D).albedo_color = Color.WHITE * exp(-seconds * 4.5)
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
	_movers.append(func(i: int) -> void:
		var tick := i - STRIKE + 6
		for k in bolts.size():
			bolts[k].visible = tick >= 0 and tick < 54 and tick / 3 == k and tick % 3 < 2
	)


# ------------------------------------------------------------------------- motion


## Moves the camera on a straight line, relative to where the scene has put it.
func _dolly(from: Vector3, to: Vector3, count: int) -> void:
	var start := _camera.position
	_movers.append(func(i: int) -> void: _camera.position = start + from.lerp(to, float(i) / count))


## Flakes of fire rise and sway. They are the last thing that a scene adds.
func _drift(speed := 1.0) -> void:
	var sparks: MeshInstance3D
	for child in _view.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D and child.material_override.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and child.mesh is ArrayMesh:
			sparks = child
	if sparks == null:
		return
	_movers.append(func(i: int) -> void:
		var seconds := float(i) / FPS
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
		_movers.append(func(i: int) -> void:
			var seconds := float(i) / FPS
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
		_movers.append(func(i: int) -> void:
			for k in starts.size():
				var turn := 0.5 * life.get_noise_2d(i * 0.5, k * 37.0)
				var roll := 0.1 * life.get_noise_2d(i * 0.8 + 500.0, k * 37.0)
				var nod := 0.12 * life.get_noise_2d(i * 0.6 + 900.0, k * 37.0)
				units.set_instance_transform(k, Transform3D(Basis(Vector3.UP, turn) * starts[k].basis * Basis(Vector3.RIGHT, roll) * Basis(Vector3.BACK, nod), starts[k].origin))
		)
