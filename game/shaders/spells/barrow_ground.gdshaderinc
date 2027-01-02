// Barrow: the wreck yard. Heavy things are dragged over the ground: it is torn into furrows, ochre
// iron is scraped off at their rims, and acid stands in a few seams.

const vec3 BARROW_RUST = vec3(0.20, 0.065, 0.018);

/// Furrows from all sides, each one of its own width, from `from` to `to` meters away from the middle.
/// It is pointed at `from` and wide at `to`. x: inside of a furrow, y: its scraped rim, z: how far
/// the place is from the point (0) to the wide end (1).
vec3 barrow_furrows(Ground g, float count, float from, float to) {
	// Unevenly spread, and bent, because what was dragged here did not go straight.
	float turn = g.angle / TAU * count + 0.55 * sin(g.angle * 2.0 + g.seed * 9.0) + (g.wide - 0.5) * 1.1
		+ g.away * 0.09 + g.seed * count;
	float own = chance(mod(floor(turn), count) + g.seed * 7.0);
	float tip = from * (0.55 + 0.9 * own);
	to -= (to - tip) * 0.35 * fract(own * 5.0) * step(0.5, fract(own * 13.0));
	float along = clamp((g.away - tip) / max(to - tip, 0.1), 0.0, 1.0);
	float across = abs(fract(turn) - 0.5) * TAU * g.away / count + (g.fine - 0.5) * 0.35;
	float width = (0.05 + 0.95 * sqrt(along)) * (0.25 + 1.3 * own * own) * min(g.radius / 7.0, 1.0);
	float there = step(tip, g.away) * step(g.away, to);
	float inside = 1.0 - smoothstep(width * 0.75, width, across);
	float rim = line(across - width - 0.08, 0.16) * smoothstep(0.35, 0.6, g.fine);
	return vec3(inside * there, rim * there, along);
}

/// The load is on its way down. The ground gets dark, and it is torn toward the middle: when the
/// points of the furrows meet there, it lands.
vec4 barrow_falling(Ground g) {
	vec4 color = vec4(SOOT, (0.32 + 0.30 * g.t * g.t) * burnt(g, g.radius));
	float tip = g.radius * 0.85 * (1.0 - g.t);
	vec3 furrow = barrow_furrows(g, 9.0, tip, g.radius - 0.4);
	color = over(color, SOOT * 0.6, furrow.x * 0.88);
	color = over(color, mix(BARROW_RUST, METAL[BARROW], g.piece) * 0.8, furrow.y * 0.8);
	// The acid is at the points, where the ground is torn just now.
	float fresh = furrow.x * (1.0 - smoothstep(0.0, 0.09, furrow.z));
	color = over(color, ember(BARROW, 0.55), fresh * 0.85);
	color = over(color, ember(BARROW, 0.25 + 0.5 * g.t), cracked(g, 0.1 + 0.3 * g.t) * furrow.x * 0.55);
	// Just before it lands, all seams below the load wake.
	float last = smoothstep(0.6, 1.0, g.t);
	float barrow_heart = 1.0 - smoothstep(0.2, 0.7, g.edge + (g.wide - 0.5) * 0.7);
	color = over(color, ember(BARROW, 0.35), cracked(g, 0.2 * last) * last * barrow_heart * 0.75);
	return with_border(color, g, 1.0);
}

vec4 barrow_zone(int which, Ground g) {
	return barrow_falling(g);
}

vec4 barrow_wave(int motion, Ground g) {
	float front = wave_front(g.t) * g.radius;
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.0, 0.45, g.t);
	if (motion == INWARD) {
		// Wrecks leave drag marks on their way into the maw.
		float reach = g.radius * (1.0 - smoothstep(0.0, 0.8, g.t));
		vec3 furrow = barrow_furrows(g, 7.0, reach * 0.3, reach);
		vec4 color = vec4(SOOT, furrow.x * 0.7 * fade);
		color = over(color, METAL[BARROW] * 0.7, furrow.y * 0.7 * fade);
		color = over(color, ember(BARROW, 0.6), cracked(g, 0.4) * (1.0 - smoothstep(0.0, 2.2, g.away)) * sin(g.t * PI));
		return color;
	}
	float passed = step(g.away, front);
	vec4 color = vec4(SOOT, burnt(g, front) * 0.55 * fade);
	// Rust and oil are flung out, and the load scrapes the ground on its way.
	color = over(color, BARROW_RUST * (0.6 + g.fine), passed * smoothstep(0.62, 0.85, g.piece) * 0.55 * fade);
	vec3 furrow = barrow_furrows(g, 9.0, g.radius * 0.22, front);
	color = over(color, SOOT * 0.6, furrow.x * 0.75 * fade);
	color = over(color, mix(BARROW_RUST, METAL[BARROW], g.piece), furrow.y * 0.65 * fade);
	// Acid comes up through the broken crust, at first everywhere, then only near the middle.
	float near = 1.0 - smoothstep(0.1, 0.35 + 0.45 * heat, g.edge + (g.wide - 0.5) * 0.9);
	color = over(color, ember(BARROW, 0.20 + 0.45 * heat), cracked(g, 0.35 * heat + 0.08) * passed * near * fade);
	color = over(color, FLASH[BARROW], cracked(g, 0.4) * line(front - g.away - 0.6, 0.9) * (1.0 - smoothstep(0.08, 0.22, g.t)));
	return with_border(color, g, 0.9 * (1.0 - smoothstep(0.15, 0.55, g.t)) * passed);
}

/// What stays: a stain of oil with flakes of rust, and a few seams that are still green.
vec4 barrow_mark(Ground g) {
	float heat = 1.0 - smoothstep(0.0, 0.35, g.t);
	float burn = burnt(g, g.radius * 0.8);
	vec4 color = vec4(SOOT, burn * 0.55);
	color = over(color, BARROW_RUST * (0.5 + g.fine), burn * smoothstep(0.68, 0.9, g.piece) * smoothstep(0.04, 0.12, g.shard) * 0.6);
	color = over(color, ember(BARROW, heat * 0.4), cracked(g, 0.35 * heat) * smoothstep(0.45, 0.65, g.wide) * burn * heat);
	color.a *= 1.0 - smoothstep(0.55, 1.0, g.t);
	return color;
}
