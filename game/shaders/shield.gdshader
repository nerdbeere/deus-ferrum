shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
// Plates of hot air around a shielded commander or Core: one sees their edges and a few cracks, and
// through the rest. COLOR: team, strength, faint.

uniform float alpha = 1.0;
/// The same as for units, see `paint.gdshaderinc`.
uniform sampler3D noise_map : filter_linear, repeat_enable;

varying flat vec3 facet;
varying flat float strength;
varying vec3 place;

void vertex() {
	facet = NORMAL;
	place = VERTEX;
	strength = clamp(COLOR.g * 5.0, 0.35, 1.0) * (COLOR.b > 0.5 ? 0.3 : 1.0);
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	vec3 normal = normalize((VIEW_MATRIX * vec4(facet, 0.0)).xyz);
	float rim = 1.0 - abs(dot(normal, VIEW));
	// Plates light up one after the other.
	float shimmer = pow(0.5 + 0.5 * sin(TIME * 2.4 + facet.x * 5.0 + facet.y * 8.0 + facet.z * 3.0), 8.0);
	float noise = textureLod(noise_map, place * 0.21 + vec3(0.0, TIME * 0.006, 0.0), 0.0).r;
	float crack = 1.0 - smoothstep(0.006, 0.028, abs(noise - 0.5));
	float body = 0.015 + rim * rim * rim * 0.50 + shimmer * 0.07;
	ALBEDO = vec3(1.0, 0.60, 0.24) * (body + crack * (0.10 + 0.55 * rim)) * strength;
}
