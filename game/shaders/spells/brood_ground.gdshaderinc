// Brood: the mould shop. Small shadows, splashes of amber that crust over, sticky drops below the
// web, and roots of amber that creep out from the hive.

const int BROOD_SPOTS = 9;

/// Honey amber: deeper than the light of the ember, which turns lemon yellow when it is bright.
vec3 brood_amber(float heat) {
	return ember(BROOD, heat) * vec3(0.90, 0.52, 0.6);
}

/// The seed of the pieces of a zone, which they get from the place of its middle.
float brood_seed(Ground g) {
	vec2 centre = g.at - g.p;
	float number = centre.x * 12.99 + centre.y * 78.23;
	return abs(number - trunc(number));
}

/// The number of the part of the circle that this pixel is in, of `count`. Part 0 is at `seed`.
float brood_part(float angle, float seed, float count) {
	return mod(floor(fract(angle / TAU - seed) * count + 0.5), count);
}

/// The same angle as in the pieces: where diver or leg `i` of `count` is.
float brood_angle(float i, float seed, float count, float spread) {
	float luck = chance(seed * 7.3 + i * 1.7);
	return (i + (luck - 0.5) * spread) * TAU / count + seed * TAU;
}

/// This pixel seen from the nearest place where a drone hits: `x` points out from the middle.
vec2 brood_spot(Ground g, float seed, out float i) {
	i = brood_part(g.angle, seed, float(BROOD_SPOTS));
	float angle = brood_angle(i, seed, float(BROOD_SPOTS), 0.4);
	vec2 way = vec2(cos(angle), sin(angle));
	float far = (mod(i, 2.0) < 0.5 ? 0.74 : 0.40) * g.radius;
	return vec2(dot(g.p, way) - far, dot(g.p, vec2(-way.y, way.x)));
}

/// A splash of `size` meters: ragged, with uneven fingers that point outward.
float brood_splash(Ground g, vec2 local, float size, float i) {
	float angle = atan(local.y, local.x);
	// One long tongue of it flies on outward.
	float tongue = pow(max(cos(angle + sin(i * 2.7) * 0.5), 0.0), 9.0);
	float reach = size * (0.62 + 0.8 * tongue + 0.14 * sin(angle * 3.0 + i * 5.1) + (g.fine - 0.5) * 1.3);
	return 1.0 - smoothstep(reach - 0.12, reach + 0.04, length(local));
}

/// While the drones dive: their shadows gather, and the ground splits where they will hit.
vec4 brood_swarm(Ground g) {
	float seed = brood_seed(g);
	float i;
	vec2 local = brood_spot(g, seed, i);
	float s = pow(g.t, 1.7);
	// The shadow moves with its drone, from outside to the spot, and gets smaller and darker.
	vec2 q = local - vec2(g.radius * 0.45 * (1.0 - s), 0.0);
	float wide = 1.0 + 0.5 * (1.0 - s);
	float body = 1.0 - smoothstep(0.7, 1.0, length(q / (vec2(0.75, 0.30) * wide)));
	float wing = 1.0 - smoothstep(0.7, 1.0, length(vec2((q.x - abs(q.y) * 0.75) / 0.22, q.y / 1.1) / wide));
	float shadow = max(body, wing);
	vec4 color = vec4(SOOT, 0.22 * burnt(g, g.radius));
	float around = 1.0 - smoothstep(0.5, 1.5, length(q / wide) + (g.fine - 0.5) * 0.8);
	color = over(color, brood_amber(0.14), around * (0.2 + 0.3 * g.t));
	color = over(color, SOOT, shadow * (0.7 + 0.25 * g.t));
	// The cracks at the spot open: the more, the less time is left.
	float near_ = 1.0 - smoothstep(0.4, 0.6 + 1.1 * g.t, length(local) + (g.fine - 0.5) * 0.8);
	color = over(color, brood_amber(0.35 + 0.5 * g.t), cracked(g, 0.35 + 0.65 * g.t) * near_ * g.t);
	color = over(color, brood_amber(0.8), (1.0 - smoothstep(0.05, 0.10 + 0.22 * g.t, length(local))) * smoothstep(0.1, 0.5, g.t));
	return with_border(color, g, 0.65 + 0.35 * g.t);
}

/// Below the web: sticky drops, and heat that creeps inward until it closes.
vec4 brood_net(Ground g) {
	const float CLOSES = 1.3 / 3.5;
	float seed = brood_seed(g);
	float age = g.t * 3.5;
	float since = age - 1.3;
	float wait_ = clamp(g.t / CLOSES, 0.0, 1.0);
	float closed = step(0.0, since);
	float hold = closed * (1.0 - smoothstep(1.4, 1.7, since));
	float ending = 1.0 - smoothstep(3.1, 3.5, age);
	vec4 color = vec4(SOOT, (0.30 + 0.22 * hold) * burnt(g, g.radius) * ending);
	// The time until it closes: amber runs in the cracks from the legs to the middle.
	float front = (1.0 - wait_) * g.radius * 0.9;
	float creeping = line(g.away - front + (g.fine - 0.5) * 2.4 + (g.wide - 0.5) * 2.0, 0.24) * smoothstep(0.44, 0.58, texture(clouds, g.at / 4.3).g);
	color = over(color, brood_amber(0.5), creeping * (1.0 - closed));
	// A drop lies where each thread meets its leg.
	float i = brood_part(g.angle, seed, 8.0);
	float angle = brood_angle(i, seed, 8.0, 0.45);
	vec2 local = g.p - vec2(cos(angle), sin(angle)) * g.radius * 0.79;
	float drop = brood_splash(g, local, 0.55 * smoothstep(0.05, 0.5, age), i) * step(0.5, abs(i - 5.0));
	color = over(color, brood_amber(0.22 + 0.25 * hold), drop * 0.8 * ending);
	// When it closes, all of it lights up, and then it holds.
	float snap = closed * exp(-max(since, 0.0) * 5.0);
	// Only near the middle, and only for a moment.
	float glue = cracked(g, 0.7 * snap) * (1.0 - smoothstep(0.2, 0.75, g.edge + (g.wide - 0.5) * 0.5));
	color = over(color, brood_amber(0.15 + 0.5 * snap), glue * snap);
	return with_border(color, g, ending);
}

/// The hive: roots of amber creep outward along the cracks.
vec4 brood_roots(Ground g) {
	float age = g.t * 9.0;
	float ending = 1.0 - smoothstep(8.4, 9.0, age);
	// Seven roots that bend. Each one is longer or shorter than the others.
	float bent = g.angle + (g.wide - 0.5) * 1.7 + 0.16 * sin(g.away * 2.3) + brood_seed(g) * TAU;
	float number = floor(fract(bent / TAU) * 7.0);
	float luck = chance(number + 3.0);
	float long_ = g.radius * (0.72 + 0.28 * luck) * smoothstep(0.1, 2.4 + luck, age);
	float off = abs(fract(bent / TAU * 7.0) - 0.5) * TAU / 7.0 * g.away;
	float thick = 0.45 * max(1.0 - g.away / max(long_, 0.01), 0.0) + 0.07;
	float inside = step(g.away, long_);
	float root = (1.0 - smoothstep(thick * 0.5, thick, off)) * inside;
	// The roots spread into the cracks beside them.
	float beside = (1.0 - smoothstep(0.4, 1.7, off)) * (1.0 - smoothstep(long_ * 0.7, long_, g.away));
	float pulse = pow(0.5 + 0.5 * sin(g.away * 1.6 - age * 3.6 + luck * 6.0), 4.0);
	vec4 color = vec4(SOOT, 0.38 * burnt(g, g.radius) * ending);
	color = over(color, SOOT, (1.0 - smoothstep(thick, thick + 0.25, off)) * inside * 0.7 * ending);
	color = over(color, brood_amber(0.16 + 0.35 * pulse), cracked(g, 0.45) * beside * 0.85 * ending);
	color = over(color, brood_amber(0.25 + 0.4 * pulse), root * (0.55 + 0.45 * smoothstep(0.35, 0.65, g.fine)) * ending);
	// The light from the gaps of the hive falls around its foot.
	float foot = (1.0 - smoothstep(1.6, 3.0, g.away + (g.fine - 0.5) * 1.2)) * smoothstep(0.0, 0.8, age);
	color = over(color, brood_amber(0.4), foot * (0.25 + 0.75 * cracked(g, 0.7)) * 0.7 * ending);
	return with_border(color, g, ending);
}

vec4 brood_zone(int which, Ground g) {
	if (which == 7) {
		return brood_roots(g);
	}
	if (which == 15) {
		return brood_net(g);
	}
	return brood_swarm(g);
}

/// The drones have hit: amber splashes, hot at first, then a dark crust of honey.
vec4 brood_impact(Ground g) {
	float i;
	vec2 local = brood_spot(g, g.seed, i);
	float size = 1.05 * (1.0 - pow(1.0 - min(g.t * 6.0, 1.0), 3.0));
	float splash = brood_splash(g, local, size, i);
	float fade = 1.0 - smoothstep(0.6, 1.0, g.t);
	float skin = smoothstep(0.05, 0.45, g.t + (g.piece - 0.5) * 0.9) * smoothstep(0.03, 0.12, g.shard);
	vec4 color = vec4(SOOT, burnt(g, g.radius) * 0.35 * fade);
	float rim = smoothstep(0.15, 0.8, length(local) + (g.fine - 0.5) * 0.8);
	vec3 amber = mix(brood_amber(0.62 - 0.45 * g.t), BODY[BROOD] * 0.4, max(skin, rim * 0.85));
	color = over(color, amber, splash * 0.92 * fade);
	color = over(color, brood_amber(0.75 - 0.5 * g.t), cracked(g, 0.6 - 0.4 * g.t) * (1.0 - smoothstep(0.8, 1.5, length(local))) * fade * 0.7);
	color = over(color, brood_amber(1.0) * 1.35, splash * (1.0 - smoothstep(0.02, 0.16, g.t)) * (1.0 - smoothstep(0.1, 0.6, length(local))));
	return with_border(color, g, fade);
}

/// The web snaps shut: a pull runs from the legs to the middle.
vec4 brood_pull(Ground g) {
	float fade = 1.0 - smoothstep(0.35, 1.0, g.t);
	float front = g.radius * (1.0 - min(g.t * 5.0, 1.0));
	float passed = smoothstep(front - 0.2, front + 0.3, g.away);
	vec4 color = vec4(SOOT, 0.0);
	float torn = smoothstep(0.50, 0.66, texture(clouds, g.at / 5.3).b) * (1.0 - smoothstep(0.75, 0.92, g.edge));
	color = over(color, brood_amber(0.6 - 0.4 * g.t), cracked(g, 0.6 - 0.35 * g.t) * passed * fade * torn);
	color = over(color, brood_amber(0.85), line(g.away - front - 0.2 + (g.fine - 0.5) * 2.4 + (g.wide - 0.5) * 2.0, 0.35) * smoothstep(0.4, 0.55, g.wide) * (1.0 - smoothstep(0.2, 0.3, g.t)));
	return with_border(color, g, fade);
}

vec4 brood_wave(int motion, Ground g) {
	if (motion == RING) {
		// The web closes.
		return brood_pull(g);
	}
	if (motion == BURST) {
		return brood_impact(g);
	}
	float fade = 1.0 - g.t * g.t;
	if (motion == BLESS) {
		// The threads leave hot streaks on their way out.
		float i = brood_part(g.angle, g.seed, 8.0);
		float angle = brood_angle(i, g.seed, 8.0, 0.45);
		float off = dot(g.p, vec2(-sin(angle), cos(angle))) + (g.fine - 0.5) * 0.7;
		float streak_ = line(off, 0.16) * step(g.away, g.radius * 0.8 * min(g.t * 6.0, 1.0));
		return vec4(brood_amber(0.6), streak_ * (1.0 - smoothstep(0.1, 0.5, g.t)));
	}
	// The call: creeping tracks run in from the edge to the middle.
	float bent = g.angle + (g.wide - 0.5) * 1.4 + 0.22 * sin(g.away * 2.6) + g.seed * TAU;
	float off = abs(fract(bent / TAU * 7.0) - 0.5) * TAU / 7.0 * g.away;
	float front = g.radius * (1.0 - min(g.t * 1.4, 1.0));
	float track = line(off, 0.14) * step(max(front, g.radius * 0.45), g.away) * smoothstep(1.8, 0.0, g.away - front) * step(g.edge, 0.95);
	vec4 color = vec4(brood_amber(0.3), track * fade * 0.8);
	return with_border(color, g, 0.75 * (1.0 - smoothstep(0.5, 1.0, g.t)));
}

/// What stays: drops of honey that cool, and dark crumbs.
vec4 brood_mark(Ground g) {
	float heat = 1.0 - smoothstep(0.0, 0.5, g.t);
	float i;
	vec2 local = brood_spot(g, g.seed, i);
	float stain = brood_splash(g, local, 0.75, i);
	float crumbs = smoothstep(0.78, 0.86, g.piece) * burnt(g, g.radius * 0.85) * smoothstep(0.06, 0.14, g.shard);
	vec4 color = vec4(SOOT, max(stain, crumbs) * 0.65);
	color = over(color, brood_amber(0.5 * heat), stain * cracked(g, 0.5) * heat);
	color.a *= 1.0 - smoothstep(0.55, 1.0, g.t);
	return color;
}
