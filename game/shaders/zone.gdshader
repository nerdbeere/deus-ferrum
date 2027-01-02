shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// All areas on the ground. The kinds are:
// - 0 to 16: the zones, in the order of `ZoneKind`
// - 20: the range of a bastion
// - 21: the Sleeper
// - 22: the range of a commander in siege mode
// - 23 to 26: the signs below someone who is stunned, rooted, slow or weakened
// - 27: the seal below the own units of a saint
// - 31: the light of a ball in flight
// - from 32: the waves of abilities, 16 times the `Motion` plus the commander
// - from 256: the marks of abilities, plus the commander
//
// COLOR:           kind; commander (0 to 8), strength (20), claimed part or -1 when it sleeps (21),
//                  or seed (waves and marks); 1 for an enemy, or 1 when it hunts the player (20);
//                  duration
// INSTANCE_CUSTOM: way back to the previous tick, age in w
// UV.x:            0 in the middle, 1 at the edge

#include "ground.gdshaderinc"
#include "spells.gdshaderinc"

const float TICK = 1.0 / 30.0;
const int WAVES = 32;
const int MARKS = 256;

uniform float alpha = 1.0;

varying flat float kind;
varying flat float progress;
varying flat vec2 state;
varying vec2 place;
varying flat vec2 middle;
varying flat float radius;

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

// 1 on a line. `away` is the distance to the line in meters.
float line(float away, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(away));
}

// From 0 to 1 and back. `count` is the number of teeth around the center.
float teeth(float angle, float count) {
	return abs(fract(angle / TAU * count) - 0.5) * 2.0;
}

vec4 over(vec4 below, vec3 color, float strength) {
	float a = strength + below.a * (1.0 - strength);
	return vec4(mix(below.rgb, color, a > 0.0 ? strength / a : 0.0), a);
}

// A thin line at the edge shows the team.
vec4 with_border(vec4 below, float edge, float is_enemy, float strength) {
	return over(below, side_color(is_enemy), line((1.0 - edge) * radius - 0.2, 0.26) * strength);
}

float cracks(vec2 p, float time) {
	float c = abs(sin(p.x + sin(p.y * 1.3 + time)) + sin(p.y * 1.1 + sin(p.x * 0.9)));
	return 1.0 - smoothstep(0.05, 0.5, c);
}

// Six-sided cells: 0 in a cell, 1 on the walls. `size` is the width of a cell in meters.
float comb(vec2 p, float size) {
	const vec2 ROW = vec2(1.0, 1.7320508);
	p /= size;
	vec2 a = mod(p, ROW) - ROW * 0.5;
	vec2 b = mod(p - ROW * 0.5, ROW) - ROW * 0.5;
	vec2 cell = abs(dot(a, a) < dot(b, b) ? a : b);
	return smoothstep(0.40, 0.46, max(cell.x, dot(cell, ROW * 0.5)));
}

// Lightning from the center to the edge. Each `beat` has different lines.
float arcs(float angle, float edge, float count, float beat) {
	float turn = angle / TAU * count;
	float sector = floor(turn);
	float step_out = edge * max(radius * 0.8, 4.0);
	float first = chance(sector * 7.0 + floor(step_out) + beat * 3.0);
	float second = chance(sector * 7.0 + floor(step_out) + 1.0 + beat * 3.0);
	float bend = (mix(first, second, fract(step_out)) - 0.5) * 0.75;
	float away = (fract(turn) - 0.5 - bend) / count * TAU * edge * radius;
	return line(away, 0.16) * step(0.4, chance(sector * 3.0 + beat));
}

vec4 warning(vec2 p, float edge, float is_enemy) {
	// Cracks open from the center to the edge.
	float reach = smoothstep(progress * 1.15, progress * 1.15 - 0.3, edge);
	float crack = cracks(place * 1.1, 0.0) * reach;
	vec4 color = vec4(vec3(0.05, 0.02, 0.012), 0.18 + 0.35 * reach);
	color = over(color, mix(GLOW[KILN], FLASH[KILN], progress * crack), crack * 0.95);
	color = over(color, GLOW[KILN], line((edge - progress) * radius, 0.3) * 0.8);
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 lava(vec2 p, float edge, float is_enemy) {
	// Dark crust with glowing cracks.
	float heat = cracks(place * 1.3, TIME * 0.7) * (1.0 - progress * 0.6);
	vec2 q = place * 1.3;
	float ragged = edge + 0.08 * sin(q.x * 2.0) * sin(q.y * 2.3);
	float fade = 1.0 - smoothstep(0.7, 1.0, progress);
	// The edge is hotter.
	vec3 melt = mix(vec3(0.05, 0.02, 0.015), mix(GLOW[KILN], FLASH[KILN], heat * heat), heat);
	melt += GLOW[KILN] * smoothstep(0.7, 0.92, ragged) * 0.35 * (1.0 - progress);
	vec4 color = vec4(melt, smoothstep(1.0, 0.86, ragged) * fade * 0.9);
	return with_border(color, edge, is_enemy, fade * 0.7);
}

vec4 falling(int saint, vec2 p, float edge, float is_enemy) {
	// The shadow gets darker when the object comes near.
	float angle = atan(p.y, p.x);
	vec4 color;
	if (saint == TOLL) {
		float size = mix(0.95, 0.30, progress);
		color = vec4(vec3(0.012), smoothstep(size + 0.25 * (1.0 - progress), size - 0.1, edge) * mix(0.25, 0.75, progress));
		// The rings move to the center and show the time that is left.
		float ring = max(line((edge - (1.0 - progress)) * radius, 0.22), line((edge - fract(1.5 - progress)) * radius, 0.16) * step(progress, 0.5));
		color = over(color, GLOW[TOLL], ring * 0.9);
		color = over(color, GLOW[TOLL], step(0.86, teeth(angle, 12.0)) * step(0.86, edge) * step(edge, 0.95) * 0.8);
	} else if (saint == BROOD) {
		float cell = comb(p, 1.5);
		float reach = step(1.0 - progress * 1.1, edge);
		color = vec4(vec3(0.03, 0.018, 0.006), 0.35);
		color = over(color, GLOW[BROOD], mix(0.02, 0.07, reach) + cell * mix(0.15, 0.5, reach));
		color = over(color, GLOW[BROOD], step(0.75, teeth(angle + progress * 2.0, 6.0)) * step(0.84, edge) * step(edge, 0.94) * 0.9);
	} else {
		// Each piece of scrap has a shadow.
		vec2 q = place * 0.9;
		float lumps = sin(q.x * 1.7 + sin(q.y * 1.3)) * sin(q.y * 1.9 + sin(q.x));
		float shadow = smoothstep(0.9, -0.2, lumps - progress) * smoothstep(1.02, 0.85, edge);
		color = vec4(vec3(0.02, 0.015, 0.012), shadow * mix(0.3, 0.7, progress));
		color = over(color, GLOW[BARROW] * 1.3, step(0.4, fract(angle / TAU * 16.0 + progress * 0.5)) * step(0.88, edge) * step(edge, 0.95) * 0.85);
	}
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 victim(vec2 p, float edge, float is_enemy) {
	// Four blades that close in on the victim.
	float quarter = abs(mod(atan(p.y, p.x) / (PI * 0.5) + progress, 1.0) - 0.5) * 2.0;
	float reach = mix(0.75, 0.2, progress);
	float blade = step(reach, edge) * step(quarter, (edge - reach) / (1.0 - reach) * 0.55);
	vec4 color = vec4(vec3(0.05, 0.0, 0.005), 0.35);
	color = over(color, mix(GLOW[SHRIKE], FLASH[SHRIKE], progress), blade * 0.95);
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 miracle(vec2 p, float edge, float is_enemy) {
	// The rays grow to the edge. A broken halo is around them.
	float angle = atan(p.y, p.x);
	float rays = smoothstep(0.55, 1.0, teeth(angle + TIME * 0.08, 24.0)) * step(edge, progress);
	float gap = step(0.12, teeth(angle + 0.6, 3.0));
	vec4 color = vec4(GLOW[PARAGON], 0.02 + 0.04 * progress * progress);
	color = over(color, FLASH[PARAGON] * 0.8, rays * (0.08 + 0.12 * progress));
	color = over(color, GLOW[PARAGON], max(line((edge - 0.86) * radius, 0.3), line((edge - 0.78) * radius, 0.12)) * gap);
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 storm(vec2 p, float edge, float is_enemy) {
	// Dark clouds turn around the center. Lightning is between them.
	float angle = atan(p.y, p.x);
	float swirl = sin(angle * 3.0 + edge * 9.0 - TIME * 3.0);
	float fade = smoothstep(0.0, 0.05, progress) * (1.0 - smoothstep(0.93, 1.0, progress));
	vec4 color = vec4(vec3(0.02, 0.03, 0.08), smoothstep(1.0, 0.85, edge) * mix(0.35, 0.62, smoothstep(-0.2, 1.0, swirl)));
	color = over(color, GLOW[TEMPEST] * 0.6, smoothstep(0.75, 1.0, swirl) * 0.4);
	color = over(color, FLASH[TEMPEST] * 0.8, arcs(angle, edge, 9.0, floor(TIME * 9.0)) * smoothstep(0.1, 0.4, edge) * 0.8);
	color = with_border(color, edge, is_enemy, 1.0);
	color.a *= fade;
	return color;
}

vec4 barrage(vec2 p, float edge, float is_enemy) {
	// The dial of a clock shows the time that is left.
	float angle = atan(p.x, -p.y) / TAU + 0.5;
	vec4 color = vec4(vec3(0.03, 0.033, 0.04), 0.22);
	float hours = step(0.88, teeth(atan(p.y, p.x), 12.0)) * step(0.80, edge) * step(edge, 0.9);
	color = over(color, GLOW[TOLL], hours * 0.8);
	color = over(color, GLOW[TOLL], step(progress, angle) * step(0.92, edge) * step(edge, 0.965) * 0.85);
	float hand = abs(fract(angle - progress + 0.5) - 0.5) * TAU * edge * radius;
	color = over(color, FLASH[TOLL] * 0.7, line(hand, 0.24) * step(edge, 0.9) * 0.6);
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 hive(vec2 p, float edge, float is_enemy) {
	// Cells of a comb that pulse.
	float cells = comb(p, 1.7);
	float pulse = 0.6 + 0.4 * sin(TIME * 5.0 - edge * 6.0);
	vec4 color = vec4(vec3(0.05, 0.03, 0.015), smoothstep(1.02, 0.85, edge) * 0.4);
	color = over(color, GLOW[BROOD], (0.08 + 0.6 * cells) * pulse);
	color = with_border(color, edge, is_enemy, 1.0);
	color.a *= smoothstep(0.0, 0.03, progress) * (1.0 - smoothstep(0.94, 1.0, progress));
	return color;
}

vec4 ball(vec2 p, float edge, float is_enemy) {
	// The ball lights the ground. Lightning goes to an edge of sparks.
	float angle = atan(p.y, p.x);
	float beat = floor(TIME * 13.0);
	float life = smoothstep(0.0, 0.06, progress);
	float light = pow(1.0 - edge, 1.5) * (0.75 + 0.25 * chance(beat));
	vec4 color = vec4(vec3(0.015, 0.03, 0.09), 0.35 * smoothstep(1.0, 0.9, edge));
	color = over(color, GLOW[TEMPEST], light * 0.3);
	color = over(color, mix(GLOW[TEMPEST], FLASH[TEMPEST], 1.0 - edge), arcs(angle, edge, 11.0, beat) * 0.95);
	float zigzag = (teeth(angle + chance(beat) * 0.3, 36.0) - 0.5) * 0.9;
	color = over(color, GLOW[TEMPEST] * 1.2, line((0.92 - edge) * radius + zigzag, 0.17) * (0.5 + 0.5 * chance(floor(angle * 5.0) + beat)));
	color = with_border(color, edge, is_enemy, 1.0);
	color.a *= life * step(edge, life + 0.05);
	return color;
}

vec4 trap(vec2 p, float edge, float is_enemy) {
	// Thorns that point to the center.
	float angle = atan(p.y, p.x);
	float thorn = step(0.35 + 0.6 * teeth(angle, 8.0), edge) * step(edge, 0.95);
	float beat = 0.5 + 0.5 * sin(TIME * 3.0);
	vec4 color = vec4(vec3(0.05, 0.0, 0.005), 0.55);
	color = over(color, GLOW[SHRIKE], thorn * (0.7 + 0.25 * beat));
	// The heart of the trap. One sees it from far away.
	color = over(color, mix(GLOW[SHRIKE], FLASH[SHRIKE], beat * 0.6), 1.0 - smoothstep(0.16, 0.24, edge));
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 banner(vec2 p, float edge, float is_enemy) {
	float angle = atan(p.y, p.x);
	float rays = smoothstep(0.7, 1.0, teeth(angle + TIME * 0.15, 12.0)) * (1.0 - edge);
	vec4 color = vec4(GLOW[PARAGON], 0.05);
	color = over(color, FLASH[PARAGON] * 0.8, rays * 0.3);
	// The ring burns down with the time that is left.
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	color = over(color, GLOW[PARAGON], line((edge - 0.93) * radius, 0.3) * step(progress, turn));
	return with_border(color, edge, is_enemy, 1.0);
}

vec4 web(vec2 p, float edge, float is_enemy) {
	// A third of the time it opens. Then it closes, and is tight.
	float shut = smoothstep(0.0, 0.37, progress);
	float angle = atan(p.y, p.x);
	float spokes = line((0.5 - teeth(angle, 10.0) * 0.5) / 10.0 * TAU * edge * radius, 0.14);
	float corner = cos(mod(angle, TAU / 10.0) - PI / 10.0);
	float rings = line((fract(edge * corner * 5.0 + shut) - 0.5) * radius / 5.0, 0.13);
	vec4 color = vec4(vec3(0.05, 0.03, 0.01), 0.35);
	color = over(color, mix(GLOW[BROOD], FLASH[BROOD], step(0.99, shut) * 0.6), max(spokes, rings) * mix(0.45, 0.95, shut));
	color = with_border(color, edge, is_enemy, 1.0);
	color.a *= 1.0 - smoothstep(0.9, 1.0, progress);
	return color;
}

// The wave on the ground when a commander uses an ability.
vec4 wave(int motion, int saint, vec2 p, float edge, float seed, float is_enemy) {
	float angle = atan(p.y, p.x);
	float away = edge * radius;
	bool is_inward = motion == INWARD;
	float front = (is_inward ? 1.0 - wave_front(progress * 0.9) : wave_front(progress)) * radius;
	// Distance behind the front in meters.
	float behind = is_inward ? away - front : front - away;
	bool helps = motion == BLESS || motion == WALL;
	// Waves that help allies are large, so they are less bright.
	float fade = (1.0 - progress * progress) * (helps ? 0.65 : 1.0);
	float passed = step(0.0, behind);
	// Width of the pattern in meters. It must not fill a small area.
	float width = min(radius * 0.33, 3.4);
	// A weak light behind the front. If the wave causes damage, there is also a short flash.
	vec4 color = vec4(GLOW[saint], passed * (0.02 + 0.07 * smoothstep(5.0, 0.0, behind)) * fade);
	if (!helps && !is_inward) {
		color.a += 0.16 * (1.0 - smoothstep(0.0, 0.2, progress)) * passed;
	}
	if (saint == KILN) {
		float tongue = 1.9 + 1.0 * sin(angle * 9.0 + seed * 6.0) + 0.7 * sin(angle * 23.0 - TIME * 9.0);
		float flame = passed * smoothstep(tongue * width / 3.4, 0.0, behind);
		color = over(color, mix(GLOW[KILN], FLASH[KILN], flame * flame), flame * 0.85 * fade);
	} else if (saint == BARROW) {
		float ragged = (sin(angle * 7.0 + seed * 9.0) * 0.6 + sin(angle * 17.0) * 0.35) * width / 3.4;
		float dust = step(0.0, behind + ragged) * smoothstep(width, 0.0, behind + ragged);
		float streaks = is_inward ? 0.35 + 0.65 * smoothstep(0.3, 0.9, sin(angle * 18.0 + away * 0.9)) : 1.0;
		color = over(color, GLOW[BARROW], dust * streaks * (is_inward ? 0.6 : 0.4) * fade);
	} else if (saint == SHRIKE) {
		float saw = fract(angle / TAU * 18.0 + behind * 0.06 + seed);
		float blade = passed * step(behind, width * saw * saw);
		color = over(color, mix(FLASH[SHRIKE], GLOW[SHRIKE], min(behind * 0.5, 1.0)), blade * 0.9 * fade);
	} else if (saint == PARAGON) {
		float gap = step(0.10, teeth(angle + seed * 6.0, 3.0));
		float halo = max(line(behind - 0.35, 0.34), line(behind - 1.3, 0.14)) * gap;
		float rays = step(0.8, teeth(angle, 24.0)) * passed * smoothstep(width * 1.3, 1.0, behind) * 0.4;
		color = over(color, mix(GLOW[PARAGON], FLASH[PARAGON], 0.4), max(halo, rays) * fade);
	} else if (saint == TEMPEST) {
		float beat = floor(TIME * 18.0);
		float zigzag = (teeth(angle, 26.0) - 0.5) * (0.6 + 1.6 * chance(floor(angle / TAU * 26.0) + beat));
		float bolt = max(line(behind - 1.0 + zigzag, 0.26), line(behind - 2.0 - zigzag, 0.13) * 0.7);
		color = over(color, mix(GLOW[TEMPEST], FLASH[TEMPEST], bolt), bolt * fade);
		color = over(color, GLOW[TEMPEST] * 1.2, arcs(angle, edge, 10.0, beat) * passed * fade * fade * 0.8);
	} else if (saint == TOLL) {
		// Three rings, as from a bell.
		float rings = max(line(behind - 0.4, 0.45), max(line(behind - width * 0.75, 0.36) * 0.75, line(behind - width * 1.4, 0.28) * 0.5));
		color = over(color, mix(GLOW[TOLL], FLASH[TOLL], 0.3), rings * fade * 0.75);
	} else {
		// The front has six corners.
		float hexagon = away * cos(mod(angle, PI / 3.0) - PI / 6.0) / cos(PI / 6.0);
		behind = is_inward ? hexagon - front : front - hexagon;
		float cell = comb(p, 1.8) * step(0.0, behind) * smoothstep(width * 1.5, 0.0, behind);
		color = over(color, GLOW[BROOD], max(line(behind - 0.3, 0.3), cell * 0.7) * fade);
	}
	return with_border(color, edge, is_enemy, 0.8 * fade * (is_inward ? 1.0 : passed));
}

// The mark of an ability. It glows at the start.
vec4 remains(int saint, vec2 p, float edge, float seed) {
	float angle = atan(p.y, p.x) + seed * TAU;
	float heat = 1.0 - smoothstep(0.0, 0.4, progress);
	float fade = 1.0 - smoothstep(0.55, 1.0, progress);
	float noise = sin(angle * 5.0) * 0.07 + sin(angle * 11.0 + seed * 9.0) * 0.05;
	float burn = smoothstep(0.85, 0.3, edge + noise);
	noise *= saint == TOLL ? 0.35 : 1.0;
	vec4 color = vec4(vec3(0.016, 0.013, 0.012), burn * 0.6);
	vec2 q = vec2(p.x * cos(seed * TAU) - p.y * sin(seed * TAU), p.x * sin(seed * TAU) + p.y * cos(seed * TAU)) / radius;
	if (saint == KILN) {
		color = over(color, GLOW[KILN], cracks(place * 1.4, 0.0) * burn * heat * 0.9);
	} else if (saint == BARROW) {
		float dirt = smoothstep(0.1, 0.7, sin(place.x * 1.9 + sin(place.y * 1.4)) * sin(place.y * 2.1 + sin(place.x)));
		color.a *= 0.5;
		color = over(color, vec3(0.10, 0.07, 0.045), dirt * smoothstep(0.95, 0.5, edge) * 0.35);
	} else if (saint == SHRIKE) {
		// Three slashes of a claw.
		float along = 1.0 - q.y * q.y / 0.62;
		float bent = q.x + 0.14 * q.y * q.y;
		float slash = 0.0;
		slash = max(slash, step(abs(bent), 0.05 * along));
		slash = max(slash, step(abs(bent - 0.28), 0.04 * (along - 0.15)));
		slash = max(slash, step(abs(bent + 0.28), 0.04 * (along - 0.15)));
		color.a *= 0.55;
		color = over(color, mix(vec3(0.03, 0.004, 0.006), GLOW[SHRIKE], heat), slash * 0.9);
	} else if (saint == PARAGON) {
		float rays = step(1.0 - 0.5 * (1.0 - edge), teeth(angle, 12.0)) * step(0.22, edge) * step(edge, 0.85);
		color.a *= 0.3;
		color = over(color, mix(vec3(0.10, 0.07, 0.03), GLOW[PARAGON], heat), max(rays, line((edge - 0.2) * radius, 0.16)) * 0.7);
	} else if (saint == TEMPEST) {
		// The burnt lines of the lightning.
		float branches = arcs(angle, edge, 9.0, floor(seed * 90.0)) + arcs(angle + 0.3, edge, 13.0, floor(seed * 50.0)) * step(0.4, edge);
		color.a *= 0.7;
		color = over(color, mix(vec3(0.02, 0.022, 0.035), GLOW[TEMPEST], heat), min(branches, 1.0) * smoothstep(0.95, 0.7, edge) * 0.9);
	} else if (saint == TOLL) {
		// A crater with cracks around it.
		float wall = smoothstep(0.38, 0.46, edge + noise) * smoothstep(0.62, 0.5, edge + noise);
		float crack = step(0.955 + 0.04 * edge, teeth(angle + 0.12 * sin(edge * 14.0), 9.0)) * step(0.5, edge) * step(edge, 0.95);
		color = over(color, vec3(0.15, 0.15, 0.16), wall * 0.25);
		color = over(color, vec3(0.01), crack * 0.8);
		color = over(color, GLOW[TOLL] * 0.6, wall * heat * heat * 0.4);
	} else {
		float cell = comb(p, 1.3);
		color.a *= 0.6;
		color = over(color, mix(vec3(0.07, 0.04, 0.012), GLOW[BROOD], heat), (0.08 + 0.45 * cell) * smoothstep(0.9, 0.6, edge + noise));
	}
	color.a *= fade;
	return color;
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

vec4 sleeper(vec2 p, float edge) {
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float ring = smoothstep(0.93, 0.95, edge);
	float mark = step(0.80, edge) * step(edge, 0.9) * step(0.5, fract(turn * 24.0));
	float claimed = step(turn, state.x) * step(0.66, edge) * step(edge, 0.9);
	vec3 team = state.y > 0.5 ? vec3(2.2, 0.3, 0.15) : vec3(0.3, 1.0, 2.2);
	float is_awake = step(0.0, state.x);
	float beat = mix(0.35, 0.8 + 0.2 * sin(TIME * 3.0), is_awake);
	return vec4(mix(vec3(1.5, 0.75, 0.25) * beat, team, claimed * is_awake), max(max(ring, mark * 0.6) * beat, claimed * is_awake * 0.85));
}

vec4 siege_reach(vec2 p, float edge) {
	// The dial of a clock, only at the edge.
	float angle = atan(p.y, p.x);
	float ring = line((1.0 - edge) * radius - 0.3, 0.3);
	float hours = step(0.94, teeth(angle, 24.0)) * step(edge, 1.0) * step((1.0 - edge) * radius, 1.8);
	return vec4(GLOW[TOLL] * 1.1, max(ring * 0.75, hours * 0.6) * state.x);
}

// A ring in the color of the saint, with four points, and the color of the team around it.
vec4 seal(int saint, vec2 p, float edge, float is_enemy) {
	float rim = (1.0 - edge) * radius;
	float point = teeth(atan(p.y, p.x) + TIME * 0.5, 4.0);
	vec3 glow = mix(GLOW[saint], FLASH[saint], 0.25);
	vec4 color = vec4(glow * 0.5, 0.25 * smoothstep(0.2, 1.0, edge));
	color = over(color, glow * 0.8, step(0.72, point) * step(1.3 - 0.5 * point, edge) * 0.8);
	color = over(color, glow * 0.8, line(rim - 0.34, 0.13) * 0.9);
	return over(color, side_color(is_enemy) * 0.7, line(rim - 0.13, 0.15));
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
	// Weakened: a cross-hair that closes in.
	float beat = fract(TIME * 1.2);
	float closing = line(away - mix(radius, radius * 0.45, beat), 0.22) * (1.0 - beat);
	float marks = step(0.93, teeth(angle, 4.0)) * step(0.62, edge);
	return vec4(vec3(2.5, 0.35, 0.12), max(max(line(rim - 0.2, 0.22) * 0.8, marks * 0.9), closing));
}

void fragment() {
	int which = int(kind + 0.5);
	float edge = UV.x;
	vec2 p = place - middle;
	vec4 color;
	if (which >= MARKS) {
		color = remains(which - MARKS, p, edge, state.x);
	} else if (which >= WAVES) {
		color = wave((which - WAVES) / 16, (which - WAVES) % 16, p, edge, state.x, state.y);
	} else if (which == 0) {
		color = warning(p, edge, state.y);
	} else if (which == 1) {
		color = lava(p, edge, state.y);
	} else if (which == 2) {
		color = falling(int(state.x + 0.5), p, edge, state.y);
	} else if (which == 3) {
		color = victim(p, edge, state.y);
	} else if (which == 4) {
		color = miracle(p, edge, state.y);
	} else if (which == 5) {
		color = storm(p, edge, state.y);
	} else if (which == 6) {
		color = barrage(p, edge, state.y);
	} else if (which == 7) {
		color = hive(p, edge, state.y);
	} else if (which == 8) {
		color = ball(p, edge, state.y);
	} else if (which == 9) {
		color = warning(p, edge, state.y);
	} else if (which == 10) {
		color = trap(p, edge, state.y);
	} else if (which == 11) {
		// The bars of light show where the wall is.
		color = vec4(0.0);
	} else if (which == 12) {
		color = banner(p, edge, state.y);
	} else if (which == 13) {
		color = ball(p, edge, state.y);
	} else if (which == 14) {
		color = falling(TOLL, p, edge, state.y);
	} else if (which == 15) {
		color = web(p, edge, state.y);
	} else if (which == 16) {
		color = trap(p, edge, state.y);
	} else if (which == 31) {
		color = vec4(GLOW[TEMPEST], (1.0 - edge) * (1.0 - edge) * 0.35);
	} else if (which == 20) {
		color = bastion_reach(p, edge);
	} else if (which == 22) {
		color = siege_reach(p, edge);
	} else if (which >= 23 && which <= 26) {
		color = sign_of(which, p, edge);
	} else if (which == 27) {
		color = seal(int(state.x + 0.5), p, edge, state.y);
	} else {
		color = sleeper(p, edge);
	}
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
