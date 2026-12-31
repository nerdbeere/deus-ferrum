class_name WorldView
extends Node3D
## Draws everything that moves, with one MultiMesh per kind of thing. The simulation
## prepares the buffers once per tick; the shaders interpolate in between.

## Own units, enemies and allies.
const TEAM_COLORS: PackedColorArray = [Color(0.2, 0.5, 1.0), Color(1.0, 0.3, 0.2), Color(0.12, 0.72, 0.66)]
const UNIT_KINDS: Array[int] = [
	GameSim.KILN, GameSim.BARROW, GameSim.SHRIKE, GameSim.PARAGON,
	GameSim.TEMPEST, GameSim.TOLL, GameSim.BROOD, GameSim.DRONE, GameSim.BOT, GameSim.ANTI_ARMOR, GameSim.TANK,
	GameSim.ARTILLERY, GameSim.COLOSSUS, GameSim.RADAR_TOWER, GameSim.TURRET,
	GameSim.REPAIR_PAD, GameSim.FACTORY, GameSim.BASTION, GameSim.WASP,
	GameSim.BOT_WORKS, GameSim.TANK_WORKS, GameSim.AIR_WORKS,
]
const FLOATS_PER_INSTANCE := 20
## Buffers grow in steps of this many instances, because resizing them is slow.
const GROWTH := 256

var _layers: Dictionary[int, MultiMesh] = {}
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
		_add_layer(kind, UnitLook.mesh(kind), material)

	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.0
	ring.rings = 20
	ring.ring_segments = 3
	_add_layer(GameSim.RINGS, ring, _material(preload("res://game/shaders/ring.gdshader")))

	var wreck := StandardMaterial3D.new()
	wreck.vertex_color_use_as_albedo = true
	wreck.roughness = 0.8
	_add_layer(GameSim.WRECKS, EffectMeshes.wreck(), wreck)

	var scorch := _material(preload("res://game/shaders/scorch.gdshader"))
	scorch.render_priority = -1
	_add_layer(GameSim.SCORCHES, EffectMeshes.scorch(), scorch)
	_add_layer(GameSim.SHOTS, EffectMeshes.shot(), _material(preload("res://game/shaders/shot.gdshader")))
	_add_layer(GameSim.BURSTS, EffectMeshes.burst(), _material(preload("res://game/shaders/burst.gdshader")))
	var shock := _material(preload("res://game/shaders/shock.gdshader"))
	_add_layer(GameSim.SHOCKS, EffectMeshes.shock(), shock)
	var zone := _material(preload("res://game/shaders/zone.gdshader"))
	_add_layer(GameSim.ZONES, EffectMeshes.disc(), zone)
	on_ground = [shock, zone]

	_add_layer(GameSim.SPELLS, EffectMeshes.spell(), _material(preload("res://game/shaders/spell.gdshader")))
	_add_layer(GameSim.SHIELDS, EffectMeshes.bubble(), _material(preload("res://game/shaders/shield.gdshader")))

	var bars := _material(preload("res://game/shaders/bar.gdshader"))
	bars.render_priority = 1
	_add_layer(GameSim.BARS, QuadMesh.new(), bars)
	_icons = _material(preload("res://game/shaders/icon.gdshader"))
	_icons.render_priority = 2
	_icons.set_shader_parameter("atlas", preload("res://game/icons.svg"))
	_add_layer(GameSim.ICONS, QuadMesh.new(), _icons)


func update_tick(sim: GameSim) -> void:
	for buffer in _layers:
		var layer := _layers[buffer]
		var count := sim.buffer_size(buffer)
		if count > layer.instance_count:
			layer.instance_count = ceili(count * 1.25 / GROWTH) * GROWTH
		layer.visible_instance_count = count
		if count > 0:
			layer.buffer = sim.buffer(buffer, layer.instance_count)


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


func _add_layer(buffer: int, mesh: Mesh, material: Material) -> void:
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
	if buffer not in UNIT_KINDS and buffer != GameSim.WRECKS:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_layers[buffer] = multimesh
