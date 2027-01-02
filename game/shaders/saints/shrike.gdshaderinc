// SHRIKE: an impaler of needles and blades. Her red lacquer blistered, and below it she is charred
// black. Her steel is gray with ash. She has no rust, so that her red stays clear. The rod of her
// lance is still hot.
//
// Own paints: 15 the rod of the lance, 16 cable
#include "res://game/shaders/saints/base.gdshaderinc"

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	base_paint(paint, base, light, metal);
	if (paint == 3) {
		base = vec3(0.058, 0.057, 0.064);
	} else if (paint == 15) {
		base = f_iron * 5.0 + 0.03;
		metal = 0.6;
		light = vec3(0.0);
	} else if (paint == 16) {
		base = vec3(0.022, 0.018, 0.019);
		metal = 0.0;
		light = vec3(0.0);
	} else if (paint == 13) {
		// What she took from others is dull next to her own steel.
		base = vec3(0.042, 0.033, 0.030);
	}
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	if (kind == 1 || kind == 12) {
		// Lacquer that blistered and came off. Below it she is charred. Paint 12 is its dark shade.
		float depth = kind == 12 ? 0.50 : 1.0;
		float flakes = f_noise(at * 3.1) * 0.55 + f_noise(at * 8.0) * 0.30 + f_noise(at * 21.0) * 0.15;
		float left = smoothstep(0.38, 0.44, flakes);
		float ash = f_noise(vec3(at.x * 6.0, at.y * 1.4, at.z * 6.0));
		vec3 bare = mix(vec3(0.012, 0.011, 0.014), vec3(0.050, 0.048, 0.054), ash * ash);
		color = mix(bare, f_main * depth * 1.25, left) * hammered(normal) * mix(0.55, 1.0, smoothstep(0.0, 3.5, at.y));
		metal = mix(0.1, 0.45, left);
		rough = mix(0.9, 0.48, left);
	} else if (kind == 4) {
		// Ground on the wheel: fine scratches across the edge.
		float scratch = f_noise(vec3(at.x + at.y, at.y - at.z, at.z + at.x) * vec3(30.0, 5.0, 30.0));
		color = f_second * hammered(normal) * mix(0.62, 0.92, scratch) * mix(0.65, 1.05, smoothstep(0.0, 3.0, at.y));
		light += vec3(0.050, 0.054, 0.064) * (0.4 + rim);
	} else if (kind == 3 || kind == 6) {
		// Blued black.
		metal = 0.5;
		rough = 0.34;
		light += vec3(0.020, 0.030, 0.070) * rim * rim;
	} else if (kind == 7) {
		// The burnt half never went cold: it glows in patches, with veins in them.
		light *= mix(0.25, 1.15, smoothstep(0.40, 0.70, f_noise(at * 4.0))) * 0.35;
		float vein = 1.0 - smoothstep(0.0, 0.030, abs(f_noise(at * 2.3) - 0.5));
		light += f_fire * vein * (0.45 + 0.15 * sin(TIME * 1.3 + at.y * 2.0));
	} else if (kind == 15) {
		// Straw, violet and blue where the steel was hot, then red, then white. It starts at
		// x = 4.45 and is white at 8.15 (the lance in `tools/saints/shrike.gd`).
		vec3 place = at + vec3(0.15, 0.0, 0.0);
		float heat_ = smoothstep(4.6, 8.3, place.x);
		float flaw = (f_noise(place * 6.0) - 0.5) * 0.10;
		float h = clamp(heat_ + flaw * (1.0 - heat_), 0.0, 1.0);
		color = mix(color * 1.6, vec3(0.10, 0.09, 0.24), smoothstep(0.02, 0.14, h));
		color = mix(color, vec3(0.05, 0.01, 0.01), smoothstep(0.14, 0.30, h));
		light += vec3(1.0, 0.07, 0.03) * (0.55 * smoothstep(0.18, 0.42, h) + 0.6 * smoothstep(0.42, 0.62, h)) + (f_fire + vec3(0.6, 0.5, 0.42)) * 1.9 * smoothstep(0.58, 0.92, h);
	}
	if (kind == 3 || kind == 4) {
		// Nobody has ground these edges for a long time.
		float ash = f_noise(at * 4.0) * 0.6 + f_noise(at * 15.0) * 0.4;
		color = mix(color, vec3(0.040, 0.039, 0.045), 0.8 * smoothstep(0.46, 0.66, ash));
		metal = 0.35;
		rough = 0.66;
	}
}
