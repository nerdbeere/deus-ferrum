shader_type spatial;
// The crust on the road to the furnace. The cracks between its plates glow as long as the
// god burns.

uniform float fire = 1.0;
/// Length of the road, and how far it swings to each side. See `WalkStage.road`.
uniform vec2 road = vec2(340.0, 16.0);

varying vec3 world;

vec2 scatter(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Distance to the edge of the closest plate.
	vec2 p = world.xz / 6.5;
	vec2 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	vec2 plate = cell;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(y));
			float d = distance(p, at + 0.15 + 0.7 * scatter(at));
			if (d < first) {
				second = first;
				first = d;
				plate = at;
			} else {
				second = min(second, d);
			}
		}
	}
	float gap = second - first;
	float shade = scatter(plate).x;
	float middle = road.y * sin(clamp(-world.z / road.x, 0.0, 1.0) * TAU);
	float trodden = 1.0 - smoothstep(4.0, 9.0, abs(world.x - middle) + shade * 2.5);
	vec3 color = mix(vec3(0.060, 0.052, 0.056), vec3(0.17, 0.14, 0.125), trodden) * (0.75 + 0.5 * shade);
	float detail = 1.0 - smoothstep(60.0, 240.0, -VERTEX.z);
	float crack = (1.0 - smoothstep(0.01, 0.06, gap)) * detail;
	color *= 1.0 - 0.8 * crack;
	float pulse = 0.75 + 0.25 * sin(TIME * 1.6 + shade * 6.0 + world.z * 0.05);
	ALBEDO = color;
	EMISSION = vec3(1.0, 0.24, 0.03) * crack * (1.0 - trodden) * fire * pulse * 1.05;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
