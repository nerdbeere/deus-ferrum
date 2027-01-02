// KILN: a blast furnace of cracked red clay, beaten copper and soot. His left side faced the
// furnace. There the clay is black, and the cracks in it still glow.
//
// Own paints: 14 clay brick, 15 clay plate, 16 copper, 17 apron, 18 seam, 19 slag, 20 melt,
// 21 burnt iron, 22 the inside of the furnace, where it has burst
#include "res://game/shaders/saints/base.gdshaderinc"

const int CLAY = 14;
const int PLATE = 15;
const int COPPER = 16;
const int APRON = 17;
const int SEAM = 18;
const int SLAG = 19;
const int MELT = 20;
const int CHAR = 21;
const int BREACH = 22;

/// `Rig.SAINT` in `game/units/rig.gd`, by which `tools/saints/kiln_kit.gd` enlarges him.
const float SIZE = 1.2;
/// `LIFT` in `tools/saints/kiln_parts.gd`.
const float LIFT = 0.28;
/// Where the melt leaves the ladle, as x and z. See the spout in `tools/saints/kiln.gd`.
const vec2 SPOUT = vec2(0.50, 1.15);

float fine_noise(vec3 p) {
	return f_noise(p * 9.0) * 0.6 + f_noise(p * 21.0) * 0.4;
}

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	base_paint(paint, base, light, metal);
	if (paint < CLAY) {
		return;
	}
	// The game paints what it does not know as fire. That is a sum of a cold fire, a hot one and
	// the flash of a hit, so the heat can be found in it again.
	float hot = (light.g - 0.17 * light.r - 1.01 * light.b) / 0.4855;
	float flash = clamp((light.b - 0.25 * hot) / 0.11, 0.0, 1.0);
	float cold = light.r - 2.6 * hot - 0.17 * flash;
	// The pixels need the heat, and nothing else can carry it there.
	metal = clamp(hot / max(cold, 0.1), 0.0, 1.0);
	light = vec3(0.17, 0.14, 0.11) * flash;
	base = paint == COPPER ? f_second : paint <= PLATE ? f_main : f_iron;
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	vec3 p = at / SIZE - vec3(0.0, LIFT, 0.0);
	if (kind < CLAY) {
		if (kind == 0 || kind == 3) {
			float coarse = f_noise(p * 2.3);
			// Soot rises from below, in tongues.
			float soot = 1.0 - smoothstep(0.3, 2.6, p.y + (coarse - 0.5) * 1.6);
			color *= 1.0 - 0.30 * soot;
			if (kind == 0) {
				// Hot iron glows in patches, or the shape would be lost.
				light *= 0.08 + 0.7 * smoothstep(0.40, 0.85, coarse);
			}
		}
		return;
	}
	float heat = metal;
	if (kind == BREACH) {
		// A bed of coal: bright in the gaps, and darker where a piece has cooled.
		float coal = f_noise(p * 4.2 + vec3(0.0, TIME * 0.10, 0.0)) * 0.7 + f_noise(p * 9.5) * 0.3;
		float hot = smoothstep(0.36, 0.62, coal);
		color = vec3(0.01);
		light += f_fire * (0.22 + hot * (1.35 + 1.6 * heat)) + vec3(0.30, 0.16, 0.03) * smoothstep(0.55, 0.80, coal) * (1.0 + 2.0 * heat);
		metal = 0.0;
		rough = 1.0;
	} else if (kind == CLAY || kind == PLATE || kind == COPPER) {
		float coarse = f_noise(p * 2.3);
		float fine = fine_noise(p);
		float face = 0.90 + 0.20 * f_hash(floor(normal * 9.0 + 0.5));
		float soot = 0.82 * (1.0 - smoothstep(0.39, 2.6, p.y + (coarse - 0.5) * 1.6));
		// The side that faced the furnace.
		float burnt = smoothstep(-0.5, 1.3, -p.z + (coarse - 0.5) * 2.2);
		if (kind == COPPER) {
			// Beaten, so each dent has its own light. Heat has drawn violet on it, and in places
			// the copper is lost and the iron shows.
			float dent = f_noise(p * 7.0);
			color = f_second * face * (0.45 + 0.80 * dent);
			color = mix(color, f_second * vec3(0.34, 0.32, 0.55), smoothstep(0.45, 0.75, coarse) * 0.6);
			float lost = smoothstep(0.57, 0.65, coarse * 0.55 + fine * 0.45 + 0.2);
			color = mix(color, f_iron * 0.9, max(max(soot, burnt) * 0.7, lost));
			metal = 0.45 * (1.0 - 0.8 * lost);
			rough = 0.34 + 0.3 * fine;
			light += f_fire * 0.10 * heat * heat;
			return;
		}
		color = f_main * face * 0.95 * (0.72 + 0.50 * fine);
		if (kind == CLAY) {
			// Courses of fire brick. From far away they melt into one color.
			float row = p.y * 5.5;
			float around = atan(p.z, p.x) * 7.0 + floor(row) * 0.5;
			vec2 edge = abs(fract(vec2(around, row)) - 0.5);
			float soft = clamp(fwidth(row) * 2.0, 0.03, 1.0);
			float joint = max(smoothstep(0.46 - soft, 0.48, edge.x), smoothstep(0.44 - soft, 0.48, edge.y));
			color *= (0.84 + 0.32 * f_hash(vec3(floor(around), floor(row), 1.0))) * (1.0 - 0.55 * joint * (1.0 - soft));
		}
		color = mix(color, f_iron * 0.7, max(soot, burnt * 0.85));
		metal = f_shine.x;
		rough = 0.80 - 0.45 * f_shine.x;
		float crack = 1.0 - smoothstep(0.0, 0.035, abs(f_noise(p * 2.7 + 4.0) - 0.5));
		crack *= smoothstep(0.50, 0.62, f_noise(p * 1.6 + 11.0));
		light += f_fire * crack * burnt * (0.30 + 1.5 * heat * heat);
		light += f_fire * 0.16 * coarse * heat * heat;
	} else if (kind == APRON) {
		// Thin iron, oiled and bent for so long that it looks like leather.
		float fine = fine_noise(p);
		float face = 0.86 + 0.28 * f_hash(floor(normal * 9.0 + 0.5));
		float crease = f_noise(vec3(p.x * 2.0, p.y * 5.0, p.z * 9.0));
		color = mix(f_iron * 0.9, vec3(0.120, 0.027, 0.014) * 0.75 + 0.012, crease) * face;
		metal = 0.1;
		rough = 0.5 + 0.3 * crease;
		// The hem is singed.
		light += f_fire * 0.16 * (1.0 - smoothstep(0.36, 0.60, p.y + fine * 0.3)) * smoothstep(0.50, 0.62, fine);
	} else if (kind == SEAM) {
		// What one sees between the plates: nearly out at rest, and white before the meltdown.
		float coarse = f_noise(p * 2.3);
		color = vec3(0.008);
		float breath = 0.75 + 0.25 * sin(TIME * 1.6 + p.y * 2.5);
		light += f_fire * (0.10 + 0.34 * coarse) * breath + (f_fire * 3.0 + vec3(0.25, 0.20, 0.06)) * heat * heat;
		metal = 0.0;
		rough = 1.0;
	} else if (kind == SLAG) {
		// It ran over the edge and froze from the outside. Black glass, with a hot vein.
		float fine = fine_noise(p);
		float vein = 1.0 - smoothstep(0.01, 0.07, abs(f_noise(vec3(p.x * 3.4, p.y * 1.1, p.z * 3.4) + 7.0) - 0.5));
		color = f_iron * (0.25 + 0.5 * fine);
		light += f_fire * vein * (0.55 + 1.6 * heat) * (0.6 + 0.4 * sin(TIME * 1.3 + p.y * 3.0));
		metal = 0.25;
		rough = 0.22 + 0.3 * fine;
	} else if (kind == CHAR) {
		// Iron that the furnace has burnt to scale. Few cracks are left that glow.
		float coarse = f_noise(p * 2.3);
		float fine = fine_noise(p);
		float face = 0.86 + 0.28 * f_hash(floor(normal * 9.0 + 0.5));
		float crack = 1.0 - smoothstep(0.0, 0.03, abs(f_noise(p * 3.1 + 2.0) - 0.5));
		crack *= smoothstep(0.52, 0.66, f_noise(p * 1.9 + 5.0));
		color = f_iron * (0.35 + 0.7 * fine) * face;
		light += f_fire * (crack * (0.45 + 1.5 * heat) + 0.12 * heat * heat * coarse);
		metal = 0.1;
		rough = 0.75;
	} else if (kind == MELT) {
		// Plates of slag drift to the far side, and the way to the spout is open.
		// The patterns are slid a little against the model.
		vec2 q = p.xz - vec2(0.28, 0.02);
		vec2 drift = vec2(sin(TIME * 0.11), cos(TIME * 0.09)) * 0.35;
		float n = f_noise(vec3(q * 1.7 + drift, TIME * 0.05)) * 0.65 + f_noise(vec3(q * 4.1 - drift, 3.0)) * 0.35;
		float open = n + 0.55 - 0.42 * distance(p.xz, SPOUT) + 0.5 * heat;
		float bare = smoothstep(0.43, 0.47, open);
		float crack = 1.0 - smoothstep(0.0, 0.05, abs(f_noise(vec3(q * 3.1 + drift * 0.6, 9.0)) - 0.5));
		// It flows to the spout in darker and brighter bands.
		float band = f_noise(vec3(q.x * 5.0 - q.y * 2.5, q.y * 1.2 + q.x * 0.6 - TIME * 0.12, 1.0));
		float glowing = max(bare * (0.55 + 0.75 * band), crack * 0.55);
		color = f_iron * (0.3 + 0.5 * n);
		light += f_fire * (0.025 + glowing * (1.25 + 2.0 * heat)) + vec3(0.30, 0.16, 0.03) * smoothstep(0.52, 0.85, open + 0.4 * (band - 0.5)) * (0.8 + 2.0 * heat);
		metal = 0.0;
		rough = mix(0.9, 0.4, bare);
	}
}
