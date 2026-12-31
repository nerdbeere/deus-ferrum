shader_type spatial;
// Slag glass: black, sharp and glossy, lit from below where the melt is close.

#include "land.gdshaderinc"

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);

varying vec3 world;
varying flat vec3 paint;
varying float warm;
varying vec3 lamp;

void vertex() {
	world = VERTEX;
	paint = pow(COLOR.rgb, vec3(2.2));
	// The side that faces the melt catches its light, more so at the foot.
	vec2 at = VERTEX.xz;
	float here = land_at(at).a;
	vec2 toward = vec2(land_at(at + vec2(2.0, 0.0)).a - land_at(at - vec2(2.0, 0.0)).a, land_at(at + vec2(0.0, 2.0)).a - land_at(at - vec2(0.0, 2.0)).a);
	float facing = 0.35 + 0.65 * max(dot(normalize(toward + vec2(1e-5)), NORMAL.xz), 0.0);
	warm = here * facing * exp(-max(VERTEX.y, 0.0) * 0.16) * melt_flicker(at);
	lamp = lamp_light(at) * exp(-max(VERTEX.y, 0.0) * 0.12) * (1.0 - 0.5 * NORMAL.y);
}

void fragment() {
	float sight = smoothstep(0.15, 0.85, texture(fog, world.xz / fog_extent).r);
	// Darker towards the foot, so that it stands on the ground and does not float.
	vec3 color = paint * mix(0.35, 1.1, smoothstep(0.0, 6.5, world.y));
	// Soot has settled on all but the sharpest blades.
	color *= mix(1.0, 0.55, smoothstep(0.42, 0.62, sin(world.x * 1.9 + sin(world.z * 1.3) * 2.0) * sin(world.y * 1.7 + world.z) * 0.5 + 0.5));
	ALBEDO = color * mix(vec3(0.52, 0.55, 0.66), vec3(1.0), sight);
	// Glass shines at a flat angle.
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	EMISSION = vec3(0.085, 0.086, 0.115) * rim * rim * rim * mix(0.5, 1.0, sight);
	EMISSION += MELT_LIGHT * warm * 0.42 + lamp * (color * 2.5 + 0.02);
	ROUGHNESS = 0.42;
	SPECULAR = 0.32;
}
