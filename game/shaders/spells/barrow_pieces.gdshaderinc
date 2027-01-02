// Barrow: the wreck yard. A grab of scrap on its chain, jaws of a bucket, and a load of gears,
// girders and plates in chipped moss green and ochre.

const vec3 BARROW_PAINT = vec3(0.062, 0.105, 0.030);
const vec3 BARROW_OCHRE = vec3(0.205, 0.120, 0.022);
const vec3 BARROW_SCRAPE = vec3(0.115, 0.038, 0.014);

/// A block from one point to another. `width` is across on the ground, `thick` is the other way.
Piece barrow_bar(vec3 a, vec3 b, float width, float thick, vec3 color) {
	Piece q = nothing();
	vec3 way = b - a;
	float far_ = length(way);
	q.at = (a + b) * 0.5;
	q.axis = way / max(far_, 0.001);
	q.side = cross(abs(q.axis.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), q.axis);
	q.side = normalize(q.side);
	q.scale = vec3(far_ * 0.5, width, thick);
	q.color = color;
	return q;
}

/// Acid that shows where the paint is torn.
Piece barrow_torn(Piece q, float heat) {
	q.glow = ember(BARROW, heat);
	q.crust = 1.0;
	return q;
}

/// The grab in flight. The first axis is ahead. Its fingers are open at the front: two in green, one
/// that was replaced by ochre iron and is bent, and a short one below.
Piece barrow_grab_small(Moment m) {
	if (!m.is_piece || m.k > 14) {
		return nothing();
	}
	if (m.k == 0) {
		// The wrist.
		return barrow_torn(barrow_bar(vec3(-1.05, 0.0, 0.0), vec3(-0.40, 0.0, 0.0), 0.34, 0.30, BARROW_PAINT), 0.1);
	}
	if (m.k == 1) {
		return barrow_bar(vec3(-0.48, 0.0, 0.0), vec3(-0.22, 0.0, 0.0), 0.62, 0.34, BARROW_OCHRE);
	}
	if (m.k == 2) {
		Piece q = barrow_bar(vec3(-0.25, 0.25, 0.0), vec3(0.15, 0.25, 0.05), 0.18, 0.14, IRON);
		q.glow = ember(BARROW, 0.5 + 0.1 * sin(m.age * 30.0));
		return q;
	}
	int finger = (m.k - 3) / 3;
	int part = (m.k - 3) % 3;
	// Where it points to from the wrist, seen from behind: up is y, right is x.
	vec2 way = finger == 0 ? vec2(1.0, 0.18) : finger == 1 ? vec2(-0.96, 0.12) : finger == 2 ? vec2(-0.25, 0.9) : vec2(0.2, -0.85);
	vec3 out_ = vec3(0.0, way.y, way.x);
	float open = 1.0 + 0.10 * sin(m.age * 19.0 + float(finger) * 2.0);
	float long_ = finger == 2 ? 1.15 : finger == 3 ? 0.65 : 1.0;
	vec3 root = vec3(-0.30, 0.0, 0.0) + out_ * 0.34;
	vec3 elbow = vec3(0.30 * long_, 0.0, 0.0) + out_ * 1.40 * open * long_;
	vec3 tip = vec3(1.50 * long_, 0.0, 0.0) + out_ * 0.72 * open;
	if (finger == 2) {
		// The bent one does not close with the others.
		tip = elbow + vec3(0.80, 0.22, -0.40);
	}
	vec3 paint = finger == 2 ? BARROW_OCHRE : finger == 1 ? BARROW_PAINT * 0.8 : BARROW_PAINT * 1.15;
	if (part == 0) {
		return barrow_bar(root, elbow, 0.20, 0.17, paint * 1.4);
	}
	if (part == 1) {
		Piece q = barrow_bar(elbow - (tip - elbow) * 0.08, tip, 0.24, 0.16, finger == 2 ? BARROW_SCRAPE : mix(IRON, paint, 0.55));
		q.taper = 0.92;
		return q;
	}
	// The bolt of the joint.
	return barrow_bar(elbow - vec3(0.17, 0.0, 0.0), elbow + vec3(0.17, 0.0, 0.0), 0.20, 0.21, finger == 2 ? IRON : BARROW_OCHRE * 0.8);
}

/// Units are large, and so is the claw that catches them.
Piece barrow_grab(Moment m) {
	Piece q = barrow_grab_small(m);
	q.at = q.at * 1.9 - vec3(0.5, 0.0, 0.0);
	q.scale *= 1.9;
	return q;
}

/// Flakes of paint and rust that spring off and fall. `ground` is its height.
Piece barrow_flake(Moment m, float reach, float ground) {
	Piece q = nothing();
	float s = m.t;
	vec3 way = normalize(vec3(m.way.x, 0.2, m.way.y));
	q.at = way * (0.5 + reach * (0.35 + 0.65 * m.luck.x) * (1.0 - pow(1.0 - s, 2.5)));
	q.at.y = max(q.at.y + 2.6 * s * (0.3 + m.luck.z) - 4.5 * s * s, ground);
	q.axis = normalize(vec3(cos(s * 14.0 + m.luck.x * 9.0), sin(s * 11.0 + m.luck.y * 9.0), m.luck.z - 0.5));
	q.scale = vec3(0.42, 0.28, 0.08) * (0.6 + 0.8 * m.luck.y) * (1.0 - s * s) * float(m.is_piece);
	q.taper = 0.6;
	float sort = fract(m.luck.y * 7.0);
	q.color = sort < 0.45 ? BARROW_PAINT * 1.4 : sort < 0.75 ? BARROW_SCRAPE * 1.3 : BARROW_OCHRE;
	q.glow = ember(BARROW, 0.9) * step(0.85, m.luck.x) * (1.0 - s);
	return q;
}

/// The grab closes around its catch: four crooked fingers from four sides.
Piece barrow_bite(Moment m) {
	float ground = -1.15;
	float shut = smoothstep(0.0, 0.22, m.t);
	float gone = smoothstep(0.80, 1.0, m.t);
	if (m.k < 12) {
		if (!m.is_piece) {
			return nothing();
		}
		int finger = m.k / 3;
		int part = m.k % 3;
		float angle = m.seed + float(finger) * 1.57 + (chance(float(finger) + m.seed) - 0.5) * 0.7;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		float reach = mix(3.6, 2.2, shut * shut) + gone * 0.5;
		vec3 root = way * (reach + 0.75) + vec3(0.0, -0.45, 0.0);
		vec3 elbow = way * (reach + 0.25) + vec3(0.0, 1.20, 0.0);
		vec3 tip = way * (reach - 0.90) + vec3(0.0, 0.40, 0.0);
		vec3 paint = finger == 2 ? BARROW_OCHRE : BARROW_PAINT * (0.9 + 0.2 * float(finger));
		Piece q;
		if (part == 0) {
			q = barrow_torn(barrow_bar(root, elbow, 0.22, 0.20, paint), 0.12);
		} else if (part == 1) {
			q = barrow_bar(elbow, tip, 0.22, 0.18, mix(IRON, paint, 0.6));
			q.taper = 0.92;
		} else {
			q = barrow_bar(elbow - way * 0.18, elbow + way * 0.18, 0.24, 0.24, IRON);
		}
		q.at = q.at * 1.5 + vec3(0.0, 0.3, 0.0);
		q.scale *= vec3(1.5, 2.0, 2.0) * (1.0 - gone);
		q.at.y -= gone * 1.2;
		return q;
	}
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= 0.55;
		q.at.y = 0.4;
		return q;
	}
	return m.is_dust ? nothing() : barrow_flake(m, 5.0, ground);
}

/// The maw: the two lips of a bucket come up beside the victim, full of teeth, and bite.
Piece barrow_maw(Moment m) {
	float ground = -1.15;
	float shut = smoothstep(0.0, 0.24, m.t);
	float gone = smoothstep(0.80, 1.0, m.t);
	if (m.k < 18) {
		if (!m.is_piece) {
			return nothing();
		}
		float jaw = m.k < 9 ? 1.0 : -1.0;
		int n = m.k % 9;
		// Four teeth above, five below, so that they do not mirror each other.
		float teeth_ = jaw > 0.0 ? 5.0 : 4.0;
		bool is_tooth = float(n) < teeth_;
		float place_ = is_tooth ? (float(n) + 0.5) / teeth_ : (float(n) - teeth_ + 0.5) / (9.0 - teeth_);
		float angle = m.seed + (jaw > 0.0 ? 0.0 : PI) + (place_ - 0.5) * 2.0;
		vec3 way = vec3(cos(angle), 0.0, sin(angle));
		vec3 along = vec3(-way.z, 0.0, way.x);
		float reach = mix(5.0, 3.3, shut * shut) + gone * 0.5;
		float up = smoothstep(0.0, 0.10, m.t) * (1.0 - gone);
		Piece q;
		if (is_tooth) {
			float high = 2.1 + 1.3 * chance(float(m.k) + m.seed);
			vec3 foot = way * (reach + 0.1) + vec3(0.0, ground + 0.9, 0.0);
			vec3 tip = way * (reach + 0.9 - 2.0 * shut) + vec3(0.0, ground + 0.9 + high, 0.0);
			q = barrow_bar(foot, tip, 0.62, 0.48, chance(float(m.k) * 3.0 + m.seed) < 0.3 ? BARROW_SCRAPE : IRON * 2.2);
			q.side = along;
			q.taper = 0.93;
		} else {
			// The lip: plates of the bucket, side by side.
			float half_ = reach * 2.0 / (9.0 - teeth_) * 0.54;
			vec3 middle = way * (reach + 0.45) + vec3(0.0, ground + 0.65, 0.0);
			q = barrow_bar(middle - along * half_, middle + along * half_, 0.20, 0.42, n % 3 == 1 ? BARROW_OCHRE : BARROW_PAINT);
			q.side = normalize(vec3(0.0, 1.0, 0.0) + way * 0.7);
			q.scale = vec3(q.scale.x, 1.05, 0.40);
			q = n == int(teeth_) + 1 ? barrow_torn(q, 0.25) : q;
		}
		q.scale *= up;
		q.at.y -= gone * 2.0;
		return q;
	}
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= 0.6;
		return q;
	}
	if (m.is_dust) {
		Piece q = dust(m, vec3(0.055, 0.045, 0.030), 0.9);
		q.at.y += ground;
		return q;
	}
	return barrow_flake(m, 6.5, ground);
}

// The load of the avalanche is made of nine wrecks: 0 a gear, 1 and 2 girders, 3 a bucket, 4 half a
// gear, 5 to 8 plates.

/// Which wreck the piece belongs to, and its number in it.
ivec2 barrow_part(int k) {
	if (k < 10) {
		return ivec2(0, k);
	}
	if (k < 16) {
		return ivec2(1 + (k - 10) / 3, (k - 10) % 3);
	}
	if (k < 22) {
		return ivec2(3, k - 16);
	}
	if (k < 27) {
		return ivec2(4, k - 22);
	}
	return ivec2(5 + k - 27, 0);
}

/// Where a wreck lands. The same in the fall and in the impact, because both have the same seed.
vec3 barrow_spot(Moment m, int part) {
	float angle = m.seed + float(part) * 2.4;
	float share = part == 0 ? 0.40 : part == 1 ? 0.60 : part == 2 ? 0.62 : part == 3 ? 0.44 : part == 4 ? 0.74 : 0.30 + 0.14 * float(part - 5) + 0.06;
	return vec3(cos(angle), 0.0, sin(angle)) * m.size * share;
}

vec3 barrow_tilted(vec3 v, float tilt, float yaw) {
	vec2 a = turned(v.xy, tilt);
	vec2 b = turned(vec2(a.x, v.z), yaw);
	return vec3(b.x, a.y, b.y);
}

/// One block of a wreck that is whole, at `middle`.
Piece barrow_wreck(Moment m, int part, int n, vec3 middle, float tilt, float yaw) {
	vec3 a = vec3(0.0);
	vec3 b = vec3(0.0);
	float width = 0.2;
	float thick = 0.2;
	float taper = 0.0;
	float torn = 0.0;
	vec3 color = BARROW_PAINT;
	if (part == 0 || part == 4) {
		// A gear: a ring of six, a spoke across and teeth. The broken one has only four of its ring.
		float radius = part == 0 ? 1.75 : 1.35;
		color = part == 0 ? BARROW_OCHRE : BARROW_SCRAPE * 1.2;
		if (n == 6) {
			a = vec3(-radius, 0.0, 0.0);
			b = vec3(radius, 0.0, 0.0);
			width = 0.22;
			thick = 0.16;
			color *= 0.65;
		} else if (n < 6 && (part == 0 || n < 4)) {
			float from = float(n) / 6.0 * TAU;
			float to = float(n + 1) / 6.0 * TAU;
			a = vec3(cos(from), 0.0, sin(from)) * radius * 1.04;
			b = vec3(cos(to), 0.0, sin(to)) * radius * 1.04;
			width = 0.30;
			thick = 0.26;
			torn = n == 2 ? 0.6 : 0.0;
		} else {
			// Teeth: the broken gear has one.
			float at_ = (part == 0 ? float(n - 7) * 2.0 + 0.5 : 1.5) / 6.0 * TAU;
			vec3 way = vec3(cos(at_), 0.0, sin(at_));
			a = way * radius;
			b = way * (radius + 0.75);
			width = 0.32;
			thick = 0.24;
			taper = 0.35;
		}
	} else if (part == 1 || part == 2) {
		// A girder: its web and two flanges, one of them torn off short.
		float long_ = part == 1 ? 2.7 : 2.1;
		color = part == 1 ? BARROW_PAINT : BARROW_SCRAPE;
		float side_ = n == 1 ? 0.36 : n == 2 ? -0.36 : 0.0;
		a = vec3(-long_, 0.0, side_);
		b = vec3(n == 2 ? long_ * 0.55 : long_, n == 1 ? 0.65 : 0.0, side_ * (n == 1 ? 1.5 : 1.0));
		width = n == 0 ? 0.36 : 0.08;
		thick = n == 0 ? 0.09 : 0.32;
		torn = n == 0 ? 0.5 : 0.0;
	} else if (part == 3) {
		// The bucket: back, floor, side wall and three teeth.
		if (n == 0) {
			a = vec3(-0.65, 0.40, -1.35);
			b = vec3(-0.65, 0.40, 1.35);
			width = 0.14;
			thick = 0.70;
			torn = 0.5;
		} else if (n == 1) {
			a = vec3(0.10, -0.20, -1.35);
			b = vec3(0.10, -0.20, 1.35);
			width = 0.80;
			thick = 0.14;
			color *= 0.7;
		} else if (n == 2) {
			a = vec3(-0.65, 0.20, -1.40);
			b = vec3(0.85, -0.10, -1.40);
			width = 0.14;
			thick = 0.48;
			color = BARROW_OCHRE;
		} else {
			float z = float(n - 4) * 0.95;
			a = vec3(0.80, -0.20, z);
			b = vec3(1.75, 0.05, z + 0.1);
			width = 0.26;
			thick = 0.15;
			taper = 0.9;
			color = IRON * 2.6;
		}
	} else {
		// A plate, bent and torn to a point.
		float long_ = 0.8 + 0.5 * chance(float(part));
		a = vec3(-long_, 0.0, 0.0);
		b = vec3(long_, 0.15, 0.2);
		width = long_ * 0.72;
		thick = 0.11;
		taper = 0.4;
		color = part == 5 ? BARROW_PAINT : part == 6 ? BARROW_OCHRE * 0.8 : part == 7 ? IRON * 1.2 : BARROW_PAINT * 0.7;
		torn = 0.45;
	}
	const float LARGE = 1.3;
	vec3 from = barrow_tilted(a, tilt, yaw) * LARGE;
	vec3 to = barrow_tilted(b, tilt, yaw) * LARGE;
	width *= LARGE;
	thick *= LARGE;
	Piece q = barrow_bar(middle + from, middle + to, width, thick, color);
	// The flat faces turn with the wreck.
	q.side = normalize(cross(barrow_tilted(vec3(0.0, 1.0, 0.0), tilt, yaw), q.axis));
	q.taper = taper;
	if (torn > 0.0) {
		// Acid only in a few of them.
		if (part == 0 || part == 3) {
			q = barrow_torn(q, torn * 0.4);
		} else {
			// Rust has eaten into the others.
			q.color = mix(q.color, BARROW_SCRAPE, 0.35 * chance(float(part * 7 + n)));
		}
	}
	return q;
}

/// The load comes down. Below each large wreck its shadow grows.
Piece barrow_load(Moment m) {
	if (!m.is_piece) {
		return nothing();
	}
	float fall = m.t * m.t;
	if (m.k > 30) {
		int which = m.k - 31;
		vec3 spot = barrow_spot(m, which);
		float yaw = chance(float(which) * 5.0 + m.seed) * TAU;
		vec2 size = which == 1 ? vec2(2.8, 0.5) : which == 2 ? vec2(2.2, 0.5) : which == 3 ? vec2(1.1, 1.5) : vec2(1.6, 1.25) * (which == 0 ? 1.15 : 1.0);
		Piece q = nothing();
		q.at = spot + vec3(0.0, 0.05 + 0.012 * float(which), 0.0);
		q.axis = vec3(cos(yaw), 0.0, sin(yaw));
		q.side = vec3(-sin(yaw), 0.0, cos(yaw));
		q.scale = vec3(size * 1.3 * (0.35 + 0.65 * fall), 0.02);
		q.taper = 0.25;
		q.color = SOOT * 0.5;
		return q;
	}
	ivec2 at_ = barrow_part(m.k);
	int part = at_.x;
	float own = chance(float(part) * 5.0 + m.seed);
	// They start at different heights, and all arrive at the same time.
	float high = (1.0 - fall) * (9.0 + 5.0 * chance(float(part) + m.seed));
	vec3 middle = barrow_spot(m, part) * (0.75 + 0.25 * m.t) + vec3(0.0, high + 0.45, 0.0);
	float tumble = (1.0 - m.t) * (own > 0.5 ? 3.5 : -3.5);
	Piece q = barrow_wreck(m, part, at_.y, middle, tumble, own * TAU + tumble * 0.4);
	q.scale *= smoothstep(0.05, 0.2, m.t);
	return q;
}

/// The impact: the wrecks jump once, lie in a heap and sink into the ground.
Piece barrow_heap(Moment m) {
	if (m.is_flash) {
		Piece q = flash(m);
		q.scale *= 0.8;
		return q;
	}
	if (m.is_dust) {
		Piece q = dust(m, vec3(0.062, 0.050, 0.034), 0.95);
		q.at.xz *= 1.15;
		return q;
	}
	if (m.k > 30) {
		Piece q = debris(m, vec3(0.75, 0.45, 0.14), m.luck.y < 0.5 ? BARROW_PAINT : BARROW_SCRAPE, 4.5);
		q.glow *= step(0.6, m.luck.x);
		return q;
	}
	ivec2 at_ = barrow_part(m.k);
	int part = at_.x;
	float own = chance(float(part) * 5.0 + m.seed);
	float hop = min(m.t / 0.26, 1.0);
	float again = clamp((m.t - 0.26) / 0.13, 0.0, 1.0);
	float high = sin(hop * PI) * (1.0 + 1.6 * own) + sin(again * PI) * 0.3;
	float sunk = smoothstep(0.62, 1.0, m.t);
	vec3 middle = barrow_spot(m, part) * (1.0 + 0.12 * (1.0 - pow(1.0 - hop, 2.0)));
	middle.y = 0.40 + high - sunk * 1.3;
	// It lies crooked, each one its own way.
	float rest = (chance(float(part) * 11.0 + m.seed) - 0.5) * 0.55;
	float tilt = rest * hop + sin(hop * PI) * (own - 0.5) * 2.0;
	Piece q = barrow_wreck(m, part, at_.y, middle, tilt, own * TAU + (own - 0.5) * 1.2 * hop);
	q.scale *= 1.0 - smoothstep(0.9, 1.0, m.t);
	return q;
}

Piece barrow_piece(Moment m) {
	if (m.motion == FLY) {
		return barrow_grab(m);
	}
	if (m.motion == HIT) {
		return m.size > 2.1 ? barrow_maw(m) : barrow_bite(m);
	}
	if (m.motion == FALL) {
		return barrow_load(m);
	}
	if (m.motion == GREAT) {
		return barrow_heap(m);
	}
	if (m.motion == BURST || m.motion == RING) {
		// Trampling: plates of the crust jump, and scrap flies.
		if (m.is_flash) {
			return flash(m);
		}
		if (m.is_dust) {
			return dust(m, vec3(0.055, 0.045, 0.030), 0.7);
		}
		if (m.k < 12) {
			Piece q = lifted(m, 0.3 + 0.62 * m.out_, min(m.size * 0.28, 1.2));
			q.color = mix(IRON, BARROW_SCRAPE, m.luck.z);
			q.glow *= 0.5;
			return q;
		}
		return debris(m, vec3(0.55, 0.32, 0.12), m.luck.y < 0.55 ? BARROW_PAINT : BARROW_OCHRE, min(m.size * 0.45, 3.0));
	}
	if (m.motion == INWARD) {
		// Scrap is dragged along the ground into the maw. It rattles, tips in and is gone.
		if (!m.is_piece) {
			return nothing();
		}
		float s = clamp(m.t * 1.6 - m.luck.y * 0.6, 0.0, 1.0);
		float reach = m.size * (0.35 + 0.6 * m.luck.x) * (1.0 - s * s);
		vec2 way = turned(m.way, s * 0.35);
		Piece q = nothing();
		q.at = vec3(way.x * reach, 0.22 + 0.35 * abs(sin(s * 17.0 + m.luck.z * 9.0)) * (1.0 - s), way.y * reach);
		q.axis = upward(turned(way, m.luck.z * 4.0), 0.35 * sin(s * 13.0 + m.luck.x * 9.0));
		q.scale = vec3(0.55, 0.28, 0.10) * (0.6 + 0.8 * m.luck.z) * smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.85, 1.0, s));
		q.taper = 0.5 * m.luck.y;
		q.color = m.k % 3 == 0 ? BARROW_OCHRE : m.k % 3 == 1 ? BARROW_PAINT : BARROW_SCRAPE;
		return barrow_torn(q, 0.3 + 0.6 * s);
	}
	if (m.motion == TRAIL) {
		// Something heavy drags behind: low dust and loose bits that scrape.
		if (m.is_dust) {
			return dust(m, vec3(0.062, 0.050, 0.034), 0.6);
		}
		Piece q = barrow_flake(m, m.size * 1.2, 0.08);
		q.scale *= step(m.number, 0.45);
		return q;
	}
	return common_piece(m);
}
