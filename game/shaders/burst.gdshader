shader_type spatial;
render_mode unshaded, shadows_disabled;
// Explosions: a flash in the middle, shards flying out and smoke rising.
//
// COLOR:           effect kind (0 impact, 1 explosion, 2 death, 6 ember, 9 chimney smoke), seed, team, duration
// INSTANCE_CUSTOM: way back to the previous tick, age in w
// NORMAL:          flight direction of the shard, zero length for the flash
// UV:              random number, and shard (0), smoke (0.5) or flash (1)

const float TICK = 1.0 / 30.0;

uniform float alpha = 1.0;
uniform vec3 team_colors[13] : source_color;

varying flat vec3 color;

void vertex() {
	float kind = COLOR.r;
	float t = clamp((INSTANCE_CUSTOM.w + alpha * TICK) / COLOR.a, 0.0, 1.0);
	bool is_ember = kind > 5.5 && kind < 6.5;
	bool is_smoke = kind > 8.5;
	bool is_death = kind > 1.5 && kind < 2.5;
	bool is_small = kind < 0.5 || is_ember;
	float angle = COLOR.g * TAU;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));

	if (is_smoke) {
		// One puff per instance; it cools down as it rises.
		VERTEX *= UV.y > 0.75 ? smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.6, 1.0, t)) : 0.0;
		vec3 gray = vec3(0.10 + 0.05 * NORMAL.y + 0.05 * COLOR.g);
		color = mix(vec3(1.6, 0.45, 0.05) * (0.3 + COLOR.b), gray, smoothstep(0.0, 0.3 + COLOR.b * 0.3, t));
	} else if (UV.y > 0.75) {
		// The flash is over early.
		float s = t / (is_small ? 1.0 : 0.28);
		VERTEX *= s < 1.0 ? (0.35 + 0.65 * sqrt(s)) * (1.0 - s * s) * 0.6 : 0.0;
		color = mix(vec3(2.1, 1.15, 0.40), vec3(1.1, 0.26, 0.03), s);
	} else if (UV.y > 0.25) {
		vec3 direction = NORMAL;
		direction.xz = turn * direction.xz;
		float s = clamp((t - 0.08) / 0.92, 0.0, 1.0);
		// The smoke of explosions is made of puffs, see puff.gdshader.
		float size = is_small || kind < 2.5 ? 0.0 : 0.22 * sqrt(s) * (1.0 - s * s) * (0.7 + UV.x);
		float shade = 0.045 + 0.05 * (VERTEX.y + 1.0) * (0.5 + UV.x);
		color = mix(vec3(0.9, 0.3, 0.05), vec3(shade * 1.4), smoothstep(0.0, 0.25, s));
		VERTEX = VERTEX * size + direction * (0.35 + 0.5 * s);
		VERTEX.y += s * (0.9 + UV.x * 0.8);
	} else {
		t = min(t * (is_small ? 1.0 : 1.5), 1.0);
		vec3 direction = NORMAL;
		direction.xz = turn * direction.xz;
		float fast = 0.5 + UV.x;
		float way = (1.0 - pow(1.0 - t, 3.0)) * fast * (is_death ? 1.7 : 1.1);
		float size = (1.0 - t) * (is_death ? 0.24 : 0.1) * fast;
		// Small impacts only have a few sparks.
		if (is_small && UV.x > 0.4) {
			size = 0.0;
		}
		VERTEX.xz = turn * VERTEX.xz;
		VERTEX = VERTEX * size + direction * way;
		VERTEX.y -= t * t * 0.9;
		// They cool down fast.
		vec3 hot = mix(vec3(1.9, 0.75, 0.16), vec3(0.45, 0.07, 0.01), min(t * 2.2, 1.0));
		vec3 debris = UV.x > 0.5 ? team_colors[int(COLOR.b + 0.5)] : vec3(0.05);
		color = is_death ? mix(hot, debris, smoothstep(0.0, 0.18, t)) : hot;
	}
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	ALBEDO = color;
}
