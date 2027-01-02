// Tempest: lightning. It burns forked scorch lines into the ground, fuses the dirt to dark glass, and
// jumps from place to place. Nothing of it moves smoothly.

/// A figure of forked lightning around a point: `count` jagged arms out to `reach` meters, with twigs
/// that split off. `key` picks the shape. Gives the bright core in x and the burnt track around it in y.
vec2 tempest_fork(vec2 p, float reach, float count, float key, float width) {
	float away = length(p);
	float turn = (atan(p.y, p.x) / TAU + chance(key)) * count;
	float arm = key + mod(floor(turn), count) * 17.31;
	float aside = (fract(turn) - 0.5) * TAU * away / count;
	// The arm goes straight from knee to knee.
	float s = away / 0.85;
	float i = floor(s);
	float f = s - i;
	float room = TAU * 0.85 / count * 0.75;
	float from = (chance(arm + i * 3.71) - 0.5) * min(i * room, 1.1);
	float to = (chance(arm + (i + 1.0) * 3.71) - 0.5) * min((i + 1.0) * room, 1.1);
	float end = reach * (0.4 + 0.6 * chance(arm + 0.5));
	float thin = max(width * (1.0 - 0.6 * away / max(end, 0.1)), 0.02);
	float off = abs(aside - mix(from, to, f)) / thin;
	// A twig leaves at a knee, to one side, and gets thin.
	float side = chance(arm + i * 9.13) > 0.5 ? 0.8 : -0.8;
	if (chance(arm + i * 5.37) > 0.35) {
		off = min(off, abs(aside - from - side * f) / max(thin * 0.8 * (1.0 - f), 0.01));
	}
	float inside = step(away, end);
	return vec2(1.0 - smoothstep(0.5, 1.0, off), 1.0 - smoothstep(0.8, 3.2, off)) * inside;
}

/// The glass that the ground is fused to: black violet splinters, some of them catch the light.
vec4 tempest_glass(vec4 below, Ground g, float cover, float heat) {
	float glint = smoothstep(0.72, 0.9, g.piece) * (0.5 + 0.5 * g.fine);
	vec3 glass = mix(SOOT, BODY[TEMPEST] * 1.3, glint);
	vec4 color = over(below, glass, cover * 0.85);
	float rim = 1.0 - smoothstep(0.02, 0.09, g.shard);
	return over(color, ember(TEMPEST, 0.15 + 0.35 * heat), rim * cover * (0.25 + 0.6 * heat));
}

/// One forked streak along the x axis, from -`reach` to `reach`, with twigs. Core in x, track in y.
vec2 tempest_streak(vec2 p, float reach, float key, float width) {
	float s = (p.x + reach) / 0.75;
	float i = floor(s);
	float f = s - i;
	float from = (chance(key + i * 3.71) - 0.5) * 0.9;
	float to = (chance(key + (i + 1.0) * 3.71) - 0.5) * 0.9;
	float ends = clamp(1.0 - abs(p.x) / max(reach, 0.01), 0.0, 1.0);
	float thin = max(width * (0.25 + 0.75 * ends), 0.02);
	float off = abs(p.y - mix(from, to, f)) / thin;
	float side = chance(key + i * 9.13) > 0.5 ? 1.0 : -1.0;
	if (chance(key + i * 5.37) > 0.4) {
		off = min(off, abs(p.y - from - side * f * 1.15) / max(thin * 0.8 * (1.0 - f), 0.01));
	}
	float inside = step(abs(p.x), reach);
	return vec2(1.0 - smoothstep(0.5, 1.0, off), 1.0 - smoothstep(0.8, 3.6, off)) * inside;
}

/// Under the ball: old burns that fork out from the middle, and live lightning that jumps over them.
vec4 tempest_ball(Ground g) {
	float beat = floor(TIME * 17.0);
	float born = smoothstep(0.0, 0.07, g.t);
	float key = floor(g.seed * 97.0);
	vec4 color = vec4(SOOT, burnt(g, g.radius) * 0.30);
	vec2 old = tempest_fork(g.p, g.radius * min(0.6 + g.t * 1.6, 1.0), 7.0, key, 0.17);
	color = over(color, SOOT, old.y * 0.80);
	color = over(color, ember(TEMPEST, 0.25 + 0.25 * chance(beat + g.piece)), old.x * 0.85);
	// The cracks of the ground take up the charge from the middle on: at the edge, the ball bursts.
	float charged = 1.0 - smoothstep(g.t * g.radius - 0.9, g.t * g.radius, g.away + (g.wide - 0.5) * 1.4);
	color = over(color, ember(TEMPEST, 0.45 + 0.25 * g.t), cracked(g, 0.45 + 0.3 * g.t) * charged * (0.7 + 0.3 * chance(beat)));
	vec2 live = tempest_fork(g.p, g.radius * 0.93, 5.0, key + mod(beat, 61.0) * 2.39, 0.13);
	color = over(color, ember(TEMPEST, 0.75), live.y * 0.22);
	color = over(color, ember(TEMPEST, 0.75), live.x * step(0.9, g.away));
	color = tempest_glass(color, g, burnt(g, 1.6), 0.4 + 0.4 * chance(beat + 3.0));
	color = with_border(color, g, 1.0);
	color.a *= born;
	return color;
}

/// Around the feet of the chained one: from each electrode a burnt root creeps to the feet. When the
/// roots are there, it is rooted.
vec4 tempest_chain(Ground g) {
	float beat = floor(TIME * 18.0);
	// The same places as the electrodes in `tempest_post_way`.
	float k = mod(floor(g.angle / TAU * 6.0 + 0.5), 6.0);
	float way = (k + 0.3 * (chance(k + 2.0) - 0.5)) * TAU / 6.0;
	// A jagged line: it goes straight from knee to knee.
	float s = g.away / 0.55;
	float knee = mix(chance(k * 9.0 + floor(s)), chance(k * 9.0 + floor(s) + 1.0), fract(s)) - 0.5;
	float aside = (mod(g.angle - way + PI, TAU) - PI) * g.away + knee * 0.55 * min(g.away, 1.0);
	float tip = g.radius * (1.0 - 0.85 * g.t);
	float gone = smoothstep(tip - 0.25, tip + 0.25, g.away) * step(g.away, g.radius);
	vec4 color = vec4(SOOT, burnt(g, g.radius) * 0.38);
	color = over(color, SOOT, line(aside, 0.62) * gone * 0.9);
	color = over(color, ember(TEMPEST, 0.45 + 0.5 * chance(beat + k)), line(aside, 0.20) * gone);
	color = over(color, ember(TEMPEST, 0.3 + 0.6 * g.t), cracked(g, 0.25 + 0.4 * g.t) * gone * (0.4 + 0.6 * chance(beat + 5.0)));
	return with_border(color, g, 0.85);
}

/// Where the storm strikes the ground: a long forked streak flashes up, each time at another place
/// and in another direction. Gives core and track.
vec2 tempest_strikes(Ground g) {
	vec2 cell = floor(g.p / 6.0);
	float own = chance(cell.x * 7.13 + cell.y * 31.7 + g.seed);
	float time = TIME * 5.0 + own * 9.0;
	float beat = mod(floor(time), 127.0);
	float pick = chance(own * 53.0 + beat);
	if (pick > 0.55) {
		return vec2(0.0);
	}
	vec2 middle_ = (cell + 0.5) * 6.0 + (vec2(chance(pick + beat), chance(pick * 3.0 + beat)) - 0.5) * 1.4;
	float way = chance(pick * 7.0 + beat) * TAU;
	vec2 p = g.p - middle_;
	p = vec2(p.x * cos(way) + p.y * sin(way), p.y * cos(way) - p.x * sin(way));
	// The shape jumps while the streak dies down.
	vec2 streak = tempest_streak(p, 2.3, own * 41.0 + floor(TIME * 18.0) * 0.17 + beat, 0.13);
	return streak * (1.0 - 0.8 * fract(time));
}

/// Wet black ground below a low cloud, and violet light in it that never stays.
vec4 tempest_storm(Ground g) {
	float fade = smoothstep(0.0, 0.04, g.t) * (1.0 - smoothstep(0.93, 1.0, g.t));
	float beat = floor(TIME * 16.0);
	// Shadows of the cloud drift over it. Between them, the water on the ground has some shine.
	float cloud = texture(clouds, g.at / 13.0 + TIME * vec2(0.07, 0.04)).g;
	float shadow = smoothstep(0.38, 0.62, cloud);
	float wet = burnt(g, g.radius * 1.02) * step(g.edge, 1.0);
	vec4 color = vec4(mix(SOOT * 1.5 + BODY[TEMPEST] * 0.08, SOOT * 0.5, shadow), wet * mix(0.40, 0.66, shadow));
	// Puddles mirror the sky in some plates.
	float puddle = smoothstep(0.55, 0.64, g.wide + (g.piece - 0.5) * 0.2) * smoothstep(0.06, 0.2, g.shard);
	color = over(color, BODY[TEMPEST] * 0.9, puddle * wet * 0.45 * (1.0 - shadow));
	vec2 strike = tempest_strikes(g) * step(g.edge, 0.94);
	color = over(color, ember(TEMPEST, 0.4), strike.y * 0.35);
	color = over(color, ember(TEMPEST, 0.9), strike.x);
	color = over(color, ember(TEMPEST, 0.35), cracked(g, 0.35) * strike.y);
	// A burn of torn cracks runs along the edge.
	float torn = smoothstep(g.radius - 2.4, g.radius - 0.5, g.away + (g.wide - 0.5) * 2.5) * wet;
	color = over(color, SOOT, torn * 0.6);
	color = over(color, ember(TEMPEST, 0.3 + 0.4 * chance(beat + floor(g.piece * 8.0))), cracked(g, 0.4) * torn * step(0.45, chance(floor(g.angle * 3.0) + floor(TIME * 7.0))));
	color = with_border(color, g, 1.0);
	color.a *= fade;
	return color;
}

vec4 tempest_zone(int which, Ground g) {
	if (which == 13) {
		return tempest_chain(g);
	}
	if (which == 8) {
		return tempest_ball(g);
	}
	return tempest_storm(g);
}

vec4 tempest_wave(int motion, Ground g) {
	float front = wave_front(g.t) * g.radius;
	float passed = 1.0 - smoothstep(front - 0.2, front, g.away);
	float fade = 1.0 - smoothstep(0.45, 1.0, g.t);
	float beat = floor(TIME * 18.0);
	float key = floor(g.seed * 31.0);
	float first = 1.0 - smoothstep(0.0, 0.3, g.t);
	if (motion == RING) {
		// The chain has closed: the ground is pulled into a knot of burns.
		vec2 knot = tempest_fork(g.p, g.radius * 0.95, 6.0, key + beat * 0.37 * step(g.t, 0.4), 0.15);
		vec4 color = vec4(SOOT, burnt(g, g.radius * 0.7) * 0.55 * fade);
		color = over(color, SOOT, knot.y * 0.8 * fade);
		color = over(color, ember(TEMPEST, 0.65 - 0.4 * g.t), knot.x * fade);
		float snap = g.radius * max(1.0 - g.t * 7.0, 0.35);
		color = over(color, ember(TEMPEST, 1.0), line(g.away - snap + (g.fine - 0.5) * 0.9, 0.3) * first);
		return with_border(color, g, 0.8 * fade);
	}
	if (motion == GREAT) {
		// The ball bursts: lightning runs out to the edge, and its burns stay for a moment.
		// Some arms are longer than the area, and are cut off at the edge. The burn starts beside the
		// middle, so that it is no star.
		vec2 off = vec2(cos(g.seed * TAU), sin(g.seed * TAU)) * 1.3;
		vec2 burn = tempest_fork(g.p - off, front * 1.5, 6.0, key, 0.30) * step(g.away, front);
		vec2 live = tempest_fork(g.p, front * 1.5, 8.0, key + 5.0 + mod(beat, 53.0) * 1.7, 0.24) * step(g.away, front);
		vec4 color = vec4(SOOT, passed * burnt(g, g.radius) * 0.42 * fade);
		color = over(color, SOOT, burn.y * passed * 0.8 * fade);
		color = over(color, ember(TEMPEST, 0.4 - 0.28 * g.t), burn.x * fade);
		color = over(color, ember(TEMPEST, 0.95), live.x * first);
		color = over(color, ember(TEMPEST, 0.8), cracked(g, 0.6 * first) * line(front - g.away - 0.8, 2.0) * first);
		color = tempest_glass(color, g, burnt(g, g.radius * 0.28) * fade, first);
		// The front of the blow is a ring of jagged light.
		float jag = (g.fine - 0.5) * 2.2 + (g.wide - 0.5) * 1.8;
		color = over(color, ember(TEMPEST, 0.85), line(g.away - front + 0.6 + jag, 0.32) * (1.0 - smoothstep(0.15, 0.45, g.t)));
		return with_border(color, g, fade);
	}
	// Flicker: the dirt is fused to glass, slashed by two crossing forks, with a scorched rim.
	float turn = chance(key + g.radius) * TAU;
	vec2 q = vec2(g.p.x * cos(turn) + g.p.y * sin(turn), g.p.y * cos(turn) - g.p.x * sin(turn));
	vec2 fork = max(tempest_streak(q, front * 0.98, key, 0.24), tempest_streak(vec2(q.y + 0.6, q.x - 0.9), front * 0.65, key + 7.0, 0.18));
	float seared = burnt(g, g.radius * 0.5);
	vec4 color = vec4(SOOT, burnt(g, g.radius * 0.72) * 0.55 * fade);
	color = over(color, SOOT, fork.y * passed * 0.75 * fade);
	color = tempest_glass(color, g, seared * fade, first);
	float rim = line(g.away - g.radius * 0.5 + (g.fine - 0.5) * 1.6 + (g.wide - 0.5) * 1.2, 0.22);
	color = over(color, ember(TEMPEST, 0.32 - 0.25 * g.t), rim * fade * (0.6 + 0.4 * chance(beat + floor(g.angle * 5.0))));
	color = over(color, ember(TEMPEST, 0.4 - 0.28 * g.t), fork.x * fade);
	// Only the place that was left hurts.
	return g.radius > 4.0 ? with_border(color, g, 0.85 * fade * passed) : color;
}

vec4 tempest_mark(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.0, 0.4, g.t);
	// Two forks that cross off the middle, each burn at another angle.
	float key = floor(g.seed * 31.0);
	float turn = g.seed;
	vec2 q = vec2(g.p.x * cos(turn) + g.p.y * sin(turn), g.p.y * cos(turn) - g.p.x * sin(turn));
	vec2 fork = max(tempest_streak(q + vec2(0.4, 0.3), g.radius * 0.9, key, 0.26), tempest_streak(vec2(q.y - 0.7, q.x + 0.9), g.radius * 0.6, key + 7.0, 0.2));
	vec4 color = vec4(SOOT, burnt(g, g.radius * 0.6) * 0.42);
	color = over(color, SOOT, fork.y * 0.75);
	// The track itself is glass, violet while it is warm.
	color = over(color, mix(BODY[TEMPEST] * 0.9, ember(TEMPEST, 0.5), heat), fork.x * 0.85);
	color = tempest_glass(color, g, burnt(g, g.radius * 0.3), heat * 0.5);
	color.a *= fade;
	return color;
}
