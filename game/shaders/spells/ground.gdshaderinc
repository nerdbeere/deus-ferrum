// What abilities do to the ground. They do not paint on it: they burn it, and they open the same
// cracks that `terrain.gdshader` draws.

/// The patterns of the terrain, see `patterns.rs`.
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap_anisotropic, repeat_enable;

/// One pixel of the ground in an ability. All lengths are in meters.
struct Ground {
	/// From the middle, on the map, and how far from the middle.
	vec2 p;
	vec2 at;
	float away;
	/// From 0 in the middle to 1 at the edge, and the radius.
	float edge;
	float radius;
	float angle;
	/// From 0 to 1 over the time it lasts.
	float t;
	float seed;
	float is_enemy;
	/// Of a mark: an ultimate ability or something as heavy has left it.
	bool is_great;
	/// Distance to the next crack between the plates of the crust, and to the next fine crack.
	float seam;
	float shard;
	/// A random number for each fine piece.
	float piece;
	/// Noise from 0 to 1 in two sizes, mostly around 0.5: about 4 m and 1 m.
	float wide;
	float fine;
};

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

/// 1 inside of `reach` meters, with an edge as ragged as a burn.
float burnt(Ground g, float reach) {
	float ragged = (g.wide - 0.5) * 1.6 + (g.fine - 0.5) * 0.9;
	float soft = 0.25 + reach * 0.08;
	return 1.0 - smoothstep(reach - soft, reach + 0.05, g.away - ragged * min(reach * 0.3, 1.2));
}

/// 1 in the cracks of the ground: wide ones between its plates, and fine ones in them. `open` from 0
/// to 1 says how far they are torn open.
float cracked(Ground g, float open) {
	float wide = 1.0 - smoothstep(0.05 + 0.20 * open, 0.12 + 0.34 * open, g.seam);
	float fine = 1.0 - smoothstep(0.02 + 0.10 * open, 0.07 + 0.18 * open, g.shard);
	return max(wide, fine * smoothstep(0.1, 0.5, open)) * step(0.001, open);
}

/// The exact edge of an area, in the color of the team. It is a seam that glows, worn in some places
/// but never open, because players must see where it ends. That of an enemy is brighter.
vec4 with_border(vec4 below, Ground g, float strength) {
	float away = (1.0 - g.edge) * g.radius - 0.16;
	float worn = 0.55 + 0.45 * smoothstep(0.36, 0.56, g.fine);
	float heart = line(away, 0.15 + 0.05 * g.is_enemy) * worn;
	float light = exp(-abs(away) * 3.2) * 0.30;
	below = over(below, SOOT, line(away, 0.42) * 0.55 * strength);
	return over(below, side_color(g.is_enemy), max(heart, light) * strength * mix(0.80, 1.0, g.is_enemy));
}
