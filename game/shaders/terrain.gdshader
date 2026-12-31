shader_type spatial;
// Terrain with the fog of war and the player's aiming aids on top, which this way follow
// the ground exactly.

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

varying vec3 world;

void vertex() {
	world = VERTEX;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

vec2 scatter(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

/// Distance to the closest border between the plates that the ground is broken into.
float crack_distance(vec2 p) {
	vec2 cell = floor(p);
	vec2 nearest = vec2(0.0);
	float closest = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = cell + vec2(float(x), float(y)) + scatter(cell + vec2(float(x), float(y))) - p;
			float d = dot(to, to);
			if (d < closest) {
				closest = d;
				nearest = to;
			}
		}
	}
	float border = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = cell + vec2(float(x), float(y)) + scatter(cell + vec2(float(x), float(y))) - p;
			vec2 between = to - nearest;
			if (dot(between, between) > 0.001) {
				border = min(border, dot(0.5 * (to + nearest), normalize(between)));
			}
		}
	}
	return border;
}

/// Glow of the embers under the ground. Only some places have cracks, and they taper off.
float embers(vec2 p, float allowed, float pixel) {
	float field = sin(p.x * 0.071 + 1.3) * sin(p.y * 0.083 + 0.4) + 0.6 * sin(p.x * 0.031 - p.y * 0.047);
	float open = smoothstep(0.55, 1.15, field) * allowed;
	if (open <= 0.01) {
		return 0.0;
	}
	// Bent and of uneven width, with gaps where the ground has closed again.
	vec2 bent = p + 1.3 * vec2(sin(p.y * 0.61) + sin(p.y * 1.7) * 0.4, sin(p.x * 0.53 + 2.0) + sin(p.x * 1.9) * 0.4);
	float d = crack_distance(bent / 8.0) * 8.0;
	float uneven = sin(p.x * 0.37 + sin(p.y * 0.29) * 2.0) * sin(p.y * 0.41 + 1.0);
	float full = 0.26 * open * smoothstep(-0.55, 0.45, uneven);
	// Never thinner than a pixel, but fainter instead.
	float width = max(full, pixel);
	float strength = full / width;
	float pulse = 0.8 + 0.2 * sin(TIME * 0.9 + p.x * 0.2 + p.y * 0.13);
	return ((1.0 - smoothstep(width * 0.4, width, d)) * strength + full * 0.45 * (1.0 - smoothstep(0.0, 1.6, d))) * pulse;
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
	vec3 color = COLOR.rgb;
	vec3 glow = vec3(0.0);
	if (sanctuary_size.x > 0.0) {
		color = pave(color, world.xz, length(fwidth(world.xz)), glow);
	}
	float gray = dot(color, vec3(0.3, 0.5, 0.2));
	vec3 hidden = mix(vec3(gray), color, 0.72) * vec3(0.52, 0.55, 0.66);
	color = mix(hidden, color, sight);
	// A hint of green where only the radar reaches.
	EMISSION = vec3(0.001, 0.006, 0.0055) * radar;
	EMISSION += vec3(1.25, 0.20, 0.015) * embers(world.xz, COLOR.a, length(fwidth(world.xz))) * mix(0.45, 1.0, sight);

	EMISSION += glow * mix(0.5, 1.0, sight);

	float aim = aim_strength(world.xz);
	ALBEDO = color * (1.0 - aim * 0.7);
	EMISSION += aim_color * aim * 0.8;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
