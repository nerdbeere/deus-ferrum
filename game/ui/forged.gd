class_name Forged
## The logo of iron, with embers that flicker in its cracks. `tools/make_logo.py` makes the
## pictures.

## Cold iron, and the embers in it.
const NAME: Array[Texture2D] = [preload("res://game/ui/wordmark.webp"), preload("res://game/ui/wordmark_embers.webp")]
const EMBLEM: Array[Texture2D] = [preload("res://game/ui/emblem.webp"), preload("res://game/ui/emblem_embers.webp")]
## The property of a dressed part that says how strong its fire is: 0 is cold, 1 is normal.
const FIRE := "material:shader_parameter/fire"


## Each part has its own fire.
static func dress(part: TextureRect, pictures: Array[Texture2D], fire := 1.0) -> void:
	part.texture = pictures[0]
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	part.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/shaders/forged.gdshader")
	material.set_shader_parameter("embers", pictures[1])
	material.set_shader_parameter("fire", fire)
	part.material = material
