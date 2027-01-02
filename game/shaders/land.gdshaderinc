#ifndef LAND_INCLUDED
#define LAND_INCLUDED
// What the land is made of, and the patterns that ground and melt share.

/// Distance to the road, depth inside of rocks and of the melt, all in meters, and how much
/// light the melt gives. Empty where there is no map, as in menus: no light.
uniform sampler2D land_map : filter_linear, repeat_disable, hint_default_transparent;
/// First corner and size of the area that it covers.
uniform vec4 land_area = vec4(0.0, 0.0, 1.0, 1.0);

/// Light of the fires in buildings, one texel for each meter. See lamps.gd.
uniform sampler2D lamp_map : filter_linear, repeat_disable, hint_default_transparent;

const vec3 MELT_LIGHT = vec3(1.0, 0.26, 0.055);
const vec3 LAMP_LIGHT = vec3(1.0, 0.47, 0.15);

vec4 land_at(vec2 at) {
	vec2 size = vec2(textureSize(land_map, 0));
	vec2 grid = (at - land_area.xy) / land_area.zw * (size - 1.0);
	return textureLod(land_map, (grid + 0.5) / size, 0.0);
}

/// The surface of the melt is never still, so its light is not either.
float melt_flicker(vec2 at) {
	return 0.86 + 0.09 * sin(TIME * 1.3 + at.x * 0.11 + at.y * 0.07) + 0.05 * sin(TIME * 3.7 + at.x * 0.23);
}

vec3 lamp_light(vec2 at) {
	float lamp = textureLod(lamp_map, at / vec2(textureSize(lamp_map, 0)), 0.0).a;
	return LAMP_LIGHT * lamp * (0.90 + 0.07 * sin(TIME * 5.3 + at.x * 0.05) + 0.03 * sin(TIME * 13.0 + at.y * 0.07));
}

/// All light from below or from the side: of the melt and of the buildings.
vec3 fire_light(vec2 at) {
	return MELT_LIGHT * land_at(at).a * melt_flicker(at) + lamp_light(at);
}
#endif
