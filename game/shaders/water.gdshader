shader_type spatial;
// Low poly sea: facets that rise and fall, foam where it meets the land.

#include "ground.gdshaderinc"

varying vec3 world;

float wave(vec2 p) {
	return sin(p.x * 0.21 + TIME * 0.9) * 0.16 + sin(p.y * 0.27 - TIME * 0.7) * 0.14
			+ sin((p.x + p.y) * 0.43 + TIME * 1.3) * 0.07;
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
	vec3 shallow = vec3(0.10, 0.46, 0.46);
	vec3 deep = vec3(0.012, 0.09, 0.17);
	vec3 color = mix(shallow, deep, smoothstep(0.2, 5.0, depth));
	// Two lines of foam that wash up and fade.
	float edge = depth + 0.10 * sin(world.x * 1.1) * sin(world.z * 1.3);
	float wash = 0.5 + 0.5 * sin(TIME * 0.8 + world.x * 0.05);
	float foam = 1.0 - smoothstep(0.08, 0.16, edge);
	foam = max(foam, (1.0 - smoothstep(0.03, 0.08, abs(edge - 0.3 - wash * 0.2))) * (1.0 - wash) * 0.8);
	ALBEDO = mix(color, vec3(0.85, 0.93, 0.95), foam);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
}
