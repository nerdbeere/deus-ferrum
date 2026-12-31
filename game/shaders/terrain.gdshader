shader_type spatial;
// The crust, the melt between it, and pavements. The fog of war and the player's aiming aids
// lie on top, which this way follow the ground exactly.

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);

/// From, to; and half the width, 0 for none.
uniform vec4 aim_line;
uniform float aim_width = 0.0;
/// Center, radius, and style: 0 none, 1 outline, 2 filled.
uniform vec4 aim_circles[3];
uniform vec3 aim_color : source_color = vec3(1.0, 0.55, 0.15);

/// The paved ground behind each Core: middle, the direction of the Core along x, and team.
uniform vec4 sanctuaries[2];
/// Radius of the pavement and of the part that heals; 0 for none.
uniform vec2 sanctuary_size = vec2(0.0);
uniform vec3 sanctuary_colors[2] : source_color;

/// Distance to the border of a plate, a number for each plate, and the place in it.
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
/// Meters until the plates repeat, and the largest distance to a border that they know.
uniform vec2 plates_scale = vec2(100.0, 2.5);
uniform vec2 core_places[2];
/// 0 for a map without main buildings.
uniform float core_radius = 0.0;

#include "land.gdshaderinc"
#include "melt.gdshaderinc"

varying vec3 world;

/// Where a shadow falls for each meter of height; the sun of match.tscn.
const vec2 SUN = vec2(0.637, -0.910);

void vertex() {
	world = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

vec2 scatter(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

/// How much of a line of this width covers the point, never thinner than a pixel.
float line(float d, float width, float pixel) {
	float w = max(width, pixel);
	return (1.0 - smoothstep(w * 0.5 - pixel * 0.5, w * 0.5 + pixel * 0.5, abs(d))) * width / w;
}

/// Worn slabs in rings around a pool of embers, from which channels lead to a ring of brass.
/// `glow` is what shines in the color of the team.
vec3 pave(vec3 ground, vec2 p, float pixel, out vec3 glow) {
	glow = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = (p - sanctuaries[i].xy) * sanctuaries[i].z;
		float r = length(q);
		if (r > sanctuary_size.x + 6.0) {
			continue;
		}
		vec3 team = sanctuary_colors[int(sanctuaries[i].w)];
		float turn = atan(q.y, q.x) / TAU + 0.5;

		// Slabs: every ring has more of them, and is laid with an offset.
		float deep = 2.6;
		float row = floor(r / deep);
		float count = 6.0 * (row + 1.0);
		float along = turn * count + mod(row, 2.0) * 0.5;
		float number = mod(floor(along), count);
		float side = (0.5 - abs(fract(along) - 0.5)) * TAU * r / count;
		float front = (0.5 - abs(fract(r / deep) - 0.5)) * deep;
		bool is_way = false;
		if (q.x > sanctuary_size.x - 3.2 && abs(q.y) < 3.6) {
			// The way to the Core.
			is_way = true;
			row = 100.0 + floor(q.x / 1.7);
			along = q.y / 2.4 + mod(row, 2.0) * 0.5;
			number = floor(along);
			side = (0.5 - abs(fract(along) - 0.5)) * 2.4;
			front = (0.5 - abs(fract(q.x / 1.7) - 0.5)) * 1.7;
		}
		vec2 dice = scatter(vec2(number + 3.0, row * 7.0 + 1.0));
		// Slabs at the edge have sunk or are gone.
		float ragged = is_way ? 0.0 : smoothstep(sanctuary_size.x - 5.5, sanctuary_size.x + 1.5, r);
		float is_there = step(ragged * 1.05, dice.x + 0.12) * step(r, sanctuary_size.x + 1.5);
		if (is_way) {
			is_there = step(q.x, sanctuary_size.x + 3.4);
		}
		float joint = 1.0 - smoothstep(0.05, 0.05 + max(pixel, 0.06), min(side, front));
		float bevel = 1.0 - smoothstep(0.08, 0.35 + pixel, min(side, front));
		vec3 slab = mix(vec3(0.052, 0.047, 0.050), vec3(0.098, 0.088, 0.086), dice.y);
		slab *= 1.0 + 0.10 * sin(p.x * 1.9 + dice.x * 9.0) * sin(p.y * 2.3 + dice.y * 7.0);
		slab = mix(slab, slab * 1.35, bevel * (1.0 - joint));
		slab = mix(slab, vec3(0.012, 0.010, 0.012), joint);
		ground = mix(ground, slab, is_there);

		// Brass marks where the healing ends: a halo with rays that point outward.
		vec3 brass = vec3(0.36, 0.19, 0.045);
		float heals = sanctuary_size.y;
		float rays = abs(fract(turn * 48.0) - 0.5) * 2.0;
		float ray = step(heals, r) * step(r, heals + 0.25 + 1.0 * rays * rays * rays);
		float halo = max(line(r - heals, 0.34, pixel), ray * 0.9);
		halo = max(halo, line(r - 5.6, 0.26, pixel));
		if (is_way) {
			halo = max(halo, line(abs(q.y) - 3.35, 0.24, pixel) * step(q.x, sanctuary_size.x + 3.4));
		}
		ground = mix(ground, brass * (0.8 + 0.4 * dice.x), halo * 0.92);

		// Eight channels, and light that runs outward in them.
		float eighth = (fract(turn * 8.0) - 0.5) / 8.0 * TAU * r;
		float inside = step(4.2, r) * step(r, heals);
		float channel = line(eighth, 0.24, pixel) * inside;
		channel = max(channel, line(r - heals + 0.55, 0.16, pixel));
		float flow = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(r * 0.85 - TIME * 2.2), 3.0);
		float shine = exp(-abs(eighth) * 1.6) * inside * 0.05;
		glow += team * (channel * flow * 1.5 + shine * flow);

		// The pool in the middle.
		float pool = 1.0 - smoothstep(4.0, 4.0 + max(pixel, 0.1), r + 0.12 * sin(turn * TAU * 9.0));
		float waves = sin(r * 2.7 - TIME * 1.6 + 1.1 * sin(turn * TAU * 3.0 + TIME * 0.5));
		float crust = smoothstep(-0.2, 0.9, waves + 0.35 * sin(q.x * 3.1) * sin(q.y * 2.7));
		ground = mix(ground, vec3(0.02), pool);
		glow = mix(glow, team * mix(0.12, 1.25, crust) + vec3(0.25) * pow(crust, 4.0), pool);
		glow += team * 0.10 * exp(-max(r - 4.0, 0.0) * 0.45) * (1.0 - pool);
	}
	return ground;
}

/// Slabs in rings around each main building, with an edge of brass.
vec3 pave_core(vec3 ground, vec2 p, float pixel) {
	for (int i = 0; i < 2; i++) {
		vec2 q = p - core_places[i];
		float r = length(q);
		if (core_radius <= 0.0 || r > core_radius + 1.0) {
			continue;
		}
		const float DEEP = 2.3;
		float row = floor(r / DEEP);
		float count = 8.0 * (row + 1.0);
		float along = (atan(q.y, q.x) / TAU + 0.5) * count + mod(row, 2.0) * 0.5;
		float side = min((0.5 - abs(fract(along) - 0.5)) * TAU * r / count, (0.5 - abs(fract(r / DEEP) - 0.5)) * DEEP);
		vec2 dice = scatter(vec2(mod(floor(along), count) + 5.0, row * 5.0 + 2.0));
		float joint = 1.0 - smoothstep(0.05, 0.05 + max(pixel, 0.06), side);
		float bevel = 1.0 - smoothstep(0.08, 0.35 + pixel, side);
		vec3 slab = mix(vec3(0.050, 0.045, 0.049), vec3(0.090, 0.081, 0.081), dice.y);
		slab = mix(slab, slab * 1.35, bevel * (1.0 - joint));
		slab = mix(slab, vec3(0.012, 0.010, 0.012), joint);
		float edge = core_radius - 0.5;
		ground = mix(ground * mix(0.55, 1.0, smoothstep(edge, edge + 1.5, r)), slab, 1.0 - smoothstep(edge, edge + max(pixel, 0.05), r));
		ground = mix(ground, vec3(0.36, 0.19, 0.045), line(r - edge, 0.3, pixel) * 0.9);
	}
	return ground;
}

/// Matt plates of cold slag. Only here and there is it still warm below; `glow` tells.
vec3 crust(vec2 p, vec4 land, float pixel, out float glow) {
	float road = land.r;
	vec4 wide = texture(clouds, p / 210.0);
	vec4 fine = texture(clouds, p / 23.0);
	vec4 plate = texture(plates, (p + (fine.rg - 0.5) * 1.6) / plates_scale.x);
	float border = plate.r * plates_scale.y;

	vec3 base = mix(vec3(0.032, 0.0265, 0.030), vec3(0.060, 0.050, 0.051), smoothstep(0.35, 0.65, wide.r));
	base *= 0.90 + 0.20 * fine.b;
	// Each plate has its own shade and leans a little.
	vec2 lean = vec2(plate.g - 0.5, fract(plate.g * 7.3) - 0.5);
	float shade = mix(0.84, 1.16, plate.g) * (1.0 + dot(plate.ba - 0.5, lean) * 1.1);
	float joint = 1.0 - smoothstep(0.07, 0.07 + max(pixel, 0.08), border);
	float bevel = 1.0 - smoothstep(0.12, 0.50 + pixel, border);
	// Roads are worn smooth, and rocks and shores have closed the gaps.
	float open = smoothstep(4.2, 7.5, road);
	vec3 color = base * mix(1.0, shade, open);
	color *= 1.0 + 0.32 * bevel * (1.0 - joint) * open;
	// From far away the gaps get fainter instead of wider.
	float thin = 0.15 / (0.07 + max(pixel, 0.08));
	color = mix(color, vec3(0.007, 0.005, 0.006), joint * open * thin * 0.92);

	// Bone dust on the roads.
	float d = road + (fine.r - 0.5) * 2.2;
	vec3 dust = vec3(0.128, 0.098, 0.079) * (0.86 + 0.28 * fine.g);
	color = mix(color, color * 0.72, 1.0 - smoothstep(4.0, 5.6, d));
	color = mix(color, dust, 1.0 - smoothstep(3.1, 4.3, d));

	float calm = smoothstep(5.5, 10.0, road) * smoothstep(-1.5, -5.0, land.b) * smoothstep(0.0, -2.0, land.g);
	float warm = smoothstep(0.60, 0.70, wide.g) * calm;
	float pulse = 0.78 + 0.22 * sin(TIME * 0.8 + p.x * 0.15 + p.y * 0.11);
	glow = ((1.0 - smoothstep(0.05, 0.05 + max(0.16, pixel), border)) * 0.85 + 0.075 * exp(-border * 1.5)) * warm * pulse;
	return color;
}

float aim_strength(vec2 p) {
	float strength = 0.0;
	if (aim_width > 0.0) {
		vec2 way = aim_line.zw - aim_line.xy;
		float len = max(length(way), 0.001);
		vec2 dir = way / len;
		vec2 q = p - aim_line.xy;
		float along = dot(q, dir);
		float side = abs(dot(q, vec2(-dir.y, dir.x)));
		// The end is an arrow head.
		float width = aim_width * (1.0 - smoothstep(len - aim_width * 1.6, len, along));
		if (along > 0.0 && side < width) {
			float border = step(width - 0.16, side);
			strength = max(0.18 + 0.32 * along / len, border * 0.85);
		}
	}
	for (int i = 0; i < 3; i++) {
		vec4 circle = aim_circles[i];
		if (circle.w > 0.5) {
			float d = distance(p, circle.xy) - circle.z;
			float ring = smoothstep(-0.32, -0.16, d) * (1.0 - smoothstep(-0.02, 0.06, d));
			float fill = circle.w > 1.5 && d < 0.0 ? 0.25 : 0.0;
			strength = max(strength, max(ring * 0.85, fill));
		}
	}
	return strength;
}

void fragment() {
	// A few samples around the point round off the coarse cells.
	vec2 at = world.xz / fog_extent;
	vec2 cell = 0.8 / vec2(textureSize(fog, 0));
	vec2 known = texture(fog, at).rg * 0.28;
	known += texture(fog, at + vec2(cell.x, 0.0)).rg * 0.18;
	known += texture(fog, at - vec2(cell.x, 0.0)).rg * 0.18;
	known += texture(fog, at + vec2(0.0, cell.y)).rg * 0.18;
	known += texture(fog, at - vec2(0.0, cell.y)).rg * 0.18;
	float sight = smoothstep(0.15, 0.85, known.r);
	float radar = smoothstep(0.15, 0.85, known.g) * (1.0 - sight);

	// The land is always well known; the fog only hides who is there.
	vec2 p = world.xz;
	float pixel = length(fwidth(p)) * 0.7;
	vec4 land = land_at(p);
	vec3 color = vec3(0.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 shine = vec3(0.0);
	float rough = 1.0;
	float gloss = 0.15;
	float is_melt = smoothstep(-0.5 * pixel, 0.5 * pixel, land.b);
	if (is_melt < 1.0) {
		float warm = 0.0;
		color = crust(p, land, pixel, warm);
		// Where the melt once stood: old shores on the edge of the crust, one below the other.
		if (land.b > -5.0) {
			float uneven = land.b + (texture(clouds, p / 17.0).g - 0.5) * 1.3;
			float steps = fract(uneven / 1.15);
			float near = smoothstep(-5.0, -1.0, land.b);
			color *= mix(1.0, 0.72, near);
			color *= 1.0 + near * (0.45 * smoothstep(0.78, 0.92, steps) * (1.0 - smoothstep(0.92, 1.0, steps)) - 0.25 * (1.0 - smoothstep(0.0, 0.2, steps)));
			// The edge itself is lit from below.
			shine += MELT_LIGHT * 0.30 * smoothstep(-0.42, -0.05, land.b) * melt_flicker(p);
		}
		// Rocks and what stands in the way of the sun.
		float shadow = 0.0;
		shadow = max(shadow, smoothstep(-0.2, 1.4, land_at(p - SUN * 2.0).g));
		shadow = max(shadow, smoothstep(0.6, 2.6, land_at(p - SUN * 4.6).g));
		shadow = max(shadow, smoothstep(2.0, 4.5, land_at(p - SUN * 7.4).g));
		color *= mix(1.0, 0.42, shadow);
		color *= mix(1.0, 0.40, smoothstep(-2.4, 0.4, land.g));
		if (core_radius > 0.0) {
			color = pave_core(color, p, pixel);
		}
		if (sanctuary_size.x > 0.0) {
			vec3 channels;
			color = pave(color, p, pixel, channels);
			shine += channels;
		}
		shine += vec3(1.15, 0.19, 0.016) * warm;
		// The light of the melt.
		shine += color * MELT_LIGHT * land.a * melt_flicker(p) * 3.4;
	}
	if (is_melt > 0.0) {
		vec3 liquid;
		vec3 swell;
		vec3 hot = melt_surface(p, land.b, liquid, swell);
		// The camera looks north, so it sees the broken face of the crust at that shore.
		const float WALL = 1.5;
		float behind = land_at(p - vec2(0.0, WALL)).b;
		float wall = 1.0 - smoothstep(-0.5 * pixel, 0.5 * pixel, behind);
		float foot = clamp(1.0 + behind / WALL, 0.0, 1.0);
		vec3 face = vec3(0.026, 0.020, 0.022) * (0.75 + 0.5 * texture(clouds, vec2(p.x / 9.0, foot * 0.25)).r);
		liquid = mix(liquid, face, wall);
		hot = mix(hot, MELT_LIGHT * 0.42 * foot * foot, wall);
		// A bright line where metal meets stone, the same width everywhere.
		float contact = wall > 0.5 ? 0.0 : 1.0 - smoothstep(0.12, 0.45 + pixel, min(land.b, max(behind, 0.0)));
		hot += vec3(0.85, 0.27, 0.045) * contact * melt_flicker(p * 3.0);
		color = mix(color, liquid, is_melt);
		shine = mix(shine, hot, is_melt);
		up = normalize(mix(up, swell, is_melt * (1.0 - wall)));
		rough = mix(1.0, 0.26, is_melt * (1.0 - wall));
		gloss = mix(0.15, 0.6, is_melt * (1.0 - wall));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float gray = dot(color, vec3(0.3, 0.5, 0.2));
	vec3 hidden = mix(vec3(gray), color, 0.72) * vec3(0.52, 0.55, 0.66);
	color = mix(hidden, color, sight);
	// A hint of green where only the radar reaches.
	EMISSION = vec3(0.001, 0.006, 0.0055) * radar;
	EMISSION += shine * mix(0.58, 1.0, sight);

	float aim = aim_strength(world.xz);
	ALBEDO = color * (1.0 - aim * 0.7);
	EMISSION += aim_color * aim * 0.8;
	ROUGHNESS = rough;
	SPECULAR = gloss;
}
