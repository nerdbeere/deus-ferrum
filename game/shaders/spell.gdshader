shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The pieces of an ability: a flash, solid pieces and dust. The `Motion` controls how they move.
// The commander controls their shape and color. All lengths are in meters.
//
// COLOR:           16 times the motion plus the commander, seed, 1 for an enemy, duration
//                  (0 for an effect without an end)
// INSTANCE_CUSTOM: way back to the previous tick, age in w
// NORMAL:          direction from the middle, on the ground; y is a random number
// UV:              another random number, and piece (0), dust (0.5) or flash (1)
// UV2:             number of the piece from 0 to 1, and one more random number

#include "spells.gdshaderinc"

const float TICK = 1.0 / 30.0;

// Half the length, width and thickness of a piece.
const vec3 PIECE[7] = {
	vec3(0.42, 0.20, 0.20), vec3(0.50, 0.42, 0.10), vec3(0.95, 0.15, 0.08), vec3(0.75, 0.09, 0.09),
	vec3(0.85, 0.06, 0.06), vec3(0.40, 0.32, 0.26), vec3(0.42, 0.13, 0.10)
};
const vec3 DUST[7] = {
	vec3(0.07, 0.055, 0.05), vec3(0.27, 0.20, 0.13), vec3(0.09, 0.025, 0.03), vec3(0.0),
	vec3(0.0), vec3(0.21, 0.21, 0.22), vec3(0.14, 0.085, 0.03)
};
const float DUST_SIZE[7] = { 0.7, 0.85, 0.5, 0.0, 0.0, 0.9, 0.45 };

uniform float alpha = 1.0;

varying flat vec3 color;
// 0: the piece glows. 1: the piece has a bright side and a dark side.
varying flat float is_lit;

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

void vertex() {
	int code = int(COLOR.r + 0.5);
	int motion = code / 16;
	int saint = code % 16;
	float size = length(MODEL_MATRIX[0].xyz);
	float age = INSTANCE_CUSTOM.w + alpha * TICK;
	float t = COLOR.a > 0.0 ? clamp(age / COLOR.a, 0.0, 1.0) : 0.5;
	float number = UV2.x;
	vec3 luck = vec3(UV.x, UV2.y, NORMAL.y);
	vec2 out_there = turned(NORMAL.xz, COLOR.g * TAU);
	bool is_piece = UV.y < 0.25;
	bool is_dust = UV.y > 0.25 && UV.y < 0.75;

	// The place, the long axis and the size of the piece.
	vec3 at = vec3(0.0);
	vec3 axis = vec3(0.0, 1.0, 0.0);
	vec3 scale = PIECE[saint];
	float heat = 1.0 - smoothstep(0.0, 0.45, t);
	float spread = sqrt(luck.x) * 0.95;
	float way = 1.0 - pow(1.0 - t, 3.0);
	color = GLOW[saint];
	is_lit = 0.0;

	if (motion == HOVER && saint == TEMPEST) {
		// The ball: crystals with one common center, sparks, and the parts of a broken cage.
		float life = COLOR.a > 0.0 ? smoothstep(0.0, 0.12, t) * (1.0 + 0.35 * smoothstep(0.9, 1.0, t)) : 1.0;
		life *= 1.4;
		float beat = floor(age * 20.0);
		if (is_piece && number < 0.4) {
			float angle = number / 0.4 * TAU + age * 2.6;
			at = vec3(cos(angle), 0.0, sin(angle)) * 1.75;
			axis = vec3(-sin(angle), 0.0, cos(angle));
			at.yz = turned(at.yz, 0.5);
			axis.yz = turned(axis.yz, 0.5);
			scale = vec3(0.34, 0.16, 0.10);
			color = REMAINS[TEMPEST];
			is_lit = 1.0;
		} else if (is_piece) {
			float a = chance(number * 91.0 + beat) * TAU;
			float b = chance(number * 57.0 + beat * 1.7) * 2.0 - 1.0;
			axis = vec3(cos(a) * sqrt(1.0 - b * b), b, sin(a) * sqrt(1.0 - b * b));
			at = axis * 1.35;
			scale = vec3(0.75, 0.08, 0.08) * step(0.45, chance(number * 31.0 + beat));
			color = FLASH[TEMPEST];
		} else {
			float a = luck.x * TAU + age * (2.0 + 5.0 * luck.y);
			axis = normalize(vec3(cos(a), luck.z * 2.0 - 1.0, sin(a)));
			scale = vec3(is_dust ? 1.15 + 0.12 * chance(number * 17.0 + beat) : 0.7);
			float flicker = chance(number * 23.0 + beat);
			color = mix(GLOW[TEMPEST] * 0.55, FLASH[TEMPEST] * 0.8, is_dust ? flicker * flicker : 1.0);
			is_lit = 0.6;
		}
		at *= life;
		scale *= life;
	} else if (motion == HOVER && saint == BROOD) {
		// Cocoons between ribs. Small drones fly around them.
		float life = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.96, 1.0, t));
		is_lit = 1.0;
		if (is_piece && number < 0.4) {
			at = vec3(out_there.x, 0.0, out_there.y) * 1.7 + vec3(0.0, 0.8, 0.0);
			axis = normalize(vec3(-out_there.x, 1.3, -out_there.y));
			scale = vec3(1.5, 0.2, 0.14);
			color = vec3(0.11, 0.07, 0.035);
		} else if (is_piece) {
			float angle = luck.x * TAU + age * (3.0 + 2.0 * luck.y);
			float reach = 2.2 + 1.8 * luck.y;
			at = vec3(cos(angle) * reach, 1.0 + luck.z * 1.8 + 0.3 * sin(age * 7.0 + luck.x * 20.0), sin(angle) * reach);
			axis = vec3(-sin(angle), 0.0, cos(angle));
			scale = vec3(0.24, 0.08, 0.08);
			is_lit = 0.0;
		} else {
			float breath = 1.0 + 0.10 * sin(age * 5.0 + luck.x * 9.0);
			at = is_dust ? vec3(out_there.x, 0.0, out_there.y) * 1.0 + vec3(0.0, 0.7, 0.0) : vec3(0.0, 1.5, 0.0);
			scale = (is_dust ? vec3(0.95, 0.6, 0.6) : vec3(1.6, 0.85, 0.85)) * breath;
			color = mix(vec3(0.5, 0.26, 0.05), vec3(1.5, 0.8, 0.12), 0.5 + 0.5 * sin(age * 5.0 + luck.x * 9.0));
		}
		at *= life;
		scale *= life;
	} else if (motion == HOVER && saint == PARAGON) {
		// Rays of light grow out of the ground.
		float is_there = step(luck.y * 0.7, t);
		float height = mix(0.4, 2.6, t) * (0.6 + 0.6 * luck.z);
		at = vec3(out_there.x * size * spread, height, out_there.y * size * spread);
		scale = vec3(height, 0.09, 0.09) * is_there * float(is_piece);
	} else if (motion == HOVER) {
		// Small flames above the lava.
		float s = fract(age * (0.8 + 0.5 * luck.y) + luck.z);
		at = vec3(out_there.x * size * spread * 0.85, s * 1.3, out_there.y * size * spread * 0.85);
		scale = vec3(0.5, 0.17, 0.17) * (1.0 - s) * smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.6, 1.0, t)) * float(is_piece);
		color = mix(FLASH[saint] * 0.8, GLOW[saint] * 0.7, s);
	} else if (motion == STORM) {
		// The wind moves pieces around the edge.
		float life = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.94, 1.0, t));
		float angle = (is_dust ? luck.x : number) * TAU + age * (1.5 + luck.y);
		float reach = size * (0.86 + 0.12 * luck.x);
		at = vec3(cos(angle) * reach, 0.5 + luck.z * 2.2, sin(angle) * reach);
		axis = vec3(-sin(angle), 0.0, cos(angle));
		scale = (is_dust ? vec3(1.5, 0.35, 0.5) : vec3(0.5, 0.10, 0.07)) * life * (UV.y > 0.75 ? 0.0 : 1.0);
		bool is_spark = is_piece && luck.y > 0.6;
		color = is_spark ? GLOW[TEMPEST] : vec3(0.05, 0.065, 0.13);
		is_lit = is_spark ? 0.0 : 1.0;
	} else if (motion == WALL) {
		// A ring of shields rises around the allies. Then it goes down.
		float s = smoothstep(0.0, 0.14, t - 0.10 * luck.x) * (1.0 - smoothstep(0.72, 0.95, t));
		float angle = number * TAU;
		float reach = size * 0.97;
		at = vec3(cos(angle) * reach, 1.35 * s, sin(angle) * reach);
		scale = vec3(1.35 * s, 0.10, min(TAU * reach / 24.0 * 0.4, 1.25) * s) * float(is_piece);
		// The broad side points to the center.
		vec3 corner = VERTEX * scale;
		VERTEX = vec3(-sin(angle) * corner.z + cos(angle) * corner.y, corner.x, cos(angle) * corner.z + sin(angle) * corner.y);
		color = mix(REMAINS[saint] * 1.5, FLASH[saint] * 0.6, 1.0 - smoothstep(0.0, 0.35, t));
		is_lit = 1.0;
	} else if (motion == FALL && saint == KILN) {
		// The stones shake and rise.
		at = vec3(out_there.x * size * spread, t * t * (0.4 + 1.6 * luck.y) + 0.12 * sin(age * 50.0 + luck.x * 40.0) * t, out_there.y * size * spread);
		axis = normalize(vec3(luck.y - 0.5, 0.6, luck.z - 0.5));
		scale = vec3(0.45, 0.32, 0.26) * smoothstep(0.0, 0.3, t) * float(is_piece);
		color = mix(REMAINS[KILN], GLOW[KILN] * 0.7, t * t * step(0.5, luck.x));
		is_lit = 1.0;
	} else if (motion == FALL && (saint == TOLL || saint == SHRIKE)) {
		// One large object falls: a shell, or the lance of the verdict.
		bool is_shell = saint == TOLL;
		float drop = is_shell ? 24.0 * (1.0 - t * sqrt(t)) : mix(8.0 + 0.4 * sin(age * 9.0), 2.0, smoothstep(0.84, 1.0, t));
		at = vec3(0.0, drop + (is_shell ? 0.6 : 2.0), 0.0);
		float grown = smoothstep(0.0, 0.25, t);
		if (is_piece) {
			// Rings of the shell, or the crossguard of the lance.
			float angle = number * TAU + age * (is_shell ? 5.0 : 2.5);
			float reach = is_shell ? 0.75 : 1.0;
			at += vec3(cos(angle) * reach, is_shell ? 0.8 : 2.2, sin(angle) * reach);
			axis = is_shell ? vec3(-sin(angle), 0.0, cos(angle)) : normalize(vec3(cos(angle), -1.6, sin(angle)));
			scale = (is_shell ? vec3(0.30, 0.14, 0.14) : vec3(0.9, 0.12, 0.08)) * grown * step(number, is_shell ? 1.0 : 0.3);
			color = is_shell ? GLOW[TOLL] : GLOW[SHRIKE];
		} else {
			scale = (is_shell ? vec3(1.5, 0.75, 0.75) : vec3(3.4, 0.36, 0.36)) * grown * (is_dust ? 0.0 : 1.0);
			color = is_shell ? vec3(0.13, 0.14, 0.16) : FLASH[SHRIKE] * 0.75;
			is_lit = 1.0;
		}
	} else if (motion == FALL) {
		// Scrap or drones fall.
		bool is_scrap = saint == BARROW;
		float height = is_scrap ? 20.0 + 6.0 * luck.y : 9.0 + 5.0 * luck.y;
		float reach = size * spread * (is_scrap ? 0.9 : mix(1.3, 0.8, t));
		at = vec3(out_there.x * reach, height * (1.0 - t * t) + 0.3, out_there.y * reach);
		float spin = age * (4.0 + 5.0 * luck.y) + luck.x * 9.0;
		axis = is_scrap ? normalize(vec3(cos(spin), sin(spin), luck.z)) : normalize(vec3(out_there.x * 0.5, 1.0, out_there.y * 0.5));
		scale *= (is_scrap ? 1.3 + 1.2 * luck.z : 1.5) * smoothstep(0.1, 0.4, t) * (UV.y > 0.75 ? 0.0 : 1.0);
		color = is_scrap ? mix(REMAINS[BARROW], vec3(0.2, 0.19, 0.2), step(0.5, luck.x)) : GLOW[BROOD];
		is_lit = is_scrap ? 1.0 : 0.0;
	} else if (motion == STRIKE) {
		// The hit of an attack. The first axis is the direction of the shot: most pieces fly on,
		// a few fly back.
		bool is_back = number < 0.14;
		vec3 direction = normalize(vec3(is_back ? -0.7 : 0.55 + 0.6 * luck.y, 0.15 + 0.9 * luck.z, (luck.x - 0.5) * 2.4));
		float reach = size * (0.9 + 2.6 * luck.y) * way;
		at = direction * reach + vec3(0.0, -3.2 * t * t, 0.0);
		axis = normalize(direction - vec3(0.0, 1.4 * t, 0.0));
		scale *= 0.85 * size * (1.0 - t * t) * step(number, 0.55) * float(is_piece);
		color = mix(mix(FLASH[saint] * 1.3, GLOW[saint], min(t * 3.0, 1.0)), REMAINS[saint], smoothstep(0.45, 0.9, t));
		is_lit = smoothstep(0.45, 0.9, t);
	} else if (is_dust) {
		// The clouds are few and small, because they must not hide units.
		bool is_used = motion == BURST || motion == TRAIL && (saint == BARROW || saint == TOLL);
		float s = sqrt(t);
		float reach = size * (motion == TRAIL ? 0.7 : mix(0.3, 0.75, way));
		at = vec3(out_there.x * reach, 0.3 + (0.6 + luck.y) * s * (motion == TRAIL ? 0.8 : 1.6), out_there.y * reach);
		scale = vec3(DUST_SIZE[saint] * min(size * (motion == TRAIL ? 0.3 : 0.18), 1.5) * s * (1.0 - t * t) * (0.7 + 0.6 * luck.x)) * float(is_used);
		color = DUST[saint];
		is_lit = 0.8;
	} else if (UV.y > 0.75) {
		// The flash is short, and not larger than a commander.
		bool is_used = motion == BURST || motion == HIT;
		float s = age / (motion == HIT ? 0.12 : 0.2);
		scale = vec3(min(size * 0.38, 2.3) * (s < 1.0 ? (0.5 + 0.5 * sqrt(s)) * (1.0 - s * s) : 0.0) * float(is_used));
		if (saint == PARAGON || saint == SHRIKE) {
			scale *= vec3(2.2, 0.45, 0.45);
		} else if (saint == TOLL || saint == BARROW) {
			scale *= vec3(0.6, 1.2, 1.2);
		}
		at.y = motion == BURST ? scale.x * 0.5 : 0.0;
		color = mix(FLASH[saint], GLOW[saint], clamp(s, 0.0, 1.0));
	} else if (motion == BLESS) {
		// Signs rise behind the wave.
		float s = clamp((t - spread * 0.35) / 0.65, 0.0, 1.0);
		at = vec3(out_there.x * size * spread, 0.3 + 3.2 * s * (0.6 + 0.6 * luck.y), out_there.y * size * spread);
		axis = saint == SHRIKE ? normalize(vec3(out_there.x, 0.5, out_there.y)) : vec3(0.0, 1.0, 0.0);
		scale *= sin(s * PI) * 1.6;
		color = mix(FLASH[saint], GLOW[saint], s) * 0.8;
	} else if (motion == INWARD) {
		// All pieces fly to the center and then up.
		float s = clamp(t * 1.5 - luck.y * 0.5, 0.0, 1.0);
		float reach = size * (0.35 + 0.6 * luck.x) * (1.0 - s * s);
		vec2 bent = turned(out_there, s * s * 1.2);
		at = vec3(bent.x * reach, 0.3 + 3.4 * s * s * s + thrown(s, 1.0) * 0.8, bent.y * reach);
		axis = normalize(vec3(-bent.x, 0.4, -bent.y));
		scale *= smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.85, 1.0, s)) * 1.6;
		color = mix(REMAINS[saint] * 1.3, GLOW[saint], s);
		is_lit = saint == BARROW ? 0.8 : 0.0;
	} else if (motion == TRAIL || motion == HIT) {
		float reach = size * way * (0.35 + 0.65 * luck.x);
		vec3 direction = normalize(vec3(out_there.x, 0.25 + luck.z, out_there.y));
		if (motion == TRAIL) {
			at = vec3(out_there.x * reach, 0.1 + thrown(t, 0.8) * (0.4 + luck.y), out_there.y * reach);
		} else {
			at = direction * reach;
		}
		axis = direction;
		scale *= (motion == HIT ? 0.55 : 0.85) * (1.0 - t) * step(number, 0.42) * min(size, 2.4) * 1.2;
		color = mix(mix(FLASH[saint], GLOW[saint], min(t * 3.0, 1.0)), REMAINS[saint], smoothstep(0.3, 0.8, t));
		is_lit = smoothstep(0.3, 0.8, t);
	} else if (saint == SHRIKE) {
		// Blades come out of the ground. Then they go back.
		float s = smoothstep(0.0, 0.08, t - spread * 0.10) * (1.0 - smoothstep(0.55, 0.9, t));
		float length = min(size * 0.28, 1.9) * (0.6 + 0.7 * luck.y);
		axis = normalize(vec3(out_there.x * 0.6, 1.0, out_there.y * 0.6));
		at = vec3(out_there.x * size * spread * 0.9, 0.0, out_there.y * size * spread * 0.9) + axis * length * (2.0 * s - 1.05);
		scale = vec3(length, 0.22, 0.13) * step(0.001, s);
		color = mix(REMAINS[SHRIKE] * 1.6, FLASH[SHRIKE], heat);
		is_lit = 1.0 - heat;
	} else if (saint == PARAGON) {
		float height = min(size * 0.5, 2.6) * (0.5 + 0.7 * luck.y) * way;
		at = vec3(out_there.x * size * spread * 0.9, height * (0.7 + t), out_there.y * size * spread * 0.9);
		scale = vec3(height, 0.12, 0.12) * vec3(1.0, 1.0 - t, 1.0 - t);
		color = mix(FLASH[PARAGON], GLOW[PARAGON], t);
	} else if (saint == TEMPEST) {
		// The sparks change their place many times each second.
		float beat = floor(age * 20.0) + number * 77.0;
		float angle = chance(beat) * TAU;
		float reach = size * sqrt(chance(beat * 1.3)) * 0.95;
		float turn = chance(beat * 2.1) * TAU;
		at = vec3(cos(angle) * reach, 0.3 + chance(beat * 1.7) * 1.6, sin(angle) * reach);
		axis = normalize(vec3(cos(turn), chance(beat * 2.7) - 0.3, sin(turn)));
		scale *= step(t, chance(beat * 3.1)) * min(size * 0.35, 1.5);
		color = mix(FLASH[TEMPEST], GLOW[TEMPEST], chance(beat * 3.7));
	} else if (saint == BROOD) {
		// The drones fly away in curves.
		float angle = t * 2.4;
		vec2 bent = turned(out_there, angle);
		float reach = size * way * (0.3 + 0.65 * luck.x);
		at = vec3(bent.x * reach, 0.4 + thrown(t, 1.0) * (0.5 + 1.5 * luck.y), bent.y * reach);
		axis = normalize(vec3(bent.x - bent.y, 0.3, bent.y + bent.x));
		scale *= (1.0 - t * t) * 1.5;
		color = mix(FLASH[BROOD], GLOW[BROOD] * 0.8, t);
	} else {
		// Debris: slag, scrap or stones. It falls, stays on the ground, and then disappears.
		float landing = 0.55;
		float reach = size * (1.0 - pow(1.0 - min(t / landing, 1.0), 1.6)) * (0.25 + 0.7 * luck.x);
		float up = min(size * 0.45, 3.6) * (0.35 + luck.y);
		at = vec3(out_there.x * reach, 0.12 + thrown(t, landing) * up, out_there.y * reach);
		float spin = min(t, landing) * (12.0 + 14.0 * luck.z) + luck.x * 9.0;
		axis = saint == KILN && t < landing
			? normalize(vec3(out_there.x, 1.4 - 3.4 * t / landing, out_there.y))
			: normalize(vec3(cos(spin), saint == KILN ? 0.1 : sin(spin) * 0.8, luck.z - 0.5));
		scale *= (0.7 + 0.9 * luck.z) * min(size * 0.3, 1.9) * (1.0 - smoothstep(0.75, 1.0, t));
		float cooled = smoothstep(saint == KILN ? 0.35 : 0.0, saint == KILN ? 0.9 : 0.18, t);
		color = mix(mix(FLASH[saint], GLOW[saint], min(t * 4.0, 1.0)), REMAINS[saint] * (0.6 + 0.8 * luck.x), cooled);
		is_lit = cooled;
	}

	if (motion != WALL) {
		vec3 side = normalize(cross(axis, abs(axis.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 corner = VERTEX * scale;
		VERTEX = axis * corner.x + side * corner.y + cross(axis, side) * corner.z;
	}
	VERTEX = (VERTEX + at) / size + INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	vec3 normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	normal *= sign(normal.z);
	// Flat facets. The light comes from the upper left.
	float light = 0.45 + 1.0 * max(dot(normal, normalize(vec3(-0.55, 0.75, 0.4))), 0.0);
	ALBEDO = color * mix(1.0, light, is_lit);
}
