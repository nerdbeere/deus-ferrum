shader_type spatial;
// Rockets in flight. UV.x: 0 body, 1 band in the color of the team, 2 head, 3 flame.
//
// COLOR:           glow of the team
// INSTANCE_CUSTOM: way back to the previous tick (own frame)

uniform float alpha = 1.0;

varying flat vec3 color;
varying flat vec3 light;

void vertex() {
	int part = int(UV.x + 0.5);
	light = vec3(0.0);
	if (part == 0) {
		color = vec3(0.046, 0.039, 0.036);
	} else if (part == 1) {
		color = COLOR.rgb * 0.4;
		light = COLOR.rgb * 0.8;
	} else if (part == 2) {
		color = vec3(0.40, 0.165, 0.070);
	} else {
		float flicker = 0.75 + 0.35 * sin(TIME * 71.0 + MODEL_MATRIX[3].x * 9.0) * sin(TIME * 43.0);
		VERTEX.x = -1.0 + (VERTEX.x + 1.0) * flicker;
		color = vec3(0.0);
		light = mix(vec3(2.6, 0.8, 0.12), vec3(3.2, 2.2, 1.1), step(-1.05, VERTEX.x));
	}
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	ALBEDO = color;
	EMISSION = light;
	METALLIC = 0.3;
	ROUGHNESS = 0.5;
}
