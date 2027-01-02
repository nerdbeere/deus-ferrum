// Paragon: plates of cracked ivory enamel and dull gold, a burnt banner and a broken halo.

const vec3 PARAGON_SHINE = vec3(2.0, 1.45, 0.62);

/// A beam or a strip from one point to another. Its width lies along `side`.
Piece paragon_bar(vec3 from, vec3 to, vec3 side, float width, float thick, vec3 color) {
	Piece q = nothing();
	vec3 way = to - from;
	float span = max(length(way), 0.001);
	q.at = from + way * 0.5;
	q.axis = way / span;
	q.side = normalize(side - q.axis * dot(side, q.axis));
	q.scale = vec3(span * 0.5, width, thick);
	q.color = color;
	q.crust = 1.0;
	return q;
}

/// The seal of the decree: wedges of gold and enamel come down and close on the one who is named.
Piece paragon_seal(Moment m) {
	if (!m.is_piece || m.k >= 22) {
		return nothing();
	}
	float fall = min(m.t / 0.28, 1.0);
	fall *= fall;
	float hit = clamp((m.t - 0.28) / 0.72, 0.0, 1.0);
	float end = 1.0 - smoothstep(0.7, 1.0, m.t);
	// The point of the effect is above the head.
	float height = mix(5.5, 0.9, fall);
	if (m.k < 7) {
		// Wedges that point to the middle. One of them is broken short.
		float angle = (float(m.k) + 0.3 * m.luck.x) / 7.0 * TAU + m.seed;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		float short_ = m.k == 2 ? 0.55 : 1.0;
		float out_ = mix(4.2, 2.1, fall);
		Piece q = paragon_bar(way * (out_ + 0.9 * short_), way * (out_ - 1.15 * short_), vec3(-way.z, 0.0, way.x), 0.88, 0.16, m.k % 3 == 1 ? BODY[PARAGON] * 1.2 : METAL[PARAGON] * 1.25);
		q.at.y = height + 0.12 * (m.luck.y - 0.5);
		q.taper = 0.6;
		q.scale *= end;
		q.glow = mix(PARAGON_SHINE * 0.8, GLOW[PARAGON] * 0.7, smoothstep(0.0, 0.15, hit)) * fall;
		q.crust = smoothstep(0.0, 0.12, hit);
		return q;
	}
	if (m.k < 14) {
		// Nails of light that it leaves where it struck.
		float angle = (float(m.k) + 0.5) / 7.0 * TAU + m.seed;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		Piece q = nothing();
		float up = fall * (1.0 - smoothstep(0.45, 0.9, m.t));
		q.at = way * 2.3 + vec3(0.0, height + 1.0 * up, 0.0);
		q.axis = vec3(0.0, -1.0, 0.0);
		q.scale = vec3(1.4, 0.16, 0.16) * up;
		q.taper = 1.0;
		q.glow = PARAGON_SHINE;
		return q;
	}
	// Splinters of enamel at the blow.
	float angle = m.number * 29.0 + m.seed;
	vec3 way = vec3(cos(angle), 0.0, sin(angle));
	float s = 1.0 - (1.0 - hit) * (1.0 - hit);
	Piece q = nothing();
	q.at = way * (1.8 + 2.2 * s * (0.5 + m.luck.x)) + vec3(0.0, 0.1 + 1.6 * thrown(hit, 1.0) * m.luck.y, 0.0);
	q.axis = normalize(way + vec3(0.0, m.luck.z - 0.5, 0.0));
	q.scale = vec3(0.5, 0.22, 0.10) * step(0.28, m.t) * (1.0 - hit);
	q.taper = 0.7;
	q.color = BODY[PARAGON];
	q.glow = GLOW[PARAGON] * (1.0 - hit);
	return q;
}

/// The banner: a bent pole, a crossbar, torn cloth that moves, and a broken halo on top.
Piece paragon_banner(Moment m) {
	if (!m.is_piece) {
		return nothing();
	}
	// It falls from above and is rammed into the ground.
	float down = min(m.age / 0.16, 1.0);
	float drop = (1.0 - down * down) * 5.0;
	float shudder = exp(-max(m.age - 0.16, 0.0) * 7.0) * sin(m.age * 38.0) * 0.12 * step(0.16, m.age);
	// Behind the middle, so that the one who plants it does not stand inside.
	vec3 foot = vec3(-2.4, drop - 0.3, -0.9);
	vec3 bend = foot + vec3(0.45 + shudder, 5.6, 0.0);
	vec3 top = bend + vec3(-0.28 + shudder, 2.4, 0.05);
	vec3 across = normalize(vec3(1.0, -0.13, 0.12));
	vec3 hang = bend + vec3(-0.05, 1.3, 0.2);
	vec3 front = vec3(0.0, 0.0, 1.0);
	int k = m.k;
	if (k < 2) {
		Piece q = paragon_bar(k == 0 ? foot : bend, k == 0 ? bend : top, front, 0.18, 0.18, METAL[PARAGON] * 0.65);
		q.glow = GLOW[PARAGON] * 0.35;
		return q;
	}
	if (k == 2) {
		return paragon_bar(hang - across * 2.2, hang + across * 2.2, front, 0.14, 0.14, METAL[PARAGON] * 1.1);
	}
	if (k < 15) {
		// Three strips of cloth, each torn to its own length, in four links.
		int strip = (k - 3) / 4;
		int link = (k - 3) % 4;
		float long_ = strip == 0 ? 1.4 : strip == 1 ? 1.75 : 0.85;
		vec3 head = hang + across * (float(strip) - 1.0) * 1.36 + vec3(0.0, -0.08 - 0.12 * float(strip), 0.06);
		vec3 ends[2];
		for (int e = 0; e < 2; e++) {
			float j = float(link + e);
			float wave = sin(m.age * 3.4 - j * 1.25 + float(strip) * 0.8 + m.seed);
			// The strips drift apart toward their ends.
			ends[e] = head + vec3((0.07 * float(strip - 1) + 0.07 * wave) * j, -long_ * j, wave * 0.14 * j + 0.04 * j);
		}
		float burn = float(link) / 3.0;
		vec3 cloth = mix(BODY[PARAGON] * (strip == 1 ? 1.0 : 0.75), vec3(0.060, 0.035, 0.022), smoothstep(0.5, 1.0, burn));
		if (link == 1 && strip != 2) {
			// What is left of a gold band.
			cloth = METAL[PARAGON] * 1.1;
		}
		Piece q = paragon_bar(ends[0], ends[1], across, 0.66 - 0.09 * float(link), 0.05, cloth);
		q.side = across;
		q.taper = link == 3 ? 0.75 : 0.0;
		q.glow = ember(PARAGON, 0.75) * burn * burn;
		return q;
	}
	vec3 halo = top + vec3(0.0, 0.85, 0.0);
	if (k < 23) {
		// The halo: arcs of a ring with a gap, and one piece has slipped.
		int part = k - 15;
		float from = float(part) * 0.69 + 1.40;
		vec3 a = vec3(cos(from), sin(from), 0.0) * 1.15;
		vec3 b = vec3(cos(from + 0.73), sin(from + 0.73), 0.0) * 1.15;
		vec3 slip = part == 6 ? vec3(0.22, -0.35, 0.08) : vec3(0.0);
		Piece q = paragon_bar(halo + a + slip, halo + b + slip, front, part == 6 ? 0.11 : 0.18, 0.14, METAL[PARAGON] * 1.5);
		q.glow = PARAGON_SHINE * (part == 6 ? 0.15 : 0.45 + 0.12 * sin(m.age * 2.5));
		q.crust = 0.5;
		return q;
	}
	if (k == 23) {
		Piece q = paragon_bar(top - vec3(0.0, 0.1, 0.0), top + vec3(0.05, 1.15, 0.0), front, 0.26, 0.12, METAL[PARAGON] * 1.4);
		q.taper = 1.0;
		q.glow = GLOW[PARAGON] * 0.4;
		return q;
	}
	if (k < 30) {
		// Broken plates of the ground that the pole pushed up.
		float angle = float(k - 24) * 1.05 + m.seed;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		vec3 base = vec3(-2.4, -0.05, -0.9) + way * 0.4;
		Piece q = paragon_bar(base, base + way * (0.8 + 0.55 * m.luck.y) + vec3(0.0, 0.4 + 0.45 * m.luck.z, 0.0), vec3(-way.z, 0.0, way.x), 0.42, 0.11, m.k % 2 == 0 ? BODY[PARAGON] * 0.75 : IRON * 1.5);
		q.taper = 0.55;
		q.scale *= down;
		q.glow = GLOW[PARAGON] * 0.5;
		return q;
	}
	// A few sparks of pale gold leave the halo.
	float s = fract(m.age * 0.4 + m.number * 6.0);
	Piece q = nothing();
	q.at = vec3(-2.0 + (m.luck.x - 0.5) * 2.8, 6.0 + 3.5 * s, -0.8 + (m.luck.y - 0.5));
	q.scale = vec3(0.26, 0.06, 0.06) * sin(s * PI) * step(0.4, m.age);
	q.taper = 0.5;
	q.glow = PARAGON_SHINE;
	return q;
}

/// The stun: a broken circle of shields slams up out of the ground, stands, and falls outward.
Piece paragon_shields(Moment m) {
	if (m.is_flash) {
		return flash(m);
	}
	if (m.is_dust) {
		return dust(m, vec3(0.09, 0.075, 0.055), 0.6);
	}
	if (m.k >= 24) {
		Piece q = debris(m, vec3(0.55, 0.32, 0.12), m.k % 2 == 0 ? BODY[PARAGON] : METAL[PARAGON], 2.6);
		return q;
	}
	int shield = m.k / 2;
	float lot = chance(float(shield) + m.seed);
	float angle = (float(shield) + 0.5 * lot) / 12.0 * TAU + m.seed;
	vec3 way = vec3(cos(angle), 0.0, sin(angle));
	vec3 side = vec3(-way.z, 0.0, way.x);
	float rise = clamp((m.age - 0.05 * lot) / 0.10, 0.0, 1.0);
	float tip = clamp((m.age - 0.55 - 0.3 * lot) / 0.3, 0.0, 1.0);
	float lean = 0.15 + tip * tip * 1.38;
	vec3 up = vec3(way.x * sin(lean), cos(lean), way.z * sin(lean));
	float high = (2.6 + 1.0 * lot) * (shield % 5 == 3 ? 0.6 : 1.0);
	vec3 foot = way * m.size * (0.70 + 0.10 * lot) + vec3(0.0, high * (rise - 1.0) - 0.5 * smoothstep(0.75, 1.0, m.t), 0.0);
	float there = step(0.01, rise) * (1.0 - smoothstep(0.85, 1.0, m.t));
	Piece q;
	if (m.k % 2 == 0) {
		// The face, pointed at its foot.
		q = paragon_bar(foot + up * high, foot, side, 1.0, 0.14, BODY[PARAGON] * (0.65 + 0.30 * lot));
		q.taper = 0.5;
		q.glow = mix(PARAGON_SHINE * 0.7, GLOW[PARAGON] * 0.3, min(m.age * 6.0, 1.0)) * (1.0 - tip * 0.7);
		q.crust = smoothstep(0.03, 0.15, m.age);
	} else {
		// A broken rim of gold over it.
		vec3 head = foot + up * high - way * 0.16;
		q = paragon_bar(head - side * 1.1, head + side * (1.1 - 0.7 * lot) - up * 0.28 * lot, up, 0.24, 0.18, METAL[PARAGON] * 1.5);
		q.glow = GLOW[PARAGON] * 0.45 * (1.0 - tip);
	}
	q.scale *= there;
	return q;
}

/// One plate of a wreck that the miracle lifts. It has its own place, which is the same before and
/// after the light breaks out.
Piece paragon_plate(Moment m, float height, float turn, float size) {
	float angle = turn + m.luck.x * 9.0;
	Piece q = nothing();
	q.at = on_area(m, 0.16 + 0.76 * m.out_, height);
	q.axis = normalize(vec3(cos(angle), 0.45 * sin(angle * 1.3 + m.luck.z * 7.0), sin(angle)));
	q.side = normalize(cross(q.axis, vec3(0.5 * sin(angle * 0.8), 1.0, 0.3 * cos(angle))));
	q.scale = vec3(1.05, 0.72, 0.15) * (0.55 + 0.75 * m.luck.y) * size;
	q.taper = 0.25 + 0.5 * m.luck.z;
	q.color = m.k % 5 == 0 ? BODY[PARAGON] * 0.8 : m.k % 5 == 1 ? METAL[PARAGON] * 0.6 : IRON * (1.2 + m.luck.z);
	return q;
}

/// The second before the miracle: motes are drawn up out of the ground, and the wrecks stir.
Piece paragon_stir(Moment m) {
	if (!m.is_piece) {
		return nothing();
	}
	if (m.k < 20) {
		float up = smoothstep(0.15 + 0.3 * m.luck.y, 1.0, m.t);
		float shake = sin(m.age * 47.0 + m.luck.z * 30.0) * 0.06 * m.t;
		Piece q = paragon_plate(m, -0.05 + up * up * (0.3 + 0.8 * m.luck.z) + shake, m.age * 0.5 * up, smoothstep(0.0, 0.25, m.t));
		q.glow = GLOW[PARAGON] * 0.5 * m.t;
		q.crust = 1.0;
		return q;
	}
	// Threads of light that stand up, more and more.
	float s = fract(m.t * (1.2 + m.luck.y) + m.luck.z);
	Piece q = nothing();
	q.at = on_area(m, 0.2 + 0.75 * m.out_, 2.2 * s * s);
	q.axis = vec3(0.0, 1.0, 0.0);
	q.scale = vec3(0.4 + 1.1 * m.t, 0.07, 0.07) * sin(s * PI) * smoothstep(0.0, 0.5, m.t);
	q.taper = 0.8;
	q.glow = PARAGON_SHINE;
	return q;
}

/// The miracle: blades of light break out of the ground, and the broken plates are carried up and
/// burn away to nothing.
Piece paragon_miracle(Moment m) {
	if (m.is_flash) {
		return flash(m);
	}
	if (m.is_dust) {
		return dust(m, vec3(0.20, 0.16, 0.10), 0.55);
	}
	if (m.k < 20) {
		float s = clamp((m.t - 0.12 * m.luck.y) / 0.88, 0.0, 1.0);
		float climb = 1.0 - (1.0 - s) * (1.0 - s);
		float left = 1.0 - smoothstep(0.35 + 0.35 * m.luck.z, 0.75 + 0.25 * m.luck.z, s);
		Piece q = paragon_plate(m, 0.4 + 0.8 * m.luck.z + climb * (3.0 + 4.0 * m.luck.y), m.age * 2.0, left);
		// The metal turns to light from its cracks outward.
		// Dark metal at first, then it glows through.
		q.glow = mix(GLOW[PARAGON] * 0.3, PARAGON_SHINE, smoothstep(0.3, 0.75, s));
		q.crust = 1.0 - smoothstep(0.4, 0.75, s);
		return q;
	}
	float number = float(m.k - 20) / 16.0;
	float s = clamp((m.t - 0.12 * m.luck.y) / 0.6, 0.0, 1.0);
	float high = (2.0 + 3.5 * m.luck.x) * min(s * 7.0, 1.0);
	float angle = number * TAU + m.seed + 0.3 * m.luck.y;
	float out_ = m.size * (0.22 + 0.70 * m.luck.z);
	Piece q = nothing();
	q.at = vec3(cos(angle) * out_, high * (0.7 + 0.8 * s), sin(angle) * out_);
	q.axis = upward(vec2(cos(angle), sin(angle)) * 0.16, 1.0);
	float thin = (1.0 - s) * step(0.001, s);
	q.scale = vec3(high, 0.22 * thin, 0.22 * thin);
	q.taper = 0.9;
	q.glow = mix(PARAGON_SHINE, GLOW[PARAGON], s);
	return q;
}

Piece paragon_piece(Moment m) {
	if (m.motion == HIT) {
		return paragon_seal(m);
	}
	if (m.motion == STAND) {
		return paragon_banner(m);
	}
	if (m.motion == WALL) {
		return paragon_shields(m);
	}
	if (m.motion == HOVER) {
		return paragon_stir(m);
	}
	if (m.motion == GREAT) {
		return paragon_miracle(m);
	}
	if (m.motion == BLESS) {
		// Flakes of gold leaf float up behind the wave and turn.
		if (!m.is_piece) {
			return nothing();
		}
		float s = clamp((m.t - m.out_ * 0.3) / 0.7, 0.0, 1.0);
		float angle = m.age * 7.0 + m.luck.x * 20.0;
		Piece q = nothing();
		q.at = on_area(m, m.out_, 0.15 + 2.4 * s * (0.4 + m.luck.y));
		q.axis = normalize(vec3(cos(angle), sin(angle * 0.7), sin(angle)));
		q.scale = vec3(0.34, 0.22, 0.04) * sin(s * PI) * (0.6 + m.luck.z);
		q.taper = 0.5;
		q.color = m.k % 3 == 0 ? BODY[PARAGON] : METAL[PARAGON] * 1.4;
		q.glow = GLOW[PARAGON] * (0.35 + 0.65 * max(sin(angle * 1.7), 0.0));
		return q;
	}
	return common_piece(m);
}
