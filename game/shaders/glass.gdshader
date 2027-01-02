shader_type spatial;
// Slag glass: black, sharp and glossy. It froze around the fire, and in its cracks the fire still
// burns. Where the melt is close, it lights the blades from below.

#include "land.gdshaderinc"

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);
uniform sampler3D noise_map : filter_linear, repeat_enable;

varying vec3 world;
varying flat vec3 paint;
varying flat vec3 face;
varying float warm;
varying vec3 lamp;

void vertex() {
	world = VERTEX;
	face = NORMAL;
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
	float wide = textureLod(noise_map, world * 0.032 + 0.2, 0.0).r;
	float fine = textureLod(noise_map, world * 0.13, 0.0).r;
	float high = smoothstep(0.0, 6.5, world.y);
	// Darker towards the foot, so that it stands on the ground and does not float.
	vec3 color = paint * mix(0.35, 1.1, high);
	// Bands in which it cooled, one after the other. Each blade has them across its height.
	float band = fract(world.y * 0.62 + fine * 2.1 + face.x * 0.7);
	color *= 0.86 + 0.30 * smoothstep(0.0, 0.14, band) * (1.0 - smoothstep(0.55, 1.0, band) * 0.5);
	// Slag that ran down and burnt to a red crust.
	color = mix(color, vec3(0.052, 0.021, 0.014), smoothstep(0.60, 0.72, fine) * smoothstep(0.50, 0.68, wide) * 0.75);
	// Soot has settled on all but the sharpest blades, and ash on their tips.
	color *= mix(0.68, 1.0, smoothstep(0.25, 0.60, fine));
	color = mix(color, vec3(0.080, 0.071, 0.067), smoothstep(0.35, 0.85, face.y) * smoothstep(0.35, 0.75, wide) * 0.30);
	ALBEDO = color * mix(vec3(0.52, 0.55, 0.66), vec3(1.0), sight);

	// Cracks with fire in them, from the foot up. Only some of the rocks have them.
	float thin = fwidth(fine) + 0.003;
	float crack = (1.0 - smoothstep(0.004, 0.008 + thin, abs(fine - 0.455))) * clamp(0.014 / thin, 0.15, 1.0);
	float burns = smoothstep(0.36, 0.20, wide) * (1.0 - smoothstep(1.5, 7.0, world.y));
	float pulse = 0.78 + 0.22 * sin(TIME * 0.8 + world.x * 0.15 + world.z * 0.11);
	EMISSION = vec3(1.25, 0.24, 0.020) * crack * burns * pulse * mix(0.35, 1.0, sight);
	EMISSION += vec3(0.10, 0.014, 0.002) * burns * smoothstep(0.50, 0.30, fine) * pulse * sight;
	// Glass shines at a flat angle.
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	EMISSION += vec3(0.105, 0.088, 0.092) * rim * rim * rim * mix(0.5, 1.0, sight);
	EMISSION += MELT_LIGHT * warm * 0.42 + lamp * (color * 2.5 + 0.02);
	ROUGHNESS = mix(0.34, 0.75, smoothstep(0.50, 0.62, fine));
	SPECULAR = 0.36;
}
