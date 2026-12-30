shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never;
// Faceted bubble around a shielded commander or Core. COLOR: team, strength, faint.

uniform float alpha = 1.0;

varying flat vec3 facet;
varying flat float strength;

void vertex() {
	facet = NORMAL;
	strength = clamp(COLOR.g * 5.0, 0.35, 1.0) * (COLOR.b > 0.5 ? 0.3 : 1.0);
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	vec3 normal = normalize((VIEW_MATRIX * vec4(facet, 0.0)).xyz);
	float rim = pow(1.0 - abs(dot(normal, VIEW)), 2.0);
	// Facets light up one after the other.
	float shimmer = pow(0.5 + 0.5 * sin(TIME * 3.0 + facet.x * 5.0 + facet.y * 8.0 + facet.z * 3.0), 6.0);
	ALBEDO = vec3(1.0, 0.72, 0.42) * (0.05 + rim * 0.55 + shimmer * 0.16) * strength;
}
