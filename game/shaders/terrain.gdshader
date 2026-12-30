shader_type spatial;
// Terrain with the fog of war and the player's aiming aids on top, which this way follow
// the ground exactly.

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);

/// From, to; and half the width, 0 for none.
uniform vec4 aim_line;
uniform float aim_width = 0.0;
/// Center, radius, and style: 0 none, 1 outline, 2 filled.
uniform vec4 aim_circles[3];
uniform vec3 aim_color : source_color = vec3(1.0, 0.55, 0.15);

varying vec3 world;

void vertex() {
	world = VERTEX;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

vec2 scatter(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

/// Distance to the closest border between the plates that the ground is broken into.
float crack_distance(vec2 p) {
	vec2 cell = floor(p);
	vec2 nearest = vec2(0.0);
	float closest = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = cell + vec2(float(x), float(y)) + scatter(cell + vec2(float(x), float(y))) - p;
			float d = dot(to, to);
			if (d < closest) {
				closest = d;
				nearest = to;
			}
		}
	}
	float border = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = cell + vec2(float(x), float(y)) + scatter(cell + vec2(float(x), float(y))) - p;
			vec2 between = to - nearest;
			if (dot(between, between) > 0.001) {
				border = min(border, dot(0.5 * (to + nearest), normalize(between)));
			}
		}
	}
	return border;
}

/// Glow of the embers under the ground. Only some places have cracks, and they taper off.
float embers(vec2 p, float allowed, float pixel) {
	float field = sin(p.x * 0.071 + 1.3) * sin(p.y * 0.083 + 0.4) + 0.6 * sin(p.x * 0.031 - p.y * 0.047);
	float open = smoothstep(0.55, 1.15, field) * allowed;
	if (open <= 0.01) {
		return 0.0;
	}
	// Bent and of uneven width, with gaps where the ground has closed again.
	vec2 bent = p + 1.3 * vec2(sin(p.y * 0.61) + sin(p.y * 1.7) * 0.4, sin(p.x * 0.53 + 2.0) + sin(p.x * 1.9) * 0.4);
	float d = crack_distance(bent / 8.0) * 8.0;
	float uneven = sin(p.x * 0.37 + sin(p.y * 0.29) * 2.0) * sin(p.y * 0.41 + 1.0);
	float full = 0.26 * open * smoothstep(-0.55, 0.45, uneven);
	// Never thinner than a pixel, but fainter instead.
	float width = max(full, pixel);
	float strength = full / width;
	float pulse = 0.8 + 0.2 * sin(TIME * 0.9 + p.x * 0.2 + p.y * 0.13);
	return ((1.0 - smoothstep(width * 0.4, width, d)) * strength + full * 0.45 * (1.0 - smoothstep(0.0, 1.6, d))) * pulse;
}

float aim_strength(vec2 p) {
	float strength = 0.0;
	if (aim_width > 0.0) {
		vec2 way = aim_line.zw - aim_line.xy;
		float len = max(length(way), 0.001);
		vec2 dir = way / len;
		vec2 q = p - aim_line.xy;
		float along = dot(q, dir);
		float side = abs(dot(q, vec2(-dir.y, dir.x)));
		// The end is an arrow head.
		float width = aim_width * (1.0 - smoothstep(len - aim_width * 1.6, len, along));
		if (along > 0.0 && side < width) {
			float border = step(width - 0.16, side);
			strength = max(0.18 + 0.32 * along / len, border * 0.85);
		}
	}
	for (int i = 0; i < 3; i++) {
		vec4 circle = aim_circles[i];
		if (circle.w > 0.5) {
			float d = distance(p, circle.xy) - circle.z;
			float ring = smoothstep(-0.32, -0.16, d) * (1.0 - smoothstep(-0.02, 0.06, d));
			float fill = circle.w > 1.5 && d < 0.0 ? 0.25 : 0.0;
			strength = max(strength, max(ring * 0.85, fill));
		}
	}
	return strength;
}

void fragment() {
	// A few samples around the point round off the coarse cells.
	vec2 at = world.xz / fog_extent;
	vec2 cell = 0.8 / vec2(textureSize(fog, 0));
	vec2 known = texture(fog, at).rg * 0.28;
	known += texture(fog, at + vec2(cell.x, 0.0)).rg * 0.18;
	known += texture(fog, at - vec2(cell.x, 0.0)).rg * 0.18;
	known += texture(fog, at + vec2(0.0, cell.y)).rg * 0.18;
	known += texture(fog, at - vec2(0.0, cell.y)).rg * 0.18;
	float sight = smoothstep(0.15, 0.85, known.r);
	float radar = smoothstep(0.15, 0.85, known.g) * (1.0 - sight);

	// The land is always well known; the fog only hides who is there.
	vec3 color = COLOR.rgb;
	float gray = dot(color, vec3(0.3, 0.5, 0.2));
	vec3 hidden = mix(vec3(gray), color, 0.72) * vec3(0.52, 0.55, 0.66);
	color = mix(hidden, color, sight);
	// Slow scan lines where only the radar reaches.
	float line = smoothstep(0.985, 1.0, sin(world.x * 0.35 + world.z * 0.35 - TIME * 1.5));
	EMISSION = vec3(0.02, 0.10, 0.09) * radar * (0.05 + 0.3 * line);
	EMISSION += vec3(1.25, 0.20, 0.015) * embers(world.xz, COLOR.a, length(fwidth(world.xz))) * mix(0.45, 1.0, sight);

	float aim = aim_strength(world.xz);
	ALBEDO = color * (1.0 - aim * 0.7);
	EMISSION += aim_color * aim * 0.8;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
