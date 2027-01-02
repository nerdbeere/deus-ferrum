// BARROW: a wreck eater. Moss and mould grow over what is left of his paint. He is the only saint
// with some rust, and even he is more green than brown.
//
// Own paints: 14 ember deep in the maw, 15 plate with young paint, 16 plate with old paint,
// 17 scraped edge of a plate, 18 rust inside the hopper, 19 steel that grinding keeps bright,
// 20 the iron of the mask, 21 the hook, 22 buckets of the wheel
#include "res://game/shaders/saints/base.gdshaderinc"

const vec3 MOSS = vec3(0.076, 0.138, 0.031);
const vec3 RUST = vec3(0.120, 0.042, 0.014);

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	base_paint(paint, base, light, metal);
	if (paint > 14) {
		light = vec3(0.0);
		metal = 0.0;
	}
	if (paint == 6) {
		// As a metal it mirrors less of the sky, and stays black in the sun.
		base = f_iron * 0.75;
		metal = 0.75;
	} else if (paint == 1 || paint == 15 || paint == 16) {
		base = f_main * (paint == 15 ? 1.5 : 1.0);
		metal = 0.0;
	} else if (paint == 3) {
		base = f_iron * 2.0;
	} else if (paint == 4 || paint == 22) {
		base = f_second;
		metal = f_shine.y;
	} else if (paint == 13) {
		base = vec3(0.078, 0.118, 0.040);
		metal = 0.1;
	} else if (paint == 14) {
		// More of it shines with more in his belly.
		base = f_fire * 0.05;
		light = f_fire * (0.75 + 0.25 * max(light.r, light.g)) * 1.5;
		metal = 0.0;
	} else if (paint == 17) {
		base = vec3(0.050, 0.055, 0.042);
		metal = 0.35;
	} else if (paint == 18) {
		base = RUST * 0.18;
	} else if (paint == 19 || paint == 21) {
		base = vec3(0.25, 0.235, 0.205);
		metal = paint == 19 ? 0.55 : 0.35;
	} else if (paint == 20) {
		base = vec3(0.090, 0.080, 0.068);
		metal = 0.25;
	}
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	int kind = int(paint + 0.5);
	if (kind == 1 || kind == 15 || kind == 16 || kind == 4 || kind == 22) {
		// Paint flakes off, and below it are mould, moss and a little rust.
		float big = f_noise(at * 1.4 + 2.0);
		float flake = big * 0.55 + f_noise(at * 6.0) * 0.30 + f_noise(at * 17.0) * 0.15;
		float soft = fwidth(flake) + 0.01;
		vec3 burnt = mix(vec3(0.014, 0.016, 0.012), vec3(0.052, 0.088, 0.027), smoothstep(0.35, 0.65, f_noise(at * 2.7 + 9.0)));
		burnt = mix(burnt, vec3(0.085, 0.036, 0.014), 0.8 * smoothstep(0.66, 0.76, f_noise(at * 3.3 + 17.0)));
		burnt *= 0.7 + 0.6 * f_noise(at * 12.0);
		color = mix(color, burnt, smoothstep(0.49 - soft, 0.49 + soft, flake));
		rough = 0.85;
		return;
	}
	if (kind == 14) {
		// Here nothing holds the ember back.
		float ash = f_noise(at * 2.2 + vec3(0.0, TIME * 0.15, 0.0)) * 0.65 + f_noise(at * 6.0 - vec3(TIME * 0.2)) * 0.35;
		light *= 0.16 + 1.5 * smoothstep(0.36, 0.60, ash);
		light += vec3(0.5, 0.5, 0.3) * smoothstep(0.60, 0.75, ash);
		return;
	}
	base_finish(paint, at, color, light, metal, rough);
	if (kind == 7) {
		// Thin cracks in burnt iron still glow.
		float crack = abs(f_noise(at * 1.5) * 0.85 + f_noise(at * 6.0) * 0.15 - 0.5);
		light = f_fire * 0.9 * (1.0 - smoothstep(0.004, 0.022, crack));
	} else if (kind == 17) {
		// Some of the paint still sticks to the edge.
		float left_ = f_noise(at * vec3(4.0, 5.5, 4.0));
		color = mix(color, MOSS, smoothstep(0.56, 0.66, left_) * 0.8);
		color = mix(color, RUST, smoothstep(0.44, 0.30, left_) * 0.6);
		rough = 0.5;
	} else if (kind == 18 || kind == 13) {
		color *= 0.55 + 0.9 * f_noise(at * 4.5) * (0.6 + 0.8 * f_noise(at * 15.0));
		rough = 0.95;
		if (kind == 18 && at.x < 1.4 && at.z > -1.54) {
			// The ember lights the lower walls of the maw (`LEVELS` in `tools/saints/barrow_hopper.gd`).
			light += f_fire * 0.16 * smoothstep(3.8, 2.65, at.y) * (0.9 + 0.1 * sin(TIME * 1.3));
		}
	} else if (kind == 20) {
		// Tears of rust below the eyes.
		float tear = f_noise(vec3(at.x * 6.0, at.y * 0.7, at.z * 11.0));
		color *= 0.75 + 0.45 * f_noise(at * 6.0);
		color = mix(color, RUST * 0.8, 0.8 * smoothstep(0.55, 0.72, tear));
		rough = 0.6;
	} else if (kind == 19 || kind == 21) {
		// Scratches, all in the way it turns.
		color *= 0.70 + 0.5 * f_noise(at * vec3(5.0, 22.0, 5.0));
		rough = 0.38;
	}
}
