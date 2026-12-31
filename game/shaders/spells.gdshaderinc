// The look of the abilities. `spell.gdshader` draws the pieces, `zone.gdshader` draws the ground.
// `saint_index` in `snapshot.rs` uses the same numbers for the commanders.

const int KILN = 0;
const int BARROW = 1;
const int SHRIKE = 2;
const int PARAGON = 3;
const int TEMPEST = 4;
const int TOLL = 5;
const int BROOD = 6;

// The same numbers as `Motion` in `snapshot.rs`.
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

// The color in the first moment, the color after that, and the color of cold pieces.
const vec3 FLASH[7] = {
	vec3(2.3, 1.05, 0.24), vec3(0.95, 0.64, 0.36), vec3(2.3, 0.5, 0.42), vec3(1.9, 1.35, 0.5),
	vec3(1.6, 2.1, 2.7), vec3(1.15, 1.35, 1.65), vec3(1.9, 1.2, 0.2)
};
const vec3 GLOW[7] = {
	vec3(1.8, 0.5, 0.06), vec3(0.72, 0.52, 0.32), vec3(1.5, 0.05, 0.09), vec3(1.25, 0.8, 0.2),
	vec3(0.4, 0.8, 2.3), vec3(0.48, 0.63, 0.86), vec3(1.3, 0.66, 0.04)
};
const vec3 REMAINS[7] = {
	vec3(0.09, 0.05, 0.04), vec3(0.34, 0.22, 0.13), vec3(0.24, 0.03, 0.04), vec3(0.62, 0.42, 0.14),
	vec3(0.10, 0.13, 0.30), vec3(0.17, 0.18, 0.20), vec3(0.26, 0.15, 0.04)
};

vec3 side_color(float is_enemy) {
	return mix(vec3(0.2, 0.75, 2.0), vec3(2.0, 0.16, 0.07), is_enemy);
}

// A random number from 0 to 1 for each input.
float chance(float number) {
	return fract(sin(number * 12.9898 + 4.1) * 43758.5453);
}

// The place of the front of a wave, from 0 to 1. It is fast at the start.
float wave_front(float t) {
	return 1.0 - pow(1.0 - min(t * 1.25, 1.0), 2.5);
}
