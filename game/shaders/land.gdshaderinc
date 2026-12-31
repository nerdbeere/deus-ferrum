// What the land is made of, and the patterns that ground and melt share.

/// Distance to the road, depth inside of rocks and of the melt, all in meters, and how much
/// light the melt gives. Empty where there is no map, as in menus: no light.
uniform sampler2D land_map : filter_linear, repeat_disable, hint_default_transparent;
/// First corner and size of the area that it covers.
uniform vec4 land_area = vec4(0.0, 0.0, 1.0, 1.0);

const vec3 MELT_LIGHT = vec3(1.0, 0.26, 0.055);

vec4 land_at(vec2 at) {
	vec2 size = vec2(textureSize(land_map, 0));
	vec2 grid = (at - land_area.xy) / land_area.zw * (size - 1.0);
	return textureLod(land_map, (grid + 0.5) / size, 0.0);
}

/// The surface of the melt is never still, so its light is not either.
float melt_flicker(vec2 at) {
	return 0.86 + 0.09 * sin(TIME * 1.3 + at.x * 0.11 + at.y * 0.07) + 0.05 * sin(TIME * 3.7 + at.x * 0.23);
}
