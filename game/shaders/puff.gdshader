shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// Smoke: ragged clouds that face the camera. They come out of a fire, rise, grow and thin out.
//
// COLOR:           fire in it at first, seed, unused, seconds it lasts
// INSTANCE_CUSTOM: age in w

const float TICK = 1.0 / 30.0;

uniform float alpha = 1.0;

varying flat float burning;
varying flat float strength;
varying flat vec3 smoke;

void vertex() {
	float seed = COLOR.g;
	float seconds = INSTANCE_CUSTOM.w + alpha * TICK;
	float t = clamp(seconds / COLOR.a, 0.0, 1.0);
	vec3 at = MODEL_MATRIX[3].xyz;
	// The wind of the wasteland blows to one side.
	at += vec3(0.5 + 0.4 * seed, 1.1 + 0.8 * seed, 0.25 * (seed - 0.3)) * seconds * (1.0 - 0.3 * t);
	float size = length(MODEL_MATRIX[0].xyz) * (0.9 + 2.3 * sqrt(t)) * (t < 1.0 ? 1.0 : 0.0);
	float spin = seed * TAU + seconds * (seed - 0.5) * 1.6;
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(corner * size, 0.0, 0.0));
	burning = COLOR.r * (1.0 - smoothstep(0.0, 0.22, t));
	smoke = vec3(0.085, 0.077, 0.073) * (0.7 + 0.7 * seed);
	strength = mix(0.62, 0.95, burning) * (1.0 - t) * (1.0 - t * 0.4);
}

void fragment() {
	// UV.x is the distance from the middle. The mesh itself has the ragged edge, because
	// thousands of these overlap and each pixel has to be cheap.
	float body = 1.0 - UV.x * UV.x;
	ALBEDO = mix(smoke, mix(vec3(0.75, 0.12, 0.01), vec3(1.7, 0.58, 0.10), burning * body), burning);
	ALPHA = min(body * 1.5, 1.0) * strength;
}
