// Shrike: thorns of black iron with grey edges, splinters of red lacquer, and the lance.

/// Red lacquer, old and burnt, and steel that is gray with ash.
const vec3 SHRIKE_LACQUER = BODY[SHRIKE] * 0.70;
const vec3 SHRIKE_ASH = METAL[SHRIKE] * 0.70;

/// A block from `from` to `to`. With `taper` 1 it ends in a point at `to`.
Piece shrike_bar(vec3 from, vec3 to, float width, float thick, float taper, vec3 color) {
	Piece q = nothing();
	vec3 way = to - from;
	float long_ = max(sqrt(dot(way, way)), 0.001);
	q.at = (from + to) * 0.5;
	q.axis = way / long_;
	q.scale = vec3(long_ * 0.5, width, thick);
	q.taper = taper;
	q.color = color;
	return q;
}

/// Splinters of lacquer and steel that the blow throws out. They are thin.
Piece shrike_splinter(Moment m, float size, float height) {
	bool is_steel = m.k % 4 == 0;
	Piece q = debris(m, vec3(1.0, 0.24, 0.12) * size, is_steel ? SHRIKE_ASH : SHRIKE_LACQUER, height);
	q.taper = 0.85;
	return q;
}

/// One of the nine thorns around the pit of a trap, in two parts. They are no dial: each one stands
/// askew and has its own length. It stands at `share` of the way from open (0) to closed (1), and is
/// `up` out of the ground (0 to 1). One of them is broken.
Piece shrike_jaw(Moment m, int slot, bool is_point, float reach, float share, float up) {
	float luck = chance(float(slot) + m.seed * 3.0);
	float other = chance(float(slot) * 7.0 + m.seed);
	float angle = (float(slot) + 0.9 * (luck - 0.5)) * TAU / 9.0 + m.seed;
	vec3 way = vec3(cos(angle), 0.0, sin(angle));
	vec3 side = vec3(-way.z, 0.0, way.x);
	float long_ = 1.1 + 1.0 * other;
	float deep = (1.0 - up) * 1.6;
	vec3 root = way * reach * (0.72 + 0.20 * luck) - vec3(0.0, 0.25 + deep, 0.0);
	// Open, it leans in low over the pit. Closed, it hooks past whoever stands there, and the points
	// cross each other.
	vec3 elbow = way * reach * mix(0.64, 0.58, share) + side * reach * 0.14 * (other - 0.5)
			+ vec3(0.0, mix(0.90, 2.8, share) * long_ - deep, 0.0);
	vec3 point = way * reach * mix(0.30, 0.10, share) + side * reach * (0.34 * (luck - 0.5) + 0.12 * share)
			+ vec3(0.0, mix(0.65 + 0.4 * luck, 2.4 + 1.3 * luck, share) * long_ - deep, 0.0);
	vec3 iron = mix(IRON, METAL[SHRIKE], 0.15 + 0.30 * luck);
	bool is_broken = slot == 7;
	if (is_broken && is_point) {
		// Its point lies in the pit.
		root = way * reach * 0.46 + vec3(0.0, 0.08 - deep, 0.0);
		point = root - way * reach * 0.20 + side * reach * 0.26;
	}
	Piece q;
	if (is_point) {
		vec3 from = is_broken ? root : elbow;
		q = shrike_bar(from, point, 0.22 * long_, 0.17, 1.0, mix(iron, SHRIKE_ASH, 0.55));
	} else {
		vec3 to = is_broken ? mix(root, elbow, 0.55) : elbow;
		q = shrike_bar(root, to, 0.32 * long_, 0.27, is_broken ? 0.1 : 0.4, mix(SOOT * 2.0, SHRIKE_LACQUER, step(0.55, luck)));
	}
	q.scale *= step(0.01, up);
	return q;
}

Piece shrike_trap_piece(Moment m) {
	if (!m.is_piece) {
		return nothing();
	}
	// They grind out of the ground while the trap arms, and then they wait.
	float up = smoothstep(0.0, 0.8, m.age);
	float end_ = 1.0 - smoothstep(m.lasts - 1.5, m.lasts, m.age);
	if (m.k < 18) {
		Piece q = shrike_jaw(m, m.k % 9, m.k >= 9, m.size, 0.0, up * end_);
		return q;
	}
	// Old splinters of lacquer lie between them.
	vec3 at = on_area(m, 0.35 + 0.55 * m.out_, 0.05);
	vec3 way = vec3(cos(m.luck.y * TAU), 0.0, sin(m.luck.y * TAU)) * (0.15 + 0.3 * m.luck.z);
	Piece q = shrike_bar(at - way, at + way + vec3(0.0, 0.18 * m.luck.x, 0.0), 0.08, 0.05, 0.9, SHRIKE_LACQUER * (0.7 + m.luck.x));
	q.scale *= up * end_ * step(m.luck.z, 0.75);
	return q;
}

/// The trap snaps shut.
Piece shrike_hunt(Moment m) {
	if (m.is_flash) {
		return flash(m);
	}
	if (m.is_dust) {
		return dust(m, vec3(0.045, 0.035, 0.035), 0.6);
	}
	float reach = max(m.size - 1.0, 1.0);
	if (m.k < 18) {
		float shut = min(m.age / 0.10, 1.0);
		float jolt = sin(clamp((m.age - 0.10) / 0.18, 0.0, 1.0) * PI) * -0.10;
		float sunk = smoothstep(0.68, 1.0, m.t);
		Piece q = shrike_jaw(m, m.k % 9, m.k >= 9, reach, shut * shut + jolt, 1.0 - sunk);
		q.glow = ember(SHRIKE, 0.75) * (1.0 - smoothstep(0.0, 0.3, m.t)) * 0.4;
		q.crust = smoothstep(0.0, 0.18, m.t);
		return q;
	}
	return shrike_splinter(m, 0.55, 3.0);
}

/// The leap: thorns burst out of the three furrows and sink back.
Piece shrike_pounce(Moment m) {
	if (m.is_flash) {
		return flash(m);
	}
	if (m.is_dust) {
		return dust(m, vec3(0.045, 0.035, 0.035), 0.7);
	}
	if (m.k >= 18) {
		return shrike_splinter(m, min(m.size * 0.13, 0.65), min(m.size * 0.45, 2.8));
	}
	// The same lines as in `shrike_claw`.
	float line_ = float(m.k % 3) - 1.0;
	float s = (float(m.k / 3) + 0.2 + 0.6 * m.luck.x) / 6.0 * 2.0 - 1.0;
	float x = s * m.size * (0.76 - 0.06 * line_) + 0.07 * m.size * line_;
	float y = line_ * m.size * 0.31 + 0.16 * x * x / m.size - 0.05 * m.size;
	float lean = (m.k % 2 == 0 ? 1.0 : -1.0) * (0.3 + 0.6 * m.luck.y);
	vec2 at = turned(vec2(x, y), m.seed);
	vec2 tip = turned(vec2(0.55 + 0.5 * s, lean), m.seed);
	// One after the other, as the claw comes by.
	float since = m.age - 0.04 * (s + 1.0);
	float up = min(max(since, 0.0) / 0.07, 1.0) * (1.0 - smoothstep(0.30 + 0.2 * m.luck.z, 0.85, m.t));
	float long_ = min(0.30 + m.size * 0.28, 1.9) * (0.5 + 0.8 * m.luck.z) * (1.0 - 0.35 * s * s);
	vec3 root = vec3(at.x, -0.2, at.y);
	vec3 point = root + vec3(tip.x, 1.35, tip.y) * long_ * up;
	Piece q = shrike_bar(root, point, 0.10 + 0.07 * long_, 0.10, 1.0, mix(IRON, METAL[SHRIKE], 0.3 + 0.6 * m.luck.y));
	q.scale *= step(0.02, up);
	q.glow = ember(SHRIKE, 0.65) * (1.0 - smoothstep(0.0, 0.25, m.t)) * 0.4;
	q.crust = smoothstep(0.02, 0.2, m.t);
	return q;
}

/// The huge thorn of the Verdict, `big` times the usual. Its point is at `point`, and it rises from
/// there along `up`. Piece 0 is the shaft, 1 the hot point, 2 a collar of lacquer, the rest are
/// barbs. `heat` goes from 0 to 1.
Piece shrike_great_thorn(Moment m, int k, vec3 point, vec3 up, float big, float heat) {
	vec3 side = normalize(cross(up, vec3(0.0, 0.0, 1.0)));
	vec3 front = cross(side, up);
	Piece q;
	if (k == 0) {
		// Thin at its end, and heavy toward the point.
		q = shrike_bar(point + up * 2.2 * big, point + up * 5.8 * big, 0.48 * big, 0.40 * big, 0.8, SHRIKE_LACQUER * 0.8);
		return q;
	}
	if (k == 1) {
		q = shrike_bar(point + up * 2.6 * big, point, 0.80 * big, 0.48 * big, 1.0, METAL[SHRIKE]);
		q.glow = ember(SHRIKE, 0.5 + 0.7 * heat);
		q.crust = 1.0 - smoothstep(0.35, 1.0, heat);
		return q;
	}
	if (k == 2) {
		// A blade of lacquer on one side of its neck.
		return shrike_bar(point + up * 1.7 * big, point + up * 4.2 * big + side * 0.9 * big, 0.28 * big, 0.10 * big, 1.0, SHRIKE_LACQUER * 1.2);
	}
	// Barbs that point back from where it goes, no two the same.
	float turn = float(k) * 2.4;
	vec3 out_ = side * cos(turn) + front * sin(turn);
	float high = (2.5 + 0.44 * float(k - 3) + 0.2 * m.luck.y) * big;
	vec3 root = point + up * high;
	float long_ = (0.9 + 0.9 * m.luck.z) * big;
	return shrike_bar(root, root + (out_ * 0.85 + up * 0.7) * long_ * 1.1, 0.24 * big, 0.12 * big, 1.0, SHRIKE_ASH * (0.8 + 0.4 * m.luck.x));
}

/// It hangs over the victim and comes down. Below, thorns close in.
Piece shrike_sentence(Moment m) {
	if (!m.is_piece) {
		return nothing();
	}
	if (m.k < 9) {
		float come = smoothstep(0.0, 0.15, m.age);
		float high = mix(7.4, 5.8, m.t * m.t) + (1.0 - come) * 1.5;
		vec3 shake = vec3(sin(m.age * 61.0), 0.0, cos(m.age * 47.0)) * 0.09 * m.t * m.t;
		Piece q = shrike_great_thorn(m, m.k, vec3(0.0, high, 0.0) + shake, vec3(0.0, 1.0, 0.0), 0.8, m.t);
		q.scale *= come;
		return q;
	}
	if (m.k < 20) {
		// Low thorns come out of the ground at the edge and reach for the victim.
		float angle = (float(m.k) + 0.7 * (m.luck.x - 0.5)) * TAU / 11.0 + m.seed;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		float come = smoothstep(0.0, 0.25, m.age - 0.3 * m.luck.y);
		// They start outside of the area, where the victim does not hide them.
		vec3 root = way * m.size * mix(1.30, 1.06, m.t) - vec3(0.0, 0.3, 0.0);
		vec3 point = way * m.size * mix(1.08, 0.62 + 0.14 * m.luck.z, m.t) + vec3(0.0, 1.5 + 2.2 * m.t + m.luck.y, 0.0);
		Piece q = shrike_bar(root, mix(root, point, come), 0.55, 0.40, 1.0, mix(IRON, SHRIKE_ASH, 0.15 + 0.45 * m.luck.z));
		q.scale *= step(0.02, come);
		return q;
	}
	return nothing();
}

/// It is driven in, stands there and breaks.
Piece shrike_execution(Moment m) {
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= 0.75;
		return q;
	}
	if (m.is_dust) {
		return dust(m, vec3(0.050, 0.036, 0.036), 0.85);
	}
	const float BREAKS = 0.68;
	if (m.k < 9) {
		// It leans away to one side, so that the victim is not behind it.
		vec3 up = normalize(vec3(cos(m.seed) < 0.0 ? -0.72 : 0.72, 1.0, -0.15));
		float drop = 1.0 - min(m.age / 0.07, 1.0);
		vec3 point = up * (drop * drop * 5.0 - 0.9);
		Piece q = shrike_great_thorn(m, m.k, point, up, 1.8, 1.0 - 0.9 * smoothstep(0.05, 0.6, m.age));
		float s = max(m.age - BREAKS, 0.0);
		if (s > 0.0) {
			// Its parts fall apart and sink.
			vec3 out_ = vec3(cos(float(m.k) * 2.4 + m.seed), 0.0, sin(float(m.k) * 2.4 + m.seed));
			float fall = min(s / 0.35, 1.0);
			q.at += out_ * fall * (0.6 + 1.2 * m.luck.y);
			q.at.y = mix(q.at.y, 0.1, fall * fall) - smoothstep(0.35, 0.6, s) * 0.8;
			q.axis = normalize(mix(q.axis, vec3(out_.z, 0.05, -out_.x), fall));
			q.scale *= 1.0 - smoothstep(0.4, 0.62, s);
		}
		return q;
	}
	if (m.k < 20) {
		// Iron bursts out around the crater.
		float angle = (float(m.k) + 0.8 * (m.luck.x - 0.5)) * TAU / 11.0 + m.seed;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		float up = min(m.age / 0.09, 1.0) * (1.0 - smoothstep(0.55, 0.95, m.t));
		vec3 root = way * m.size * (0.50 + 0.14 * m.luck.y) - vec3(0.0, 0.2, 0.0);
		float long_ = m.size * (0.22 + 0.30 * m.luck.z * m.luck.z);
		vec3 point = root + (way * 0.95 + vec3(0.0, 0.75, 0.0)) * long_ * up;
		Piece q = shrike_bar(root, point, 0.40, 0.28, 1.0, mix(IRON, SHRIKE_ASH, 0.15 + 0.5 * m.luck.y));
		q.scale *= step(0.02, up);
		q.glow = ember(SHRIKE, 0.75) * (1.0 - smoothstep(0.0, 0.3, m.t)) * 0.4;
		q.crust = smoothstep(0.0, 0.2, m.t);
		return q;
	}
	return shrike_splinter(m, 0.85, 4.0);
}

/// The lance in flight. Its barbs are as wide as what it hits: 1.7 m to each side.
Piece shrike_lance(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	vec3 ahead = vec3(1.0, 0.0, 0.0);
	if (m.k == 0) {
		q = shrike_bar(-ahead * 5.2, ahead * 0.7, 0.15, 0.15, -0.15, SOOT * 2.5);
		q.glow = ember(SHRIKE, 0.45);
		q.crust = 1.0;
		return q;
	}
	if (m.k == 1) {
		// The white hot point.
		q = shrike_bar(ahead * 1.3, ahead * 3.2, 0.34, 0.16, 1.0, METAL[SHRIKE]);
		q.glow = FLASH[SHRIKE] * 1.15;
		return q;
	}
	if (m.k == 2) {
		// Behind it, the steel is red.
		q = shrike_bar(ahead * 0.2, ahead * 1.55, 0.50, 0.15, 0.35, METAL[SHRIKE]);
		q.glow = ember(SHRIKE, 0.75);
		return q;
	}
	if (m.k == 3) {
		return shrike_bar(ahead * 0.5, -ahead * 0.35, 0.50, 0.18, 0.75, BODY[SHRIKE] * 1.6);
	}
	if (m.k < 12) {
		// Barbs in pairs, swept back. The first pair is the widest.
		int pair = (m.k - 4) / 2;
		float side = m.k % 2 == 0 ? 1.0 : -1.0;
		float wide = pair == 0 ? 1.7 : pair == 1 ? 1.25 : pair == 2 ? 0.85 : 0.65;
		wide *= side > 0.0 || pair == 0 ? 1.0 : 0.78;
		float at = pair == 0 ? 0.9 : pair == 1 ? -0.55 : pair == 2 ? -2.1 : -3.7;
		at -= side > 0.0 ? 0.0 : 0.25;
		vec3 root = ahead * at;
		vec3 elbow = ahead * (at - wide * 0.55) + vec3(0.0, 0.0, side * wide * 0.72);
		q = shrike_bar(root, elbow, 0.34, 0.14, 0.35, mix(METAL[SHRIKE], SHRIKE_LACQUER, 0.28 * float(pair)));
		q.side = normalize(cross(q.axis, vec3(0.0, 1.0, 0.0)));
		q.glow = ember(SHRIKE, 0.7 - 0.12 * float(pair));
		q.crust = 1.0;
		return q;
	}
	if (m.k < 20) {
		// The hooks at the ends of the barbs.
		int pair = (m.k - 12) / 2;
		float side = m.k % 2 == 0 ? 1.0 : -1.0;
		float wide = pair == 0 ? 1.7 : pair == 1 ? 1.25 : pair == 2 ? 0.85 : 0.65;
		wide *= side > 0.0 || pair == 0 ? 1.0 : 0.78;
		float at = pair == 0 ? 0.9 : pair == 1 ? -0.55 : pair == 2 ? -2.1 : -3.7;
		at -= side > 0.0 ? 0.0 : 0.25;
		vec3 elbow = ahead * (at - wide * 0.55) + vec3(0.0, 0.0, side * wide * 0.72);
		vec3 point = ahead * (at - wide * 1.45) + vec3(0.0, 0.0, side * wide);
		q = shrike_bar(elbow, point, 0.24, 0.10, 1.0, METAL[SHRIKE] * 1.0);
		q.side = normalize(cross(q.axis, vec3(0.0, 1.0, 0.0)));
		return q;
	}
	// Splinters and red sparks that it leaves behind, over its whole width.
	float s = fract(m.age * 5.0 + m.luck.x);
	float across = (m.luck.y - 0.5) * 3.2;
	vec3 at = vec3(-1.0 - 7.0 * s, (m.luck.z - 0.5) * 0.9 - s * s * 0.8, across * (0.45 + 0.55 * s));
	q = shrike_bar(at - ahead * (0.5 + 0.7 * m.luck.z) * (1.0 - s), at, 0.07, 0.05, 0.9, BODY[SHRIKE] * 1.5);
	q.glow = m.k % 3 == 0 ? ember(SHRIKE, 0.9 - 0.7 * s) : vec3(0.0);
	q.scale *= step(s, 0.92);
	return q;
}

/// The lance went through someone: a few splinters fly on.
Piece shrike_pierced(Moment m) {
	if (!m.is_piece || m.number > 0.40) {
		return nothing();
	}
	vec3 way = normalize(vec3(m.way.x, 0.2 + 0.8 * m.luck.z, m.way.y));
	float far = (1.0 - pow(1.0 - m.t, 2.5)) * (2.0 + 3.0 * m.luck.x);
	vec3 at = vec3(0.0, 2.6, 0.0) + way * far - vec3(0.0, 2.0 * m.t * m.t, 0.0);
	bool is_steel = m.k % 3 == 0;
	Piece q = shrike_bar(at, at + way * (1.0 + 1.0 * m.luck.y) * (1.0 - m.t * m.t), 0.17, 0.10, 1.0, is_steel ? METAL[SHRIKE] : BODY[SHRIKE] * 1.5);
	q.glow = ember(SHRIKE, 1.0 - 1.1 * m.t) * float(!is_steel);
	return q;
}

Piece shrike_piece(Moment m) {
	switch (m.motion) {
		case FLY: return shrike_lance(m);
		case HIT: return shrike_pierced(m);
		case STAND: return shrike_trap_piece(m);
		case BLESS: return shrike_hunt(m);
		case BURST: return shrike_pounce(m);
		case FALL: return shrike_sentence(m);
		case GREAT: return shrike_execution(m);
	}
	return common_piece(m);
}
