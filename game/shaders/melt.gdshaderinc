// The melt: liquid metal that flows slowly, with dark skins of slag adrift on it.
// Needs land.gdshaderinc.

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
/// How fast the glow fades with each meter from the shore. The relief in the lobby uses it, so
/// that the sea is darker than the map.
uniform float melt_fade = 0.0;

/// `depth` is the distance from its edge. Returns what it glows with; `up` is its normal.
vec3 melt_surface(vec2 p, float depth, out vec3 color, out vec3 up) {
	// Currents bend the pattern that they carry.
	vec2 bend = texture(clouds, p / 71.0 + TIME * vec2(0.0021, 0.0013)).rg - 0.5;
	vec2 q = p + bend * 26.0;
	vec4 slow = texture(clouds, q / vec2(64.0, 47.0) + TIME * vec2(0.0052, -0.0031));
	vec4 fast = texture(clouds, q / 29.0 - TIME * vec2(0.0064, 0.0088));
	float heat = slow.r * 0.62 + fast.g * 0.38;
	// Long bright streaks where two currents meet.
	float streak = 1.0 - smoothstep(0.0, 0.055, abs(slow.g - 0.5 + (fast.r - 0.5) * 0.35));
	float shore = exp(-max(depth, 0.0) * 0.34);
	// Duller far out: the warmth is at the shore.
	heat += shore * 0.27 - 0.075 * smoothstep(3.0, 16.0, depth);

	vec3 glow = mix(vec3(0.055, 0.006, 0.003), vec3(0.215, 0.024, 0.004), smoothstep(0.36, 0.60, heat));
	glow = mix(glow, vec3(0.66, 0.125, 0.013), smoothstep(0.57, 0.80, heat));
	glow += vec3(0.42, 0.092, 0.011) * streak * smoothstep(0.42, 0.62, heat);
	glow += vec3(1.0, 0.44, 0.09) * smoothstep(0.78, 0.96, heat);

	// Skins of slag drift with the slow current, with a hot rim.
	float slag = texture(clouds, q / 52.0 + TIME * vec2(0.0040, -0.0024) + 0.37).b + (fast.a - 0.5) * 0.16;
	float skin = smoothstep(0.565, 0.60, slag) * smoothstep(0.8, 3.0, depth);
	float rim = smoothstep(0.545, 0.57, slag) * (1.0 - skin) * smoothstep(0.8, 3.0, depth);
	glow = mix(glow, vec3(0.012, 0.003, 0.002), skin * 0.94) + vec3(0.17, 0.027, 0.004) * rim;

	// The skins crack again and again.
	float split = 1.0 - smoothstep(0.0, 0.016, abs(fast.b - 0.5 + (slow.r - 0.5) * 0.4));
	glow += vec3(0.40, 0.065, 0.007) * split * skin;

	color = mix(vec3(0.030, 0.012, 0.010), vec3(0.024, 0.0185, 0.0175), skin);
	float fade = exp(-max(depth - 1.0, 0.0) * melt_fade);
	glow *= fade;
	color *= fade;
	// Swells, which the sun glides over.
	vec2 slope = vec2(fast.b - fast.a, slow.b - slow.a) * (1.0 - skin * 0.6);
	up = normalize(vec3(slope.x * 0.55, 1.0, slope.y * 0.55));
	return glow;
}
