shader_type spatial;
// Common engines, of which there are thousands. Saints and buildings: rig.gdshader.
// Units are uploaded once per simulation tick; everything in between happens here.
//
// COLOR:           packed (side, hit flash, size, walk amount, heat, recoil, ally), walk phase
//                  (plus 8 for each step of a gesture and 2000 for each `Condition`),
//                  weapon angle relative to the body, way back to its last angle
// INSTANCE_CUSTOM: way back to the previous tick (own frame), turn back
// UV:              how the part moves: -1 left leg, 1 right leg, 0 body, 2 turns with
//                  the weapon, 3 recoiling gun
//                  paint: 0 iron, 1 team, 2 glowing, 3 steel, 4 brass, 5 fire, 6 iron that
//                  never glows
// UV2:             hip height, stride

#include "land.gdshaderinc"

uniform float alpha = 1.0;
uniform vec3 team_colors[3] : source_color;

varying flat vec3 albedo;
varying flat vec3 glow;
varying flat float shine;
varying flat float molten;
varying flat float cloaked;
varying flat vec3 tint;
varying vec3 local;

vec2 rotate(vec2 v, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

void vertex() {
	float remaining = 1.0 - alpha;
	int packed = int(COLOR.r + 0.5);
	// Own, enemy or ally.
	int team = (packed & 1) + ((packed >> 23) & 1) * 2;
	float flash = float((packed >> 1) & 15) / 15.0;
	float size = float((packed >> 5) & 15) / 15.0;
	float amount = float((packed >> 9) & 31) / 31.0;
	float heat = float((packed >> 14) & 31) / 31.0;
	float recoil = float((packed >> 19) & 15) / 15.0;
	float condition = floor(COLOR.g / 2000.0);
	cloaked = condition == 1.0 ? 1.0 : 0.0;
	tint = vec3(0.0);
	if (condition == 2.0) {
		tint = vec3(0.34, 0.26, 0.1);
	} else if (condition == 3.0) {
		tint = vec3(0.45, 0.05, 0.02);
	} else if (condition == 4.0) {
		tint = vec3(0.05, 0.16, 0.4);
	}
	float hip = UV2.x;
	float stride = UV2.y;
	float part = UV.x;

	local = VERTEX;
	molten = 0.0;
	float phase = 0.0;
	if (stride > 0.0) {
		float walked = length(INSTANCE_CUSTOM.xz) * remaining;
		phase = mod(COLOR.g - condition * 2000.0, 8.0) - walked * PI / (2.0 * stride);
	}
	if (part > 2.5 && part < 3.5) {
		VERTEX.x -= recoil * recoil * 0.45;
	}
	if (part > 1.5) {
		float aim = COLOR.b + COLOR.a * remaining;
		VERTEX.xz = rotate(VERTEX.xz, aim);
		NORMAL.xz = rotate(NORMAL.xz, aim);
	}
	if (stride > 0.0) {
		if (abs(part) == 1.0) {
			float reach = clamp(1.0 - VERTEX.y / hip, 0.0, 1.0);
			VERTEX.x += part * sin(phase) * stride * reach * amount;
			VERTEX.y += max(part * cos(phase), 0.0) * stride * 0.45 * reach * amount;
		} else {
			// Bob, sway and lean into the run.
			VERTEX.y += abs(cos(phase)) * stride * 0.12 * amount;
			VERTEX.z += sin(phase) * stride * 0.05 * amount * VERTEX.y / hip;
			VERTEX.x += max(VERTEX.y - hip, 0.0) * 0.09 * amount;
		}
	}

	float turn = INSTANCE_CUSTOM.w * remaining;
	VERTEX.xz = rotate(VERTEX.xz, turn);
	NORMAL.xz = rotate(NORMAL.xz, turn);
	VERTEX *= smoothstep(0.0, 1.0, size);
	VERTEX += INSTANCE_CUSTOM.xyz * remaining;

	int paint = int(UV.y + 0.5);
	vec3 color = team_colors[team];
	glow = vec3(0.17, 0.14, 0.11) * flash;
	shine = 0.0;
	if (paint == 0 || paint == 6) {
		albedo = vec3(0.045, 0.047, 0.058);
		shine = 0.15;
	} else if (paint == 1) {
		albedo = color;
	} else if (paint == 2) {
		albedo = color;
		glow += color * 1.5 + 0.25;
	} else if (paint == 3) {
		albedo = vec3(0.21, 0.22, 0.25);
		shine = 0.4;
	} else if (paint == 4) {
		albedo = vec3(0.52, 0.27, 0.07);
		shine = 0.6;
	} else {
		// Embers when cold, white-hot when it melts down.
		float flicker = 0.9 + 0.1 * sin(TIME * 11.0 + VERTEX.y * 9.0);
		albedo = vec3(0.1, 0.02, 0.0);
		molten = 1.0;
		glow += mix(vec3(1.0, 0.17, 0.0), vec3(3.6, 1.35, 0.25), heat) * flicker;
	}
	// Fired-up units and a hot commander glow at the seams.
	glow += vec3(0.30, 0.07, 0.0) * heat * (paint == 0 ? 1.0 : 0.25);
	// The melt lights up whoever stands at its shore, mostly from below.
	vec2 at = MODEL_MATRIX[3].xz;
	glow += (albedo * 1.6 + 0.02) * MELT_LIGHT * land_at(at).a * melt_flicker(at) * (1.2 - 0.6 * NORMAL.y);
}

void fragment() {
	if (cloaked > 0.5) {
		// Only its own team sees this: thin ripples of light where it stands.
		float ripple = sin(local.y * 9.0 - TIME * 5.0 + sin(local.x * 3.0 + TIME) * 1.5);
		float edge = 1.0 - abs(dot(NORMAL, VIEW));
		ivec2 pixel = ivec2(FRAGCOORD.xy) % 2;
		float dither = float(pixel.x * 2 + pixel.y * 3 - pixel.x * pixel.y * 4) * 0.25;
		if (smoothstep(0.55, 1.0, ripple) * 0.6 + edge * edge < dither + 0.3) {
			discard;
		}
	}
	ALBEDO = albedo;
	// The tint is on the outline, because it must not hide the color of the team.
	float outline = 1.0 - abs(dot(NORMAL, VIEW));
	EMISSION = glow + vec3(0.25, 0.5, 0.75) * cloaked + tint * (0.12 + 0.8 * outline * outline);
	if (molten > 0.5) {
		// Slabs of crust drift on the melt.
		vec2 p = local.xz * 3.2 + vec2(TIME * 0.25, -TIME * 0.18);
		float crust = sin(p.x + sin(p.y * 1.4)) * sin(p.y + sin(p.x * 0.8) * 1.3) + sin(local.y * 14.0) * 0.12;
		EMISSION *= mix(1.25, 0.28, smoothstep(0.12, 0.42, crust));
	}
	METALLIC = shine;
	ROUGHNESS = 0.7 - shine * 0.5;
}
