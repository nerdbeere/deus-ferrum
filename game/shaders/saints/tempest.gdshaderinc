// TEMPEST: violet enamel over iron, burnt by lightning to a dark crust; wound copper; pale
// insulators; and a storm in her torn cage.
//
// Own paints: 14 enamel, 15 pale insulator, 16 lightning, 17 heart of the storm,
// 18 graphite, 19 the hot end of an electrode, 20 the mask
#include "res://game/shaders/saints/base.gdshaderinc"

/// A more violet shade of her ember, for what should not burn out to white.
const vec3 ARC = vec3(0.50, 0.32, 1.0);

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	// Only the fire of the game has blue, and only when it is charged.
	float heat = clamp(light.b * 4.0, 0.0, 1.0);
	base_paint(paint, base, light, metal);
	if (paint == 4) {
		base = f_second;
		metal = f_shine.y;
	} else if (paint == 7) {
		light *= 0.2;
	} else if (paint == 13) {
		base = vec3(0.040, 0.034, 0.058);
		metal = 0.0;
	} else if (paint == 14) {
		base = f_main;
		light = vec3(0.0);
		// The pixels need the charge for the burn marks, `look_finish` takes it from here.
		metal = heat;
	} else if (paint == 15) {
		base = vec3(0.225, 0.225, 0.261);
		light = vec3(0.0);
		metal = 0.35;
	} else if (paint == 16) {
		// Each piece of a bolt jumps by itself, many times per second.
		float jump = f_hash(floor(at * 3.0) + floor(TIME * 17.0));
		base = vec3(0.0);
		light = (ARC * 2.0 + vec3(0.16)) * (0.45 + 0.9 * jump + 0.7 * heat) * 1.05;
		metal = 0.0;
	} else if (paint == 17) {
		float jump = f_hash(vec3(floor(TIME * 13.0), 1.0, 2.0));
		base = vec3(0.0);
		// Each side of a splinter is as bright as it wants, so that one sees its edges.
		light = (ARC * 1.7 + vec3(0.42)) * (0.22 + 0.85 * f_hash(floor(normal * 9.0)) + 0.22 * jump + 0.4 * heat) * 1.05;
		metal = 0.0;
	} else if (paint == 18) {
		base = vec3(0.020, 0.019, 0.026);
		light = ARC * 0.04 * heat;
		metal = 0.3;
	} else if (paint == 19) {
		base = vec3(0.03);
		light = (ARC * 1.9 + vec3(0.50)) * (0.9 + 0.2 * f_hash(vec3(floor(TIME * 15.0), at.xz)) + 0.6 * heat) * 1.05;
		metal = 0.0;
	} else if (paint == 20) {
		base = vec3(0.120, 0.108, 0.115);
		light = vec3(0.0);
		metal = 0.4;
	}
}

/// Lines where soft noise crosses its middle, `thin` wide.
float vein(vec3 p, float thin) {
	return 1.0 - smoothstep(0.0, thin, abs(f_noise(p) - 0.5));
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	// Only on enamel: `look_paint` put the charge there.
	float heat = clamp(metal, 0.0, 1.0);
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	if (kind >= 16 && kind <= 19) {
		// The storm and what glows in it get no crust.
		if (kind == 17) {
			// Thinner clouds move over the heart, so that it is never a plain white lump.
			float cloud = f_noise(at * 2.6 + vec3(TIME * 1.9, -TIME * 2.7, TIME * 1.3));
			light *= mix(1.2, 0.30, smoothstep(0.38, 0.62, cloud));
		}
		return;
	}
	if (kind == 14) {
		metal = 0.0;
		rough = 0.20 + 0.25 * f_noise(at * 4.0);
		// The glaze is thicker in some places, and lighter where it is thin at the edge.
		color *= 0.75 + 0.5 * f_noise(at * 1.7 + 4.0);
		color += vec3(0.05, 0.04, 0.11) * rim * rim;
		// Chips: bare iron, with a pale line of broken glaze around.
		float chip = f_noise(at * 2.1) * 0.50 + f_noise(at * 9.5) * 0.32 + f_noise(at * 23.0) * 0.18;
		float soft = fwidth(chip) + 0.008;
		float bare = smoothstep(0.685 - soft, 0.685 + soft, chip);
		color = mix(color, vec3(0.34, 0.33, 0.46), smoothstep(0.668 - soft, 0.668 + soft, chip) * 0.7);
		color = mix(color, f_iron * 0.9, bare);
		rough = mix(rough, 0.85, bare);
		// Burn marks that branch out like frozen lightning. The charge wakes them up.
		vec3 bent = at + 0.35 * vec3(f_noise(at * 3.1), f_noise(at * 3.1 + 7.0), f_noise(at * 3.1 + 15.0));
		float where_ = smoothstep(0.50 - 0.12 * heat, 0.66 - 0.12 * heat, f_noise(at * 0.9 + 21.0));
		float trunk = vein(bent * 1.5, 0.022);
		float twigs = vein(bent * 4.3 + 9.0, 0.045) * smoothstep(0.22, 0.0, abs(f_noise(bent * 1.5) - 0.5));
		float mark = clamp(trunk + twigs * 0.8, 0.0, 1.0) * where_ * (1.0 - bare);
		color = mix(color, vec3(0.012, 0.010, 0.018), 0.55 * smoothstep(0.13, 0.0, abs(f_noise(bent * 1.5) - 0.5)) * where_);
		float beat = 0.7 + 0.3 * sin(TIME * 23.0 + at.y * 9.0) * sin(TIME * 7.0 + at.x * 5.0);
		light += (f_fire + 0.1) * mark * (0.30 + 2.2 * heat) * beat;
	} else if (kind == 4) {
		// Copper: bright where it is wound tightly, and brown and violet where it got too hot.
		float burnt = f_noise(at * 1.9 + 3.0);
		color *= 0.85 + 0.45 * f_noise(at * 7.0);
		color = mix(color, vec3(0.16, 0.050, 0.075), 0.55 * smoothstep(0.60, 0.78, burnt));
		rough = 0.55;
	} else if (kind == 7) {
		// Only the seams glow, also when it is charged.
		light *= 0.45;
	} else if (kind == 20) {
		// The mask is scratched and sooty.
		color *= 0.55 + 0.65 * f_noise(at * vec3(5.0, 1.8, 5.0));
	} else if (kind == 15) {
		// Soot has run over the insulators.
		float soot = f_noise(at * vec3(6.0, 1.6, 6.0));
		color *= mix(1.0, 0.30, smoothstep(0.48, 0.72, soot));
		rough = 0.55;
	}
	// Where lightning hit, everything is burnt to a dark violet crust. Nothing on it is brown but copper.
	float run = f_noise(at * vec3(4.5, 0.9, 4.5) + 31.0) * 0.65 + f_noise(at * 11.0) * 0.35;
	float crust = smoothstep(0.47, 0.60, run);
	color = mix(color, vec3(0.026, 0.021, 0.042) * (0.6 + 0.8 * f_noise(at * 17.0)), crust * 0.85);
	color *= 0.50 + 0.6 * f_noise(at * 1.3 + 8.0);
	metal *= 1.0 - crust;
	rough = mix(max(rough, 0.55), 0.95, crust);
	// The storm shines on all iron that is close to it. Its middle is `MIDDLE` in
	// `tools/saints/tempest_parts.gd`, in the size of the model.
	if (kind != 4) {
		float near = length((at - vec3(0.0, 4.9, 0.0)) * vec3(1.0, 0.6, 1.0));
		light += f_fire * color * 0.7 * smoothstep(2.6, 0.9, near);
	}
}
