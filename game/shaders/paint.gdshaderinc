#ifndef PAINT_INCLUDED
#define PAINT_INCLUDED
// What units and buildings are painted with. UV.y says which paint a part has. Plus 16 for each place
// in SECOND, it has the second color and the ember of a saint, for units that belong to one.
// 0 iron, 1 team, 2 glow of the team, 3 steel, 4 brass or the second color of a saint, 5 fire,
// 6 iron that never glows, 7 burnt iron, 8 melt, 9 ember, 10 a dark hole, 11 polished steel,
// 12 cloth, 13 scale: old iron, or the dark shade of 4

/// Second color and light of the ember: of common engines, then of Kiln, Shrike, Paragon, Barrow,
/// Tempest, Toll and Brood. Their own surfaces are in `saints/`, with the same colors.
const vec3 SECOND[8] = {
	vec3(0.37, 0.19, 0.055), vec3(0.52, 0.19, 0.075), vec3(0.30, 0.30, 0.33), vec3(0.62, 0.325, 0.055),
	vec3(0.32, 0.20, 0.035), vec3(0.50, 0.165, 0.070), vec3(0.050, 0.235, 0.165), vec3(0.62, 0.40, 0.070)
};
const vec3 EMBER[8] = {
	vec3(1.0, 0.30, 0.03), vec3(1.0, 0.25, 0.015), vec3(1.0, 0.085, 0.030), vec3(1.0, 0.43, 0.09),
	vec3(0.50, 1.0, 0.06), vec3(0.72, 0.46, 1.0), vec3(1.0, 0.60, 0.15), vec3(1.0, 0.52, 0.025)
};

/// `heat` makes the fire brighter, `flash` is the light of a hit.
void get_paint(int kind, vec3 team, float heat, float flash, float height, out vec3 albedo, out vec3 glow, out float shine) {
	int saint = kind / 16;
	kind -= saint * 16;
	glow = vec3(0.17, 0.14, 0.11) * flash;
	shine = 0.0;
	if (kind == 0 || kind == 6) {
		albedo = vec3(0.036, 0.035, 0.038);
		shine = 0.15;
	} else if (kind == 1) {
		albedo = team * 0.86;
		shine = 0.1;
	} else if (kind == 2) {
		albedo = team;
		glow += team * 1.5 + 0.25;
	} else if (kind == 3) {
		// Gray with ash.
		albedo = vec3(0.155, 0.152, 0.160);
		shine = 0.35;
	} else if (kind == 4) {
		// The table is slow, and most engines do not need it.
		albedo = saint == 0 ? vec3(0.37, 0.19, 0.055) : SECOND[saint];
		shine = 0.5;
	} else if (kind == 7) {
		albedo = vec3(0.017, 0.015, 0.018);
	} else if (kind == 9) {
		float beat = 0.92 + 0.08 * sin(TIME * 7.0 + height * 3.0);
		albedo = vec3(0.1, 0.04, 0.0);
		glow += (saint == 0 ? vec3(3.4, 1.75, 0.55) : EMBER[saint] * 3.0 + 0.3) * beat;
	} else if (kind == 10) {
		albedo = vec3(0.006);
	} else if (kind == 11) {
		albedo = vec3(0.42, 0.42, 0.45);
		shine = 0.75;
	} else if (kind == 12) {
		albedo = team * 0.62;
	} else if (kind == 13) {
		// Not rust: with that, all of them had the same brown.
		albedo = saint == 0 ? vec3(0.056, 0.047, 0.043) : SECOND[saint] * 0.30;
		shine = 0.1;
	} else {
		// Embers when cold, white-hot when it melts down.
		float flicker = 0.9 + 0.1 * sin(TIME * 11.0 + height * 9.0);
		albedo = vec3(0.1, 0.02, 0.0);
		glow += (saint == 0 ? mix(vec3(1.0, 0.17, 0.0), vec3(3.6, 1.35, 0.25), heat) : EMBER[saint] * mix(1.1, 3.4, heat) + 0.25 * heat) * flicker;
	}
	// Hot iron glows, but only when it is really hot.
	glow += vec3(0.34, 0.055, 0.0) * heat * heat * (kind == 0 ? 0.55 : kind == 7 ? 0.8 : 0.0);
}

/// Every plate was hammered by hand, so none is exactly as bright as the one beside it. `normal` is
/// that of the model, before it moves.
float hammered(vec3 normal) {
	return 0.84 + 0.30 * fract(sin(dot(floor(normal * 9.0 + 0.5), vec3(12.99, 78.23, 37.72))) * 437.58);
}

#ifndef SAINT
uniform sampler3D noise_map : filter_linear, repeat_enable;

/// What the furnace did to them. The color of the team blistered and came off in pieces. Below it they
/// are charred, and in the deepest places it has not gone out. All metals are uneven, and black where
/// the soot is thick. At most two lookups for each pixel, because there are thousands of them.
void wear_paint(float paint, vec3 at, int saint, inout vec3 color, inout vec3 light) {
	bool is_colored = paint > 0.5 && paint < 1.5 || paint > 11.5 && paint < 12.5;
	if (!is_colored && (paint > 1.5 && paint < 2.5 || paint > 4.5 && paint < 5.5 || paint > 7.5 && paint < 10.5)) {
		return;
	}
	float worn = textureLod(noise_map, at * 0.10 + 0.37, 0.0).r;
	if (!is_colored) {
		color *= 0.55 + 0.70 * worn;
		return;
	}
	worn = worn * 0.62 + textureLod(noise_map, at * 0.39, 0.0).r * 0.38;
	// From far away all of this is smaller than a pixel. Then it must not flicker.
	float soft = fwidth(worn) + 0.02;
	worn = mix(worn, 0.56, clamp(soft * 3.0 - 0.4, 0.0, 1.0));
	float left = smoothstep(0.40 - soft, 0.40 + soft, worn);
	// Darker towards its edge, where the heat reached it.
	color = mix(vec3(0.020, 0.018, 0.019), color * mix(0.50, 1.06, smoothstep(0.40, 0.52, worn)), left);
	if (worn < 0.31) {
		light += EMBER[saint] * 0.9 * smoothstep(0.31, 0.24, worn);
	}
}
#endif

/// What changes within a face: slag that drifts on the melt, and seams that still glow.
void finish_paint(float paint, vec3 at, int saint, inout vec3 color, inout vec3 light) {
	if (paint > 4.5 && paint < 5.5 || paint > 7.5 && paint < 8.5) {
		vec2 p = at.xz * (paint > 6.0 ? 2.3 : 3.2) + vec2(TIME * 0.25, -TIME * 0.18);
		float crust = sin(p.x + sin(p.y * 1.4)) * sin(p.y + sin(p.x * 0.8) * 1.3) + sin(at.y * 14.0) * 0.12;
		light *= mix(1.25, 0.28, smoothstep(0.12, 0.42, crust));
	} else if (paint > 6.5 && paint < 7.5) {
		// It ran when it was hot. In the folds it has not gone out.
		float fold = sin(at.x * 3.1 + sin(at.y * 4.3) * 1.2) * sin(at.z * 3.7 + sin(at.y * 3.1 + at.x) * 1.4);
		float seam = 1.0 - smoothstep(0.0, 0.07, abs(fold));
		light += (saint == 0 ? vec3(0.85, 0.13, 0.01) : EMBER[saint] * 0.85) * seam * (0.35 + 0.25 * sin(TIME * 1.1 + at.y * 2.0));
	}
}
#endif
