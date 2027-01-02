// Shrike: red lacquer, charred iron and thorns. The ground is not baked: it is clawed open and
// stabbed. Everything here is long, thin and pointed.

/// Splinters of iron in the ground, one in each of `count` directions. Each starts `base` meters from
/// the middle and ends in a point `tip` meters from it. x: 1 inside, y: 1 on one of its two flanks,
/// z: from 0 at the base to 1 at the point.
vec3 shrike_spines(Ground g, float count, float base, float tip, float width) {
	float turn = (g.angle / TAU + g.seed) * count;
	float k = mod(floor(turn), count);
	float luck = chance(k + g.seed * 17.0);
	float other = chance(k * 3.7 + g.seed * 5.0);
	// None is like the next one: it stands askew, is shorter and is bent.
	float end_ = mix(base, tip, 0.70 + 0.30 * other);
	float s = (g.away - base) / (end_ - base);
	float across = (fract(turn) - 0.5 - (luck - 0.5) * 0.45) * TAU / count * g.away;
	across -= (other - 0.5) * 1.1 * width * 3.0 * s * s;
	float thick = width * (0.5 + 0.8 * luck) * (1.0 - clamp(s, 0.0, 1.0));
	float inside = (1.0 - smoothstep(thick - 0.04, thick + 0.04, abs(across))) * step(0.0, s) * step(s, 1.0);
	return vec3(inside, step(0.0, across), clamp(s, 0.0, 1.0));
}

/// Draws the splinters: black iron with one grey flank, and a point that glows with `heat`.
vec4 shrike_iron(vec4 below, vec3 spine, float heat, float strength) {
	vec3 iron = mix(SOOT, METAL[SHRIKE] * 0.85, spine.y);
	iron = mix(iron, ember(SHRIKE, heat), smoothstep(0.45, 1.0, spine.z) * step(0.01, heat));
	return over(below, iron, spine.x * strength);
}

/// Three furrows that a claw tore, side by side. `reach` is the radius of the leap, `tear` from 0 to
/// 1 says how far the claw has come. x: distance to the middle of a furrow in its own widths,
/// y: 1 where it is torn.
vec2 shrike_claw(Ground g, float reach, float tear) {
	float turn = -g.seed * TAU;
	vec2 q = vec2(g.p.x * cos(turn) - g.p.y * sin(turn), g.p.x * sin(turn) + g.p.y * cos(turn));
	q.y -= 0.16 * q.x * q.x / reach - 0.05 * reach;
	float k = clamp(floor(q.y / (reach * 0.31) + 0.5), -1.0, 1.0);
	// The middle claw cuts deepest, and the three do not start together.
	float long_ = reach * (0.82 - 0.09 * k * k - 0.06 * k);
	float x = (q.x - 0.07 * reach * k) / long_;
	float wide = reach * (0.080 - 0.014 * k * k) * sqrt(max(1.0 - x * x, 0.0)) * (0.65 - 0.35 * x);
	float ragged = (g.fine - 0.5) * 0.35 + (g.wide - 0.5) * 0.25;
	float away = abs(q.y - k * reach * 0.31 + ragged) / max(wide, 0.001);
	return vec2(away, step(abs(x), 1.0) * step(x, tear * 2.2 - 1.0));
}

/// The torn ground of a claw: black depth, burnt lips with flakes of red lacquer and a thin glowing
/// cut.
vec4 shrike_furrows(vec4 below, Ground g, float reach, float tear, float heat, float strength) {
	vec2 claw = shrike_claw(g, reach, tear);
	float torn = claw.y * strength;
	float lip = (1.0 - smoothstep(1.1, 1.7, claw.x + (g.piece - 0.5) * 0.9)) * torn;
	vec3 skin = mix(SOOT * 1.5, BODY[SHRIKE] * (0.5 + g.fine), smoothstep(0.35, 0.75, g.piece));
	below = over(below, skin, lip * 0.92);
	below = over(below, SOOT * 0.4, (1.0 - smoothstep(0.70, 1.0, claw.x)) * torn);
	float cut = (1.0 - smoothstep(0.06, 0.28, claw.x)) * torn * smoothstep(0.34, 0.54, g.wide + heat * 0.25);
	below = over(below, ember(SHRIKE, heat * (0.45 + 0.6 * g.wide)), cut * smoothstep(0.0, 0.3, heat));
	return below;
}

/// A trap that waits: a dark pit with a faint red heat in its cracks.
vec4 shrike_trap(Ground g) {
	float end_ = 1.0 - smoothstep(0.97, 1.0, g.t);
	float pit = burnt(g, g.radius * 0.55);
	vec4 color = vec4(SOOT, burnt(g, g.radius * 0.90) * 0.40);
	color = over(color, SOOT * 0.5, pit * 0.75);
	// Enemies see it too, and have to notice it from far away.
	float breath = 0.68 + 0.14 * sin(TIME * 3.0 + g.seed * 20.0);
	float heart = 1.0 - smoothstep(0.0, g.radius * 0.6, g.away + (g.fine - 0.5) * 1.2);
	color = over(color, ember(SHRIKE, breath), cracked(g, 0.35) * heart * 0.95);
	color = over(color, ember(SHRIKE, breath + 0.15), 1.0 - smoothstep(g.radius * 0.10, g.radius * 0.20, g.away + (g.fine - 0.5) * 0.6));
	color = shrike_iron(color, shrike_spines(g, 7.0, g.radius * 0.88, g.radius * 0.38, 0.16), 0.0, 0.8);
	color.a *= end_;
	return with_border(color, g, 0.95 * end_);
}

/// The Verdict: splinters grow from the edge toward the victim. When their points are at its feet,
/// the time is up.
vec4 shrike_verdict(Ground g) {
	float reach = mix(g.radius * 0.80, g.radius * 0.24, g.t);
	// Behind the points, the ground is dead and its cracks are red.
	float taken = smoothstep(reach - 0.3, reach + 0.5, g.away + (g.wide - 0.5) * 1.2);
	vec4 color = vec4(SOOT, 0.22 + 0.40 * taken);
	color = over(color, ember(SHRIKE, 0.20 + 0.55 * g.t), cracked(g, 0.15 + 0.50 * g.t) * taken * 0.85);
	color = shrike_iron(color, shrike_spines(g, 11.0, g.radius * 0.96, reach, 0.34), 0.35 + 0.60 * g.t, 0.96);
	return with_border(color, g, 1.0);
}

vec4 shrike_zone(int which, Ground g) {
	if (which == 3) {
		return shrike_verdict(g);
	}
	return shrike_trap(g);
}

vec4 shrike_wave(int motion, Ground g) {
	float age = g.t;
	float fade = 1.0 - smoothstep(0.55, 1.0, age);
	if (motion == BLESS) {
		// The trap snaps: the pit flashes and all its points meet.
		float snap = min(age / 0.08, 1.0);
		vec4 color = vec4(SOOT, burnt(g, g.radius * 0.85) * 0.60 * fade);
		color = over(color, ember(SHRIKE, 0.75 - 0.6 * age), cracked(g, 0.7 - 0.4 * age) * burnt(g, g.radius * 0.7) * fade);
		color = shrike_iron(color, shrike_spines(g, 9.0, g.radius * 0.80, mix(g.radius * 0.55, 0.1, snap), 0.30), 0.9 - 0.8 * age, fade);
		return with_border(color, g, 0.8 * fade);
	}
	if (motion == GREAT) {
		// The thorn went in: a bowl of red hot cracks, long splits that run out of it, and dead
		// ground around.
		float blow = min(age / 0.07, 1.0);
		float bowl = burnt(g, g.radius * 0.52 * blow);
		vec4 color = vec4(SOOT, burnt(g, g.radius * 0.95 * blow) * 0.62 * fade);
		color = over(color, ember(SHRIKE, 0.68 - 0.6 * age), cracked(g, 0.60 - 0.3 * age) * bowl * fade);
		// The wall of the bowl stands black around the hole.
		float wall = line(g.away - g.radius * 0.30 + (g.wide - 0.5) * 1.8, 0.75);
		color = over(color, SOOT * 0.8, wall * 0.85 * fade);
		color = over(color, ember(SHRIKE, 0.9 - 0.7 * age), line(g.away - g.radius * 0.24 + (g.wide - 0.5) * 1.8, 0.14) * fade);
		vec3 split = shrike_spines(g, 7.0, 0.3, g.radius * 0.96 * blow, 0.30);
		color = over(color, SOOT * 0.5, split.x * 0.9 * fade);
		float core = 1.0 - smoothstep(0.0, g.radius * 0.24, g.away + (g.fine - 0.5) * 1.6);
		color = over(color, ember(SHRIKE, 1.05 - 0.9 * age), core * 0.9 * fade);
		color = over(color, ember(SHRIKE, 1.0 - 1.3 * age), split.x * step(split.z, 0.45) * split.y * fade);
		color = over(color, FLASH[SHRIKE], (1.0 - smoothstep(0.02, 0.10, age)) * (1.0 - smoothstep(0.1, 0.6, g.edge)) * 0.8);
		return with_border(color, g, fade);
	}
	// The leap: the claw rips through the ground.
	float tear = min(age / 0.08, 1.0);
	vec4 color = vec4(SOOT, burnt(g, g.radius * 0.92 * wave_front(age * 2.0)) * 0.38 * fade);
	vec2 claw = shrike_claw(g, g.radius, tear);
	float near = (1.0 - smoothstep(1.5, 3.6, claw.x)) * claw.y;
	color = over(color, ember(SHRIKE, 0.65 - 0.6 * age), cracked(g, 0.45) * near * fade);
	color = shrike_furrows(color, g, g.radius, tear, 0.66 - 1.2 * age, fade);
	return with_border(color, g, 0.9 * fade);
}

vec4 shrike_mark(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.0, 0.45, g.t);
	if (g.is_great) {
		// The hole that the great thorn has left.
		float burn = burnt(g, g.radius * 0.7);
		vec4 hole = vec4(SOOT, burn * 0.6 * fade);
		hole = over(hole, vec3(0.004), burnt(g, g.radius * 0.16) * 0.9 * fade);
		return over(hole, ember(SHRIKE, 0.7 * heat), cracked(g, 0.6 * heat) * burn * heat * fade);
	}
	// The mark is a little smaller than the leap was. The furrows stay where they were.
	vec4 color = vec4(SOOT, burnt(g, g.radius * 0.75) * 0.25);
	color = shrike_furrows(color, g, g.radius / 0.9, 1.0, heat * 0.65, 1.0);
	color.a *= fade;
	return color;
}
