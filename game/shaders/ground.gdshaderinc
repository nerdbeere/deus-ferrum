// Height of the terrain at a place on the map.
uniform sampler2D ground_heights : filter_linear, repeat_disable;
/// First corner and size of the area that the texture covers.
uniform vec4 ground_area;

float ground_height(vec2 at) {
	// Texels sit on the corners of the terrain grid.
	vec2 size = vec2(textureSize(ground_heights, 0));
	vec2 grid = (at - ground_area.xy) / ground_area.zw * (size - 1.0);
	return textureLod(ground_heights, (grid + 0.5) / size, 0.0).r;
}
