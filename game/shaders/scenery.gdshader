shader_type spatial;
render_mode cull_disabled;
// Plants and stones. COLOR is the paint times the tint of the instance; UV.x is how much
// a part sways in the wind, UV.y how much it glows.

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);
/// How much light of the melt it catches. Less for what lies in the middle of it.
uniform float melt_share = 3.0;

#include "land.gdshaderinc"

varying flat vec3 color;
varying flat vec3 glow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float wind = sin(TIME * 1.4 + root.x * 0.15 + root.z * 0.11) + 0.5 * sin(TIME * 3.1 + root.x);
	VERTEX.x += wind * UV.x * 0.05 * VERTEX.y;
	color = pow(COLOR.rgb, vec3(2.2));
	glow = color * UV.y * (1.6 + 0.4 * sin(TIME * 1.7 + root.x));
	vec2 at = root.xz / fog_extent;
	bool outside = any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)));
	float sight = outside ? 0.0 : smoothstep(0.15, 0.85, textureLod(fog, at, 0.0).r);
	color *= mix(vec3(0.52, 0.55, 0.66), vec3(1.0), sight);
	glow += color * MELT_LIGHT * land_at(root.xz).a * melt_flicker(root.xz) * melt_share;
}

void fragment() {
	ALBEDO = color;
	EMISSION = glow;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
