// Toll: the bell foundry. Its ground does not burn, it rings: dust stands in ridges, plates jump,
// and warm ember shows where the crust was struck.

/// The side on which the great bell lacks a stave. It looks to the camera. The pieces use it too.
const float TOLL_GAP = 1.2;
const vec3 TOLL_BLACK = vec3(0.030, 0.024, 0.017);
const vec3 TOLL_DUST = vec3(0.20, 0.25, 0.19);

/// Dust that stands in ridges, as on a struck plate. `away` is in meters across the ridges: one side
/// of each is lit and the other is dark.
vec4 toll_ridges(vec4 below, Ground g, float away, float apart, float strength) {
	float wave = sin(away / apart * TAU);
	// Pieces of each ridge are gone, so that no ridge is a clean ring.
	float broken = smoothstep(0.36, 0.52, g.fine + (g.piece - 0.5) * 0.25);
	below = over(below, SOOT, smoothstep(0.1, 0.9, -wave) * strength * 0.75);
	vec3 crest = mix(BODY[TOLL] * 1.3, METAL[TOLL], g.piece * 0.7);
	return over(below, crest, smoothstep(0.55, 0.95, wave) * strength * broken * 0.85);
}

/// The shadow of a bell that falls. It grows until it fills the area, and then the bell is there.
vec4 toll_falling(Ground g) {
	float reach = g.radius * (0.22 + 0.78 * g.t);
	float ragged = (g.wide - 0.5) * 0.5 + (g.fine - 0.5) * 0.35;
	float in_ = reach - g.away + ragged;
	vec4 color = vec4(SOOT, 0.22 * burnt(g, g.radius));
	// Darkest at the lip, as the shadow of something hollow.
	float lip = smoothstep(1.6, 0.25, in_) * step(0.0, in_);
	color = over(color, SOOT, step(0.0, in_) * (0.42 + 0.30 * g.t) + lip * 0.25);
	// Light falls from the gap in its side.
	float turn = abs(mod(g.angle - TOLL_GAP + PI, TAU) - PI);
	float wedge = smoothstep(0.34, 0.14, turn + (g.fine - 0.5) * 0.3) * step(0.0, in_);
	color = over(color, ember(TOLL, 0.14), wedge * smoothstep(0.35, 0.9, g.away / reach) * (0.2 + 0.25 * g.t));
	// The air below it presses the cracks open at the lip.
	float press = smoothstep(1.3, 0.0, abs(in_ - 0.1));
	float small = step(g.radius, 5.75);
	color = over(color, ember(TOLL, 0.18 + 0.35 * g.t), cracked(g, press * (0.15 + 0.35 * g.t)) * press);
	color = over(color, METAL[TOLL], line(in_ - 0.1, 0.24) * smoothstep(0.35, 0.55, g.fine) * 0.85);
	// The many shells of the Last Hour show their edges less strongly.
	return with_border(color, g, 1.0 - 0.35 * small);
}

/// The wait for the second ring. The ground hums: dust stands in ridges that tremble, and a dark
/// band of silence runs from the edge to the bell. When it is there, the bell rings.
vec4 toll_humming(Ground g) {
	float inside = step(g.edge, 1.0);
	float shiver = sin(TIME * 47.0 + g.wide * 9.0) * 0.16 * (0.4 + g.t);
	// It stops at the feet of the bell, where one still sees it.
	float closing = mix(g.radius, 4.0, g.t);
	float from_band = g.away - closing + (g.wide - 0.5) * 1.6 + (g.piece - 0.5) * 0.6;
	vec4 color = vec4(SOOT, 0.20 * inside);
	// The dust is awake behind the band, and most at the edge.
	float awake = smoothstep(-0.5, 0.8, from_band) * inside;
	float strength = (0.22 + 0.50 * g.t) * max(awake * exp(-max(from_band, 0.0) * 0.22), smoothstep(0.80, 1.0, g.edge) * inside);
	// The dust stands in patches, not in whole rings.
	color = toll_ridges(color, g, g.away + (g.wide - 0.5) * 4.5 + shiver, 1.35, strength * smoothstep(0.40, 0.62, g.wide + (g.fine - 0.5) * 0.5));
	// The band itself: the plates in it light up in their cracks.
	float band = smoothstep(2.2, 0.0, abs(from_band)) * inside;
	color = over(color, SOOT, smoothstep(2.6, 0.6, from_band) * step(0.0, from_band) * inside * 0.45);
	color = over(color, ember(TOLL, 0.25 + 0.25 * g.t), cracked(g, band * (0.2 + 0.25 * g.t)) * band);
	color = over(color, METAL[TOLL] * 1.3, line(from_band, 0.6) * inside * smoothstep(0.36, 0.56, g.fine) * (0.35 + 0.55 * g.piece));
	return with_border(color, g, 1.0);
}

/// Last Hour: cracked ground below the shells, and a fuse of ember along the rim that burns down.
vec4 toll_hour(Ground g) {
	float inside = step(g.edge, 1.0);
	float fade = 1.0 - smoothstep(0.94, 1.0, g.t);
	float rim = (1.0 - g.edge) * g.radius;
	vec4 color = vec4(SOOT, (0.20 + 0.20 * smoothstep(5.0, 0.5, rim)) * inside);
	// Faint cracks, some of which breathe.
	float breath = 0.5 + 0.5 * sin(TIME * 2.4 + g.piece * 20.0);
	color = over(color, ember(TOLL, 0.05 + 0.15 * breath), cracked(g, 0.12) * inside * smoothstep(0.54, 0.68, g.wide) * 0.7);
	// The trench of the fuse: what is left of the time glows, what is over is black.
	float trench = rim - 1.0 - (g.wide - 0.5) * 0.9;
	float turn = fract((g.angle + PI * 0.5) / TAU + g.seed);
	float left = step(g.t, turn);
	float in_trench = line(trench, 0.7) * inside;
	color = over(color, SOOT, in_trench * 0.85);
	// The coals of it are broken, each glows as it will.
	float coals = smoothstep(0.04, 0.10, g.shard) * smoothstep(0.15, 0.45, g.piece);
	color = over(color, ember(TOLL, 0.10 + 0.20 * g.piece), line(trench, 0.20) * inside * left * coals);
	color = over(color, METAL[TOLL] * 0.25, line(trench, 0.24) * inside * (1.0 - left) * step(0.55, g.piece));
	// The burning end of it.
	float head = abs(turn - g.t) * TAU * g.away;
	color = over(color, ember(TOLL, 0.85), smoothstep(1.3, 0.2, head) * line(trench, 0.9) * inside);
	return with_border(color, g, fade);
}

vec4 toll_zone(int which, Ground g) {
	if (which == 6) {
		return toll_hour(g);
	}
	if (which == 14) {
		return toll_humming(g);
	}
	return toll_falling(g);
}

/// The bell has struck: its lip is pressed into the crust, and the sound runs out of it.
vec4 toll_struck(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float front = wave_front(g.t * 1.6) * g.radius;
	float behind = front - g.away + (g.wide - 0.5) * 1.2;
	float passed = step(0.0, behind);
	float mouth = g.radius * 0.46;
	// Quieter for the shells of the Last Hour, which come in numbers.
	float heat = (1.0 - smoothstep(0.05, 0.75, g.t)) * (1.0 - 0.5 * step(g.radius, 5.75));
	vec4 color = vec4(SOOT, burnt(g, front) * 0.55 * fade);
	float sound = passed * exp(-behind * 0.55) * (1.0 - smoothstep(0.25, 0.7, g.t));
	color = toll_ridges(color, g, behind - 0.25, 1.15, sound);
	color = over(color, SOOT, line(g.away - mouth + (g.fine - 0.5) * 0.6, 0.85) * 0.85 * fade);
	float near = smoothstep(g.radius * 0.55, 0.0, abs(g.away - mouth)) * passed;
	color = over(color, ember(TOLL, 0.15 + 0.4 * heat), cracked(g, near * (0.15 + 0.45 * heat)) * near * fade);
	color = over(color, ember(TOLL, 0.6), line(g.away - mouth - 0.25 + (g.fine - 0.5) * 0.9, 0.24) * heat);
	color = over(color, FLASH[TOLL], (1.0 - smoothstep(0.0, 0.09, g.t)) * line(behind - 0.3, 1.0) * 0.6);
	return with_border(color, g, 0.85 * fade * passed);
}

/// A peal: ridges of dust follow the front, plate by plate, and the cracks light up where the sound
/// is loudest.
vec4 toll_peal(Ground g) {
	float front = wave_front(g.t) * g.radius;
	// Each fine plate of the ground hears it a little sooner or later, so that the front is torn.
	float behind = front - g.away + (g.wide - 0.5) * 2.6 + (g.piece - 0.5) * 1.3;
	float passed = step(0.0, behind);
	float fade = 1.0 - smoothstep(0.35, 0.78, g.t);
	float inside = step(g.edge, 1.0);
	vec4 color = vec4(SOOT, passed * inside * 0.28 * fade);
	float sound = passed * inside * smoothstep(7.0, 0.5, behind) * fade;
	color = toll_ridges(color, g, behind - 0.35, 1.6, sound);
	float blow = passed * inside * smoothstep(2.0, 0.0, behind);
	color = over(color, ember(TOLL, 0.15 + 0.35 * blow), cracked(g, blow * 0.45) * blow * fade);
	// The crest is dust that the front throws up, in torn pieces.
	color = over(color, METAL[TOLL], line(behind - 0.45, 0.6) * inside * fade * 0.85 * smoothstep(0.42, 0.62, g.fine) * (0.3 + 0.7 * g.piece));
	return with_border(color, g, fade * passed);
}

/// The spades are in: a torn crack runs from one to the next, and four more toward the middle.
vec4 toll_planted(Ground g) {
	float fade = 1.0 - smoothstep(0.65, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.08, 0.8, g.t);
	float torn = (g.fine - 0.5) * 0.9 + (g.wide - 0.5) * 0.7;
	// The spades stand on the diagonals, so the cracks between them make a square.
	vec2 q = abs(g.p);
	float corner = g.radius * 0.97 * 0.7071;
	float chord = abs(max(q.x, q.y) - corner * (0.93 + 0.07 * abs(q.x - q.y) / corner) + torn);
	float spoke = abs(q.x - q.y) * 0.7071 + torn * 0.7;
	spoke = mix(9.0, abs(spoke), smoothstep(g.radius * 0.38, g.radius * 0.6, g.away) * step(g.away, g.radius * 0.96));
	float pit = length(q - vec2(corner)) + torn * 1.5;
	float open = smoothstep(0.0, 0.1, g.t);
	vec4 color = vec4(SOOT, burnt(g, g.radius) * 0.34 * fade);
	color = over(color, SOOT, smoothstep(2.0, 0.8, pit) * 0.80 * fade);
	float seam = min(chord, spoke);
	color = over(color, SOOT, line(seam, 0.75) * 0.75 * fade * open);
	color = over(color, ember(TOLL, 0.15 + 0.35 * heat), line(seam, 0.17) * fade * open * smoothstep(0.3, 0.55, g.wide + g.piece * 0.2));
	float near = smoothstep(2.4, 0.4, min(pit, seam + 0.8));
	color = over(color, ember(TOLL, 0.2 + 0.3 * heat), cracked(g, 0.4 * near * open) * near * heat);
	return with_border(color, g, 0.9 * fade);
}

vec4 toll_wave(int motion, Ground g) {
	if (motion == RING) {
		return toll_peal(g);
	}
	if (motion == BURST) {
		return toll_planted(g);
	}
	return toll_struck(g);
}

/// What stays: dust that has settled in the ridges of the last sound, and green flakes.
vec4 toll_mark(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float heat = 1.0 - smoothstep(0.0, 0.45, g.t);
	float burn = burnt(g, g.radius * 0.80);
	vec4 color = vec4(SOOT, burn * 0.45);
	color = toll_ridges(color, g, g.away + (g.wide - 0.5) * 2.6, 1.3, burn * 0.28 * smoothstep(0.25, 0.6, g.edge));
	color = over(color, BODY[TOLL], burn * step(0.86, g.piece) * 0.4);
	color = over(color, ember(TOLL, heat * 0.55), cracked(g, 0.4 * heat) * burn * heat * step(g.edge, 0.6));
	color.a *= fade;
	return color;
}
