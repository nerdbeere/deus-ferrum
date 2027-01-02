// Toll: the bell foundry. A great cracked bell built from staves of black bronze with verdigris,
// bands of pale bronze where it is struck, and a warm ember inside. Spades, posts and flakes of the
// same metal.

/// Number of the side on which it lacks a stave: `TOLL_GAP` of the ground.
const float TOLL_SIDE = 1.2;
const vec3 TOLL_BRONZE = vec3(0.060, 0.045, 0.028);

/// Green crust on black bronze: some plates have much of it, some little.
vec3 toll_patina(float share) {
	return mix(TOLL_BRONZE, BODY[TOLL] * 1.05, smoothstep(0.2, 0.95, share));
}

/// A bell of the Knell is large; the shells of the Last Hour are smaller and have a smaller area.
bool toll_is_shell(Moment m) {
	return m.size < 5.75;
}

/// A part of the bell as it hangs or stands upright, with its mouth of radius `r` at height 0.
Piece toll_bell_part(Moment m, float r, bool is_shell) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	// The stave on the side of the gap is not there.
	int sides = is_shell ? 8 : 12;
	int staves = sides - 1;
	int k = m.k;
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (k < staves * 2) {
		bool is_lip = k < staves;
		int j = k % staves;
		float angle = TOLL_SIDE + float(j + 1) * TAU / float(sides);
		vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
		// From the foot to the head of the stave: the lip flares, the waist is steep.
		vec2 foot = is_lip ? vec2(1.06, 0.0) : vec2(0.76, 0.46);
		vec2 head = is_lip ? vec2(0.76, 0.46) : vec2(0.56, 1.34);
		vec2 way = (head - foot) * r;
		vec2 middle_ = (head + foot) * 0.5 * r;
		q.at = out_ * middle_.x + up * middle_.y;
		q.axis = normalize(out_ * way.x + up * way.y);
		q.side = vec3(-out_.z, 0.0, out_.x);
		float wide = r * (is_lip ? 1.0 : 0.76) * 3.4 / float(sides);
		q.scale = vec3(length(way) * 0.54, wide, r * (is_lip ? 0.13 : 0.08));
		q.taper = is_lip ? 0.24 : 0.26;
		// The lip is struck bare and pale in some places.
		q.color = is_lip ? (j % 4 == 1 ? METAL[TOLL] * 0.75 : toll_patina(m.luck.x * 0.65)) : toll_patina(0.3 + m.luck.x * 0.7);
		return q;
	}
	k -= staves * 2;
	if (k < 6) {
		// The shoulder, which closes it at the top.
		float angle = TOLL_SIDE + (float(k) + 0.5) * TAU / 6.0;
		vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
		q.at = out_ * 0.31 * r + up * 1.48 * r;
		q.axis = normalize(up * 0.30 - out_ * 0.46);
		q.side = vec3(-out_.z, 0.0, out_.x);
		q.scale = vec3(0.30, 0.34, 0.08) * r;
		q.taper = 0.7;
		q.color = toll_patina(0.2 + m.luck.x * 0.6);
		return q;
	}
	k -= 6;
	if (k < 3) {
		// The loop on which it once hung.
		float side_ = k == 0 ? 0.0 : (k == 1 ? -1.0 : 1.0);
		q.at = vec3(side_ * 0.24, k == 0 ? 2.0 : 1.79, 0.0) * r;
		q.axis = k == 0 ? vec3(1.0, 0.06, 0.0) : normalize(vec3(-side_ * 0.25, 1.0, 0.0));
		q.scale = vec3(k == 0 ? 0.34 : 0.26, 0.09, 0.09) * r;
		q.color = k == 0 ? METAL[TOLL] * 0.8 : TOLL_BRONZE;
		return q;
	}
	k -= 3;
	if (k == 0) {
		// The ember inside.
		q.at = up * 0.66 * r;
		q.axis = up;
		q.scale = vec3(0.52, 0.40, 0.40) * r;
		q.taper = 0.35;
		q.color = TOLL_BRONZE;
		q.glow = ember(TOLL, 0.60 + 0.08 * sin(m.age * 17.0));
		q.crust = 0.35;
		return q;
	}
	if (k == 1) {
		// The clapper hangs out of the mouth.
		q.at = vec3(cos(TOLL_SIDE) * 0.45, 0.16, sin(TOLL_SIDE) * 0.45) * r;
		q.axis = up;
		q.scale = vec3(0.24, 0.17, 0.17) * r;
		q.taper = -0.2;
		q.color = METAL[TOLL];
		q.glow = ember(TOLL, 0.8) * 0.4;
		return q;
	}
	return q;
}

/// Leans a part of the bell to the side, about the point where it stands.
Piece toll_leaned(Piece q, float lean) {
	q.at.xy = turned(q.at.xy, lean);
	q.axis.xy = turned(q.axis.xy, lean);
	q.side.xy = turned(q.side.xy, lean);
	return q;
}

float toll_mouth(Moment m) {
	return toll_is_shell(m) ? 2.2 : 3.4;
}

/// The bell on its way down.
Piece toll_falls(Moment m) {
	bool is_shell = toll_is_shell(m);
	float r = toll_mouth(m);
	float high = (is_shell ? 10.0 : 10.5) * (1.0 - m.t * m.t * (0.35 + 0.65 * m.t));
	if (m.is_piece && m.k >= 33) {
		// Flakes of verdigris that it leaves behind.
		float s = fract(m.age * 2.0 + m.luck.x);
		Piece q = nothing();
		q.at = vec3((m.luck.y - 0.5) * r * 1.6, high + r * 2.0 + s * 3.5, (m.luck.z - 0.5) * r);
		q.axis = normalize(vec3(m.luck.z - 0.5, 1.0, 0.2));
		q.scale = vec3(0.30, 0.13, 0.05) * (1.0 - s) * smoothstep(0.1, 0.3, m.t);
		q.color = BODY[TOLL] * 1.2;
		return q;
	}
	Piece q = toll_leaned(toll_bell_part(m, r, is_shell), 0.16 * sin(m.age * 5.0) * (1.0 - m.t));
	q.at.y += high;
	q.scale *= smoothstep(0.0, 0.14, m.t);
	return q;
}

/// It strikes, sinks in askew, rings once and breaks into its staves, which lie around.
Piece toll_strikes(Moment m) {
	bool is_shell = toll_is_shell(m);
	float r = toll_mouth(m);
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= is_shell ? 0.4 : 0.8;
		q.at.y = q.scale.x * 0.3;
		return q;
	}
	if (m.is_dust) {
		Piece q = dust(m, vec3(0.085, 0.100, 0.075), 0.7);
		q.at.xz *= 1.3;
		q.at.y *= 0.5;
		return q;
	}
	// Shells come one after the other, so what is left of each goes sooner.
	float gone = is_shell ? 0.52 : 0.82;
	float end = 1.0 - smoothstep(gone, gone + 0.2, m.t);
	float sunk = smoothstep(gone - 0.12, gone + 0.2, m.t) * 0.6;
	int staves = is_shell ? 7 : 11;
	Piece q = toll_bell_part(m, r, is_shell);
	if (m.k >= staves * 2 + 11) {
		// Clods and splinters that the blow throws.
		q = debris(m, vec3(0.55, 0.40, 0.18) * (is_shell ? 0.75 : 1.0), toll_patina(m.luck.z), min(m.size * 0.5, 3.4));
		q.at.xz *= 0.85;
		return q;
	}
	// It rings: the whole of it swells and shrinks, quickly, and less and less.
	float hum = sin(m.age * 75.0) * exp(-m.age * 7.0);
	q.at.xz *= 1.0 + 0.11 * hum;
	q = toll_leaned(q, 0.24 * smoothstep(0.0, 0.07, m.t) - 0.05 * hum);
	q.at.y -= r * 0.22 * smoothstep(0.0, 0.05, m.t);
	// For a moment the blow shows in its torn skin.
	if (m.age < 0.16 && m.luck.z > 0.7) {
		q.glow = ember(TOLL, 0.6) * (1.0 - m.age / 0.16);
		q.crust = 1.0;
	}

	float s = clamp((m.t - 0.24 - 0.07 * m.luck.y) / 0.17, 0.0, 1.0);
	float fallen = s * s;
	if (m.k >= staves * 2 + 9) {
		// The ember and the clapper go out.
		q.scale *= 1.0 - smoothstep(0.22, 0.40, m.t);
		q.at.y -= fallen * r * 0.5;
		return q;
	}
	// Each part falls outward and lies flat. The higher it was, the further it goes.
	bool is_lip = m.k < staves;
	vec2 way = normalize(q.at.xz + vec2(0.001, 0.002));
	way = turned(way, (m.luck.x - 0.5) * (is_lip ? 0.35 : 0.9));
	float reach = r * (is_lip ? 1.15 + 0.25 * m.luck.z : 1.55 + 0.65 * m.luck.z);
	if (m.k >= staves * 2) {
		reach = r * (0.5 + 1.4 * m.luck.z);
	}
	reach = min(reach, m.size * 0.92);
	vec3 lies = vec3(way.x * reach, 0.04, way.y * reach);
	vec3 flat_axis = normalize(vec3(way.x, 0.05 + 0.1 * m.luck.y, way.y));
	q.at = mix(q.at, lies, fallen);
	q.at.y += sin(s * PI) * r * (is_lip ? 0.15 : 0.5) - sunk;
	q.axis = normalize(mix(q.axis, flat_axis, fallen));
	q.side = normalize(mix(q.side, vec3(-way.y, (m.luck.y - 0.5) * 0.9, way.x), fallen));
	// It is broken: each lies there with a different length and a different end.
	q.scale.x *= 1.0 - 0.45 * m.luck.y * fallen;
	q.taper = mix(q.taper, 0.8 * m.luck.x, fallen);
	q.scale *= end;
	// On the ground, the crust loses its shine.
	q.color = mix(q.color, TOLL_BRONZE, 0.45 * smoothstep(0.35, 0.65, m.t));
	q.glow *= 1.0 - smoothstep(0.35, 0.65, m.t);
	q.scale.z *= 1.0 - 0.3 * fallen;
	return q;
}

/// A peal: plates of the crust jump where the sound comes by, and flakes of verdigris fly off.
Piece toll_peals(Moment m) {
	if (m.is_flash) {
		return flash(m);
	}
	if (m.is_dust) {
		float s = wave_front(m.t);
		Piece q = nothing();
		q.at = vec3(m.way.x, 0.0, m.way.y) * m.size * 0.9 * s;
		q.at.y = 0.35 + m.t;
		q.scale = vec3(1.1 * sin(min(m.t * 1.4, 1.0) * PI));
		q.color = vec3(0.075, 0.095, 0.072);
		return q;
	}
	if (m.k < 20) {
		// Spread around, from near to the edge.
		float angle = (float(m.k) + m.luck.x * 0.8) * 2.39996 + m.seed;
		float share = 0.22 + 0.73 * fract(float(m.k) * 0.381966 + m.luck.z * 0.1);
		m.way = vec2(cos(angle), sin(angle));
		Piece q = lifted(m, share, 1.8);
		q.color = toll_patina(m.luck.z);
		q.glow *= 0.25;
		return q;
	}
	float angle = (float(m.k - 20) + m.luck.x) * TAU / 16.0 + m.seed;
	vec2 way = vec2(cos(angle), sin(angle));
	float share = 0.2 + 0.75 * m.luck.z;
	float reached = 0.8 * (1.0 - pow(1.0 - share, 0.4));
	float s = clamp((m.t - reached) / 0.4, 0.0, 1.0);
	Piece q = nothing();
	q.at = vec3(way.x, 0.0, way.y) * m.size * (share + 0.07 * s);
	q.at.y = 0.1 + sin(s * PI) * (0.8 + 1.6 * m.luck.y);
	q.axis = normalize(vec3(cos(s * 11.0), sin(s * 11.0), m.luck.y - 0.5));
	q.scale = vec3(0.32, 0.18, 0.05) * step(0.001, s) * (1.0 - s * s * s);
	q.color = m.k % 3 == 0 ? METAL[TOLL] : BODY[TOLL] * 1.7;
	return q;
}

/// Four heavy spades are rammed into the ground around it, on the diagonals. Each is a beam that
/// leans outward into a broad blade.
Piece toll_spades(Moment m) {
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= 0.6;
		q.at.y = q.scale.x * 0.3;
		return q;
	}
	if (m.is_dust) {
		float angle = PI * 0.25 + float(m.k % 4) * PI * 0.5;
		Piece q = nothing();
		float s = sqrt(m.t);
		q.at = vec3(cos(angle), 0.0, sin(angle)) * m.size * (0.9 + 0.1 * s);
		q.at.y = 0.3 + s * 0.9;
		q.scale = vec3(1.2 * s * (1.0 - m.t));
		q.color = vec3(0.075, 0.070, 0.055);
		return q;
	}
	int spade = m.k / 6;
	int part = m.k % 6;
	float angle = PI * 0.25 + float(m.k % 4 * int(m.k >= 24) + spade * int(m.k < 24)) * PI * 0.5;
	vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
	vec3 across = vec3(-out_.z, 0.0, out_.x);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (m.k >= 24) {
		// Clods that burst out where each one goes in.
		float s = clamp((m.t - 0.06) / 0.28, 0.0, 1.0);
		vec3 way = normalize(out_ * (0.4 + m.luck.y) + across * (m.luck.x - 0.5) * 2.0);
		Piece q = nothing();
		q.at = out_ * m.size * 0.97 + way * (1.9 * (1.0 - pow(1.0 - s, 2.0)) * (0.4 + m.luck.z));
		q.at.y = 0.08 + thrown(s, 1.0) * (0.7 + 1.5 * m.luck.y);
		q.axis = normalize(vec3(cos(s * 7.0 + m.luck.x * 9.0), sin(s * 7.0), m.luck.z - 0.5));
		q.scale = vec3(0.36, 0.28, 0.22) * (0.5 + m.luck.z) * step(0.001, s) * (1.0 - smoothstep(0.65, 1.0, m.t));
		q.color = mix(IRON, TOLL_BRONZE, m.luck.x);
		q.glow = ember(TOLL, 0.6) * (1.0 - smoothstep(0.15, 0.6, m.t));
		q.crust = 0.8;
		return q;
	}
	float rammed = clamp(m.t / 0.07, 0.0, 1.0);
	float stuck = exp(-max(m.age - 0.1, 0.0) * 9.0) * sin(m.age * 45.0) * step(0.1, m.age);
	vec3 place = out_ * m.size * 1.02;
	// The way of the ram: down and outward.
	vec3 ram = normalize(out_ * 0.55 - up * 0.84);
	vec3 lean = normalize(-ram + across * (chance(float(spade) + m.seed) - 0.5) * 0.25);
	Piece q = nothing();
	q.side = across;
	if (part == 0) {
		// The blade, broad and thick, half in the ground.
		q.at = place + up * 0.45;
		q.axis = -lean;
		q.scale = vec3(0.95, 1.15, 0.18);
		q.taper = 0.6;
		q.color = toll_patina(0.5);
	} else if (part == 1) {
		// A band of pale bronze where it is struck.
		q.at = place + up * 0.45 + lean * 0.9;
		q.axis = across;
		q.side = lean;
		q.scale = vec3(1.18, 0.20, 0.28);
		q.color = METAL[TOLL];
	} else if (part == 2) {
		// The beam that holds it, from the side of the bell.
		q.at = place + up * 0.55 + lean * 1.65;
		q.axis = lean;
		q.scale = vec3(1.15, 0.24, 0.24);
		q.color = mix(IRON, TOLL_BRONZE, 0.5);
	} else if (part == 3) {
		// A collar around the beam.
		q.at = place + up * 0.55 + lean * 2.45;
		q.axis = lean;
		q.scale = vec3(0.20, 0.36, 0.36);
		q.color = toll_patina(1.0);
	} else {
		// Teeth of the blade on both sides.
		float side_ = part == 4 ? -1.0 : 1.0;
		// The edges of the blade, worn bright, that meet in its point.
		q.at = place + up * 0.5 + across * side_ * 0.72 + lean * 0.05;
		q.axis = normalize(-lean - across * side_ * 0.62);
		q.scale = vec3(1.0, 0.15, 0.24);
		q.taper = 0.5;
		q.color = METAL[TOLL] * 0.55;
	}
	// They come from above, hit, shudder, and at the end sink into the ground.
	q.at -= ram * (1.0 - rammed * rammed) * 3.5;
	q.at += across * stuck * 0.14;
	q.at.y -= smoothstep(0.75, 1.0, m.t) * 2.2;
	// Heavy: as large as its legs.
	q.at = place + (q.at - place) * 1.4;
	q.scale *= 1.4 * float(m.is_piece) * (1.0 - smoothstep(0.9, 1.0, m.t));
	return q;
}

/// The spades come out again: they tear up earth and flakes.
Piece toll_drags(Moment m) {
	Piece q = nothing();
	float angle = PI * 0.25 + float(m.k % 4) * PI * 0.5 + (m.luck.x - 0.5) * 0.5;
	vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
	q.at = out_ * m.size * (1.0 + 0.5 * m.t * m.luck.y);
	q.at.y = 0.1 + thrown(m.t, 1.0) * (0.5 + 1.2 * m.luck.z);
	q.axis = normalize(vec3(cos(m.t * 8.0 + m.luck.x * 7.0), sin(m.t * 8.0), m.luck.y - 0.5));
	q.scale = vec3(0.34, 0.22, 0.14) * (1.0 - m.t * m.t) * step(float(m.k), 19.0) * float(m.is_piece);
	q.color = m.k % 3 == 0 ? BODY[TOLL] * 1.6 : mix(IRON, TOLL_BRONZE, m.luck.z);
	return q;
}

/// The wait for the second ring: dust and flakes dance on the humming ground, most of them on the
/// exact edge.
Piece toll_hums(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	bool is_edge = m.k < 28;
	float angle = (float(m.k) + (is_edge ? m.luck.x * 0.6 : m.luck.x * 3.0)) * TAU / (is_edge ? 28.0 : 8.0) + m.seed;
	float reach = is_edge ? m.size - 0.25 : m.size * (1.0 - m.t * (0.35 + 0.4 * m.luck.y));
	float hop = abs(sin(m.age * (13.0 + 6.0 * m.luck.y) + m.luck.z * 9.0));
	vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
	q.at = out_ * reach;
	q.at.y = 0.05 + hop * (0.25 + 0.9 * m.t) * (0.4 + 0.8 * m.luck.y);
	q.axis = normalize(vec3(-out_.z, (hop - 0.5) * 0.8, out_.x));
	q.scale = vec3(0.42, 0.20, 0.09) * (0.6 + 0.7 * m.luck.z) * smoothstep(0.0, 0.15, m.t);
	q.color = m.k % 4 == 0 ? METAL[TOLL] * 1.2 : toll_patina(0.4 + m.luck.x);
	return q;
}

/// Last Hour: a few broken bronze posts lean at the edge. Each is a foot, a shaft and a piece that
/// has broken off.
Piece toll_posts(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	const int POSTS = 9;
	int post = m.k % POSTS;
	int part = m.k / POSTS;
	float odd = chance(float(post) + m.seed);
	float angle = (float(post) + (odd - 0.5) * 0.55) * TAU / float(POSTS) + m.seed;
	vec3 out_ = vec3(cos(angle), 0.0, sin(angle));
	vec3 across = vec3(-out_.z, 0.0, out_.x);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 place = out_ * (m.size - 0.45);
	vec3 axis = normalize(up + out_ * (0.15 + 0.35 * odd) + across * (chance(odd) - 0.5) * 0.9);
	float high = 1.2 + 0.7 * chance(odd * 7.0);
	float risen = clamp(m.age / 0.18, 0.0, 1.0) * (1.0 - smoothstep(0.9, 1.0, m.t));
	q.side = across;
	if (part == 0) {
		q.at = place + axis * high;
		q.axis = axis;
		q.scale = vec3(high, 0.55, 0.45);
		q.taper = 0.3;
		q.color = toll_patina(0.3 + odd * 0.5);
	} else if (part == 1) {
		q.at = place + up * 0.15;
		q.axis = across;
		q.side = out_;
		q.scale = vec3(1.2, 0.8, 0.45);
		q.taper = 0.35;
		q.color = TOLL_BRONZE;
	} else if (part == 2) {
		// A band of pale bronze, and on it the broken top, bent.
		q.at = place + axis * high * 2.0;
		q.axis = normalize(axis + across * (odd < 0.5 ? 0.9 : -0.9));
		q.at += q.axis * 0.2;
		q.scale = vec3(0.75, 0.58, 0.32);
		q.taper = 0.75;
		q.color = METAL[TOLL];
	} else {
		q.at = place - out_ * (0.5 + odd) + across * (odd - 0.5) * 1.6 + up * 0.08;
		q.axis = normalize(across + out_ * (odd - 0.5));
		q.side = up;
		q.scale = vec3(0.75, 0.16, 0.38) * step(0.45, odd);
		q.color = toll_patina(1.0 - odd);
	}
	q.at.y -= (1.0 - risen) * 2.6;
	return q;
}

Piece toll_piece(Moment m) {
	if (m.motion == FALL) {
		return m.is_piece ? toll_falls(m) : nothing();
	}
	if (m.motion == GREAT) {
		return toll_strikes(m);
	}
	if (m.motion == RING) {
		return toll_peals(m);
	}
	if (m.motion == BURST) {
		return toll_spades(m);
	}
	if (m.motion == TRAIL) {
		return toll_drags(m);
	}
	if (m.motion == HOVER) {
		return toll_hums(m);
	}
	if (m.motion == STAND) {
		return toll_posts(m);
	}
	return common_piece(m);
}
