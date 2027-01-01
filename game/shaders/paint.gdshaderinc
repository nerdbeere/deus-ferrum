// What units and buildings are painted with. UV.y says which paint a part has.
// 0 iron, 1 team, 2 glow of the team, 3 steel, 4 brass, 5 fire, 6 iron that never glows,
// 7 burnt iron, 8 melt, 9 ember, 10 a dark hole, 11 polished steel, 12 cloth, 13 rust

/// `heat` makes the fire brighter, `flash` is the light of a hit.
void get_paint(int kind, vec3 team, float heat, float flash, float height, out vec3 albedo, out vec3 glow, out float shine) {
	glow = vec3(0.17, 0.14, 0.11) * flash;
	shine = 0.0;
	if (kind == 0 || kind == 6) {
		albedo = vec3(0.045, 0.047, 0.058);
		shine = 0.15;
	} else if (kind == 1) {
		albedo = team * 0.86;
		shine = 0.1;
	} else if (kind == 2) {
		albedo = team;
		glow += team * 1.5 + 0.25;
	} else if (kind == 3) {
		albedo = vec3(0.21, 0.22, 0.25);
		shine = 0.4;
	} else if (kind == 4) {
		albedo = vec3(0.46, 0.235, 0.062);
		shine = 0.6;
	} else if (kind == 7) {
		albedo = vec3(0.017, 0.015, 0.018);
	} else if (kind == 9) {
		float beat = 0.92 + 0.08 * sin(TIME * 7.0 + height * 3.0);
		albedo = vec3(0.1, 0.04, 0.0);
		glow += vec3(3.4, 1.75, 0.55) * beat;
	} else if (kind == 10) {
		albedo = vec3(0.006);
	} else if (kind == 11) {
		albedo = vec3(0.42, 0.42, 0.45);
		shine = 0.75;
	} else if (kind == 12) {
		albedo = team * 0.62;
	} else if (kind == 13) {
		albedo = vec3(0.095, 0.043, 0.026);
		shine = 0.1;
	} else {
		// Embers when cold, white-hot when it melts down.
		float flicker = 0.9 + 0.1 * sin(TIME * 11.0 + height * 9.0);
		albedo = vec3(0.1, 0.02, 0.0);
		glow += mix(vec3(1.0, 0.17, 0.0), vec3(3.6, 1.35, 0.25), heat) * flicker;
	}
	// Hot iron glows, but only when it is really hot.
	glow += vec3(0.34, 0.055, 0.0) * heat * heat * (kind == 0 ? 0.55 : kind == 7 ? 0.8 : 0.0);
}

/// Every plate was hammered by hand, so none is exactly as bright as the one beside it. `normal` is
/// that of the model, before it moves.
float hammered(vec3 normal) {
	return 0.84 + 0.30 * fract(sin(dot(floor(normal * 9.0 + 0.5), vec3(12.99, 78.23, 37.72))) * 437.58);
}

/// The color of the team has come off in some places, and around them it is burnt.
void wear_paint(float paint, vec3 at, inout vec3 color) {
	if (paint < 0.5 || (paint > 1.5 && paint < 11.5) || paint > 12.5) {
		return;
	}
	float worn = sin(at.x * 6.1 + sin(at.z * 8.3) * 1.3) * sin(at.z * 7.3 + sin(at.x * 4.7 + at.y * 3.0) * 1.5);
	worn += 0.22 * sin(at.x * 27.0 + at.y * 19.0) * sin(at.z * 31.0 - at.y * 13.0);
	// From far away, the edges are soft, so that they do not flicker.
	float soft = fwidth(worn) + 0.03;
	color *= 1.0 - 0.30 * smoothstep(0.1, 0.6, worn);
	color = paint > 11.5 ? color * 0.65 : mix(color, vec3(0.05, 0.048, 0.055), 0.85 * smoothstep(0.62 - soft, 0.62 + soft, worn));
}

/// What changes within a face: slag that drifts on the melt, and seams that still glow.
void finish_paint(float paint, vec3 at, inout vec3 color, inout vec3 light) {
	if (paint > 4.5 && paint < 5.5 || paint > 7.5 && paint < 8.5) {
		vec2 p = at.xz * (paint > 6.0 ? 2.3 : 3.2) + vec2(TIME * 0.25, -TIME * 0.18);
		float crust = sin(p.x + sin(p.y * 1.4)) * sin(p.y + sin(p.x * 0.8) * 1.3) + sin(at.y * 14.0) * 0.12;
		light *= mix(1.25, 0.28, smoothstep(0.12, 0.42, crust));
	} else if (paint > 6.5 && paint < 7.5) {
		// It ran when it was hot. In the folds it has not gone out.
		float fold = sin(at.x * 3.1 + sin(at.y * 4.3) * 1.2) * sin(at.z * 3.7 + sin(at.y * 3.1 + at.x) * 1.4);
		float seam = 1.0 - smoothstep(0.0, 0.07, abs(fold));
		light += vec3(0.85, 0.13, 0.01) * seam * (0.35 + 0.25 * sin(TIME * 1.1 + at.y * 2.0));
	}
}
