shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// Dangerous ground: a warning that fills up (0, or 2 for falling scrap), lava (1),
// the mark of a victim (3), a miracle (4), a storm (5), a barrage (6), a hive (7),
// how far a bastion reaches (8), a fountain (9), and the
// Sleeper (10), whose strength is how far it is claimed, or -1 as long as it sleeps.
//
// COLOR:           kind, strength (8), team or whether it hunts the player (8), duration
// INSTANCE_CUSTOM: age in w
// UV.x:            0 in the middle, 1 at the edge

#include "ground.gdshaderinc"

const float TICK = 1.0 / 30.0;

uniform float alpha = 1.0;

varying flat float kind;
varying flat float progress;
varying flat vec2 state;
varying vec2 place;
varying flat vec2 middle;

void vertex() {
	kind = COLOR.r;
	state = COLOR.gb;
	progress = clamp((INSTANCE_CUSTOM.w + alpha * TICK) / COLOR.a, 0.0, 1.0);
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	VERTEX.y += ground_height(world.xz) + 0.12 - world.y;
	place = world.xz;
	middle = MODEL_MATRIX[3].xz;
}

void fragment() {
	float edge = UV.x;
	if (kind > 9.5) {
		vec2 p = place - middle;
		float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
		float ring = smoothstep(0.93, 0.95, edge);
		float mark = step(0.80, edge) * step(edge, 0.9) * step(0.5, fract(turn * 24.0));
		float claimed = step(turn, state.x) * step(0.66, edge) * step(edge, 0.9);
		vec3 team = state.y > 0.5 ? vec3(2.2, 0.3, 0.15) : vec3(0.3, 1.0, 2.2);
		float is_awake = step(0.0, state.x);
		float beat = mix(0.35, 0.8 + 0.2 * sin(TIME * 3.0), is_awake);
		ALBEDO = mix(vec3(1.5, 0.75, 0.25) * beat, team, claimed * is_awake);
		ALPHA = max(max(ring, mark * 0.6) * beat, claimed * is_awake * 0.85);
	} else if (kind > 8.5) {
		// Molten light that wells up from the middle, in the color of its team.
		vec2 p = place - middle;
		float waves = sin(length(p) * 2.4 - TIME * 2.6 + sin(atan(p.y, p.x) * 3.0 + TIME * 0.6) * 0.9);
		vec3 color = state.y > 0.5 ? vec3(1.5, 0.22, 0.12) : vec3(0.2, 0.75, 1.5);
		ALBEDO = color * (0.45 + 0.75 * smoothstep(0.2, 1.0, waves));
		ALPHA = smoothstep(1.0, 0.93, edge) * (0.35 + 0.35 * smoothstep(0.2, 1.0, waves)) + smoothstep(0.95, 0.97, edge) * 0.4;
	} else if (kind > 7.5) {
		// A border of teeth that point at whoever steps over it.
		vec2 p = place - middle;
		float tooth = abs(fract(atan(p.y, p.x) / TAU * 72.0) - 0.5) * 2.0;
		float line = smoothstep(0.985, 0.99, edge);
		float teeth = step(0.945 + 0.045 * tooth, edge) * 0.55;
		float beat = 0.75 + 0.25 * sin(TIME * mix(2.0, 11.0, state.y));
		ALBEDO = mix(vec3(0.9, 0.09, 0.04), vec3(2.6, 0.2, 0.08), state.y);
		ALPHA = (max(line, teeth) * beat + smoothstep(0.75, 1.0, edge) * 0.07 * (1.0 + state.y)) * state.x;
	} else if (kind > 6.5) {
		// Cells of a comb that pulse.
		vec2 p = (place - middle) * 1.1;
		float cells = sin(p.x) * sin(p.x * 0.5 + p.y * 0.87) * sin(p.x * 0.5 - p.y * 0.87);
		float pulse = 0.6 + 0.4 * sin(TIME * 5.0 - edge * 6.0);
		ALBEDO = mix(vec3(0.08, 0.05, 0.03), vec3(2.2, 1.2, 0.25), smoothstep(-0.05, 0.12, cells) * pulse);
		ALPHA = smoothstep(1.0, 0.85, edge) * 0.85 * (1.0 - smoothstep(0.92, 1.0, progress));
	} else if (kind > 5.5) {
		// A dial that runs out.
		vec2 p = place - middle;
		float angle = atan(p.x, -p.y) / TAU + 0.5;
		float ring = smoothstep(0.93, 0.96, edge);
		float hand = step(progress, angle) * step(0.86, edge) * 0.7;
		ALBEDO = vec3(1.9, 0.45, 0.1);
		ALPHA = max(max(ring, hand), 0.1);
	} else if (kind > 4.5) {
		// Bands of dark cloud that turn.
		vec2 p = place - middle;
		float swirl = sin(atan(p.y, p.x) * 3.0 + edge * 9.0 - TIME * 3.0);
		ALBEDO = mix(vec3(0.03, 0.05, 0.12), vec3(0.3, 0.75, 1.9), smoothstep(0.55, 1.0, swirl));
		ALPHA = smoothstep(1.0, 0.8, edge) * mix(0.45, 0.75, smoothstep(0.2, 1.0, swirl)) * (1.0 - smoothstep(0.9, 1.0, progress));
	} else if (kind > 3.5) {
		// Rays that grow out of the ground.
		vec2 p = place - middle;
		float rays = abs(sin(atan(p.y, p.x) * 6.0));
		float ring = smoothstep(0.9, 0.94, edge);
		ALBEDO = vec3(1.9, 1.45, 0.6);
		ALPHA = max(ring, step(edge, progress) * smoothstep(0.7, 1.0, rays) * 0.6 + 0.08);
	} else if (kind > 2.5) {
		// Four blades that close in on the victim.
		vec2 p = place - middle;
		float quarter = abs(mod(atan(p.y, p.x) / (PI * 0.5) + progress, 1.0) - 0.5) * 2.0;
		float reach = mix(0.75, 0.2, progress);
		float blade = step(reach, edge) * step(quarter, (edge - reach) / (1.0 - reach) * 0.55);
		ALBEDO = vec3(2.4, 0.12, 0.08);
		ALPHA = max(smoothstep(0.9, 0.94, edge), blade * 0.95);
	} else if (kind > 1.5) {
		// The shadow of what comes down, darker the closer it is, inside of a broken ring.
		vec2 p = place - middle;
		float dash = step(0.35, fract(atan(p.y, p.x) / TAU * 16.0 + progress * 0.5));
		float ring = smoothstep(0.92, 0.95, edge) * dash;
		float shadow = smoothstep(progress + 0.12, progress - 0.12, edge) * mix(0.35, 0.7, progress);
		ALBEDO = mix(vec3(0.015, 0.012, 0.012), vec3(1.3, 0.75, 0.3), ring);
		ALPHA = max(ring * 0.9, shadow);
	} else if (kind < 0.5) {
		float ring = smoothstep(0.9, 0.94, edge);
		float fill = step(edge, progress) * 0.35;
		ALBEDO = vec3(1.9, 0.5, 0.08);
		ALPHA = max(ring, fill + 0.12);
	} else {
		// Dark crust with glowing cracks.
		vec2 p = place * 1.3;
		float cracks = abs(sin(p.x + sin(p.y * 1.3 + TIME * 0.7)) + sin(p.y * 1.1 + sin(p.x * 0.9)));
		float heat = (1.0 - smoothstep(0.05, 0.6, cracks)) * (1.0 - progress * 0.7);
		ALBEDO = mix(vec3(0.05, 0.02, 0.015), vec3(2.4, 0.75, 0.1), heat);
		ALPHA = smoothstep(1.0, 0.8, edge + 0.08 * sin(p.x * 2.0) * sin(p.y * 2.3)) * (1.0 - smoothstep(0.7, 1.0, progress)) * 0.92;
	}
}
