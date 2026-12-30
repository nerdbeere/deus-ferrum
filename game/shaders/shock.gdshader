shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
// Expanding ring that follows the ground. Same data as burst.gdshader; 3 is stoke,
// 5 eruption, 7 repair, 8 crash.

const float TICK = 1.0 / 30.0;

uniform float alpha = 1.0;
#include "ground.gdshaderinc"

varying flat vec3 color;
varying flat float strength;
varying float edge;

void vertex() {
	float t = clamp((INSTANCE_CUSTOM.w + alpha * TICK) / COLOR.a, 0.0, 1.0);
	VERTEX.xz *= 1.0 - pow(1.0 - t, 2.5);
	float kind = COLOR.r;
	bool is_stoke = kind > 2.5 && kind < 3.5;
	bool is_eruption = kind > 4.5 && kind < 5.5;
	bool is_repair = kind > 6.5 && kind < 7.5;
	bool is_crash = kind > 7.5;
	strength = (1.0 - t) * (is_stoke || is_eruption ? 1.2 : (is_crash ? 0.45 : (is_repair ? 0.35 : 0.25)));
	color = is_repair ? vec3(0.3, 1.6, 0.6) : vec3(1.9, 0.62, 0.12);
	if (is_crash) {
		color = vec3(1.1, 0.95, 0.75);
	}
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (is_stoke || is_eruption || is_repair || is_crash) {
		VERTEX.y += (ground_height(world.xz) + 0.25 - world.y) / length(MODEL_MATRIX[1].xyz);
	}
	edge = UV.x;
}

void fragment() {
	ALBEDO = color * strength * edge * edge;
}
