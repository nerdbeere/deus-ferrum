// Kiln: clay and slag. The ground bakes, bursts along its cracks, and melt stands in them.

/// Ground that is about to burst. `quick` is 1 for the hammer, which comes at once.
vec4 kiln_warning(Ground g, float quick) {
	// The heat comes from below and runs along the cracks to the edge.
	float front = g.radius * (0.15 + 0.95 * g.t);
	float there = smoothstep(front, front - g.radius * 0.35, g.away + (g.wide - 0.5) * 2.0);
	float crack = cracked(g, there * (0.25 + 0.65 * g.t));
	vec4 color = vec4(SOOT, mix(0.25, 0.62, there));
	// The plates between the cracks get red, each at its own time.
	float hot = there * g.t * smoothstep(0.3, 0.9, g.piece + g.t * 0.5);
	color = over(color, ember(KILN, 0.25 * g.t), hot * 0.45);
	color = over(color, ember(KILN, 0.35 + 0.65 * g.t * there), crack * there);
	// The time that is left: what is dark closes around the middle.
	float closing = (1.0 - g.t) * g.radius;
	color = over(color, ember(KILN, 0.8), line(g.away - closing + (g.fine - 0.5) * 0.5, 0.20) * 0.75 * (1.0 - quick * 0.4));
	return with_border(color, g, 1.0);
}

vec4 kiln_lava(Ground g) {
	float fade = 1.0 - smoothstep(0.72, 1.0, g.t);
	float pool = burnt(g, g.radius * 1.02) * step(g.edge, 1.0);
	// Two streams against each other, as slow as honey.
	float a = texture(clouds, g.at / 9.0 + TIME * vec2(0.018, 0.009)).r;
	float b = texture(clouds, g.at / 5.0 - TIME * vec2(0.013, 0.021)).g;
	float melt = smoothstep(0.34, 0.66, a * 0.6 + b * 0.4);
	// Crust swims on it. More and more of it, until the melt is cold.
	float skin = smoothstep(0.34 - 0.30 * g.t, 0.42 - 0.30 * g.t, g.piece + (0.5 - melt) * 0.5) * smoothstep(0.05, 0.16, g.shard);
	vec3 hot = ember(KILN, (0.22 + 0.78 * melt) * (1.0 - 0.6 * g.t));
	vec3 cold = mix(SOOT * 1.6, BODY[KILN] * 0.5, g.fine);
	vec4 color = vec4(mix(hot, cold, skin * 0.94), pool * fade * 0.96);
	// The shore is the hottest place.
	float shore = smoothstep(0.62, 0.95, g.edge + (g.wide - 0.5) * 0.3) * pool;
	color = over(color, ember(KILN, 0.75 * (1.0 - g.t)), shore * 0.40 * fade * (1.0 - skin * 0.5));
	return with_border(color, g, fade * 0.8);
}

vec4 kiln_zone(int which, Ground g) {
	if (which == 1) {
		return kiln_lava(g);
	}
	return kiln_warning(g, which == 9 ? 1.0 : 0.0);
}

vec4 kiln_wave(int motion, Ground g) {
	float front = wave_front(g.t) * g.radius;
	float behind = front - g.away;
	float passed = step(0.0, behind);
	float fade = 1.0 - g.t * g.t;
	if (motion == FIRE) {
		// The breath passes over the ground, and its cracks stay hot for a moment.
		float warm = (1.0 - g.t) * burnt(g, g.radius * 0.8);
		vec4 glowing = vec4(ember(KILN, 0.2), warm * 0.25);
		return over(glowing, ember(KILN, 0.75 * (1.0 - g.t)), cracked(g, 0.45 * warm) * warm);
	}
	if (motion == RING) {
		// The blow runs through the ground: plates jump, and the cracks light up where it is.
		float blow = passed * smoothstep(3.2, 0.0, behind);
		vec4 color = vec4(SOOT, passed * 0.55 * fade);
		color = over(color, BODY[KILN] * (0.5 + g.piece), passed * smoothstep(0.5, 0.9, g.piece) * 0.35 * fade);
		color = over(color, ember(KILN, 0.25 + 0.75 * blow), cracked(g, passed * (0.35 + 0.65 * blow)) * fade);
		color = over(color, ember(KILN, 1.0), line(behind - 0.2 + (g.fine - 0.5) * 0.9, 0.35) * fade * 0.8);
		return with_border(color, g, 0.8 * fade * passed);
	}
	// Tongues of fire lick over the ground behind the front.
	float length_ = min(g.radius * 0.45, 3.6);
	float tongue = length_ * (0.35 + 1.3 * g.wide);
	float flame = passed * smoothstep(tongue, 0.0, behind) * fade;
	vec4 color = vec4(SOOT, burnt(g, front) * 0.65 * fade);
	color = over(color, ember(KILN, 0.85 - 0.7 * g.t), cracked(g, 0.8 - 0.5 * g.t) * passed * fade);
	color = over(color, ember(KILN, flame * flame), flame * 0.85);
	// For a moment all of it is white.
	color = over(color, FLASH[KILN], (1.0 - smoothstep(0.0, 0.10, g.t)) * (1.0 - g.edge) * 0.7);
	// The lava that stays there shows the edge.
	return color;
}

vec4 kiln_mark(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.0, 0.5, g.t);
	float burn = burnt(g, g.radius * 0.85);
	vec4 color = vec4(SOOT, burn * 0.70);
	// The middle is baked to red clay.
	color = over(color, BODY[KILN] * (0.4 + 0.6 * g.fine), burnt(g, g.radius * 0.45) * 0.35);
	color = over(color, ember(KILN, heat * (0.4 + 0.3 * g.wide)), cracked(g, 0.55 * heat) * burn * heat);
	color.a *= fade;
	return color;
}
