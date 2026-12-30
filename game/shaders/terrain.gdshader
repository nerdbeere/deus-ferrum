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
	vec3 hidden = mix(vec3(gray), color, 0.72) * vec3(0.70, 0.73, 0.80);
	color = mix(hidden, color, sight);
	// Slow scan lines where only the radar reaches.
	float line = smoothstep(0.985, 1.0, sin(world.x * 0.35 + world.z * 0.35 - TIME * 1.5));
	EMISSION = vec3(0.02, 0.10, 0.09) * radar * (0.15 + 0.4 * line);

	float aim = aim_strength(world.xz);
	ALBEDO = color * (1.0 - aim * 0.7);
	EMISSION += aim_color * aim * 0.8;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
