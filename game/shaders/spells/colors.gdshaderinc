// What all abilities share: numbers and colors. An ability looks as its saint does: the same metals,
// the same decay, and the light of the same ember. See `docs/identity.md`.
// `zone.gdshader` draws the ground, `spell.gdshader` draws the pieces that fly or stand. Each saint has
// two files: `<name>_ground.gdshaderinc` and `<name>_pieces.gdshaderinc`.

// The same numbers as `saint_index` in `snapshot.rs`.
const int KILN = 0;
const int BARROW = 1;
const int SHRIKE = 2;
const int PARAGON = 3;
const int TEMPEST = 4;
const int TOLL = 5;
const int BROOD = 6;

// The same numbers as `Motion` in `snapshot.rs`, which explains them.
const int BURST = 0;
const int BLESS = 1;
const int TRAIL = 2;
const int HIT = 3;
const int INWARD = 4;
const int FALL = 5;
const int HOVER = 6;
const int WALL = 7;
const int STORM = 8;
const int STRIKE = 9;
const int RING = 10;
const int GREAT = 11;
const int STAND = 12;
const int FLY = 13;
const int FIRE = 14;

/// The light of the ember, and its hottest part.
const vec3 GLOW[7] = {
	vec3(1.45, 0.29, 0.015), vec3(0.58, 1.20, 0.07), vec3(1.60, 0.11, 0.05), vec3(1.50, 0.82, 0.24),
	vec3(1.05, 0.62, 1.95), vec3(1.55, 0.86, 0.20), vec3(1.55, 0.78, 0.05)
};
const vec3 FLASH[7] = {
	vec3(2.50, 1.05, 0.20), vec3(1.50, 2.20, 0.50), vec3(2.60, 1.05, 0.70), vec3(2.40, 1.90, 1.05),
	vec3(2.20, 1.90, 2.80), vec3(2.40, 1.75, 0.80), vec3(2.40, 1.65, 0.45)
};
/// The first color of the saint: clay, moss, lacquer, ivory, enamel, verdigris, honey.
const vec3 BODY[7] = {
	vec3(0.165, 0.040, 0.022), vec3(0.090, 0.150, 0.040), vec3(0.230, 0.012, 0.016), vec3(0.46, 0.40, 0.30),
	vec3(0.095, 0.065, 0.250), vec3(0.055, 0.215, 0.155), vec3(0.430, 0.205, 0.020)
};
/// The second color: copper, ochre, ash gray steel, dull gold, copper, pale bronze, gold.
const vec3 METAL[7] = {
	vec3(0.50, 0.19, 0.075), vec3(0.32, 0.20, 0.035), vec3(0.26, 0.26, 0.29), vec3(0.58, 0.32, 0.06),
	vec3(0.48, 0.17, 0.075), vec3(0.34, 0.31, 0.22), vec3(0.58, 0.38, 0.07)
};
const vec3 IRON = vec3(0.045, 0.042, 0.044);
const vec3 SOOT = vec3(0.014, 0.012, 0.012);

vec3 side_color(float is_enemy) {
	return mix(vec3(0.18, 0.60, 1.55), vec3(1.90, 0.14, 0.06), is_enemy);
}

/// Embers from nearly out (0) to white (1).
vec3 ember(int saint, float heat) {
	return mix(GLOW[saint] * (0.10 + 0.90 * smoothstep(0.0, 0.7, heat)), FLASH[saint], smoothstep(0.78, 1.1, heat));
}

// A random number from 0 to 1 for each input.
float chance(float number) {
	return fract(sin(number * 12.9898 + 4.1) * 43758.5453);
}

// The place of the front of a wave, from 0 to 1. It is fast at the start.
float wave_front(float t) {
	return 1.0 - pow(1.0 - min(t * 1.25, 1.0), 2.5);
}
