// BROOD: a machine mother. Most of her amber is burnt off, her mould plates are dark at the rim,
// and on her left the heat has torn open cracks that still glow.
// She has no own paints.
#include "res://game/shaders/saints/base.gdshaderinc"

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	float bright = paint == 2 ? 2.0 : max(light.r, max(light.g, light.b));
	base_paint(paint, base, light, metal);
	if (paint == 2 || paint == 8 || paint == 9) {
		bright *= 1.15;
		light = f_fire * (0.5 + bright * 0.85) + vec3(0.25) * max(bright - 2.2, 0.0);
	} else if (paint == 13) {
		base = f_main * 0.40;
	} else if (paint == 11) {
		base = vec3(0.20, 0.17, 0.14);
		metal = 0.35;
	} else if (paint == 12) {
		base = vec3(0.090, 0.070, 0.055);
	}
}

/// 0 on thin lines that branch like cracks.
float crack_line(vec3 at) {
	float bend = f_noise(at * 3.1 + 7.0);
	return min(abs(f_noise(at * 1.9 + bend) - 0.5), abs(f_noise(at * 2.7 - bend + 20.0) - 0.5) * 1.5);
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	bool amber = kind == 1;
	bool iron = kind == 0 || kind == 6 || kind == 7;
	// The mesh says which corners belong to a plate, and where on it they are.
	bool plate = floor(plate_at.w + 0.001) == 1.0;
	bool edged = plate && (amber || iron);
	float grain = 0.0;
	float cloud = 0.0;
	if (amber || edged) {
		grain = f_noise(at * 22.0);
	}
	if (amber || edged || kind == 0) {
		cloud = f_noise(at * 2.2);
	}
	if (kind == 7) {
		light *= 0.55;
	} else if (kind == 0) {
		// The charge heats her in clouds, not all at once.
		light *= vec3(1.3, 0.7, 0.4) * mix(0.05, 1.2, smoothstep(0.35, 0.80, cloud));
	}
	if (amber) {
		// What is left of the color sits in the hollows.
		float gone = smoothstep(0.54, 0.70, f_noise(at * 1.7 + 3.0) * 0.7 + grain * 0.3);
		color = mix(f_main * mix(0.7, 1.4, grain), f_main * 0.10 + f_iron * 0.6, gone);
		rough = 0.85;
		metal = 0.05;
	}
	if ((amber || kind == 3 || kind == 4 || iron) && at.y > 1.2) {
		// The heat got out on her left. On the plates it still does.
		float scar = crack_line(at * 1.2);
		float side = smoothstep(0.9, -0.9, at.z);
		float open = (1.0 - smoothstep(0.006, 0.022, scar)) * smoothstep(0.70, 0.86, f_noise(at * 0.8 + 11.0) * 0.6 + side * 0.42);
		color *= mix(1.0, 0.35, open);
		if (plate) {
			light += f_fire * open * (amber ? 2.2 : 0.8);
		}
	}
	if (edged) {
		float edge = max(abs(plate_at.x * 2.0 - 1.0), abs(plate_at.y));
		// Dark towards the rim, and along it the metal shows through in patches.
		float ground = smoothstep(0.90, 0.98, edge + 0.5 * (grain - 0.5)) * 0.5 * smoothstep(0.4, 0.6, cloud);
		color *= mix(1.0, 0.45, smoothstep(0.55, 0.90, edge));
		if (amber) {
			color = mix(color, f_second * (0.75 + 0.4 * grain), ground);
			metal = mix(metal, f_shine.y, ground);
		} else {
			color = mix(color, f_iron * 3.5 + 0.02, ground * 0.7);
		}
	}
}
