class_name MapPictures
extends Node
## Takes pictures of the maps for the menu: a relief with the same ground, rocks, melt and
## buildings as in the match, from high above. It makes each picture only once. After that, a
## picture costs no more than any other texture.

const SIZE := Vector2i(1792, 1024)
## Bastions are larger than in the match, as the Cores in `SceneryView.draw_as_relief`. Those
## next to a Core have less room.
const BASTION_SCALE := 2.5
const GUARD_SCALE := 1.6
const GUARD_DISTANCE := 20.0
const FIELD_OF_VIEW := 20.0
const PITCH := deg_to_rad(54.0)
## The part of the picture that the island fills.
const FILLS := Vector2(0.97, 0.94)
## How far the land goes beyond the middle of a sanctuary.
const HEADLAND := 29.0

static var _made: Dictionary[Vector2i, Texture2D] = {}
static var _wanted: Array[Vector2i] = []
static var _maker: MapPictures

var _scout: MapScout


## Null until it is ready. `own` is the team of the player: its side is blue.
static func of(map: int, own := 0) -> Texture2D:
	var key := Vector2i(map, own)
	if key in _made:
		return _made[key]
	if key not in _wanted and DisplayServer.get_name() != "headless":
		_wanted.append(key)
		if not _maker:
			_maker = MapPictures.new()
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_maker)
	return null


## How many pictures are ready.
static func count() -> int:
	return _made.size()


func _process(_delta: float) -> void:
	if _wanted.is_empty():
		return
	var key := _wanted[0]
	if not _scout:
		_scout = MapScout.create(key.x, key.y)
	var sim := _scout.sim()
	if not sim:
		return
	set_process(false)
	var port := _build(sim)
	_scout = null
	# The first frame has no shadows yet.
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := port.get_texture().get_image()
	port.queue_free()
	image.generate_mipmaps()
	_made[key] = ImageTexture.create_from_image(image)
	_wanted.erase(key)
	set_process(true)


func _build(sim: GameSim) -> SubViewport:
	var port := SubViewport.new()
	port.own_world_3d = true
	port.size = SIZE
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_add_light(port)
	var white := Image.create_empty(1, 1, false, Image.FORMAT_R8)
	white.fill(Color.WHITE)
	var scenery := SceneryView.new()
	port.add_child(scenery)
	scenery.build(sim, ImageTexture.create_from_image(white), sim.map_size())
	scenery.draw_as_relief(sim)
	_add_bastions(port, sim)
	for side in 2:
		var middle := sim.core(side).lerp(sim.fountain(side), 0.45)
		_add_glow(port, middle, 58.0, WorldView.TEAM_COLORS[side] * 0.5)
	_add_camera(port, sim)
	add_child(port)
	return port


## As in match.tscn, but brighter: a small picture needs more contrast.
static func _add_light(port: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Style.SOOT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.55, 0.70)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	port.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, -35, 0)
	sun.light_color = Color(1.0, 0.86, 0.77)
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	sun.shadow_blur = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 1400.0
	port.add_child(sun)


## Each bastion stands in a pool of light in the color of its team.
static func _add_bastions(port: SubViewport, sim: GameSim) -> void:
	var bastions := MultiMesh.new()
	bastions.transform_format = MultiMesh.TRANSFORM_3D
	bastions.use_colors = true
	bastions.use_custom_data = true
	bastions.mesh = UnitLook.mesh(GameSim.BASTION)
	bastions.instance_count = sim.buffer_size(GameSim.BASTION)
	bastions.buffer = sim.buffer(GameSim.BASTION, bastions.instance_count)
	var middle := sim.map_size().x * 0.5
	for i in bastions.instance_count:
		var place := bastions.get_instance_transform(i)
		var at := Vector2(place.origin.x, place.origin.z)
		var side := int((at.x < middle) != (sim.core(0).x < middle))
		var is_guard := at.distance_to(sim.core(side)) < GUARD_DISTANCE
		bastions.set_instance_transform(i, place.scaled_local(Vector3.ONE * (GUARD_SCALE if is_guard else BASTION_SCALE)))
		_add_glow(port, at, 18.0, WorldView.TEAM_COLORS[side] * 0.7)
		var look := bastions.get_instance_color(i)
		# In its first tick, a building flashes as after a hit. See `rig.gdshader`.
		look.r = int(look.r) & ~(15 << 1)
		bastions.set_instance_color(i, look)
	var node := MultiMeshInstance3D.new()
	node.multimesh = bastions
	var material := UnitLook.material(GameSim.BASTION)
	# Here, those of the own team are blue and not in the color of allies.
	material.set_shader_parameter("team_colors", PackedColorArray([WorldView.TEAM_COLORS[0], WorldView.TEAM_COLORS[1], WorldView.TEAM_COLORS[0]]))
	node.material_override = material
	port.add_child(node)


static func _add_glow(port: SubViewport, at: Vector2, radius: float, color: Color) -> void:
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * radius * 2.0
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.material_override = Diorama.light(Diorama.fading(color, Color.BLACK), true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Above the hills.
	node.position = Vector3(at.x, 2.2, at.y)
	port.add_child(node)


## Looks from the south, as in the match, and as close as the outline of the island allows.
static func _add_camera(port: SubViewport, sim: GameSim) -> void:
	var size := sim.map_size()
	var middle := Vector3(size.x * 0.5, 0, size.y * 0.5)
	var outline := PackedVector3Array()
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			# The coast begins at the sanctuaries, and the headlands go beyond it.
			outline.append(Vector3(absf(sim.fountain(0).x - middle.x) * side, 0, middle.z * end))
			outline.append(Vector3(middle.x * side, 0, HEADLAND * end))
	var turned := Basis.from_euler(Vector3(-PITCH, 0, 0))
	var tall := tan(deg_to_rad(FIELD_OF_VIEW) * 0.5)
	var wide := tall * SIZE.x / SIZE.y * FILLS.x
	tall *= FILLS.y
	var away := 0.0
	var top := 0.0
	var bottom := 0.0
	for point in outline:
		var at := point * turned
		away = maxf(away, absf(at.x) / wide + at.z)
		top = maxf(top, at.y / tall + at.z)
		bottom = maxf(bottom, -at.y / tall + at.z)
	away = maxf(away, (top + bottom) * 0.5)
	var camera := Camera3D.new()
	camera.fov = FIELD_OF_VIEW
	camera.near = 20.0
	camera.far = 4000.0
	# The southern half is closer. Thus the middle of the picture is not the middle of the map.
	camera.transform = Transform3D(turned, middle + turned * Vector3(0, (top - bottom) * 0.5 * tall, away))
	port.add_child(camera)
