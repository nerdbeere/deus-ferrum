class_name Land
## What the map is made of at each place, for everything that is built on it.

var area: Vector4
var size: Vector2
var texture: ImageTexture
var lamps: Lamps

var _data: PackedFloat32Array
var _columns: int
var _rows: int
var _margin: float

static var _plates: ImageTexture
static var _clouds: ImageTexture


func _init(sim: GameSim) -> void:
	var texels := sim.height_size()
	var bytes := sim.land_data()
	_margin = sim.margin()
	size = sim.map_size()
	area = Vector4(-_margin, -_margin, size.x + 2.0 * _margin, size.y + 2.0 * _margin)
	_data = bytes.to_float32_array()
	_columns = texels.x
	_rows = texels.y
	var image := Image.create_from_data(texels.x, texels.y, false, Image.FORMAT_RGBAF, bytes)
	# Not every graphics card can smooth full floats.
	image.convert(Image.FORMAT_RGBAH)
	texture = ImageTexture.create_from_image(image)
	lamps = Lamps.new(size)


## For shaders that include `land.gdshaderinc`.
func share(material: ShaderMaterial) -> void:
	material.set_shader_parameter("land_map", texture)
	material.set_shader_parameter("land_area", area)
	material.set_shader_parameter("lamp_map", lamps.texture)


## The same for all maps, so they are made only once.
static func plates() -> ImageTexture:
	if not _plates:
		_plates = _pattern(GameSim.plates_data())
	return _plates


static func clouds() -> ImageTexture:
	if not _clouds:
		_clouds = _pattern(GameSim.clouds_data())
	return _clouds


static func _pattern(bytes: PackedByteArray) -> ImageTexture:
	@warning_ignore("integer_division")
	var side := roundi(sqrt(bytes.size() / 4))
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Depth inside of rocks, in meters; negative outside.
func rock(at: Vector2) -> float:
	return _value(at, 1)


## Depth inside of the melt, in meters; negative outside.
func melt(at: Vector2) -> float:
	return _value(at, 2)


func _value(at: Vector2, channel: int) -> float:
	var g := (at + Vector2(_margin, _margin)) * float(_columns - 1) / area.z
	var x := clampi(int(g.x), 0, _columns - 2)
	var y := clampi(int(g.y), 0, _rows - 2)
	var f := g - Vector2(x, y)
	var i := (y * _columns + x) * 4 + channel
	var j := i + _columns * 4
	return lerpf(lerpf(_data[i], _data[i + 4], f.x), lerpf(_data[j], _data[j + 4], f.x), f.y)


## The way out of the rock at that place.
func out_of_rock(at: Vector2) -> Vector2:
	return -_slope(at, 1)


## The way to the shore from a place in the melt.
func out_of_melt(at: Vector2) -> Vector2:
	return -_slope(at, 2)


func _slope(at: Vector2, channel: int) -> Vector2:
	const E := 1.5
	return Vector2(
		_value(at + Vector2(E, 0), channel) - _value(at - Vector2(E, 0), channel),
		_value(at + Vector2(0, E), channel) - _value(at - Vector2(0, E), channel)
	).normalized()


## The deepest places of the melt inside the map, one for each pool.
func pools() -> Array[Vector2]:
	const STEP := 6.0
	var found: Array[Vector2] = []
	var y := 18.0
	while y < size.y - 18.0:
		var x := 40.0
		while x < size.x - 40.0:
			var at := Vector2(x, y)
			if melt(at) > 3.0:
				# Uphill to the middle.
				for i in 30:
					var next := at - out_of_melt(at)
					if melt(next) <= melt(at):
						break
					at = next
				if at.x > 30.0 and at.x < size.x - 30.0 and at.y > 12.0 and at.y < size.y - 12.0 and found.all(func(other: Vector2) -> bool: return other.distance_to(at) > 14.0):
					found.append(at)
			x += STEP
		y += STEP
	return found
