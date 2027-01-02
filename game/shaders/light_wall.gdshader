shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// The Wall of Light of Paragon: the windows of a burnt hall, made of light. Leaded, cracked glass
// that no shot passes, sooty and broken at the top.
//
// COLOR:           1 for an enemy; duration; seed
// INSTANCE_CUSTOM: age in w
// UV, UV2:         see `EffectMeshes.light_wall`

#include "ground.gdshaderinc"
#include "spells/colors.gdshaderinc"

const float TICK = 1.0 / 30.0;
// The same numbers as in `EffectMeshes.light_wall`.
const float WINDOWS = 8.0;
const float PIER = 1.15;
const float STRIP = 2.1;
// The windows are taller than the mesh, so that the wall reads from above.
const float TALL = 1.35;
// Seconds until the wall stands, and in which it breaks apart.
const float RISE = 0.22;
const float BREAK_UP = 0.6;

uniform float alpha = 1.0;

varying flat float is_enemy;
varying flat float age;
varying flat float left;
varying flat float seed;
varying flat vec2 half_size;
varying flat int piece_kind;

void vertex() {
	is_enemy = COLOR.r;
	seed = COLOR.b * 7.0;
	age = INSTANCE_CUSTOM.w + alpha * TICK;
	left = COLOR.g - age;
	half_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	piece_kind = int(UV2.x + 0.5);
	vec4 world = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// The foot of the wall follows the terrain.
	float lift = piece_kind == 2 ? 0.14 : -0.15;
	VERTEX.y = VERTEX.y * TALL + (ground_height(world.xz) - MODEL_MATRIX[3].y + lift) / half_size.y;
	half_size.y *= TALL;
}

// 1 on a line, and soft around it.
float line(float away, float width) {
	float pixel = fwidth(away);
	return 1.0 - smoothstep(width * 0.5 - pixel, width * 0.5 + pixel, abs(away));
}

// The distance to the edge of a pointed arch, negative inside. `p.y` is 0 where it bends.
float lancet(vec2 p, float width) {
	return p.y < 0.0
		? abs(p.x) - width * 0.5
		: max(length(p - vec2(width * 0.5, 0.0)), length(p + vec2(width * 0.5, 0.0))) - width;
}

// Panes of glass that are all a little different, set in lead. `x`: distance to the next lead,
// `y` and `z`: two random numbers of the pane.
vec3 panes(vec2 p) {
	// Rows that are not level, and panes whose sides lean.
	float v = p.y / 1.35 + 0.22 * sin(p.x * 2.7 + seed) + 0.12 * sin(p.x * 6.1);
	float row = floor(v);
	float u = p.x / 0.70 + chance(row + seed) * 3.0 + (fract(v) - 0.5) * (chance(row * 7.0) - 0.5) * 1.4;
	float column = floor(u);
	float away = min((0.5 - abs(fract(u) - 0.5)) * 0.64, (0.5 - abs(fract(v) - 0.5)) * 1.20);
	float lot = chance(column * 17.0 + row * 59.0 + seed);
	return vec3(away, lot, chance(lot * 91.0));
}

void fragment() {
	const vec3 GOLD = vec3(0.62, 0.30, 0.045);
	const vec3 AMBER = vec3(0.30, 0.11, 0.022);
	const vec3 IVORY = vec3(0.56, 0.48, 0.31);
	const vec3 SHINE = vec3(2.1, 1.55, 0.70);
	const vec3 LEAD = vec3(0.035, 0.028, 0.022);
	const vec3 GILT = vec3(0.60, 0.34, 0.07);
	vec3 side = side_color(is_enemy);
	float height = half_size.y;
	float along = UV2.y * half_size.x;

	// The wall grows from the middle to the ends, and up.
	float rise = clamp((age - abs(UV2.y) * 0.12) / RISE, 0.0, 1.0);
	rise = 1.0 - pow(1.0 - rise, 3.0);

	vec3 color;
	float strength;
	float above = 0.0;
	if (piece_kind == 2) {
		// Gold light that falls through the glass onto the ground in patches.
		float away = abs(UV.y) * STRIP;
		vec3 pane = panes(vec2(along + away * 0.35, away * 1.3));
		float in_lead = step(0.05, pane.x);
		float patch_ = exp(-away * 0.7) * in_lead * (0.35 + 0.65 * pane.z);
		float ends = smoothstep(0.0, 0.5, half_size.x - abs(along));
		// Who looks along the wall sees only this. So it is a band as wide as the wall, and its edges
		// have the color of the team.
		float band = 1.0 - smoothstep(STRIP * 0.66, STRIP * 0.72, away);
		float wander = 0.5 + 0.5 * sin(along * 1.9 - TIME * 2.4 + seed);
		float team = line(away - STRIP * 0.78, 0.22) * (0.65 + 0.35 * step(0.35, pane.z));
		float foot = exp(-away * 3.0);
		vec3 gold = mix(pane.y < 0.36 ? IVORY : GOLD * 1.5, SHINE, clamp(foot * 0.8 + 0.25 * wander * pane.z, 0.0, 1.0));
		color = mix(mix(LEAD, gold, in_lead), side, team);
		strength = max(max((0.30 + patch_ * 0.65) * band, foot * 0.9), team * 0.8) * mix(1.0, ends, 0.8) * rise;
	} else {
		float y = UV.y * height;
		above = UV.y;
		float front = rise * height;
		if (y > front) {
			discard;
		}
		float across = piece_kind == 0 ? along : UV.x * PIER + UV2.y * 40.0;
		vec3 pane = panes(vec2(across, y));
		float lead = line(pane.x, 0.14);
		// A crack through a few of the panes.
		float crack = line(fract((across * 1.7 + y * (pane.z * 4.0 - 2.0)) * 0.9) - 0.5, 0.05) * step(0.72, pane.z);
		// Light wanders behind the glass.
		float wander = pow(0.5 + 0.5 * sin(across * 1.9 + y * 1.4 - TIME * 2.4 + seed), 4.0);
		vec3 glass = pane.y < 0.36 ? IVORY : pane.y < 0.74 ? GOLD : AMBER;
		glass *= 0.45 + 0.65 * pane.z + 0.60 * wander;
		glass = mix(glass, SHINE, exp(-y * 2.2) * 0.5);
		float frame;
		float dense = 0.58;
		// The team shows at the foot of the windows.
		float base = 1.0 - smoothstep(0.44, 0.54, y);
		float sill = line(y - 0.58, 0.12);
		if (piece_kind == 0) {
			float width = half_size.x * 2.0 / WINDOWS;
			float cell = (UV.x * 0.5 + 0.5) * WINDOWS;
			float window = floor(cell);
			vec2 p = vec2((fract(cell) - 0.5) * width, y - (height - width * 0.866 - 0.3));
			float arch = lancet(p, width - 0.08);
			// Above the arch there is nothing but the stumps of the wall.
			if (arch > 0.12) {
				discard;
			}
			// Some arches are broken off, each in its own slant.
			float lot = chance(window + seed);
			float broken = height * (lot < 0.35 ? 0.58 + lot * 0.5 : 1.2) + (fract(cell) - 0.5) * (lot - 0.18) * 4.0 + (pane.y - 0.5) * 0.35;
			if (y > broken) {
				discard;
			}
			frame = line(arch, 0.28);
			// A sun in the head of the window, of which a part is gone.
			vec2 q = p - vec2(0.0, width * 0.18);
			float ring = line(length(q) - width * 0.22, 0.07) * step(-0.6 + lot, sin(atan(q.y, q.x) + lot * 20.0));
			frame = max(frame, ring);
			glass = mix(glass, SHINE * 0.8, (1.0 - smoothstep(0.0, width * 0.2, length(q))) * 0.7);
		} else {
			// A pier is a low stub of what held the windows.
			float lot = chance(UV2.y * 31.0 + seed);
			float top = height * (0.24 + 0.22 * lot) - abs(UV.x) * (0.4 + lot) + UV.x * (lot - 0.5) * 0.5;
			if (y > top) {
				discard;
			}
			frame = line(y - top + 0.07, 0.12) * 0.7;
			dense = 0.16;
			base *= 0.0;
			sill *= 0.0;
		}
		// Higher up the glass is sooty, and panes have fallen out.
		float high = y / height + (pane.z - 0.5) * 0.25;
		float soot = smoothstep(0.36, 0.80, high);
		float gone = step(0.94 - 0.62 * smoothstep(0.25, 0.85, high), pane.y * 0.6 + pane.z * 0.4);
		glass = mix(glass, LEAD * 2.5, soot * (0.45 + 0.5 * pane.y));
		color = mix(glass, SHINE, crack * (1.0 - soot));
		strength = max(dense * (1.0 - 0.2 * pane.z), crack * 0.8) * (1.0 - gone);
		// Lead between the panes, gilded on the frames.
		color = mix(color, LEAD, lead);
		strength = max(strength, lead * 0.80 * (1.0 - gone * 0.4));
		color = mix(color, GILT * (0.55 + 0.9 * pane.z + wander), frame);
		strength = max(strength, frame * 0.95);
		// Glass in the color of the team, in the same lead.
		color = mix(color, mix(side * (0.35 + 0.45 * pane.z), LEAD, lead), base);
		color = mix(color, LEAD, sill);
		strength = max(strength, max(base, sill) * 0.9);
		// The edge that grows is the brightest part.
		float edge = (1.0 - smoothstep(0.0, 0.5, front - y)) * (1.0 - rise);
		color = mix(color, SHINE, edge);
		strength = max(strength, edge);
	}

	// All of it flashes once.
	float flash = exp(-age * 9.0);
	strength = min(strength * (1.0 + flash), 1.0);
	color = mix(color, SHINE, flash * 0.6);

	// At the end it breaks into pieces, from the top down.
	float fall = 1.0 - clamp(left / BREAK_UP, 0.0, 1.0);
	float piece = chance(floor(along * 3.0) + floor(UV.x * 4.0) * 13.0 + floor(above * 14.0) * 57.0 + seed);
	strength *= step(fall * 1.9 - (1.0 - above) * 0.6, piece) * (1.0 - fall * 0.5);

	ALBEDO = color;
	ALPHA = clamp(strength, 0.0, 1.0);
}
