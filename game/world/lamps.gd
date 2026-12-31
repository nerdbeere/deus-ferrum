class_name Lamps
## The light of the fires in towers and works, as a picture of the map with one texel for each
## meter. Real lights would not do: only eight of them can shine on the ground, which is one mesh.

## Radius of the light in meters, its strength, and radius of the building.
const KINDS := {
	GameSim.BASTION: [17.0, 1.0, 2.6],
	GameSim.TURRET: [9.0, 0.6, 1.2],
	GameSim.RADAR_TOWER: [7.0, 0.4, 1.2],
	GameSim.REPAIR_PAD: [7.0, 0.4, 2.6],
	GameSim.FACTORY: [11.0, 0.6, 2.6],
	GameSim.BOT_WORKS: [11.0, 0.6, 2.6],
	GameSim.TANK_WORKS: [11.0, 0.6, 2.6],
	GameSim.AIR_WORKS: [11.0, 0.6, 2.6],
}

var texture: ImageTexture

var _image: Image
var _burning := PackedVector3Array()

static var _pools: Dictionary[int, Image] = {}


func _init(size: Vector2) -> void:
	_image = Image.create_empty(ceili(size.x), ceili(size.y), false, Image.FORMAT_LA8)
	texture = ImageTexture.create_from_image(_image)


## Buildings rarely come and go, so the picture mostly stays as it is.
func update(sim: GameSim) -> void:
	var burning := sim.fires()
	if burning == _burning:
		return
	_burning = burning
	_image.fill(Color.TRANSPARENT)
	for fire in burning:
		var pool := _pool(int(fire.z))
		var corner := Vector2(fire.x, fire.y) - Vector2(pool.get_size()) * 0.5
		_image.blend_rect(pool, Rect2i(Vector2i.ZERO, pool.get_size()), Vector2i(corner.round()))
	texture.update(_image)


## The light on the ground around one building.
static func _pool(kind: int) -> Image:
	if kind not in _pools:
		var reach: float = KINDS[kind][0]
		var foot: float = KINDS[kind][2]
		var side := ceili(reach) * 2
		var image := Image.create_empty(side, side, false, Image.FORMAT_LA8)
		for y in side:
			for x in side:
				var at := Vector2(x + 0.5, y + 0.5) - Vector2(side, side) * 0.5
				var r := at.length()
				var light := pow(maxf(1.0 - r / reach, 0.0), 1.8)
				# It falls through four grates, with buttresses between them.
				light *= lerpf(0.5, 1.0, 0.5 + 0.5 * cos(at.angle() * 4.0))
				# Not on the building itself.
				light *= lerpf(0.12, 1.0, smoothstep(foot * 0.5, foot * 1.1, r))
				image.set_pixel(x, y, Color(1, 1, 1, light * KINDS[kind][1]))
		_pools[kind] = image
	return _pools[kind]
