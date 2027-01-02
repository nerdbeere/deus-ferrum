// Tempest: a broken cage of wound copper, pale insulators and violet enamel, and lightning that
// jumps to another line many times in a second.

const vec3 TEMPEST_PALE = vec3(0.52, 0.49, 0.44);
/// Height of the ball above the ground, as in `snapshot.rs`.
const float TEMPEST_BALL = 2.4;

vec3 tempest_jitter(float key) {
	return vec3(chance(key), chance(key + 1.7), chance(key + 3.1)) - 0.5;
}

/// Tilts a hoop of the cage and then turns it around.
vec3 tempest_tilt(vec3 v, float tilt, float spin) {
	v.yz = turned(v.yz, tilt);
	v.xz = turned(v.xz, spin);
	return v;
}

/// A bar from one point to another. It hides at no length or no thickness.
Piece tempest_bar(Moment m, vec3 from, vec3 to, float thick, vec3 color, vec3 glow, float crust) {
	Piece q = nothing();
	vec3 way = to - from;
	float long_ = length(way);
	q.at = (from + to) * 0.5;
	q.axis = way / max(long_, 0.001);
	q.scale = vec3(long_ * 0.5, thick, thick) * step(0.001, thick) * float(m.is_piece);
	q.color = color;
	q.glow = glow;
	q.crust = crust;
	return q;
}

/// Burnt copper with violet light in its cracks.
Piece tempest_copper(Moment m, vec3 from, vec3 to, float thick, float heat) {
	vec3 color = METAL[TEMPEST] * (0.8 + 0.7 * m.luck.y);
	return tempest_bar(m, from, to, thick, color, ember(TEMPEST, 0.25 + 0.6 * heat), 1.0);
}

/// Piece `part` of `parts` of a jagged line of lightning. `key` picks its line.
Piece tempest_spark(Moment m, vec3 from, vec3 to, int part, int parts, float stray, float thick, float key) {
	float a = float(part);
	float b = a + 1.0;
	vec3 p = mix(from, to, a / float(parts)) + tempest_jitter(key + a * 7.3) * stray * float(part > 0);
	vec3 q = mix(from, to, b / float(parts)) + tempest_jitter(key + b * 7.3) * stray * float(part + 1 < parts);
	return tempest_bar(m, p, q, thick, vec3(0.0), ember(TEMPEST, 0.9 + 0.2 * chance(key)), 0.0);
}

/// The way from the middle to electrode `i` of the chain. The ground has the same, see `tempest_chain`.
vec2 tempest_post_way(float i) {
	float angle = (i + 0.3 * (chance(i + 2.0) - 0.5)) * TAU / 6.0;
	return vec2(cos(angle), sin(angle));
}

/// One of the three parts of an electrode: a pale insulator, a copper winding and a bent tip.
/// `lean` from 0 to 1 bends it to the middle.
Piece tempest_post(Moment m, vec2 way, float reach, float lean, float rise, int part, float heat) {
	vec3 foot = vec3(way.x * reach, -3.4 * (1.0 - rise), way.y * reach);
	vec3 up = normalize(vec3(-way.x * lean, 1.0, -way.y * lean));
	if (part == 0) {
		Piece q = tempest_bar(m, foot, foot + up * 1.35, 0.46, TEMPEST_PALE * 0.8, vec3(0.0), 0.0);
		q.taper = 0.35;
		return q;
	}
	if (part == 1) {
		return tempest_copper(m, foot + up * 1.25, foot + up * 2.5, 0.52, heat);
	}
	vec3 bent = normalize(up + vec3(-way.x, -0.1, -way.y) * (0.5 + lean));
	Piece q = tempest_bar(m, foot + up * 2.4, foot + up * 2.4 + bent * 1.5, 0.30, BODY[TEMPEST] * 1.8, ember(TEMPEST, heat) * 1.1, 1.0 - heat);
	q.taper = 0.85;
	return q;
}

/// The tip of an electrode, where lightning leaves it.
vec3 tempest_tip(vec2 way, float reach, float lean, float rise) {
	return vec3(way.x * (reach - lean * 3.1), 3.25 * rise, way.y * (reach - lean * 3.1));
}

/// The ball: three broken hoops and four electrodes around a heart of lightning.
Piece tempest_cage(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	float beat = floor(m.age * 18.0);
	// A thrown ball has no end. A standing one shakes more and more before it bursts.
	float strain = m.lasts > 0.0 ? smoothstep(0.5, 1.0, m.t) : 0.0;
	float born = m.lasts > 0.0 ? smoothstep(0.0, 0.1, m.age) : 1.0;
	// Wide enough to close around a commander that stands in it.
	float open = (1.25 - 0.25 * born + 0.15 * strain * chance(beat)) * (m.lasts > 0.0 ? 2.3 : 1.15);
	vec3 shake = tempest_jitter(beat + 11.0) * (0.04 + 0.14 * strain);
	float turn = m.age * 2.6;
	if (m.k < 5) {
		// The heart: hard splinters that change their places.
		vec3 way = normalize(tempest_jitter(float(m.k) * 13.0 + floor(m.age * 15.0)) + vec3(0.0, 0.001, 0.0));
		float long_ = (0.75 + 0.6 * m.luck.y) * (1.0 + 0.3 * strain);
		if (m.k == 0) {
			q.axis = way;
			q.scale = vec3(0.55, 0.48, 0.48);
			q.color = BODY[TEMPEST];
			q.glow = ember(TEMPEST, 1.05);
		} else {
			q = tempest_bar(m, way * 0.2, way * (0.25 + long_), 0.28, vec3(0.0), ember(TEMPEST, 0.82 + 0.2 * strain), 0.0);
			q.taper = 1.0;
		}
		q.at += shake;
		return q;
	}
	if (m.k < 23) {
		// Hoops: 7, 6 and 5 of ten parts are left. Some hang loose.
		int j = m.k - 5;
		int hoop = j < 7 ? 0 : (j < 13 ? 1 : 2);
		int part = hoop == 0 ? j : (hoop == 1 ? j - 7 : j - 13);
		float tilts[3] = { 0.25, 1.45, -0.95 };
		float spins[3] = { 1.0, -0.7, 0.55 };
		float radius = (hoop == 2 ? 1.02 : 1.28) * open;
		float a = float(part) * TAU / 10.0;
		float loose = step(0.82, chance(float(j) * 3.7)) * 0.3;
		vec3 from = tempest_tilt(vec3(cos(a), 0.0, sin(a)) * radius, tilts[hoop], turn * spins[hoop]);
		vec3 to = tempest_tilt(vec3(cos(a + 0.56), loose, sin(a + 0.56)) * radius * (1.0 + loose * 0.5), tilts[hoop], turn * spins[hoop]);
		q = tempest_copper(m, from + shake, to + shake, 0.25, 0.35 + 0.5 * strain + 0.4 * step(0.8, chance(float(j) + beat)));
		if (part % 3 == 1) {
			q.color = BODY[TEMPEST] * (2.0 + m.luck.y);
			q.scale.yz *= 1.4;
		}
		return q;
	}
	// Four electrodes point at the heart.
	int j = m.k - 23;
	vec3 corners[4] = { vec3(1.0, 0.45, 0.2), vec3(-0.75, 0.6, -0.55), vec3(-0.35, -0.6, 0.9), vec3(0.15, -0.35, -1.0) };
	if (j < 8) {
		vec3 way = tempest_tilt(normalize(corners[j / 2]), 0.0, turn * 0.6);
		if (j % 2 == 0) {
			return tempest_bar(m, way * 1.25 * open + shake, way * 1.65 * open + shake, 0.34, TEMPEST_PALE * 0.85, vec3(0.0), 0.0);
		}
		q = tempest_copper(m, way * 1.27 * open + shake, way * 0.72 * open + shake, 0.25, 0.4 + 0.5 * chance(float(j) + beat));
		q.taper = 0.9;
		return q;
	}
	// Lightning from the heart to two of the electrodes, never the same two for long.
	int arc = (j - 8) / 3;
	int end = int(chance(beat * 1.3 + float(arc) * 5.0) * 3.99);
	vec3 way = tempest_tilt(normalize(corners[end]), 0.0, turn * 0.6);
	int part = (j - 8) % 3;
	return tempest_spark(m, shake, way * 0.75 * open + shake, part, 3, 1.1, 0.12, beat + float(arc) * 31.0);
}

/// The ball bursts: hoops and electrodes fly apart, and lightning goes to the ground all around.
Piece tempest_burst(Moment m) {
	float beat = floor(m.age * 18.0);
	vec3 heart = vec3(0.0, TEMPEST_BALL, 0.0);
	Piece q = nothing();
	if (m.is_flash) {
		q = flash(m);
		q.at.y = TEMPEST_BALL;
		q.axis = normalize(tempest_jitter(beat) + vec3(0.0, 0.01, 0.0));
		q.scale *= vec3(1.6, 0.55, 0.55);
		return q;
	}
	if (!m.is_piece) {
		return q;
	}
	if (m.k < 24) {
		bool is_post = m.k % 4 == 0;
		float s = min(m.t / 0.5, 1.0);
		float reach = m.size * (0.5 + 0.48 * m.luck.x) * (1.0 - pow(1.0 - s, 2.6));
		float sunk = smoothstep(0.75, 1.0, m.t);
		vec3 at = vec3(m.way.x * reach, max(mix(TEMPEST_BALL, 0.1, s * s) + thrown(m.t, 0.6) * m.luck.z * 2.0, 0.1) - sunk * 0.4, m.way.y * reach);
		float spin = s * (7.0 + 9.0 * m.luck.z) + m.luck.y * 9.0;
		vec3 half_ = normalize(vec3(cos(spin), sin(spin) * (1.0 - s), sin(spin * 0.7 + m.luck.x * 6.0))) * (0.5 + 0.45 * m.luck.y) * (1.0 - sunk);
		if (is_post) {
			q = tempest_bar(m, at - half_, at + half_, 0.34 * (1.0 - sunk), TEMPEST_PALE * 0.7, vec3(0.0), 0.0);
			q.taper = 0.5;
			return q;
		}
		q = tempest_copper(m, at - half_, at + half_, 0.21 * (1.0 - sunk), 0.9 - m.t);
		if (m.k % 3 == 0) {
			q.color = BODY[TEMPEST] * 1.8;
			q.scale.y *= 2.2;
		}
		return q;
	}
	// Four forks from the heart into the ground.
	int j = m.k - 24;
	int arc = j / 3;
	// At uneven angles and of uneven length, so that they never form a sign.
	float angle = float(arc) * 2.4 + 1.1 * chance(float(arc) + beat) + m.seed;
	float reach = m.size * (0.4 + 0.6 * chance(float(arc) * 3.0 + beat * 2.0)) * min(m.age * 9.0, 1.0);
	vec3 to = vec3(cos(angle) * reach, 0.1, sin(angle) * reach);
	float thick = 0.28 * (1.0 - smoothstep(0.24, 0.4, m.age));
	return tempest_spark(m, heart, to, j % 3, 3, 1.3, thick, beat * 3.0 + float(arc) * 17.0);
}

/// Flicker. Where it left, its burnt outline stays for a blink. Where it arrives, lightning comes down.
/// At both places, horns of fused glass grow out of the ground and bits of copper fly.
Piece tempest_flicker(Moment m) {
	float beat = floor(m.age * 18.0);
	bool is_left = m.size > 3.0;
	Piece q = nothing();
	if (m.is_flash) {
		q = flash(m);
		q.axis = vec3(0.0, 1.0, 0.0);
		q.scale *= vec3(1.7, 0.35, 0.35);
		return q;
	}
	if (m.is_dust) {
		return dust(m, vec3(0.035, 0.028, 0.055), 0.55);
	}
	if (m.k < 13) {
		// Fulgurite: thin, forked, leaning out.
		float angle = float(m.k) * 2.4 + m.seed;
		vec2 way = vec2(cos(angle), sin(angle));
		// Under the saint that arrives, they stand around its feet.
		float reach = is_left ? m.size * (0.2 + 0.35 * m.luck.x) : 2.2 + 0.9 * m.luck.x;
		float up = smoothstep(0.0, 0.1, m.t) * (1.0 - smoothstep(0.75, 1.0, m.t));
		float long_ = (0.8 + 1.6 * m.luck.y) * up;
		vec3 foot = vec3(way.x * reach, -0.05, way.y * reach);
		vec3 tip = foot + normalize(vec3(way.x * 0.8 + m.luck.z - 0.5, 0.9, way.y * 0.8 + m.luck.y - 0.5)) * long_;
		q = tempest_bar(m, foot, tip, 0.28 * up, BODY[TEMPEST] * (0.35 + 0.9 * m.luck.z), ember(TEMPEST, 0.38 - 0.3 * m.t) * up, 1.0);
		q.taper = 1.0;
		return q;
	}
	if (m.k < 20) {
		q = debris(m, vec3(0.6, 0.18, 0.18), METAL[TEMPEST], 3.4);
		q.glow = ember(TEMPEST, 0.6) * (1.0 - m.t);
		return q;
	}
	if (m.k < 30) {
		int j = m.k - 20;
		if (is_left) {
			// The burnt shape of the body that was there: charred strands around nothing, high in the
			// middle. They tear upwards and are gone.
			float angle = float(j) * 2.4;
			float out_ = 0.35 + 1.3 * chance(float(j) * 5.0);
			float high = (4.6 - 2.0 * out_) * (0.7 + 0.5 * chance(float(j) * 11.0));
			float rise = m.age * (3.0 + 5.0 * chance(float(j) * 7.0));
			vec3 foot = vec3(cos(angle) * out_, rise, sin(angle) * out_ * 0.6);
			vec3 tip = foot * vec3(0.7, 1.0, 0.7) + vec3(0.0, high * (1.0 - m.age * 1.4), 0.0) + tempest_jitter(float(j) + beat * 3.0) * 0.6;
			float thick = 0.22 * (1.0 - smoothstep(0.22, 0.45, m.age)) * step(0.15, chance(float(j) + beat * 7.0));
			Piece strand = tempest_bar(m, foot, tip, thick, SOOT * 2.5, ember(TEMPEST, 0.6 - m.age), 0.85);
			strand.taper = 0.8;
			return strand;
		}
		// The way it came: one fork from high above, only for the first blink.
		float thick = (j < 6 ? 0.32 : 0.16) * (1.0 - smoothstep(0.12, 0.22, m.age));
		vec3 top = vec3(-2.2, 9.5, -1.0);
		if (j < 6) {
			return tempest_spark(m, top, vec3(0.0, 0.2, 0.0), j, 6, 1.5, thick, beat * 5.0);
		}
		return tempest_spark(m, top * 0.5, vec3(1.9, 1.0, 0.8), j - 6, 4, 1.0, thick, beat * 5.0 + 40.0);
	}
	// Lightning still crawls over the ground.
	int j = m.k - 30;
	int arc = j / 2;
	float angle = chance(float(arc) * 5.0 + beat) * TAU;
	float reach = m.size * (0.35 + 0.4 * chance(float(arc) + beat * 2.0));
	vec3 to = vec3(cos(angle) * reach, 0.15, sin(angle) * reach);
	float thick = 0.09 * (1.0 - smoothstep(0.55, 0.8, m.t)) * step(0.45, chance(beat + float(arc)));
	return tempest_spark(m, to * 0.25 + vec3(0.0, 0.5, 0.0), to, j % 2, 2, 0.9, thick, beat + float(arc) * 23.0);
}

/// The chain has closed: the electrodes slam into the feet and hold them.
Piece tempest_snap(Moment m) {
	float beat = floor(m.age * 18.0);
	float shut = smoothstep(0.0, 0.1, m.age);
	float reach = mix(m.size + 1.2, m.size + 0.3, shut);
	float rise = 1.0 - smoothstep(0.75, 1.0, m.t);
	float lean = 0.55 * shut;
	Piece q = nothing();
	if (m.is_flash) {
		q = flash(m);
		q.axis = normalize(vec3(1.0, 0.25, 0.4));
		q.scale *= vec3(2.6, 0.4, 0.4);
		return q;
	}
	if (!m.is_piece) {
		return q;
	}
	if (m.k < 18) {
		int i = m.k / 3;
		return tempest_post(m, tempest_post_way(float(i)), reach, lean, rise, m.k % 3, 0.9 - 0.6 * m.t);
	}
	int j = m.k - 18;
	float end = 1.0 - smoothstep(0.55, 0.75, m.t);
	int i = j / 3;
	// A ring of lightning from tip to tip, and over the victim.
	vec3 from = tempest_tip(tempest_post_way(float(i)), reach, lean, rise);
	vec3 to = tempest_tip(tempest_post_way(float(i + 1)), reach, lean, rise);
	float thick = 0.16 * end * step(0.25, chance(beat + float(i) * 3.0));
	return tempest_spark(m, from, to, j % 3, 3, 0.7, thick, beat + float(i) * 29.0);
}

/// Electrodes stand around the feet of the victim and come closer. One more of them is live each
/// quarter second; when all are, it snaps.
Piece tempest_chain_posts(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	float beat = floor(m.age * 18.0);
	// Outside of the body of a commander, which is large.
	float reach = mix(m.size + 3.2, m.size + 1.0, m.t);
	float rise = smoothstep(0.0, 0.14, m.age);
	float lean = 0.15 + 0.15 * m.t;
	if (m.k < 18) {
		int i = m.k / 3;
		float lit = step(float(i) / 6.0, m.t);
		return tempest_post(m, tempest_post_way(float(i)), reach, lean, rise, m.k % 3, lit * (0.55 + 0.45 * chance(beat + float(i))));
	}
	int j = m.k - 18;
	int i = j / 3;
	vec3 from = tempest_tip(tempest_post_way(float(i)), reach, lean, rise);
	vec3 to = tempest_tip(tempest_post_way(float(i + 1)), reach, lean, rise);
	// Between two live ones, lightning holds.
	float lit = step(float(i + 1) / 6.0, m.t) * step(0.3, chance(beat * 1.7 + float(i)));
	return tempest_spark(m, from, to, j % 3, 3, 0.9, 0.12 * lit, beat + float(i) * 37.0);
}

/// The storm: torn metal of a cage around the edge, and rods that draw the lightning.
Piece tempest_storm_ring(Moment m) {
	float beat = floor(m.age * 17.0);
	Piece q = nothing();
	if (m.is_flash) {
		q = flash(m);
		q.axis = vec3(0.0, 1.0, 0.0);
		q.scale *= vec3(1.8, 0.35, 0.35);
		return q;
	}
	if (!m.is_piece) {
		return q;
	}
	float rise = smoothstep(0.0, 0.2, m.age) * (1.0 - smoothstep(0.93, 1.0, m.t));
	if (m.k < 20) {
		float angle = (float(m.k) + 0.8 * m.luck.x) * TAU / 20.0;
		vec2 way = vec2(cos(angle), sin(angle));
		vec3 at = vec3(way.x, 0.0, way.y) * m.size * (0.96 + 0.06 * m.luck.y);
		vec2 along = turned(vec2(-way.y, way.x), (m.luck.z - 0.5) * 1.1);
		float long_ = (0.8 + 1.2 * m.luck.y) * rise;
		vec3 span = vec3(along.x, (m.luck.x - 0.5) * 0.7, along.y) * long_;
		q = tempest_bar(m, at - span + vec3(0.0, 0.2, 0.0), at + span + vec3(0.0, 0.2, 0.0), 0.28 * rise, IRON * 1.4, ember(TEMPEST, 0.12 + 0.55 * step(0.85, chance(float(m.k) + beat))), 1.0);
		if (m.k % 3 == 0) {
			q.color = BODY[TEMPEST];
			q.scale.y *= 3.0;
			q.taper = 0.6;
		} else if (m.k % 3 == 1) {
			q.color = METAL[TEMPEST] * 0.8;
		}
		return q;
	}
	if (m.k < 30) {
		// Five bent rods, at uneven places, that lean outward.
		int j = m.k - 20;
		int i = j / 2;
		float angle = (float(i) + 0.5 * chance(float(i) * 7.0)) * TAU / 5.0 + m.seed;
		vec2 way = vec2(cos(angle), sin(angle));
		vec3 foot = vec3(way.x, 0.0, way.y) * m.size * 0.99;
		vec3 up = normalize(vec3(way.x * 0.35 + 0.3 * (chance(float(i)) - 0.5), 1.0, way.y * 0.35));
		float high = (4.2 + 2.0 * chance(float(i) + 4.0)) * rise;
		if (j % 2 == 0) {
			q = tempest_copper(m, foot, foot + up * high, 0.38 * rise, 0.3 + 0.6 * chance(float(i) + beat));
			q.taper = 0.55;
			return q;
		}
		q = tempest_bar(m, foot + up * high * 0.42, foot + up * high * 0.70, 0.50 * rise, TEMPEST_PALE * 0.75, vec3(0.0), 0.0);
		q.taper = 0.25;
		return q;
	}
	// Lightning from two rods along the edge.
	int j = m.k - 30;
	int arc = j / 3;
	float i = floor(chance(beat * 0.5 + float(arc) * 11.0) * 5.0);
	float angle = (i + 0.5 * chance(i * 7.0)) * TAU / 5.0 + m.seed;
	vec2 way = vec2(cos(angle), sin(angle));
	vec3 from = vec3(way.x * 1.04, 0.0, way.y * 1.04) * m.size + vec3(0.0, (4.2 + 2.0 * chance(i + 4.0)) * rise, 0.0);
	vec2 other = turned(way, (chance(beat + float(arc)) - 0.5) * 0.9);
	vec3 to = vec3(other.x, 0.0, other.y) * m.size * 0.95 + vec3(0.0, 0.1, 0.0);
	return tempest_spark(m, from, to, j % 3, 3, 1.8, 0.18 * rise * step(0.35, chance(beat + float(arc) * 5.0)), beat + float(arc) * 41.0);
}

/// A hit on one unit: three small sparks, and no more.
Piece tempest_hit(Moment m) {
	if (!m.is_piece || m.k >= 6) {
		return nothing();
	}
	float beat = floor(m.age * 20.0) + floor(m.seed * 50.0);
	int arc = m.k / 2;
	float angle = (float(arc) + chance(beat + float(arc))) * TAU / 3.0;
	vec3 to = vec3(cos(angle), chance(float(arc) * 3.0 + beat) - 0.3, sin(angle)) * m.size * 1.1;
	return tempest_spark(m, vec3(0.0), to * 1.8, m.k % 2, 2, 0.9, 0.11 * (1.0 - m.t), beat + float(arc) * 19.0);
}

Piece tempest_piece(Moment m) {
	if (m.motion == HOVER) {
		return tempest_cage(m);
	}
	if (m.motion == STAND) {
		return tempest_chain_posts(m);
	}
	if (m.motion == STORM) {
		return tempest_storm_ring(m);
	}
	if (m.motion == RING) {
		return tempest_snap(m);
	}
	if (m.motion == GREAT) {
		return tempest_burst(m);
	}
	if (m.motion == BURST) {
		return tempest_flicker(m);
	}
	if (m.motion == HIT) {
		return tempest_hit(m);
	}
	return common_piece(m);
}
