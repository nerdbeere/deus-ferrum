// PARAGON: an empty suit of armor. His ivory enamel is cracked and much of it has come off. Below it
// there is soot and no rust, so that he stays the pale one. The ember lights the inside of the armor.
//
// Own paints: 14 gold that never tarnishes, 15 cape, 16 its lining, 17 cloth of the banner,
// 18 charred cloth, 19 inside of the armor, 20 patches of iron from other machines
#include "res://game/shaders/saints/base.gdshaderinc"

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	base_paint(paint, base, light, metal);
	if (paint < 14) {
		return;
	}
	light = vec3(0.0);
	metal = 0.0;
	if (paint == 14) {
		base = f_second;
		metal = 0.8;
	} else if (paint == 15) {
		base = vec3(0.060, 0.052, 0.044);
	} else if (paint == 16) {
		base = vec3(0.020, 0.015, 0.012);
	} else if (paint == 17) {
		base = f_main * vec3(0.85, 0.72, 0.55);
	} else if (paint == 18) {
		base = vec3(0.022, 0.016, 0.012);
	} else if (paint == 19) {
		base = vec3(0.050, 0.026, 0.014);
	} else {
		base = vec3(0.105, 0.102, 0.098);
		metal = 0.25;
	}
}

/// Thin cracks, 1 in their middle.
float cracks_at(vec3 at) {
	vec3 bent = at * 1.5 + (f_noise(at * 1.5 * 0.9) - 0.5) * 2.2;
	float a = abs(f_noise(bent) - 0.5);
	float soft = fwidth(a) + 0.008;
	return 1.0 - smoothstep(0.006, 0.006 + soft, a);
}

/// Large patches, for what came off in pieces.
float patches(vec3 at) {
	return f_noise(at * 1.1) * 0.7 + f_noise(at * 3.1) * 0.3;
}

/// Sooty iron with pale ash on it.
vec3 sooty_iron(vec3 at, float fine) {
	float ash = smoothstep(0.50, 0.80, f_noise(at * 1.6 + 3.0) * 0.75 + fine * 0.25);
	return mix(vec3(0.016, 0.015, 0.015), vec3(0.058, 0.055, 0.051), ash) * (0.75 + 0.5 * fine);
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	if (kind == 1) {
		// Enamel is left in large pieces, most of them in front and above. Towards its edges it is
		// gray, and where it came off there is soot.
		float fine = f_noise(at * 12.0);
		float cracks = cracks_at(at);
		float left = patches(at) + clamp(at.x * 0.22, -0.40, 0.16) - clamp(at.z * 0.05, 0.0, 0.1);
		float soft = fwidth(left) + 0.010;
		float enamel = smoothstep(0.43, 0.43 + soft, left);
		color = f_main * mix(vec3(0.46, 0.40, 0.33), vec3(1.15, 1.10, 1.00), smoothstep(0.43, 0.58, left)) * (0.85 + 0.3 * fine);
		color = mix(sooty_iron(at, fine), color, enamel);
		color *= 1.0 - 0.75 * cracks * enamel;
		// In a few cracks the fire never went out.
		light += f_fire * 0.9 * cracks * (1.0 - enamel) * smoothstep(0.60, 0.72, f_noise(at * 0.9 + 5.0));
		metal = (1.0 - enamel) * 0.3;
		rough = mix(0.75, 0.45, enamel);
	} else if (kind == 4 || kind == 14) {
		// Gold is left only where nobody could reach it.
		float fine = f_noise(at * 12.0);
		float left = smoothstep(0.42, 0.54, patches(at));
		color = mix(sooty_iron(at, fine) * 1.5, f_second * (0.7 + 0.5 * fine), left);
		metal = mix(0.3, 0.7, left);
		rough = mix(0.8, 0.35, left);
	} else if (kind == 3 || kind == 6 || kind == 7) {
		color = mix(color * 0.40, sooty_iron(at, f_noise(at * 12.0)), 0.6) * (kind == 3 ? 1.7 : 1.0);
		rough = 0.75;
	} else if (kind == 20) {
		color *= 0.55 + 0.6 * patches(at);
		rough = 0.85;
	} else if (kind == 19) {
		// Brightest in the middle, where the ember hangs (the joint `ember` in
		// `tools/saints/paragon.gd`).
		float near = 1.0 - clamp(distance(at, vec3(0.50, 5.45, 0.10)) / 1.25, 0.0, 1.0);
		light += f_fire * (0.02 + 0.55 * near * near) * (0.6 + 0.5 * f_noise(at * 12.0));
	} else if (kind == 15 || kind == 16 || kind == 17) {
		color *= 0.65 + 0.7 * f_noise(at * vec3(13.0, 5.0, 13.0));
		// The banner burnt from below, the cape from everywhere. Their heights are those in
		// `tools/saints/paragon.gd`.
		float end = (kind == 17 ? 6.6 - at.y : 1.0 - at.y) + (f_noise(at * 1.7) - 0.5) * 2.2;
		color = mix(color, color * vec3(0.5, 0.34, 0.22), smoothstep(-1.3, 0.0, end));
		color = mix(color, vec3(0.010, 0.008, 0.007), smoothstep(0.10, 0.30, end));
		light += f_fire * vec3(0.9, 0.6, 0.4) * smoothstep(0.05, 0.12, end) * (1.0 - smoothstep(0.12, 0.24, end)) * f_noise(at * 12.0);
		rough = 0.95;
	}
}
