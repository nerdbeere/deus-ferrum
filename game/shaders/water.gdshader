shader_type spatial;
// Low poly sea of tar: facets that rise and fall, smouldering where it meets the land.

#include "ground.gdshaderinc"

varying vec3 world;

float wave(vec2 p) {
	return sin(p.x * 0.21 + TIME * 0.45) * 0.16 + sin(p.y * 0.27 - TIME * 0.35) * 0.14
			+ sin((p.x + p.y) * 0.43 + TIME * 0.6) * 0.07;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Calm at the shore, so that the waterline stays put.
	float depth = clamp(world.y - ground_height(world.xz), 0.0, 3.0) / 3.0;
	float up = wave(world.xz) * depth;
	VERTEX.y += up;
	world.y += up;
}

void fragment() {
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float depth = world.y - ground_height(world.xz);
	vec3 shallow = vec3(0.030, 0.014, 0.012);
	vec3 deep = vec3(0.006, 0.005, 0.008);
	vec3 color = mix(shallow, deep, smoothstep(0.2, 5.0, depth));
	// Two lines of embers that wash up and fade.
	float edge = depth + 0.10 * sin(world.x * 1.1) * sin(world.z * 1.3);
	float wash = 0.5 + 0.5 * sin(TIME * 0.8 + world.x * 0.05);
	float ember = 1.0 - smoothstep(0.08, 0.16, edge);
	ember = max(ember, (1.0 - smoothstep(0.03, 0.08, abs(edge - 0.3 - wash * 0.2))) * (1.0 - wash) * 0.6);
	ALBEDO = color;
	EMISSION = vec3(1.1, 0.17, 0.012) * ember * 0.75;
	ROUGHNESS = 0.32;
	SPECULAR = 0.45;
}
