// The pieces of abilities: what flies, falls or stands. Each is a block that can become a plate, a
// beam or a thorn. They are made of the same burnt metal as the saints.

/// The moment of one piece. All lengths are in meters.
struct Moment {
	int motion;
	int saint;
	/// Radius of the ability, the seconds since it began, and how far it is, from 0 to 1.
	float size;
	float age;
	float t;
	/// The seconds that it lasts, 0 if it has no end.
	float lasts;
	/// The number of this piece from 0 to PIECES - 1, and the same from 0 to 1.
	int k;
	float number;
	/// What kind of piece: a block, a cloud of dust or the flash.
	bool is_piece;
	bool is_dust;
	bool is_flash;
	/// Three random numbers from 0 to 1.
	vec3 luck;
	/// A direction on the ground, and how far out its place is, from 0 to 1. Together they cover the
	/// area evenly.
	vec2 way;
	float out_;
	float is_enemy;
	float seed;
};

struct Piece {
	vec3 at;
	/// The long axis, and the axis of its width. If `side` is zero, any will do.
	vec3 axis;
	vec3 side;
	/// Half the length, width and thickness. Zero hides it.
	vec3 scale;
	/// 0: a block. 1: a thorn with its tip at the end of the axis.
	float taper;
	vec3 color;
	/// Light that comes out of it, and how much of it shows only in cracks.
	vec3 glow;
	float crust;
};

/// The number of pieces in `EffectMeshes.spell`.
const float PIECES = 36.0;

vec2 turned(vec2 v, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// Height of a thrown piece. It is on the ground again at the time `landing`.
float thrown(float t, float landing) {
	float s = min(t / landing, 1.0);
	return 4.0 * s * (1.0 - s);
}

/// A place on the area, `height` above the ground.
vec3 on_area(Moment m, float share, float height) {
	return vec3(m.way.x * m.size * share, height, m.way.y * m.size * share);
}

vec3 upward(vec2 flat_, float y) {
	return normalize(vec3(flat_.x, y, flat_.y));
}

/// Nothing to see.
Piece nothing() {
	return Piece(vec3(0.0), vec3(0.0, 1.0, 0.0), vec3(0.0), vec3(0.0), 0.0, vec3(0.0), vec3(0.0), 0.0);
}

/// A piece of debris: it flies out, lands, lies there and sinks. It is hot at first, and then only in
/// its cracks.
Piece debris(Moment m, vec3 scale, vec3 color, float height) {
	const float LANDING = 0.5;
	float s = min(m.t / LANDING, 1.0);
	float reach = (1.0 - pow(1.0 - s, 1.6)) * (0.25 + 0.72 * m.luck.x);
	float spin = s * (8.0 + 12.0 * m.luck.z) + m.luck.x * 9.0;
	float sunk = smoothstep(0.72, 1.0, m.t);
	Piece q = nothing();
	q.at = on_area(m, reach, 0.10 + thrown(m.t, LANDING) * height * (0.35 + m.luck.y) - sunk * 0.5);
	q.axis = normalize(vec3(cos(spin), sin(spin) * (1.0 - s) * 1.5 + 0.1, m.luck.z - 0.5));
	q.scale = scale * (0.55 + 0.9 * m.luck.z) * (1.0 - sunk) * float(m.is_piece);
	q.taper = 0.35 * m.luck.y;
	q.color = color * (0.6 + 0.8 * m.luck.y);
	q.glow = ember(m.saint, 0.85 - 0.4 * min(m.t * 4.0, 1.0)) * (1.0 - smoothstep(0.25, 0.85, m.t));
	q.crust = smoothstep(0.0, 0.12, m.t);
	return q;
}

/// A plate of the crust that the blow lifts when it comes by. It falls back.
Piece lifted(Moment m, float share, float length_) {
	float reached = 0.8 * (1.0 - pow(1.0 - min(share, 0.999), 0.4));
	float s = clamp((m.t - reached) / 0.34, 0.0, 1.0);
	float up = sin(s * PI) * step(reached, m.t);
	Piece q = nothing();
	q.at = on_area(m, share, -0.25 + 0.75 * up * length_);
	q.axis = upward(m.way * (0.25 + up), 0.35 + 1.2 * up);
	q.side = vec3(-m.way.y, 0.0, m.way.x);
	q.scale = vec3(0.75, 0.62, 0.15) * length_ * (0.6 + 0.7 * m.luck.y) * step(0.02, up) * float(m.is_piece);
	q.taper = 0.45;
	q.color = mix(IRON, BODY[m.saint] * 0.7, m.luck.z * 0.6);
	q.glow = ember(m.saint, 0.7) * up;
	q.crust = 1.0;
	return q;
}

/// What most abilities have, until a saint does it in its own way.
Piece common_piece(Moment m) {
	Piece q = nothing();
	float way = 1.0 - pow(1.0 - m.t, 3.0);
	if (m.motion == STRIKE) {
		// The hit of an attack. The first axis is the direction of the shot: most pieces fly on,
		// a few fly back.
		bool is_back = m.number < 0.14;
		vec3 direction = normalize(vec3(is_back ? -0.7 : 0.55 + 0.6 * m.luck.y, 0.15 + 0.9 * m.luck.z, (m.luck.x - 0.5) * 2.4));
		q.at = direction * m.size * (0.9 + 2.6 * m.luck.y) * way + vec3(0.0, -3.2 * m.t * m.t, 0.0);
		q.axis = normalize(direction - vec3(0.0, 1.4 * m.t, 0.0));
		q.scale = vec3(0.46, 0.15, 0.09) * 0.85 * m.size * (1.0 - m.t * m.t) * step(m.number, 0.5) * float(m.is_piece);
		q.taper = 0.8;
	} else if (m.motion == HIT || m.motion == TRAIL) {
		float reach = m.size * way * (0.35 + 0.65 * m.luck.x);
		vec3 direction = normalize(vec3(m.way.x, 0.25 + m.luck.z, m.way.y));
		q.at = m.motion == HIT ? direction * reach : on_area(m, reach / m.size, 0.1 + thrown(m.t, 0.8) * (0.4 + m.luck.y));
		q.axis = direction;
		q.scale = vec3(0.45, 0.16, 0.10) * (m.motion == HIT ? 0.7 : 1.0) * (1.0 - m.t) * min(m.size, 2.4) * step(m.number, 0.36) * float(m.is_piece);
		q.taper = 0.7;
	} else if (m.motion == INWARD) {
		// All pieces fly to the center and then up.
		float s = clamp(m.t * 1.5 - m.luck.y * 0.5, 0.0, 1.0);
		vec2 bent = turned(m.way, s * s * 1.2);
		float reach = m.size * (0.35 + 0.6 * m.luck.x) * (1.0 - s * s);
		q.at = vec3(bent.x * reach, 0.3 + 3.4 * s * s * s + thrown(s, 1.0) * 0.8, bent.y * reach);
		q.axis = upward(-bent, 0.4);
		q.scale = vec3(0.5, 0.18, 0.12) * 1.4 * smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.85, 1.0, s)) * float(m.is_piece);
		q.taper = 0.6;
	} else if (m.motion == BLESS) {
		// Sparks of its ember rise behind the wave.
		float s = clamp((m.t - m.out_ * 0.35) / 0.65, 0.0, 1.0);
		q.at = on_area(m, m.out_, 0.3 + 3.2 * s * (0.6 + 0.6 * m.luck.y));
		q.scale = vec3(0.55, 0.07, 0.07) * sin(s * PI) * 1.5 * float(m.is_piece);
		q.taper = 1.0;
	}
	q.color = mix(IRON, METAL[m.saint], 0.5 * m.luck.y);
	q.glow = ember(m.saint, 1.0 - 0.8 * m.t) * (1.0 - smoothstep(0.55, 1.0, m.t));
	q.crust = smoothstep(0.2, 0.7, m.t) * float(m.motion != BLESS);
	return q;
}

/// Few and small clouds, because they must not hide units.
Piece dust(Moment m, vec3 color, float width) {
	Piece q = nothing();
	float s = sqrt(m.t);
	q.at = on_area(m, mix(0.3, 0.8, s), 0.3 + (0.6 + m.luck.y) * s * 1.5);
	q.scale = vec3(width * min(m.size * 0.18, 1.5) * s * (1.0 - m.t * m.t) * (0.7 + 0.6 * m.luck.x)) * float(m.is_dust);
	q.color = color;
	return q;
}

/// The flash of the first moment, not larger than a commander.
Piece flash(Moment m) {
	Piece q = nothing();
	float s = m.age / 0.2;
	q.scale = vec3(min(m.size * 0.34, 2.1) * (s < 1.0 ? (0.5 + 0.5 * sqrt(s)) * (1.0 - s * s) : 0.0)) * float(m.is_flash);
	q.at.y = q.scale.x * 0.5;
	q.glow = mix(FLASH[m.saint] * 1.2, GLOW[m.saint], clamp(s, 0.0, 1.0));
	return q;
}
