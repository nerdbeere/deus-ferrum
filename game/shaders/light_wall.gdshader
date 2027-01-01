shader_type spatial;
render_mode unshaded, shadows_disabled, blend_mix, depth_draw_never, cull_disabled;
// The Wall of Light of Paragon: a row of tall windows of golden light that no shot passes.
//
// COLOR:           1 for an enemy; duration; seed
// INSTANCE_CUSTOM: age in w
// UV, UV2:         see `EffectMeshes.light_wall`

#include "ground.gdshaderinc"
#include "spells.gdshaderinc"

const float TICK = 1.0 / 30.0;
// The same numbers as in `EffectMeshes.light_wall`.
const float WINDOWS = 8.0;
const float PIER = 1.15;
const float STRIP = 2.1;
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
	VERTEX.y += (ground_height(world.xz) - MODEL_MATRIX[3].y + lift) / half_size.y;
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

void fragment() {
	const vec3 GOLD = vec3(1.55, 0.92, 0.26);
	const vec3 WHITE = vec3(2.3, 1.9, 1.2);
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
		// Light on the ground, with an edge in the color of the team.
		float away = abs(UV.y) * STRIP;
		float glow = exp(-away * 1.3);
		float edge = line(away - STRIP + 0.14, 0.16);
		float ends = smoothstep(0.0, 0.5, half_size.x - abs(along));
		float beat = 0.85 + 0.15 * sin(along * 1.8 - TIME * 4.0);
		color = mix(mix(GOLD, WHITE, glow * 0.6), side, edge);
		strength = max(glow * 0.75 * beat, edge * 0.85) * mix(1.0, ends, 0.8) * rise;
	} else {
		float y = UV.y * height;
		above = UV.y;
		float front = rise * height;
		if (y > front) {
			discard;
		}
		float foot = exp(-y * 1.1);
		// Light rises in the glass.
		float across = piece_kind == 0 ? along : UV.x * PIER + UV2.y * 40.0;
		float stripe = floor(across * 5.0);
		float climb = fract(y / height * 0.7 - TIME * (0.5 + chance(stripe + seed)) + chance(stripe * 1.7 + seed));
		float streams = pow(climb, 5.0) * (0.35 + 0.65 * chance(stripe * 3.1));
		float lead;
		float glass;
		if (piece_kind == 0) {
			float width = half_size.x * 2.0 / WINDOWS;
			float cell = (UV.x * 0.5 + 0.5) * WINDOWS;
			vec2 p = vec2((fract(cell) - 0.5) * width, y - (height - width * 0.866 - 0.3));
			float arch = lancet(p, width);
			float inside = 1.0 - smoothstep(-0.12, -0.05, arch);
			// A sun in the head of each window, and a bar down from it.
			vec2 q = p - vec2(0.0, width * 0.24);
			float sun = length(q);
			float rays = pow(abs(cos(atan(q.y, q.x) * 4.0)), 6.0) * (1.0 - smoothstep(0.2, 0.62, sun));
			float ring = line(sun - 0.34, 0.07) + (1.0 - smoothstep(0.1, 0.16, sun)) + rays * 0.7;
			float bar = line(p.x, 0.07) * step(q.y, -0.34);
			lead = line(arch + 0.09, 0.16);
			lead += max(max(line(arch + 0.34, 0.06) * 0.7, ring * 0.85), bar * 0.6) * inside;
			lead = max(lead, line(height - y - 0.08, 0.14));
			glass = 0.20 + 0.30 * streams + 0.45 * foot;
		} else {
			// A pier is one slender arch, brighter at the edge than inside.
			float width = PIER * 2.0;
			float arch = lancet(vec2(UV.x * PIER, y - (height - width * 0.866)), width);
			if (arch > 0.0) {
				discard;
			}
			lead = line(arch + 0.08, 0.15) + line(UV.x * PIER, 0.1) * 0.6;
			glass = 0.10 + 0.22 * streams + 0.3 * foot + 0.25 * exp(arch * 3.0);
		}
		lead = clamp(lead, 0.0, 1.0);
		// The team shows at the foot.
		float base = 1.0 - smoothstep(0.3, 0.42, y);
		color = mix(GOLD, WHITE, clamp(streams * 0.6 + foot * 0.35, 0.0, 1.0));
		color = mix(mix(color, WHITE, lead), side, base);
		strength = max(max(glass * (0.9 + 0.1 * sin(TIME * 5.0 + UV2.y * 9.0)), lead * 0.92), base * 0.85);
		// The edge that grows is the brightest part.
		strength = max(strength, (1.0 - smoothstep(0.0, 0.5, front - y)) * (1.0 - rise));
	}

	// All of it flashes once.
	float flash = exp(-age * 7.0);
	strength = min(strength * (1.0 + flash), 1.0);
	color += WHITE * flash * 0.5;

	// At the end it breaks into pieces, from the top down.
	float fall = 1.0 - clamp(left / BREAK_UP, 0.0, 1.0);
	float piece = chance(floor(along * 3.0) + floor(UV.x * 4.0) * 13.0 + floor(above * 14.0) * 57.0 + seed);
	strength *= step(fall * 1.9 - (1.0 - above) * 0.6, piece) * (1.0 - fall * 0.5);

	ALBEDO = color;
	ALPHA = clamp(strength, 0.0, 1.0);
}
