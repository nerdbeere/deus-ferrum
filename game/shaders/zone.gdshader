shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// All areas on the ground. The kinds are:
// - 0 to 16: the zones, in the order of `ZoneKind`
// - 20: the range of a bastion
// - 21: a healing fire
// - 22: the range of a commander in siege mode
// - 23 to 26: the signs below someone who is stunned, rooted, slow or weakened
// - 27: the seal below the own units of a saint
// - 28: the sign below someone who is poisoned
// - 29: the circle of a commander who returns to the fountain
// - 31: the light of a ball in flight
// - from 32: the waves of abilities, 16 times the `Motion` plus the commander
// - from 512: the marks of abilities, plus the commander, plus 16 for heavy ones
//
// COLOR:           kind; commander (0 to 8), strength (20), how full it is (21, 29),
//                  or seed (waves and marks); 1 for an enemy, or 1 when it hunts the player (20);
//                  duration
// INSTANCE_CUSTOM: way back to the previous tick, age in w
// UV.x:            0 in the middle, 1 at the edge

#include "ground.gdshaderinc"
#include "spells/colors.gdshaderinc"

const float TICK = 1.0 / 30.0;
const int WAVES = 32;
const int MARKS = 512;

uniform float alpha = 1.0;

varying flat float kind;
varying flat float progress;
varying flat vec2 state;
varying vec2 place;
varying flat vec2 middle;
varying flat float radius;

#include "spells/ground.gdshaderinc"
#include "spells/kiln_ground.gdshaderinc"
#include "spells/barrow_ground.gdshaderinc"
#include "spells/shrike_ground.gdshaderinc"
#include "spells/paragon_ground.gdshaderinc"
#include "spells/tempest_ground.gdshaderinc"
#include "spells/toll_ground.gdshaderinc"
#include "spells/brood_ground.gdshaderinc"

void vertex() {
	kind = COLOR.r;
	state = COLOR.gb;
	progress = clamp((INSTANCE_CUSTOM.w + alpha * TICK) / COLOR.a, 0.0, 1.0);
	vec3 back = INSTANCE_CUSTOM.xyz * (1.0 - alpha);
	VERTEX.xz += back.xz;
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	VERTEX.y += ground_height(world.xz) + 0.12 - world.y;
	place = world.xz;
	middle = (MODEL_MATRIX * vec4(back, 1.0)).xz;
	radius = length(MODEL_MATRIX[0].xyz);
}

vec4 bastion_reach(vec2 p, float edge) {
	// A border of teeth that point at whoever steps over it.
	float tooth = teeth(atan(p.y, p.x), 72.0);
	float rim = smoothstep(0.985, 0.99, edge);
	float row = step(0.945 + 0.045 * tooth, edge) * 0.55;
	float beat = 0.75 + 0.25 * sin(TIME * mix(2.0, 11.0, state.y));
	float strength = (max(rim, row) * beat + smoothstep(0.75, 1.0, edge) * 0.07 * (1.0 + state.y)) * state.x;
	return vec4(mix(vec3(0.9, 0.09, 0.04), vec3(2.6, 0.2, 0.08), state.y), strength);
}

// The ring closes while the fire recovers. When it burns, a cross in the middle pulses.
vec4 healing_fire(vec2 p, float edge) {
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float rim = (1.0 - edge) * radius;
	float burns = step(0.999, state.x);
	vec3 team = side_color(state.y);
	float beat = 0.75 + 0.25 * sin(TIME * 2.5);
	vec3 heal = vec3(0.25, 1.5, 0.5);
	vec4 color = vec4(SOOT, 0.45 * step(edge, 1.0));
	color = over(color, heal * 0.5, burns * 0.45 * (1.0 - edge) * beat);
	color = over(color, heal * mix(0.35, 1.0, burns), line(rim - 0.5, 0.2) * step(turn, state.x) * mix(0.7, beat, burns));
	return over(color, team * 0.6, line(rim - 0.14, 0.13));
}

// A dial that fills up, with an inner ring of teeth that turns faster and faster.
vec4 return_circle(vec2 p, float edge) {
	float share = state.x;
	float rim = (1.0 - edge) * radius;
	float angle = atan(p.y, p.x);
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	vec3 team = side_color(state.y);
	float spin = share * share * 14.0;
	float tooth = step(0.55, teeth(angle + spin, 16.0)) * step(0.66, edge) * step(edge, 0.76);
	float front = exp(-24.0 * fract(share - turn)) * step(turn, share);
	vec4 color = vec4(SOOT, 0.40 * step(edge, 1.0));
	color = over(color, team * 0.6, share * 0.55 * (1.0 - edge));
	color = over(color, team * 0.7, tooth * (0.25 + 0.6 * share));
	color = over(color, team * 0.35, line(rim - 0.35, 0.26));
	return over(color, mix(team, vec3(1.8), front * 0.7), line(rim - 0.35, 0.30) * step(turn, share));
}

vec4 siege_reach(vec2 p, float edge) {
	// The dial of a clock, only at the edge.
	float angle = atan(p.y, p.x);
	float ring = line((1.0 - edge) * radius - 0.3, 0.3);
	float hours = step(0.94, teeth(angle, 24.0)) * step(edge, 1.0) * step((1.0 - edge) * radius, 1.8);
	return vec4(GLOW[TOLL] * 1.1, max(ring * 0.75, hours * 0.6) * state.x);
}

/// A broken ring of hot metal in the light of the saint, and the color of the team around it. It stands
/// below thousands of moving feet, so it reads no texture.
vec4 seal(int saint, vec2 p, float edge, float is_enemy) {
	float rim = (1.0 - edge) * radius;
	float angle = atan(p.y, p.x) + TIME * 0.35;
	float worn = 0.72 + 0.28 * sin(angle * 9.0 + sin(angle * 4.0) * 2.0);
	// One piece of it is missing, and three thorns point outward.
	float whole = step(0.16, abs(fract(angle / TAU) - 0.5));
	float thorn = teeth(angle, 3.0);
	vec4 color = vec4(SOOT, 0.35 * smoothstep(0.25, 1.0, edge));
	color = over(color, GLOW[saint] * 0.5, 0.25 * smoothstep(0.45, 1.0, edge));
	color = over(color, GLOW[saint] * 0.8, step(0.80, thorn) * step(1.42 - 0.6 * thorn, edge) * 0.85);
	color = over(color, GLOW[saint] * 0.95, line(rim - 0.40, 0.17) * worn * whole);
	return over(color, side_color(is_enemy) * 0.5, line(rim - 0.12, 0.12));
}

// What holds a commander or a giant. Each one has its own color and its own movement.
vec4 sign_of(int which, vec2 p, float edge) {
	float angle = atan(p.y, p.x);
	float away = edge * radius;
	float rim = (1.0 - edge) * radius;
	if (which == 23) {
		// Stunned: broken rings that turn against each other.
		float outer = line(rim - 0.35, 0.34) * step(0.3, teeth(angle + TIME * 2.6, 5.0));
		float inner = line(rim - 0.95, 0.24) * step(0.42, teeth(angle - TIME * 3.6, 7.0));
		float pulse = 0.75 + 0.25 * sin(TIME * 14.0);
		return vec4(vec3(2.3, 1.75, 0.45), max(max(outer, inner) * 0.95, 0.16 * smoothstep(0.35, 1.0, edge)) * pulse);
	}
	if (which == 24) {
		// Rooted: thorns from all sides that grip the feet.
		float grip = 0.5 + 0.5 * sin(TIME * 5.0);
		float thorn = teeth(angle + 0.12 * sin(away * 3.0), 9.0);
		float reach = smoothstep(0.0, 1.0, (edge - 0.36 - 0.07 * grip) / 0.64);
		float spikes = step(1.0 - reach * 0.75, thorn) * step(edge, 0.97);
		float ring = line(rim - 0.2, 0.28);
		return vec4(mix(vec3(0.1, 0.75, 0.3), vec3(0.7, 2.3, 1.0), edge), max(spikes * 0.85, ring * 0.95));
	}
	if (which == 25) {
		// Slow: waves that run inward and drag.
		float waves = fract(away * 0.75 + TIME * 1.1);
		float arrows = smoothstep(0.62, 0.72, waves) * smoothstep(1.0, 0.9, waves) * step(0.34, teeth(angle + waves * 0.16, 10.0));
		float ring = line(rim - 0.2, 0.2);
		return vec4(vec3(0.3, 0.95, 2.4), max(arrows * smoothstep(0.2, 0.55, edge) * 0.8, ring * 0.7));
	}
	if (which == 28) {
		// Poisoned: bubbles that swell and burst in a pool.
		vec2 cell = floor(p * 1.3);
		vec2 in_cell = fract(p * 1.3) - 0.5;
		float own = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
		float swell = fract(TIME * (0.6 + 0.5 * own) + own);
		float size = 0.42 * swell;
		float bubble = line(length(in_cell) - size, 0.13) * (1.0 - swell) * step(edge, 0.9);
		float pool = 0.16 * smoothstep(0.1, 0.9, edge);
		float wobble = sin(angle * 7.0 + TIME * 2.0) * 0.12;
		return vec4(vec3(0.58, 0.95, 0.05), max(max(bubble * 0.9, pool), line(rim - 0.3 + wobble, 0.2) * 0.85));
	}
	// Weakened: a cross-hair that closes in.
	float beat = fract(TIME * 1.2);
	float closing = line(away - mix(radius, radius * 0.45, beat), 0.22) * (1.0 - beat);
	float marks = step(0.93, teeth(angle, 4.0)) * step(0.62, edge);
	return vec4(vec3(2.5, 0.35, 0.12), max(max(line(rim - 0.2, 0.22) * 0.8, marks * 0.9), closing));
}

vec4 wave_of(int saint, int motion, Ground g) {
	switch (saint) {
		case KILN: return kiln_wave(motion, g);
		case BARROW: return barrow_wave(motion, g);
		case SHRIKE: return shrike_wave(motion, g);
		case PARAGON: return paragon_wave(motion, g);
		case TEMPEST: return tempest_wave(motion, g);
		case TOLL: return toll_wave(motion, g);
		case BROOD: return brood_wave(motion, g);
	}
	return vec4(0.0);
}

vec4 mark_of(int saint, Ground g) {
	switch (saint) {
		case KILN: return kiln_mark(g);
		case BARROW: return barrow_mark(g);
		case SHRIKE: return shrike_mark(g);
		case PARAGON: return paragon_mark(g);
		case TEMPEST: return tempest_mark(g);
		case TOLL: return toll_mark(g);
		case BROOD: return brood_mark(g);
	}
	return vec4(0.0);
}

/// `saint` only matters for what falls: all other areas belong to one saint.
vec4 zone_of(int which, int saint, Ground g) {
	switch (which) {
		case 0: case 1: case 9: return kiln_zone(which, g);
		case 2: return saint == TOLL ? toll_zone(which, g) : saint == BROOD ? brood_zone(which, g) : barrow_zone(which, g);
		case 3: case 10: case 16: return shrike_zone(which, g);
		case 4: case 12: return paragon_zone(which, g);
		case 5: case 8: case 13: return tempest_zone(which, g);
		case 6: case 14: return toll_zone(which, g);
		case 7: case 15: return brood_zone(which, g);
	}
	return vec4(0.0);
}

Ground ground_here(float edge, float seed) {
	Ground g;
	g.p = place - middle;
	g.at = place;
	g.edge = edge;
	g.radius = radius;
	g.away = edge * radius;
	g.angle = atan(g.p.y, g.p.x);
	g.t = progress;
	g.seed = seed;
	g.is_enemy = state.y;
	g.is_great = int(kind + 0.5) >= MARKS + 16;
	// As in `terrain.gdshader`, so that the cracks are the same.
	vec4 noise = texture(clouds, place / 23.0);
	g.seam = texture(plates, (place + (noise.rg - 0.5) * 1.6) / 100.0).r * 2.5;
	vec4 piece = texture(plates, (place + (noise.gb - 0.5) * 2.2) / 29.0 + 0.31);
	g.shard = piece.r * 2.5 * 0.29;
	g.piece = piece.g;
	g.wide = noise.r;
	g.fine = texture(clouds, place / 7.0).a;
	return g;
}

void fragment() {
	int which = int(kind + 0.5);
	float edge = UV.x;
	vec2 p = place - middle;
	vec4 color;
	if (which >= MARKS) {
		color = mark_of((which - MARKS) % 16, ground_here(edge, state.x));
	} else if (which >= WAVES) {
		color = wave_of((which - WAVES) % 16, (which - WAVES) / 16, ground_here(edge, state.x));
	} else if (which == 31) {
		color = vec4(GLOW[TEMPEST], (1.0 - edge) * (1.0 - edge) * 0.35);
	} else if (which == 20) {
		color = bastion_reach(p, edge);
	} else if (which == 21) {
		color = healing_fire(p, edge);
	} else if (which == 22) {
		color = siege_reach(p, edge);
	} else if (which == 29) {
		color = return_circle(p, edge);
	} else if (which >= 23 && which <= 26 || which == 28) {
		color = sign_of(which, p, edge);
	} else if (which == 27) {
		color = seal(int(state.x + 0.5), p, edge, state.y);
	} else {
		color = zone_of(which, int(state.x + 0.5), ground_here(edge, fract(dot(middle, vec2(0.37, 0.71)))));
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
