shader_type spatial;
// The crust, the melt between it, and pavements. The fog of war and the player's aiming aids
// lie on top, which this way follow the ground exactly.

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);

/// From, to; and half the width, 0 for none.
uniform vec4 aim_line;
uniform float aim_width = 0.0;
// A bar without an arrow head, for a wall.
uniform bool aim_is_bar = false;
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
/// From far away, and without shadows in the settings, the ground draws those of the rocks.
uniform bool draws_shadows = false;

/// Brightness of the roads. The relief in the lobby makes them brighter, to show the lanes.
uniform float road_light = 1.0;

#include "land.gdshaderinc"
#include "melt.gdshaderinc"

varying vec3 world;

/// Where a shadow falls for each meter of height; the sun of match.tscn.
const vec2 SUN = vec2(0.789, -1.127);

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

/// Cast iron: `side` and `front` are the distances to the joints of a plate, `dice` its own
/// numbers. Rivets sit in its corners, and boots have worn its middle.
vec3 iron(vec2 p, float side, float front, vec2 dice, float pixel) {
	float edge = min(side, front);
	vec4 stain = texture(clouds, p / 13.0 + dice * 0.5);
	vec3 plate = vec3(0.045, 0.039, 0.037) * mix(0.74, 1.26, dice.x);
	// Some were enameled once. It blistered, and black iron shows below.
	vec4 blister = texture(clouds, p / 4.3 + dice.yx);
	float left = smoothstep(0.49, 0.55, stain.g * 0.5 + blister.r * 0.5) * step(0.58, dice.y);
	plate = mix(plate, vec3(0.098, 0.031, 0.0175) * mix(0.55, 1.1, smoothstep(0.52, 0.64, blister.r)), left * 0.85);
	plate = mix(plate, vec3(0.016, 0.0135, 0.013), smoothstep(0.54, 0.68, stain.r) * 0.75);
	plate *= 0.86 + 0.32 * smoothstep(0.3, 1.5, edge) * stain.b;
	// A tread of small ridges, as long as they are larger than a pixel.
	vec2 ridge = abs(fract(vec2(p.x + p.y, p.x - p.y) * 1.15) - 0.5);
	float tread = smoothstep(0.36, 0.44, max(ridge.x, ridge.y)) * step(0.45, edge);
	plate *= 1.0 + 0.22 * tread * (1.0 - smoothstep(0.05, 0.14, pixel));
	float bevel = 1.0 - smoothstep(0.10, 0.24 + pixel, edge);
	float joint = 1.0 - smoothstep(0.05, 0.05 + max(pixel, 0.05), edge);
	plate = mix(plate, plate * 1.7, bevel * (1.0 - joint));
	float rivet = length(vec2(side, front) - 0.46);
	plate = mix(plate, vec3(0.016), (1.0 - smoothstep(0.15, 0.19 + pixel, rivet)) * 0.8);
	plate = mix(plate, vec3(0.150, 0.082, 0.046), 1.0 - smoothstep(0.09, 0.11 + pixel, rivet));
	// A few plates burst.
	float burst = texture(plates, p / (plates_scale.x * 0.21) + dice).r * plates_scale.y;
	plate *= 1.0 - 0.80 * step(0.66, fract(dice.x * 5.3)) * (1.0 - smoothstep(0.06, 0.14 + pixel, burst));
	return mix(plate, vec3(0.006, 0.005, 0.006), joint);
}

/// The hearth behind each Core: iron plates around a crucible, from which channels lead the
/// team's own melt to a ring of brass. `glow` is what shines in the color of the team.
vec3 pave(vec3 ground, vec2 p, float pixel, out vec3 glow, inout float metal) {
	glow = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = (p - sanctuaries[i].xy) * sanctuaries[i].z;
		float r = length(q);
		if (r > sanctuary_size.x + 6.0) {
			continue;
		}
		vec3 team = sanctuary_colors[int(sanctuaries[i].w)];
		float turn = atan(q.y, q.x) / TAU + 0.5;
		float heals = sanctuary_size.y;
		const float HEARTH = 5.2;

		// Two plates between each pair of channels, in rings of the same depth.
		float deep = (heals - HEARTH) / 3.0;
		float row = floor((r - HEARTH) / deep);
		float count = r > heals ? 24.0 : 16.0;
		float along = turn * count + (r > heals ? 0.5 : 0.0);
		float number = mod(floor(along), count);
		float side = (0.5 - abs(fract(along) - 0.5)) * TAU * r / count;
		float front = (0.5 - abs(fract((r - HEARTH) / deep) - 0.5)) * deep;
		bool is_way = q.x > heals && abs(q.y) < 3.5;
		if (is_way) {
			// The way to the Core.
			row = 100.0 + floor(q.x / 2.6);
			along = q.y / 3.5;
			number = floor(along);
			side = (0.5 - abs(fract(along) - 0.5)) * 3.5;
			front = (0.5 - abs(fract(q.x / 2.6) - 0.5)) * 2.6;
		}
		vec2 dice = scatter(vec2(number + 3.0, row * 7.0 + 1.0));
		// Behind the ring of brass, plates have come loose and sunk into the crust.
		float reach = sanctuary_size.x + 0.6 - 2.4 * step(0.62, dice.x) * (1.0 - step(q.x, 0.0) * 0.4);
		if (is_way) {
			reach = sanctuary_size.x + 3.4;
		}
		float is_there = 1.0 - smoothstep(reach, reach + max(pixel, 0.05), is_way ? q.x : r);
		side = min(side, max(reach - (is_way ? q.x : r), 0.0));
		ground = mix(ground, ground * 0.45, (1.0 - smoothstep(0.0, 1.3, (is_way ? q.x : r) - reach)) * (1.0 - is_there));
		ground = mix(ground, iron(q, side, front, dice, pixel), is_there);
		metal = max(metal, is_there);

		// Brass marks where the healing ends: a halo with rays that point outward.
		vec3 brass = vec3(0.235, 0.104, 0.038) * (0.7 + 0.5 * texture(clouds, p / 7.0).g);
		float rays = abs(fract(turn * 40.0) - 0.5) * 2.0;
		float ray = step(heals, r) * (1.0 - smoothstep(0.0, max(pixel, 0.05), r - heals - 0.3 - 1.3 * rays * rays * rays));
		float halo = max(line(r - heals, 0.42, pixel), ray);
		if (is_way) {
			halo = max(halo * step(r, heals + 0.3), line(abs(q.y) - 3.3, 0.26, pixel) * step(q.x, reach));
		}
		ground = mix(ground, ground * 0.35, (1.0 - smoothstep(0.2, 0.75, abs(r - heals))) * 0.8);
		ground = mix(ground, brass, halo);

		// The same melt as outside, but it burns in the color of the team.
		float eighth = abs((fract(turn * 8.0) - 0.5) / 8.0 * TAU * r);
		float inside = step(HEARTH - 0.4, r) * step(r, heals - 0.3);
		float ring = abs(r - heals + 0.85);
		float trough = min(mix(9.0, eighth, inside), ring);
		// It runs outward, and slag drifts on it.
		vec2 stream = ring < eighth ? vec2(turn * 9.0 + TIME * 0.02, 0.3) : vec2(floor(turn * 8.0) * 0.37, r / 17.0 - TIME * 0.055);
		float heat = texture(clouds, stream).r * 0.65 + texture(clouds, stream * vec2(1.0, 2.3) + 0.4).g * 0.35;
		float lip = 1.0 - smoothstep(0.42, 0.42 + max(pixel, 0.05), trough);
		float flow = 1.0 - smoothstep(0.17, 0.17 + max(pixel, 0.06), trough);
		ground = mix(ground, vec3(0.012, 0.011, 0.013), lip);
		glow += team * flow * mix(0.10, 1.35, smoothstep(0.36, 0.62, heat));
		glow += team * 0.045 * exp(-trough * 1.5) * is_there;

		// The crucible in the middle, with a thick rim.
		if (r < HEARTH + 1.5) {
			float rim = 1.0 - smoothstep(HEARTH, HEARTH + max(pixel, 0.05), r);
			float bolts = length(vec2((fract(turn * 16.0) - 0.5) / 16.0 * TAU * r, r - 4.65));
			vec3 cast = vec3(0.064, 0.054, 0.050) * (0.8 + 0.5 * smoothstep(5.2, 4.2, r));
			cast = mix(cast, vec3(0.16, 0.145, 0.145), 1.0 - smoothstep(0.17, 0.21 + pixel, bolts));
			ground = mix(ground * mix(0.4, 1.0, smoothstep(HEARTH, HEARTH + 1.4, r)), cast, rim);
			ground = mix(ground, brass, line(r - HEARTH, 0.22, pixel));
			glow *= 1.0 - rim;
			float pool = 1.0 - smoothstep(4.0, 4.0 + max(pixel, 0.05), r);
			vec3 color;
			vec3 up;
			vec3 hot = melt_surface(p * 2.1, (4.0 - r) * 1.6, color, up);
			float strength = dot(hot, vec3(0.75, 0.5, 0.5));
			vec3 fire = team * (0.05 + 1.5 * strength) + vec3(0.55) * smoothstep(0.55, 1.1, strength);
			fire *= smoothstep(4.0, 3.4, r) * 0.55 + 0.45;
			ground = mix(ground, color, pool);
			glow = mix(glow, fire, pool);
			// Its light on the rim and the first plates.
			glow += team * 0.20 * exp(-max(r - 4.0, 0.0) * 0.8) * (1.0 - pool);
		}
	}
	return ground;
}

/// The same plates around each main building.
vec3 pave_core(vec3 ground, vec2 p, float pixel, inout float metal) {
	for (int i = 0; i < 2; i++) {
		vec2 q = p - core_places[i];
		float r = length(q);
		if (core_radius <= 0.0 || r > core_radius + 1.5) {
			continue;
		}
		float edge = core_radius - 0.5;
		const float DEEP = 3.7;
		float count = 16.0;
		float turn = atan(q.y, q.x) / TAU + 0.5;
		float row = floor((edge - r) / DEEP);
		float along = turn * count + mod(row, 2.0) * 0.5;
		float side = (0.5 - abs(fract(along) - 0.5)) * TAU * r / count;
		float front = (0.5 - abs(fract((edge - r) / DEEP) - 0.5)) * DEEP;
		vec2 dice = scatter(vec2(mod(floor(along), count) + 5.0, row * 5.0 + 2.0));
		float is_there = 1.0 - smoothstep(edge, edge + max(pixel, 0.05), r);
		ground = mix(ground * mix(0.45, 1.0, smoothstep(edge, edge + 1.4, r)), iron(q, side, front, dice, pixel), is_there);
		ground = mix(ground, vec3(0.235, 0.104, 0.038), line(r - edge, 0.34, pixel));
		metal = max(metal, is_there);
	}
	return ground;
}

/// An old shell hole: a bowl of soot with a raised rim, on which the sun falls from one side.
/// Each cell has one at most, and it never reaches the border of its cell.
vec3 crater(vec3 ground, vec2 p, float uneven) {
	const float CELL = 21.0;
	vec2 cell = floor(p / CELL);
	vec2 dice = scatter(cell);
	vec2 more = scatter(cell + 57.0);
	if (more.x > 0.55) {
		return ground;
	}
	float radius = mix(1.1, 3.6, more.y * more.y);
	vec2 q = p - (cell + 0.5 + (dice - 0.5) * 0.45) * CELL;
	float r = length(q) / radius + (uneven - 0.5) * 0.9;
	float side = dot(q / max(length(q), 0.01), normalize(SUN));
	float bowl = 1.0 - smoothstep(0.78, 0.98, r);
	float rim = smoothstep(0.88, 1.0, r) * (1.0 - smoothstep(1.06, 1.34, r));
	ground *= mix(1.0, 0.44 + 0.34 * side * smoothstep(0.1, 0.8, r), bowl);
	ground *= 1.0 - 0.62 * side * rim;
	// Soot that it threw out.
	return ground * mix(0.66, 1.0, smoothstep(1.0, 2.3, r));
}

/// A plate of iron that somebody riveted over a broken place. It is flat and dark, so that nobody takes
/// it for a wreck. Each cell has one at most, and it never reaches the border of its cell.
vec3 mend(vec3 ground, vec2 p, vec4 grain, float amount, float pixel) {
	const float CELL = 16.0;
	vec2 cell = floor(p / CELL);
	vec2 dice = scatter(cell + 31.0);
	vec2 more = scatter(cell + 83.0);
	if (more.x > 0.48 || amount <= 0.0) {
		return ground;
	}
	vec2 q = p - (cell + 0.5 + (dice - 0.5) * 0.4) * CELL;
	float angle = more.y * TAU;
	q = vec2(q.x * cos(angle) - q.y * sin(angle), q.x * sin(angle) + q.y * cos(angle));
	vec2 size = vec2(mix(1.1, 2.3, dice.x), mix(0.8, 1.35, dice.y));
	vec2 inner = size - abs(q);
	float edge = min(inner.x, inner.y);
	// One corner has burst.
	edge = min(edge, (size.x + size.y - 0.75 - q.x - q.y) * 0.707 + (grain.r - 0.5) * 0.9);
	float is_there = smoothstep(0.0, max(pixel, 0.04), edge) * amount;
	ground *= mix(1.0, 0.45, smoothstep(-0.55, 0.0, edge) * amount);
	vec3 plate = mix(vec3(0.030, 0.026, 0.025), vec3(0.052, 0.043, 0.040), grain.b);
	plate = mix(plate, vec3(0.066, 0.0285, 0.0190), smoothstep(0.50, 0.58, grain.g) * step(0.45, dice.y) * 0.85);
	// The sun catches two of its edges.
	float bevel = 1.0 - smoothstep(0.04, 0.16 + pixel, edge);
	plate *= 1.0 + bevel * (q.x + q.y < 0.0 ? 1.7 : -0.35);
	float rivet = length(vec2(inner.x - 0.26, inner.y - 0.26));
	rivet = min(rivet, length(vec2(abs(q.x), inner.y - 0.26)));
	plate = mix(plate, vec3(0.145, 0.078, 0.044), 1.0 - smoothstep(0.07, 0.09 + pixel, rivet));
	return mix(ground, plate, is_there);
}

/// Matt plates of cold slag. Only here and there is it still warm below; `glow` tells.
vec3 crust(vec2 p, vec4 land, float pixel, out float glow) {
	float road = land.r;
	vec4 wide = texture(clouds, p / 210.0);
	vec4 fine = texture(clouds, p / 23.0);
	vec4 plate = texture(plates, (p + (fine.rg - 0.5) * 1.6) / plates_scale.x);
	float border = plate.r * plates_scale.y;

	vec3 base = mix(vec3(0.0335, 0.0262, 0.0248), vec3(0.0640, 0.0505, 0.0468), smoothstep(0.35, 0.65, wide.r));
	// Here and there it burnt to clay.
	base = mix(base, vec3(0.072, 0.0345, 0.0245), smoothstep(0.54, 0.70, texture(clouds, p / 83.0 + 0.41).g) * 0.55);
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
	// Some plates are broken: thin cracks, as long as they are not smaller than a pixel.
	float shards = texture(plates, (p + (fine.gb - 0.5) * 2.2) / (plates_scale.x * 0.29) + 0.31).r * plates_scale.y;
	float broken = smoothstep(0.46, 0.62, texture(clouds, p / 47.0 + 0.6).b) * open;
	color *= 1.0 - 0.62 * broken * (1.0 - smoothstep(0.08, 0.17 + pixel, shards)) * (1.0 - smoothstep(0.10, 0.30, pixel));

	// Bone dust on the roads.
	float d = road + (fine.r - 0.5) * 2.2 + (texture(clouds, p / 5.0).a - 0.5) * 0.9;
	vec3 dust = vec3(0.100, 0.078, 0.066) * (0.72 + 0.56 * fine.g) * road_light;
	// Ruts of ten thousand tracks.
	float rut = abs(road - 1.7 + (fine.b - 0.5) * 1.1);
	dust *= 1.0 - 0.40 * (1.0 - smoothstep(0.15, 0.55, rut)) * smoothstep(0.40, 0.62, texture(clouds, p / 31.0).b);
	color = mix(color, color * 0.72, 1.0 - smoothstep(3.9, 5.0, d));
	color = mix(color, dust, 1.0 - smoothstep(3.45, 3.80, d));

	// Soot and ash lie over all of it, and shells have fallen everywhere.
	vec4 stain = texture(clouds, p / 58.0 + 0.23);
	vec4 grain = texture(clouds, p / 6.1);
	color *= mix(1.0, 0.50, smoothstep(0.50, 0.66, stain.r + (grain.g - 0.5) * 0.16));
	// It gathers in flakes along the gaps, where the wind leaves it.
	float ash = smoothstep(0.60, 0.68, stain.g + (grain.r - 0.5) * 0.75 - 0.05 * min(border, 2.0)) * (1.0 - joint);
	color = mix(color, vec3(0.090, 0.080, 0.074), ash * 0.44);
	color *= 0.70 + 0.60 * grain.b;
	color = crater(color, p, fine.r * 0.6 + grain.a * 0.4);
	color = mend(color, p, grain, smoothstep(3.0, 5.0, road) * smoothstep(-1.6, -3.0, land.b) * smoothstep(-0.8, -2.2, land.g), pixel);

	float calm = smoothstep(5.5, 10.0, road) * smoothstep(-1.5, -5.0, land.b) * smoothstep(0.0, -2.0, land.g);
	for (int i = 0; i < 2; i++) {
		calm *= smoothstep(core_radius, core_radius + 6.0, distance(p, core_places[i]) + step(core_radius, 0.0) * 99.0);
		calm *= smoothstep(sanctuary_size.x + 4.0, sanctuary_size.x + 11.0, distance(p, sanctuaries[i].xy) + step(sanctuary_size.x, 0.0) * 99.0);
	}
	float warm = smoothstep(0.60, 0.70, wide.g) * calm;
	float pulse = 0.78 + 0.22 * sin(TIME * 0.8 + p.x * 0.15 + p.y * 0.11);
	glow = ((1.0 - smoothstep(0.05, 0.05 + max(0.16, pixel), border)) * 0.85 + 0.075 * exp(-border * 1.5)) * warm * pulse;
	// The fire branches into the finer cracks of the plates beside it.
	float twig = (1.0 - smoothstep(0.03, 0.05 + max(0.09, pixel), shards)) * smoothstep(0.42, 0.60, fine.a) * exp(-border * 1.1);
	glow += twig * 0.60 * warm * pulse * (1.0 - smoothstep(0.12, 0.35, pixel));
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
		// The end is an arrow head, but not for a wall.
		float width = aim_is_bar ? aim_width : aim_width * (1.0 - smoothstep(len - aim_width * 1.6, len, along));
		if (along > 0.0 && along < len && side < width) {
			float border = step(width - 0.16, side);
			if (aim_is_bar) {
				border = max(border, step(min(along, len - along), 0.16));
			}
			strength = max(aim_is_bar ? 0.45 : 0.18 + 0.32 * along / len, border * 0.85);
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
		float metal = 0.0;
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
		if (draws_shadows) {
			float shadow = smoothstep(-0.2, 1.4, land_at(p - SUN * 2.0).g);
			shadow = max(shadow, smoothstep(0.6, 2.6, land_at(p - SUN * 4.6).g));
			shadow = max(shadow, smoothstep(2.0, 4.5, land_at(p - SUN * 7.4).g));
			color *= mix(1.0, 0.42, shadow);
		}
		// Smoke drifts across the sun.
		float smoke = texture(clouds, p / 260.0 + TIME * vec2(0.0024, 0.0009)).r * 0.7 + texture(clouds, p / 97.0 + TIME * vec2(0.0041, -0.0012)).g * 0.3;
		color *= mix(1.0, 0.50, smoothstep(0.42, 0.60, smoke));
		// Little light gets into the corner between rock and ground.
		color *= mix(1.0, 0.40, smoothstep(-1.3, 0.7, land.g));
		if (core_radius > 0.0) {
			color = pave_core(color, p, pixel, metal);
		}
		if (sanctuary_size.x > 0.0) {
			vec3 channels;
			color = pave(color, p, pixel, channels, metal);
			shine += channels;
		}
		// Nothing shines through a floor of iron.
		shine += vec3(1.15, 0.19, 0.016) * warm * (1.0 - metal);
		rough = mix(1.0, 0.55, metal);
		gloss = mix(0.15, 0.45, metal);
		// The light of the melt.
		shine += color * MELT_LIGHT * land.a * melt_flicker(p) * 3.4;
		shine += (color * 6.5 + 0.012) * lamp_light(p);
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
		rough = mix(rough, 0.26, is_melt * (1.0 - wall));
		gloss = mix(gloss, 0.6, is_melt * (1.0 - wall));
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
