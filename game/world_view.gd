class_name WorldView
extends Node3D
## Draws everything that moves, with one MultiMesh per kind of thing. The simulation
## prepares the buffers once per tick; the shaders interpolate in between.

## Own units, and the units of each team that belong to nobody. Then a shade of blue for each
## other player of our team, and a shade of red for each enemy. See `shade` in `snapshot.rs`.
const TEAM_COLORS: PackedColorArray = [
	Color(0.16, 0.48, 1.0), Color(0.60, 0.27, 0.22), Color(0.34, 0.47, 0.60),
	Color(0.10, 0.82, 0.88), Color(0.42, 0.28, 1.0), Color(0.62, 0.84, 1.0), Color(0.05, 0.20, 0.62), Color(0.10, 0.62, 0.55),
	Color(1.0, 0.20, 0.12), Color(1.0, 0.52, 0.10), Color(0.95, 0.16, 0.46), Color(0.58, 0.04, 0.06), Color(1.0, 0.60, 0.50),
]
const UNIT_KINDS: Array[int] = [
	GameSim.KILN, GameSim.BARROW, GameSim.SHRIKE, GameSim.PARAGON,
	GameSim.TEMPEST, GameSim.TOLL, GameSim.BROOD, GameSim.DRONE, GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK,
	GameSim.ARTILLERY, GameSim.COLOSSUS, GameSim.RADAR_TOWER, GameSim.TURRET,
	GameSim.REPAIR_PAD, GameSim.FACTORY, GameSim.BASTION, GameSim.WASP,
	GameSim.BOT_WORKS, GameSim.TANK_WORKS, GameSim.AIR_WORKS, GameSim.BREAKER, GameSim.WARDEN,
	GameSim.STOKER, GameSim.CRUCIBLE, GameSim.GHOUL, GameSim.GRAVEDIGGER, GameSim.STALKER, GameSim.FALCON, GameSim.SCRAP,
	GameSim.CHERUB, GameSim.TEMPLAR, GameSim.COIL, GameSim.THUNDERHEAD, GameSim.BOMBARD, GameSim.SAPPER, GameSim.HATCHERY, GameSim.WEAVER,
	GameSim.SMITH, GameSim.GRAPNEL, GameSim.SOWER, GameSim.SERAPH, GameSim.ZEPHYR, GameSim.RAMPART, GameSim.LEECH,
]
const FLOATS_PER_INSTANCE := 20
## Buffers grow in steps of this many instances, because resizing them is slow.
const GROWTH := 256
## Units this far outside of the picture can still be seen: tall ones, and their shadows.
const REACH := 16.0
## How much further units are uploaded, so that a moving camera rarely needs others before
## the next tick.
const SPARE := 8.0

## Upload all units, wherever the camera looks. For films, which move the camera themselves.
var shows_all := false
## Whether common units show all their detail.
var _is_close := true
var _uploaded := Rect2()
## What there are thousands of: smoke, and kinds without joints. The others are few, and
## `rig.gdshader` gives each instance its own rhythm by its number, which must not change when
## the camera moves.
var _crowds: Array[int] = []
var _layers: Dictionary[int, MultiMesh] = {}
## Simple shapes that cast the shadows of saints and common units.
var _shadows: Dictionary[int, MultiMesh] = {}
var _materials: Array[ShaderMaterial] = []
var _icons: ShaderMaterial

## Materials that need the height of the terrain.
var on_ground: Array[ShaderMaterial] = []
## Those that catch the light of the melt.
var lit: Array[ShaderMaterial] = []


func _ready() -> void:
	var plain: ShaderMaterial
	for kind in UNIT_KINDS:
		var material := plain
		if UnitLook.has_joints(kind) or not plain:
			material = UnitLook.material(kind)
			_materials.append(material)
			lit.append(material)
			if not UnitLook.has_joints(kind):
				plain = material
		if not UnitLook.has_joints(kind):
			_crowds.append(kind)
		var node := _add_layer(kind, UnitLook.mesh(kind), material)
		var shadow := UnitLook.shadow(kind)
		if shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var caster := _add_node(shadow, material)
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_shadows[kind] = caster.multimesh
	# In a huge battle there is as much smoke as there are units.
	_crowds.append(GameSim.PUFFS)

	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.0
	ring.rings = 20
	ring.ring_segments = 3
	_add_layer(GameSim.RINGS, ring, _material(preload("res://game/shaders/ring.gdshader")))

	var husk := _material(preload("res://game/shaders/husk.gdshader"))
	husk.set_shader_parameter("noise_map", preload("res://game/shaders/noise.res"))
	lit.append(husk)
	_add_layer(GameSim.WRECKS, HuskMesh.scrap(), husk)
	for kind in UNIT_KINDS + [GameSim.CORE]:
		if kind != GameSim.DRONE:
			_add_layer(GameSim.HUSKS + kind, HuskMesh.of(kind), husk)
			# After a battle there are hundreds.
			_crowds.append(GameSim.HUSKS + kind)

	var scorch := _material(preload("res://game/shaders/scorch.gdshader"))
	scorch.render_priority = -1
	_add_layer(GameSim.SCORCHES, EffectMeshes.scorch(), scorch)
	_add_layer(GameSim.SHOTS, EffectMeshes.shot(), _material(preload("res://game/shaders/shot.gdshader")))
	_add_layer(GameSim.BURSTS, EffectMeshes.burst(), _material(preload("res://game/shaders/burst.gdshader")))
	var shock := _material(preload("res://game/shaders/shock.gdshader"))
	_add_layer(GameSim.SHOCKS, EffectMeshes.shock(), shock)
	var zone := _material(preload("res://game/shaders/zone.gdshader"))
	zone.set_shader_parameter("plates", Land.plates())
	zone.set_shader_parameter("clouds", Land.clouds())
	_add_layer(GameSim.ZONES, EffectMeshes.disc(), zone)
	var wall := _material(preload("res://game/shaders/light_wall.gdshader"))
	_add_layer(GameSim.WALLS, EffectMeshes.light_wall(), wall)
	on_ground = [shock, zone, wall]

	_add_layer(GameSim.PUFFS, EffectMeshes.cloud(), _material(preload("res://game/shaders/puff.gdshader")))
	_add_layer(GameSim.MISSILES, EffectMeshes.missile(), _material(preload("res://game/shaders/missile.gdshader")))
	_add_layer(GameSim.TRACERS, EffectMeshes.strip(), _material(preload("res://game/shaders/tracer.gdshader")))
	_add_layer(GameSim.FLASHES, EffectMeshes.strip(), _material(preload("res://game/shaders/flash.gdshader")))
	var spell := _material(preload("res://game/shaders/spell.gdshader"))
	spell.set_shader_parameter("noise_map", preload("res://game/shaders/noise.res"))
	_add_layer(GameSim.SPELLS, EffectMeshes.spell(), spell)
	var shield := _material(preload("res://game/shaders/shield.gdshader"))
	shield.set_shader_parameter("noise_map", preload("res://game/shaders/noise.res"))
	_add_layer(GameSim.SHIELDS, EffectMeshes.bubble(), shield)

	var bars := _material(preload("res://game/shaders/bar.gdshader"))
	bars.render_priority = 1
	_add_layer(GameSim.BARS, QuadMesh.new(), bars)
	_icons = _material(preload("res://game/shaders/icon.gdshader"))
	_icons.render_priority = 2
	_icons.set_shader_parameter("atlas", preload("res://game/icons.svg"))
	_add_layer(GameSim.ICONS, QuadMesh.new(), _icons)


## Call this in each frame, after the camera has moved. `seen` is the part of the map in the
## picture.
func upload(sim: GameSim, is_new_tick: bool, seen: Rect2) -> void:
	var needed := seen.grow(REACH)
	if shows_all:
		needed = Rect2(Vector2.ZERO, sim.map_size())
	if is_new_tick:
		for buffer in _layers:
			if buffer not in _crowds:
				var count := sim.buffer_size(buffer)
				var is_any := _make_room(buffer, count)
				var data: PackedFloat32Array
				if is_any:
					data = sim.buffer(buffer, _layers[buffer].instance_count)
					_layers[buffer].buffer = data
				_follow(buffer, is_any, data)
	elif _uploaded.encloses(needed):
		return
	_uploaded = needed.grow(SPARE)
	for kind in _crowds:
		var layer := _layers[kind]
		var is_any := _make_room(kind, sim.buffer_size_in(kind, _uploaded))
		var data: PackedFloat32Array
		if is_any:
			data = sim.buffer_in(kind, _uploaded, layer.instance_count)
			layer.buffer = data
		_follow(kind, is_any, data)


## What casts the shadows of a kind stands where the kind stands.
func _follow(kind: int, is_any: bool, data: PackedFloat32Array) -> void:
	if kind not in _shadows:
		return
	var layer := _layers[kind]
	var shadow := _shadows[kind]
	if shadow.instance_count != layer.instance_count:
		shadow.instance_count = layer.instance_count
	shadow.visible_instance_count = layer.visible_instance_count
	if is_any:
		shadow.buffer = data


## Returns whether there is anything to upload.
func _make_room(buffer: int, count: int) -> bool:
	var layer := _layers[buffer]
	if count > layer.instance_count:
		layer.instance_count = ceili(count * 1.25 / GROWTH) * GROWTH
	layer.visible_instance_count = count
	return count > 0


## Common units have a mesh for the close view, and one with fewer faces for all else.
func show_detail(is_close: bool) -> void:
	if is_close == _is_close:
		return
	_is_close = is_close
	for kind in UNIT_KINDS:
		if not UnitLook.has_joints(kind):
			_layers[kind].mesh = UnitLook.mesh(kind) if is_close else UnitLook.far_mesh(kind)


func update_frame(alpha: float, icon_fade: float, pixel_scale: float) -> void:
	for material in _materials:
		material.set_shader_parameter("alpha", alpha)
		material.set_shader_parameter("pixel_scale", pixel_scale)
	_icons.set_shader_parameter("fade", icon_fade)


func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("team_colors", TEAM_COLORS)
	_materials.append(material)
	return material


func _add_layer(buffer: int, mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var node := _add_node(mesh, material)
	if buffer not in UNIT_KINDS and buffer != GameSim.WRECKS:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_layers[buffer] = node.multimesh
	return node


func _add_node(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	# Skips recomputing the bounds of thousands of instances.
	multimesh.custom_aabb = AABB(Vector3(-50, -50, -50), Vector3(1000, 150, 1000))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	add_child(node)
	return node
