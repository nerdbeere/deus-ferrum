shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Burnt ground. COLOR.r is the strength, UV.x is 0 in the middle and 1 at the edge.

varying flat float strength;

void vertex() {
	strength = COLOR.r;
}

void fragment() {
	ALBEDO = vec3(0.018, 0.016, 0.015);
	ALPHA = strength * 0.6 * (1.0 - UV.x * UV.x);
}
