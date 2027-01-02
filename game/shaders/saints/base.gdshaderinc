// What all saints share: black cast iron, soot, heat. The surface of each saint calls both functions,
// and then adds what only it has. It defines its colors before it includes this file:
//   f_main    first own color
//   f_second  second own color
//   f_fire    light of its ember
//   f_iron    a hint of color in its cast iron
//   f_shine   how much the first and the second color shine like metal
//
// Saints do not show the color of their team. So TEAM means the first own color of a saint here
// (enamel that chips off and shows iron), CLOTH its dark shade, BRASS the second own color, RUST
// the dark shade of that one. FIRE, MELT, EMBER and GLOW shine in the color of its ember.

/// Random numbers, 32 in each direction. To calculate them for each pixel would cost three times
/// as much. `tools/make_saints.gd` makes the texture.
uniform sampler3D noise_map : filter_linear, repeat_enable;

float f_hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5);
}

/// Soft noise from 0 to 1. The graphics card mixes the eight numbers around `p`.
float f_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	return textureLod(noise_map, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 32.0, 0.0).r;
}

void base_paint(int paint, inout vec3 base, inout vec3 light, inout float metal) {
	if (paint == 0 || paint == 6) {
		base = f_iron;
		metal = 0.2;
	} else if (paint == 1) {
		base = f_main;
		metal = f_shine.x;
	} else if (paint == 12) {
		base = f_main * 0.5;
		metal = 0.0;
	} else if (paint == 3) {
		base = f_iron * 3.2 + 0.02;
		metal = 0.45;
	} else if (paint == 4) {
		base = f_second;
		metal = f_shine.y;
	} else if (paint == 13) {
		base = f_second * 0.4;
		metal = 0.15;
	} else if (paint == 2 || paint == 5 || paint == 8 || paint == 9) {
		// As bright as in the game, in the color of its ember, and white where it is hottest.
		float bright = paint == 2 ? 2.0 : max(light.r, max(light.g, light.b));
		base = f_fire * 0.08;
		light = f_fire * (0.5 + bright * 0.85) + vec3(0.3) * max(bright - 1.6, 0.0);
	}
	if (paint == 0 || paint == 7) {
		// Hot iron glows in the color of its ember too.
		light = f_fire * max(light.r, max(light.g, light.b));
	}
}

void base_finish(float paint, vec3 at, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	if (paint > 6.5 && paint < 7.5) {
		// The seams in burnt iron.
		light = f_fire * max(light.r, max(light.g, light.b));
	}
	bool is_iron = paint < 0.5 || paint > 5.5 && paint < 7.5;
	if (is_iron || paint > 2.5 && paint < 4.5) {
		// Cast in sand: no plate is quite even, and soot lies in the low places.
		float cast_ = f_noise(at * 5.0) * 0.6 + f_noise(at * 13.0) * 0.4;
		color *= 0.72 + 0.56 * cast_;
		rough = clamp(rough + (cast_ - 0.5) * 0.3, 0.2, 1.0);
	}
}
