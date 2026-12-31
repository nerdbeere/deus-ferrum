shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
// Lines of light: tracers behind shots, and beams. Each is a strip that turns around its own
// axis until it faces the camera.
//
// COLOR:           glow, above 1 for bloom; a is 1 for beams, which are as bright everywhere
// INSTANCE_CUSTOM: way back to the previous tick (own frame)
// VERTEX:          x along the line, y across, both from -1 to 1

uniform float alpha = 1.0;

varying flat vec3 glow;
varying flat float beam;

void vertex() {
	vec3 middle = (MODEL_MATRIX * vec4(INSTANCE_CUSTOM.xyz * (1.0 - alpha), 1.0)).xyz;
	vec3 half_length = MODEL_MATRIX[0].xyz;
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 at = middle + half_length * VERTEX.x;
	vec3 across = normalize(cross(half_length, CAMERA_POSITION_WORLD - at));
	// From far away it stays wide enough to be seen.
	width = max(width, distance(CAMERA_POSITION_WORLD, at) * 0.0011);
	at += across * width * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	glow = COLOR.rgb;
	beam = COLOR.a;
}

void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float body = across * across;
	float along = mix(UV.x * UV.x, 1.0, beam);
	// Round at the front.
	along *= smoothstep(0.0, 0.05, 1.0 - UV.x + beam);
	float core = smoothstep(0.62, 0.95, across) * along;
	ALBEDO = glow * body * along + vec3(1.5, 1.3, 1.0) * core * (1.0 - 0.6 * beam);
}
