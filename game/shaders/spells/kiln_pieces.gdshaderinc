// Kiln: lumps of slag and plates of fired clay, white inside when they fly, and black with red
// cracks when they lie.

Piece kiln_piece(Moment m) {
	if (m.motion == BURST || m.motion == GREAT) {
		if (m.is_flash && m.motion == GREAT) {
			// A column of melt shoots up and falls back.
			float s = min(m.t / 0.45, 1.0);
			float high = min(m.size * 0.9, 6.5) * sin(min(s * 1.3, 1.0) * PI * 0.5) * (1.0 - s * s);
			Piece q = nothing();
			q.at = vec3(0.0, high * 0.7, 0.0);
			q.scale = vec3(high, 0.9, 0.9) * (1.0 - s * 0.6) * step(s, 0.99);
			q.scale.x = high;
			q.glow = ember(KILN, 1.0 - 0.5 * s);
			return q;
		}
		if (m.is_flash) {
			return flash(m);
		}
		if (m.is_dust) {
			return dust(m, vec3(0.050, 0.042, 0.040), 0.75);
		}
		if (m.motion == GREAT && m.k < 14) {
			// The ground breaks up around the hole. Its plates stand there like a crown, and then sink.
			float angle = m.number * TAU * PIECES / 14.0 + m.seed;
			vec2 way = vec2(cos(angle), sin(angle));
			float up = smoothstep(0.0, 0.10, m.t) * (1.0 - smoothstep(0.55, 1.0, m.t));
			float length_ = min(m.size * 0.26, 1.9) * (0.6 + 0.8 * m.luck.y);
			Piece q = nothing();
			q.axis = upward(way, 1.1);
			q.at = vec3(way.x, 0.0, way.y) * m.size * (0.52 + 0.16 * m.luck.x) + q.axis * length_ * (1.6 * up - 1.0);
			q.side = vec3(-way.y, 0.0, way.x);
			q.scale = vec3(length_, length_ * 0.62, 0.20) * step(0.01, up);
			q.taper = 0.55;
			q.color = mix(IRON, BODY[KILN], 0.35 + 0.5 * m.luck.z);
			q.glow = ember(KILN, 0.9 - 0.7 * m.t) * up;
			q.crust = 0.75;
			return q;
		}
		float size = min(m.size * 0.16, m.motion == GREAT ? 0.95 : 0.60);
		return debris(m, vec3(1.0, 0.78, 0.62) * size, mix(SOOT * 2.0, BODY[KILN], m.luck.x), min(m.size * 0.5, 4.2));
	}
	if (m.motion == RING) {
		return m.is_flash ? flash(m) : lifted(m, 0.25 + 0.68 * m.out_, min(m.size * 0.26, 1.5));
	}
	if (m.motion == FALL || m.motion == STAND) {
		// The plates rattle and come up, more and more.
		Piece q = nothing();
		float up = m.t * m.t * (m.motion == STAND ? 0.5 : 1.0);
		float shake = sin(m.age * 55.0 + m.luck.x * 40.0) * m.t;
		q.at = on_area(m, m.out_ * 0.92, up * (0.25 + 1.3 * m.luck.y) + 0.10 * shake - 0.12);
		q.axis = normalize(vec3(m.luck.y - 0.5, 0.35 + 0.15 * shake, m.luck.z - 0.5));
		q.scale = vec3(0.55, 0.45, 0.17) * (0.6 + 0.6 * m.luck.z) * smoothstep(0.05, 0.35, m.t) * float(m.is_piece);
		q.taper = 0.3;
		q.color = mix(IRON, BODY[KILN], m.luck.x * 0.7);
		q.glow = ember(KILN, m.t) * m.t;
		q.crust = 1.0 - 0.5 * m.t;
		return q;
	}
	if (m.motion == FLY) {
		Piece q = nothing();
		if (!m.is_piece) {
			return q;
		}
		if (m.k < 9) {
			// A lump of slag: it cooled from outside, and its skin has burst.
			float turn = m.age * 9.0 + m.luck.x * TAU;
			q.at = vec3(0.1 + 0.5 * (m.luck.z - 0.5), 0.34 * cos(turn), 0.34 * sin(turn)) * step(1.0, float(m.k));
			q.axis = normalize(vec3(1.0, 0.7 * sin(turn), 0.7 * cos(turn)));
			q.scale = vec3(0.62, 0.48, 0.44) * (m.k == 0 ? 1.15 : 0.6 + 0.4 * m.luck.y);
			q.taper = 0.25;
			q.color = mix(SOOT * 2.0, BODY[KILN], m.luck.y);
			q.glow = ember(KILN, 0.95);
			q.crust = m.k == 0 ? 0.0 : 0.85;
			return q;
		}
		// Drops fall behind it and go out.
		float s = fract(m.age * 2.6 + m.luck.x);
		q.at = vec3(-0.5 - 5.0 * s, -1.5 * s * s + (m.luck.y - 0.5) * 0.6, (m.luck.z - 0.5) * (0.7 + 1.2 * s));
		q.axis = normalize(vec3(-1.0, -0.6 * s, 0.0));
		q.scale = vec3(0.36, 0.15, 0.15) * (1.0 - s) * step(m.number, 0.7);
		q.taper = 0.7;
		q.glow = ember(KILN, 0.95 - 0.8 * s);
		return q;
	}
	if (m.motion == FIRE) {
		// Tongues of fire that lean with the wind of the breath, and bits of burning coal.
		Piece q = nothing();
		float s = clamp(m.t * 1.4 - 0.4 * m.luck.y, 0.0, 1.0);
		q.at = on_area(m, m.out_ * (0.4 + 0.5 * s), -1.0 + 1.9 * s * (0.4 + m.luck.z));
		q.axis = normalize(vec3(m.way.x * 0.5 + 0.3 * sin(m.age * 18.0 + m.luck.x * 9.0), 1.0, m.way.y * 0.5));
		bool is_coal = m.k % 4 == 0;
		q.scale = (is_coal ? vec3(0.13, 0.11, 0.09) : vec3(0.78, 0.26, 0.22)) * sin(s * PI) * m.size * 0.55 * step(m.number, 0.6) * float(m.is_piece);
		q.taper = is_coal ? 0.2 : 1.0;
		q.color = SOOT;
		q.glow = ember(KILN, 1.0 - 0.75 * s);
		return q;
	}
	if (m.motion == HOVER) {
		float end = 1.0 - smoothstep(0.6, 1.0, m.t);
		Piece q = nothing();
		if (m.k % 3 == 0) {
			// Cold pieces of crust drift in the melt and tilt.
			vec2 drift = vec2(sin(m.age * 0.5 + m.luck.x * 9.0), cos(m.age * 0.4 + m.luck.y * 9.0)) * 0.35;
			q.at = on_area(m, m.out_ * 0.82, 0.02) + vec3(drift.x, 0.0, drift.y);
			q.axis = normalize(vec3(1.0, 0.12 * sin(m.age * 1.4 + m.luck.z * 9.0), m.luck.z - 0.5));
			q.side = normalize(cross(q.axis, vec3(0.12 * cos(m.age * 1.1 + m.luck.x * 9.0), 1.0, 0.0)));
			q.scale = vec3(0.70, 0.55, 0.13) * (0.5 + 0.8 * m.luck.y) * end;
			q.color = mix(SOOT * 2.0, BODY[KILN] * 0.6, m.luck.y);
			q.glow = ember(KILN, 0.6) * (1.0 - m.t);
			q.crust = 1.0;
			return q;
		}
		// Small flames.
		float s = fract(m.age * (0.8 + 0.5 * m.luck.y) + m.luck.z);
		q.at = on_area(m, m.out_ * 0.88, s * 1.4);
		q.axis = normalize(vec3(0.25 * sin(m.age * 6.0 + m.luck.x * 20.0), 1.0, 0.2));
		q.scale = vec3(0.55, 0.15, 0.15) * (1.0 - s) * smoothstep(0.0, 0.2, s) * end;
		q.taper = 1.0;
		q.glow = ember(KILN, 1.0 - s);
		return q;
	}
	return common_piece(m);
}
