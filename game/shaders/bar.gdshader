shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// Health bars, always the same size on the screen.
//
// COLOR: team plus twice the shield in hundredths, health (0 to 1), width and height in pixels

uniform float alpha = 1.0;
uniform float pixel_scale = 1.0;

varying flat float health;
varying flat float shield;
varying flat vec2 size;
varying flat vec3 color;

void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - alpha);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	size = COLOR.ba * pixel_scale;
	// The projection already flips Y.
	clip.xy += VERTEX.xy * vec2(1.0, -1.0) * size * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	int packed = int(COLOR.r + 0.5);
	bool is_mine = (packed & 1) == 0;
	shield = float(packed >> 1) / 100.0;
	health = COLOR.g;
	vec3 fine = is_mine ? vec3(0.15, 0.75, 0.25) : vec3(0.85, 0.12, 0.08);
	// Enemies stay red, because only the bar shows the team of a commander.
	color = health > 0.35 || !is_mine ? fine : vec3(0.95, 0.55, 0.05);
	// Like in League of Legends: when both do not fit, the whole bar gets denser.
	float total = max(1.0, health + shield);
	health /= total;
	shield /= total;
}

void fragment() {
	vec2 border = 1.0 / size;
	bool inside = all(greaterThan(UV, border)) && all(lessThan(UV, 1.0 - border));
	vec3 fill = vec3(0.01);
	if (UV.x < health) {
		// A little light from above gives the bar some depth.
		fill = color * (UV.y < 0.45 ? 1.25 : 0.9);
	} else if (UV.x < health + shield) {
		fill = vec3(0.86, 0.90, 1.0) * (UV.y < 0.45 ? 1.0 : 0.8);
	}
	// Notches, for bars that are large enough to read.
	if (size.x > 60.0 && UV.y < 0.55 && fract(UV.x * 9.0) < 9.0 / size.x) {
		fill *= 0.45;
	}
	ALBEDO = inside ? fill : vec3(0.01);
	ALPHA = inside ? 0.96 : 0.75;
}
