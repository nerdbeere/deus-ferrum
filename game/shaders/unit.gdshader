shader_type spatial;
// Common engines, of which there are thousands. Saints and buildings: rig.gdshader.
// Units are uploaded once per simulation tick; everything in between happens here.
//
// COLOR:           packed (side, hit flash, size, walk amount, heat, recoil, ally), walk phase
//                  (plus 8 for each step of a gesture and 2000 for each `Condition`),
//                  weapon angle relative to the body, way back to its last angle
// INSTANCE_CUSTOM: way back to the previous tick (own frame), turn back
// UV:              how the part moves: -1 left leg, 1 right leg, 0 body, 2 turns with
//                  the weapon, 3 recoiling gun, 4 lug of a track, 5 wing;
//                  paint, see paint.gdshaderinc
// UV2:             hip height, stride

#include "land.gdshaderinc"
#include "paint.gdshaderinc"

/// Between two lugs, as in unit_meshes.gd. The walk phase makes a full turn in 4 m.
const float LUG = 0.25;
const float LUGS_PER_TURN = 16.0;

uniform float alpha = 1.0;
uniform vec3 team_colors[3] : source_color;

varying flat vec3 albedo;
varying flat vec3 glow;
varying flat float shine;
varying flat float paint;
varying flat vec3 tint;
varying vec3 local;

/// Every plate was hammered by hand, so none is exactly as bright as the one beside it.
float hammered(vec3 normal) {
	return 0.84 + 0.30 * fract(sin(dot(floor(normal * 9.0 + 0.5), vec3(12.99, 78.23, 37.72))) * 437.58);
}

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
	// It fades by a ninth in each tick, see `snapshot.rs`.
	recoil = recoil > 0.0 ? min(recoil + remaining * 0.11, 1.0) : 0.0;
	float kick = recoil * recoil;
	float condition = floor(COLOR.g / 2000.0);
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
	float beaten = hammered(NORMAL);
	float walked = length(INSTANCE_CUSTOM.xz) * remaining;
	float phase = mod(COLOR.g - condition * 2000.0, 8.0) - walked * PI / (2.0 * (stride > 0.0 ? stride : 1.0));
	if (part > 3.5 && part < 4.5) {
		VERTEX.x += LUG * fract(phase / TAU * LUGS_PER_TURN);
	} else if (part > 4.5) {
		// The hind wings follow the front ones.
		VERTEX.y += sin(TIME * 34.0 + INSTANCE_CUSTOM.x * 9.0 + MODEL_MATRIX[3].x * 2.0 + VERTEX.x * 1.6) * abs(VERTEX.z) * 0.17;
	}
	if (part > 1.5 && part < 3.5) {
		// The gun jumps back, and a moment later all that carries it leans.
		VERTEX.x -= part > 2.5 ? kick * 0.45 : 0.0;
		VERTEX.x -= kick * (1.0 - recoil) * 0.6 * VERTEX.y;
		float aim = COLOR.b + COLOR.a * remaining;
		VERTEX.xz = rotate(VERTEX.xz, aim);
		NORMAL.xz = rotate(NORMAL.xz, aim);
	}
	if (stride > 0.0) {
		float s = sin(phase);
		float c = cos(phase);
		if (abs(part) == 1.0) {
			float reach = clamp(1.0 - VERTEX.y / hip, 0.0, 1.0);
			// Nearly even speed, so that the foot on the ground does not slide.
			VERTEX.x += part * s * (0.6 + 0.4 * s * s) * stride * reach * amount;
			VERTEX.y += max(part * c, 0.0) * stride * 0.45 * reach * amount;
		} else {
			// Bob, lean over the leg that stands, and lean into the run.
			VERTEX.y += abs(c) * stride * 0.12 * amount;
			VERTEX.z -= c * stride * 0.10 * amount * VERTEX.y / hip;
			VERTEX.x += max(VERTEX.y - hip, 0.0) * 0.09 * amount;
		}
	}

	float turn = INSTANCE_CUSTOM.w * remaining;
	VERTEX.xz = rotate(VERTEX.xz, turn);
	NORMAL.xz = rotate(NORMAL.xz, turn);
	VERTEX *= smoothstep(0.0, 1.0, size);
	VERTEX += INSTANCE_CUSTOM.xyz * remaining;

	paint = UV.y;
	// Varyings cannot be filled by a function.
	vec3 color;
	vec3 light;
	float polish;
	get_paint(int(UV.y + 0.5), team_colors[team], heat, flash, local.y, color, light, polish);
	albedo = color * beaten;
	glow = light;
	shine = polish;
	// Little light gets under them, and dust lies on their feet.
	albedo *= mix(0.45, 1.0, smoothstep(0.0, 0.55, local.y));
	// The melt and the towers light up whoever stands close to them, mostly from below.
	vec2 at = MODEL_MATRIX[3].xz;
	glow += (albedo * 1.6 + 0.02) * fire_light(at) * (1.2 - 0.6 * NORMAL.y);
}

// Never use `discard` here: with it, the graphics card cannot leave out what is behind other
// units, and everything gets slower. Only commanders can cloak, see rig.gdshader.
void fragment() {
	ALBEDO = albedo;
	// The tint is on the outline, because it must not hide the color of the team.
	float outline = 1.0 - abs(dot(NORMAL, VIEW));
	EMISSION = glow + tint * (0.12 + 0.8 * outline * outline);
	vec3 color = ALBEDO;
	vec3 light = EMISSION;
	finish_paint(paint, local, color, light);
	if (paint > 0.5 && paint < 1.5 || paint > 11.5) {
		// The color of the team has come off in some places, and around them it is burnt.
		float worn = sin(local.x * 6.1 + sin(local.z * 8.3) * 1.3) * sin(local.z * 7.3 + sin(local.x * 4.7 + local.y * 3.0) * 1.5);
		worn += 0.22 * sin(local.x * 27.0 + local.y * 19.0) * sin(local.z * 31.0 - local.y * 13.0);
		// From far away, the edges are soft, so that they do not flicker.
		float soft = fwidth(worn) + 0.03;
		color *= 1.0 - 0.30 * smoothstep(0.1, 0.6, worn);
		color = paint > 11.5 ? color * 0.65 : mix(color, vec3(0.05, 0.048, 0.055), 0.85 * smoothstep(0.62 - soft, 0.62 + soft, worn));
	}
	ALBEDO = color;
	EMISSION = light;
	METALLIC = shine;
	ROUGHNESS = 0.7 - shine * 0.5;
}
