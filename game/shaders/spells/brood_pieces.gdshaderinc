// Brood: the mould shop. Small drones with blade wings and amber lights, seed pods that crawl and
// crack, threads of molten amber between black iron legs, and a hive made of casting moulds.

/// How many drones dive at once. The ground puts their shadows and splashes below them.
const int BROOD_DIVERS = 9;
/// Places for the legs of the web. One leg is broken.
const int BROOD_LEGS = 8;
const int BROOD_BROKEN = 5;

/// Honey amber: deeper than the light of the ember, which turns lemon yellow when it is bright.
vec3 brood_amber(float heat) {
	return ember(BROOD, heat) * vec3(0.90, 0.52, 0.6);
}

/// A beam from one place to another.
Piece brood_bar(vec3 from, vec3 to, float width, float thick) {
	Piece q = nothing();
	vec3 way = to - from;
	float long_ = max(length(way), 0.001);
	q.at = (from + to) * 0.5;
	q.axis = way / long_;
	q.scale = vec3(long_ * 0.5, width, thick);
	return q;
}

vec3 brood_round(float angle, float far, float high) {
	return vec3(cos(angle) * far, high, sin(angle) * far);
}

/// Parts of a drone: 0 the dark body, 1 its amber light, 2 and 3 the wings.
Piece brood_drone(int part, vec3 at, vec3 ahead, float flap, float size) {
	vec3 right = cross(ahead, vec3(0.0, 1.0, 0.0));
	right = dot(right, right) > 0.01 ? normalize(right) : vec3(1.0, 0.0, 0.0);
	vec3 up = cross(right, ahead);
	Piece q = nothing();
	q.axis = ahead;
	q.side = right;
	if (part == 0) {
		q.at = at + ahead * 0.14 * size;
		q.scale = vec3(0.44, 0.27, 0.20) * size;
		q.taper = 0.65;
		q.color = IRON * 2.4;
		q.glow = brood_amber(0.2);
		q.crust = 1.0;
	} else if (part == 1) {
		q.at = at - ahead * 0.36 * size;
		q.axis = -ahead;
		q.scale = vec3(0.22, 0.15, 0.14) * size;
		q.taper = 0.6;
		q.color = BODY[BROOD];
		q.glow = brood_amber(0.62);
		q.crust = 0.35;
	} else {
		float hand = part == 2 ? 1.0 : -1.0;
		q.axis = normalize(right * hand - ahead * 0.55 + up * flap);
		q.side = normalize(ahead - q.axis * dot(ahead, q.axis));
		q.at = at + q.axis * 0.66 * size;
		q.scale = vec3(0.68, 0.26, 0.028) * size;
		q.taper = 0.8;
		q.color = mix(IRON, METAL[BROOD], 0.4);
	}
	return q;
}

/// The place where diver `i` hits.
vec3 brood_site(Moment m, int i) {
	float luck = chance(m.seed / TAU * 7.3 + float(i) * 1.7);
	float angle = m.seed + (float(i) + (luck - 0.5) * 0.4) * TAU / float(BROOD_DIVERS);
	return brood_round(angle, (i % 2 == 0 ? 0.74 : 0.40) * m.size, 0.0);
}

/// The drones come down in a loose cone.
Piece brood_dive(Moment m) {
	int i = m.k / 4;
	if (!m.is_piece || i >= BROOD_DIVERS) {
		return nothing();
	}
	vec3 site = brood_site(m, i);
	vec3 out_way = normalize(site);
	// Each one starts at its own height, and all hit at the end.
	float high = 7.0 + 3.5 * chance(float(i) * 3.1);
	vec3 start = site + out_way * m.size * 0.45 + vec3(0.0, high, 0.0);
	float s = pow(m.t, 1.7);
	vec3 side = vec3(-out_way.z, 0.0, out_way.x);
	vec3 at = mix(start, site + vec3(0.0, 0.35, 0.0), s) + side * sin(m.t * PI * 2.0 + float(i)) * 0.7 * (1.0 - s);
	vec3 ahead = normalize(site - start);
	float flap = 0.15 + 0.35 * sin(m.age * 50.0 + float(i) * 2.0);
	return brood_drone(m.k % 4, at, ahead, flap * (1.0 - s), 1.45);
}

/// They hit and break open. Some of them fly off again.
Piece brood_hit_ground(Moment m) {
	int i = m.k / 4;
	int part = m.k % 4;
	if (!m.is_piece || i >= BROOD_DIVERS) {
		return nothing();
	}
	vec3 site = brood_site(m, i);
	vec3 out_way = normalize(site);
	float angle = atan(out_way.z, out_way.x) + (m.luck.x - 0.5) * 2.4;
	vec3 fling = brood_round(angle, 1.0, 0.0);
	float s = min(m.t / 0.55, 1.0);
	float gone = 1.0 - smoothstep(0.65, 1.0, m.t);
	if (part == 3 && i % 3 == 0) {
		// A survivor: it lifts off and buzzes away.
		vec3 at = site + fling * 4.0 * m.t + vec3(0.0, 0.5 + 4.5 * m.t, 0.0);
		Piece q = brood_drone(2, at, normalize(fling + vec3(0.0, 0.8, 0.0)), sin(m.age * 55.0 + float(i)) * 0.5, 1.25);
		q.scale *= gone;
		return q;
	}
	Piece q = nothing();
	if (part == 0) {
		// A spike of amber shoots out of the break and falls back.
		float up = sin(min(m.t / 0.3, 1.0) * PI) * step(m.t, 0.3);
		q.axis = normalize(out_way * 0.5 + vec3(0.0, 1.0, 0.0));
		q.at = site + q.axis * up * 0.8;
		q.scale = vec3(1.1, 0.22, 0.22) * up;
		q.taper = 1.0;
		q.glow = brood_amber(0.85);
		return q;
	}
	float turn = s * (9.0 + 8.0 * m.luck.z);
	q.at = site + fling * (0.4 + 1.6 * m.luck.y) * (1.0 - pow(1.0 - s, 2.0));
	q.at.y = 0.12 + thrown(m.t, 0.55) * (0.6 + 1.6 * m.luck.z) - smoothstep(0.7, 1.0, m.t) * 0.4;
	q.axis = normalize(vec3(cos(turn), sin(turn) * (1.0 - s), sin(turn * 0.7 + m.luck.x * 6.0)));
	if (part == 1) {
		// Half of the broken body, hot on the inside.
		q.scale = vec3(0.42, 0.30, 0.12) * gone;
		q.taper = 0.5;
		q.color = IRON * 1.4;
		q.glow = brood_amber(0.8) * (1.0 - smoothstep(0.2, 0.8, m.t));
		q.crust = smoothstep(0.0, 0.25, m.t);
	} else if (part == 2) {
		// A torn off wing.
		q.scale = vec3(0.62, 0.17, 0.03) * gone;
		q.taper = 0.85;
		q.color = mix(IRON, METAL[BROOD], 0.3);
	} else {
		// A drop of amber.
		q.scale = vec3(0.24, 0.11, 0.11) * (1.0 - s * 0.5) * gone;
		q.taper = 0.8;
		q.glow = brood_amber(0.75 - 0.5 * m.t);
	}
	return q;
}

/// The web snaps shut: iron fangs at the edge strike inward, and drops jump from the middle.
Piece brood_snap(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	if (m.k < 14) {
		float angle = m.seed + (float(m.k) + 0.6 * m.luck.x) * TAU / 14.0;
		float s = min(m.t / 0.16, 1.0);
		float back = smoothstep(0.35, 0.8, m.t);
		float far = m.size * mix(0.98, 0.55 + 0.15 * m.luck.y, s * s);
		vec3 root = brood_round(angle + 0.08, far + 1.3, 0.1);
		vec3 tip = brood_round(angle, far - 0.5, 0.35 + 1.0 * sin(s * PI * 0.85));
		q = brood_bar(root, tip, 0.17, 0.11);
		q.scale *= 1.0 - back;
		q.taper = 0.95;
		q.color = IRON * 1.6;
		q.glow = brood_amber(0.9) * (1.0 - smoothstep(0.1, 0.5, m.t));
		q.crust = 1.0;
		return q;
	}
	float s = clamp((m.t - 0.12) / 0.6, 0.0, 1.0);
	vec3 way = brood_round(m.seed + m.number * 23.0, 1.0, 0.0);
	q.at = way * (0.4 + 3.0 * m.luck.x) * s + vec3(0.0, 0.2 + 4.0 * s * (1.0 - s) * (1.0 + 2.0 * m.luck.y), 0.0);
	q.axis = normalize(way + vec3(0.0, 2.0 - 4.0 * s, 0.0));
	q.scale = vec3(0.30, 0.09, 0.09) * (1.0 - s) * step(0.001, s);
	q.taper = 0.8;
	q.glow = brood_amber(0.85 - 0.5 * s);
	return q;
}

/// Seeds crawl in from all sides and bore into the ground.
Piece brood_call(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	int i = m.k / 2;
	bool is_trail = m.k % 2 == 1;
	float luck = chance(float(i) * 2.3 + m.seed);
	float late = 0.25 * chance(float(i) * 5.9);
	float s = clamp((m.t - late) / (0.9 - late), 0.0, 1.0);
	float here = s * (0.4 + 0.6 * s) - (is_trail ? 0.07 : 0.0);
	float wriggle = sin(here * 17.0 + luck * 20.0);
	float angle = m.seed + (float(i) + luck) * TAU / 18.0 + here * 0.7 + wriggle * 0.09;
	float far = m.size * (0.55 + 0.42 * luck) * (1.0 - clamp(here, 0.0, 0.93));
	vec3 way = brood_round(angle, 1.0, 0.0);
	vec3 across = vec3(-way.z, 0.0, way.x);
	float bore = smoothstep(0.82, 1.0, s);
	q.at = way * far + vec3(0.0, 0.18 - 0.35 * bore, 0.0);
	// It points the way it crawls.
	q.axis = normalize(-way + across * (0.6 + 0.9 * cos(here * 17.0 + luck * 20.0)) * 0.6 - vec3(0.0, bore * 1.5, 0.0));
	float shown = smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.93, 1.0, s));
	if (is_trail) {
		q.scale = vec3(0.55, 0.05, 0.03) * shown;
		q.at.y = 0.06;
		q.taper = 0.9;
		q.glow = brood_amber(0.22) * (1.0 - s * 0.5);
	} else {
		q.scale = vec3(0.38, 0.22, 0.17) * (0.8 + 0.5 * luck) * shown;
		q.taper = 0.6;
		q.color = mix(IRON * 2.2, BODY[BROOD] * 0.7, luck * 0.7);
		q.glow = brood_amber(0.4 + 0.5 * bore);
		q.crust = 1.0 - 0.6 * bore;
	}
	return q;
}

/// A seed pod cracks open, and a young drone climbs out.
Piece brood_hatch(Moment m) {
	Piece q = nothing();
	if (!m.is_piece || m.k >= 16) {
		return q;
	}
	float size = 1.05 + 0.3 * clamp((m.size - 1.4) / 1.4, 0.0, 1.0);
	// The pod lies before the unit, on the side of the camera, so that the unit does not hide it.
	vec3 front = vec3(sin(m.seed) * 1.3, 0.0, 2.9);
	float open = smoothstep(0.18, 0.38, m.t);
	float gone = 1.0 - smoothstep(0.7, 1.0, m.t);
	if (m.k < 5) {
		// Five shells of the pod. They stand closed, and then they fall open.
		float angle = m.seed + (float(m.k) + 0.3 * m.luck.x) * TAU / 5.0;
		vec3 way = brood_round(angle, 1.0, 0.0);
		float grow = smoothstep(0.0, 0.14, m.t);
		q.axis = normalize(way * (-0.45 + 1.5 * open) + vec3(0.0, 1.0 - 0.75 * open, 0.0));
		q.side = vec3(-way.z, 0.0, way.x);
		q.scale = vec3(0.72, 0.34, 0.08) * size * grow * gone * (0.75 + 0.4 * m.luck.y);
		q.at = front + way * (0.45 + 0.35 * open) * size + q.axis * q.scale.x * 0.9;
		q.taper = 0.9;
		q.color = mix(IRON * 1.5, BODY[BROOD] * 0.7, m.luck.z);
		q.glow = brood_amber(0.85) * open * gone;
		q.crust = 0.9;
		return q;
	}
	if (m.k < 9) {
		float s = clamp((m.t - 0.22) / 0.78, 0.0, 1.0);
		vec3 way = brood_round(m.seed * 3.0, 1.0, 0.0);
		vec3 at = front + way * 2.2 * s * s + vec3(0.0, 0.5 + 3.2 * sqrt(s), 0.0);
		q = brood_drone(m.k - 5, at, normalize(way + vec3(0.0, 1.0 - s, 0.0)), 0.6 * sin(m.age * 60.0), size);
		q.scale *= step(0.001, s) * (1.0 - smoothstep(0.75, 1.0, m.t));
		return q;
	}
	if (m.k == 9) {
		float swell = smoothstep(0.0, 0.2, m.t) * (1.0 - open);
		q.at = front + vec3(0.0, 0.5 * size, 0.0);
		q.axis = vec3(0.0, 1.0, 0.0);
		q.scale = vec3(0.45, 0.30, 0.30) * size * swell;
		q.taper = 0.6;
		q.glow = brood_amber(0.8 + 0.2 * sin(m.age * 40.0));
		return q;
	}
	// Little seeds crawl to the shell and bore in.
	float angle = m.seed + float(m.k) * 2.4;
	float s = min(m.t / 0.45, 1.0);
	float far = (2.6 - 2.2 * s * s) * size;
	q.at = front + brood_round(angle + 0.25 * sin(s * 11.0 + float(m.k)), far, 0.14);
	q.axis = -brood_round(angle, 1.0, 0.0);
	q.scale = vec3(0.32, 0.18, 0.14) * size * (1.0 - smoothstep(0.85, 1.0, s));
	q.taper = 0.8;
	q.color = IRON * 1.5;
	q.glow = brood_amber(0.65);
	q.crust = 0.7;
	return q;
}

/// The threads shoot out from the middle to the legs.
Piece brood_shoot(Moment m) {
	Piece q = nothing();
	if (!m.is_piece || m.k >= 16) {
		return q;
	}
	int i = m.k / 2;
	float luck = chance(m.seed / TAU * 7.3 + float(i) * 1.7);
	float angle = m.seed + (float(i) + (luck - 0.5) * 0.45) * TAU / float(BROOD_LEGS);
	float s = min(m.age / (0.16 + 0.08 * luck), 1.0);
	float gone = 1.0 - smoothstep(0.2, 0.4, m.age);
	float far = m.size * 0.80 * (1.0 - (1.0 - s) * (1.0 - s));
	vec3 head = brood_round(angle, far, 0.5 + sin(s * PI) * 1.1);
	if (m.k % 2 == 0) {
		q = brood_bar(vec3(0.0, 0.5, 0.0), head, 0.05, 0.05);
		q.glow = brood_amber(0.9);
		q.scale.yz *= gone;
		q.scale.x *= step(0.001, gone);
	} else {
		q.at = head;
		q.axis = brood_round(angle, 1.0, 0.0);
		q.scale = vec3(0.45, 0.17, 0.17) * gone;
		q.taper = 0.8;
		q.glow = brood_amber(1.0);
	}
	return q;
}

/// The web: black iron legs at the edge, and loose threads that pull tight when it closes.
Piece brood_web(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	const float CLOSES = 1.3;
	float since = m.age - CLOSES;
	float tight = smoothstep(-0.06, 0.08, since);
	float snapped = step(0.0, since) * exp(-max(since, 0.0) * 4.0);
	float hold = step(0.0, since) * (1.0 - smoothstep(1.4, 1.7, since));
	float ending = smoothstep(m.lasts - 0.4, m.lasts, m.age);
	// 16 pieces are legs, 14 run from the middle, and 6 connect those.
	bool is_leg = m.k < 16;
	bool is_ray = !is_leg && m.k < 30;
	int i = is_leg ? m.k / 2 : (is_ray ? (m.k - 16) / 2 : m.k - 30);
	if (!is_leg) {
		i += int(i >= BROOD_BROKEN);
	}
	float luck = chance(m.seed / TAU * 7.3 + float(i) * 1.7);
	float angle = m.seed + (float(i) + (luck - 0.5) * 0.45) * TAU / float(BROOD_LEGS);
	if (is_leg) {
		float up = smoothstep(0.06 * luck, 0.18 + 0.06 * luck, m.age);
		float pull = snapped * 0.5;
		float high = (2.8 + 1.1 * luck) * up * (1.0 - ending) + pull * 0.5;
		vec3 anchor = brood_round(angle, m.size * 0.80, 0.25 * up);
		vec3 knee = brood_round(angle + 0.17, m.size * (0.96 - 0.04 * pull), high);
		vec3 foot = brood_round(angle + 0.04, m.size * 1.15, -0.1);
		bool is_shin = m.k % 2 == 1;
		if (i == BROOD_BROKEN) {
			// One leg is broken: a stump, and the rest lies beside it.
			knee = brood_round(angle + 0.02, m.size * 0.99, 0.7 * up);
			if (!is_shin) {
				q = brood_bar(foot, knee, 0.26, 0.21);
				q.taper = 0.2;
			} else {
				q = brood_bar(brood_round(angle + 0.13, m.size * 0.95, 0.1), brood_round(angle - 0.03, m.size * 0.74, 0.1), 0.19, 0.15);
				q.taper = 0.85;
				q.scale *= up * (1.0 - ending);
			}
		} else if (is_shin) {
			q = brood_bar(knee, foot, 0.36, 0.27);
			q.taper = 0.85;
		} else {
			q = brood_bar(anchor, knee, 0.22, 0.20);
			q.taper = -0.6;
		}
		q.scale *= step(0.01, up) * (1.0 - smoothstep(m.lasts - 0.1, m.lasts, m.age));
		q.color = mix(IRON * 1.6, METAL[BROOD] * 0.5, is_shin ? 0.05 : 0.25);
		q.glow = brood_amber(0.4) * (0.06 + 0.12 * hold + 0.6 * snapped);
		q.crust = 1.0;
		return q;
	}
	float spun = smoothstep(0.08, 0.28, m.age) * (1.0 - ending);
	float high = 0.22 + 0.22 * tight * (1.0 - ending);
	float slack = 1.0 - 0.75 * tight;
	vec3 hub = vec3(cos(m.seed * 1.7) * 1.5, high + 0.15 * tight, sin(m.seed * 1.7) * 1.5);
	vec3 anchor = brood_round(angle, m.size * 0.80, 0.3 + 0.2 * tight);
	vec3 across = brood_round(angle + PI * 0.5, 1.0, 0.0);
	// Loose threads hang to the side and quiver.
	vec3 sag = mix(hub, anchor, 0.35 + 0.35 * luck) + across * (i % 2 == 0 ? 1.0 : -1.0) * (0.5 + 1.1 * luck) * slack;
	sag.y = mix(high, 0.08, slack) + sin(m.age * 40.0 + luck * 20.0) * 0.12 * snapped;
	if (is_ray) {
		q = m.k % 2 == 0 ? brood_bar(hub, sag, 0.07 + 0.07 * luck, 0.06) : brood_bar(sag, anchor, 0.05, 0.045);
	} else {
		int next = (i + 1) % BROOD_LEGS;
		if (next == BROOD_BROKEN) {
			next = (next + 1) % BROOD_LEGS;
		}
		float other = chance(m.seed / TAU * 7.3 + float(next) * 1.7);
		float next_angle = m.seed + (float(next) + (other - 0.5) * 0.45) * TAU / float(BROOD_LEGS);
		vec3 from = mix(hub, anchor, 0.42 + 0.46 * luck);
		vec3 to = mix(hub, brood_round(next_angle, m.size * 0.80, 0.3), 0.42 + 0.46 * chance(other + 0.4));
		q = brood_bar(from, to, 0.048, 0.035);
	}
	q.scale *= vec3(1.0, spun, spun);
	q.scale.x *= step(0.01, spun);
	// A bead of heat runs along the threads.
	float bead = pow(0.5 + 0.5 * sin(m.age * 7.0 - float(m.k) * 1.9), 6.0);
	float heat = 0.16 + 0.25 * bead + 0.16 * hold + 0.6 * snapped + 0.05 * float(m.k % 3);
	q.scale.yz *= 1.0 + 0.4 * snapped;
	q.color = BODY[BROOD] * 0.6;
	q.glow = brood_amber(heat) * (1.0 - 0.6 * ending);
	q.crust = 0.3 * (1.0 - tight);
	return q;
}

/// The hive: halves of casting moulds around an amber heart, clamped with black hoops. It grows out
/// of the ground, breathes, and falls apart. Young drones circle it.
Piece brood_hive(Moment m) {
	Piece q = nothing();
	if (!m.is_piece) {
		return q;
	}
	float left = m.lasts - m.age;
	float apart = 1.0 - smoothstep(0.0, 0.8, left);
	float breath = sin(m.age * 2.6);
	float grow = 1.0 - pow(1.0 - min(m.age / 0.8, 1.0), 3.0);
	float sunk = (1.0 - grow) * 5.0 + smoothstep(0.55, 1.0, apart) * 1.6;
	// All of it is this much larger than the numbers below.
	const float BIG = 1.28;
	if (m.k < 11) {
		// Six mould halves below, five above them, leaning in.
		bool is_top = m.k >= 6;
		int i = is_top ? m.k - 6 : m.k;
		int count = is_top ? 5 : 6;
		float angle = m.seed + (float(i) + (is_top ? 0.5 : 0.0)) * TAU / float(count) + (m.luck.x - 0.5) * 0.15;
		vec3 way = brood_round(angle, 1.0, 0.0);
		float lean = (is_top ? -0.55 : -0.08) + apart * apart * (1.2 + m.luck.y);
		q.axis = normalize(way * lean + vec3(0.0, 1.0, 0.0));
		q.side = vec3(-way.z, 0.0, way.x);
		float tall = (is_top ? 0.78 : 0.92) * (0.88 + 0.24 * m.luck.z);
		q.scale = vec3(tall, is_top ? 0.58 : 0.72, 0.24);
		float far = (is_top ? 1.08 : 1.45) + 0.07 * breath * (is_top ? -0.6 : 1.0) + apart * apart * 1.5;
		float high = (is_top ? 2.35 : 0.85) - apart * apart * (is_top ? 2.2 : 0.65);
		q.at = way * far + vec3(0.0, high - sunk, 0.0);
		q.taper = is_top ? 0.55 : 0.18;
		q.color = (i % 3 == 1 ? BODY[BROOD] * 0.22 : IRON * (0.8 + 0.9 * m.luck.y));
		q.glow = brood_amber(is_top ? 0.02 : 0.04 + 0.03 * breath) * (1.0 - apart);
		q.crust = 1.0;
		q.at *= BIG;
		q.scale *= BIG;
		return q;
	}
	if (m.k < 22) {
		// Two black hoops: six parts below, five above.
		bool is_top = m.k >= 17;
		int i = is_top ? m.k - 17 : m.k - 11;
		float count = is_top ? 5.0 : 6.0;
		float angle = m.seed + (float(i) + (is_top ? 0.5 : 0.0)) * TAU / count;
		float far = (is_top ? 1.42 : 1.72) + 0.07 * breath * (is_top ? -0.6 : 1.0) + apart * (0.9 + m.luck.x);
		float high = (is_top ? 2.15 + 0.15 * sin(angle) : 1.05 - 0.18 * sin(angle)) - sunk - apart * apart * (is_top ? 2.0 : 0.9);
		float span = PI / count * 1.05;
		q = brood_bar(brood_round(angle - span, far, high), brood_round(angle + span, far, high + apart * (m.luck.y - 0.5)), 0.17, 0.11);
		q.color = SOOT * 1.8;
		q.glow = vec3(0.0);
		q.at *= BIG;
		q.scale *= BIG;
		return q;
	}
	if (m.k < 25) {
		// The heart: lumps of amber that show in the gaps and out of the top.
		float i = float(m.k - 22);
		q.at = vec3(0.0, 0.6 + i * 0.6 - sunk - apart * 1.2 * i, 0.0);
		q.axis = normalize(vec3(0.15 * sin(i * 3.0), 1.0, 0.15 * cos(i * 4.0)));
		q.scale = vec3(0.55, 0.80 - 0.22 * i, 0.80 - 0.22 * i) * (1.0 + 0.06 * breath) * (1.0 - apart);
		q.taper = i > 1.5 ? 0.7 : 0.15;
		q.color = BODY[BROOD] * 0.3;
		q.glow = brood_amber(0.36 + 0.12 * breath);
		q.crust = 0.25;
		q.at *= BIG;
		q.scale *= BIG;
		return q;
	}
	if (m.k < 27) {
		// Two clamps like tongs that stand beside it.
		float angle = m.seed + 0.9 + float(m.k - 25) * 2.6;
		q = brood_bar(brood_round(angle, 2.6 + apart, 0.0), brood_round(angle, 1.2 + apart * 2.0, 2.6 * (1.0 - apart) - sunk), 0.12, 0.12);
		q.taper = 0.5;
		q.color = mix(IRON, METAL[BROOD], 0.3);
		q.glow = brood_amber(0.12);
		q.crust = 1.0;
		q.at *= BIG;
		q.scale *= BIG;
		return q;
	}
	int i = (m.k - 27) / 3;
	int part = (m.k - 27) % 3;
	float turn = m.seed + float(i) * TAU / 3.0 + m.age * (1.9 + 0.3 * float(i));
	float far = 3.5 + 0.5 * sin(m.age * 1.7 + float(i) * 2.0) + apart * 3.0;
	vec3 at = brood_round(turn, far * grow, 1.1 + 0.5 * sin(m.age * 3.0 + float(i) * 2.5) + apart * 3.0);
	vec3 ahead = brood_round(turn + PI * 0.5, 1.0, 0.0);
	q = brood_drone(part == 0 ? 1 : part + 1, at, ahead, 0.15 + 0.45 * sin(m.age * 45.0), 1.05);
	q.scale *= grow * step(0.01, left - 0.05) * (1.0 - smoothstep(0.7, 1.0, apart));
	return q;
}

Piece brood_piece(Moment m) {
	if (m.motion == FALL) {
		return brood_dive(m);
	}
	if (m.motion == BURST || m.motion == RING) {
		if (m.is_flash) {
			Piece q = flash(m);
			q.scale *= 0.45;
			return q;
		}
		if (m.is_dust) {
			return dust(m, vec3(0.050, 0.038, 0.020), 0.55);
		}
		return m.motion == RING ? brood_snap(m) : brood_hit_ground(m);
	}
	if (m.motion == INWARD) {
		return brood_call(m);
	}
	if (m.motion == HIT) {
		return brood_hatch(m);
	}
	if (m.motion == BLESS) {
		return brood_shoot(m);
	}
	if (m.motion == STAND) {
		return brood_web(m);
	}
	if (m.motion == HOVER) {
		return brood_hive(m);
	}
	return common_piece(m);
}
