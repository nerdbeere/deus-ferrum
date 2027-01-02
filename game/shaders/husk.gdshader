shader_type spatial;
render_mode cull_disabled;
// What is left of dead units, see husk_mesh.gd. The pieces fall from where they were, and the embers
// in them go out.
//
// VERTEX:  where a corner lies in the end, CUSTOM0 where it was
// UV:      number of the piece, paint
// COLOR:   seconds since it died, random number, height of the fall, how far it has sunk

#include "land.gdshaderinc"
#include "paint.gdshaderinc"

uniform float alpha = 1.0;

varying vec3 local;
varying vec3 flying;
varying flat float paint;
varying flat float heat;
varying vec3 fire;

void vertex() {
	float age = COLOR.r + alpha / 30.0;
	// One piece after the other.
	float chance = fract(UV.x * 7.31 + COLOR.g * 3.7);
	float length_ = 0.42 + 0.30 * chance + sqrt(COLOR.b) * 0.16;
	float t = clamp(age / length_, 0.0, 1.0);
	vec3 from = CUSTOM0.xyz + vec3(0.0, COLOR.b, 0.0);
	vec3 to = VERTEX;
	local = CUSTOM0.xyz;
	VERTEX.xz = mix(from.xz, to.xz, 1.0 - (1.0 - t) * (1.0 - t));
	VERTEX.y = mix(from.y, to.y, t * t) + (1.0 - t) * t * (1.2 + 3.0 * chance);
	VERTEX.y -= COLOR.a * COLOR.a * 1.9;
	paint = UV.y;
	// Bright when it breaks, red for some seconds, and then a last ember for a long time.
	heat = 0.85 * exp(-age * 1.3) + 0.55 * exp(-age * 0.11) + 0.07;
	fire = fire_light(MODEL_MATRIX[3].xz) * 1.5;
	flying = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float saint = floor(paint / 16.0);
	float kind = paint - saint * 16.0;
	float worn = textureLod(noise_map, local * 0.10 + 0.37, 0.0).r;
	float fine = textureLod(noise_map, local * 0.41 + 0.13, 0.0).r;
	float soft = fwidth(fine) + 0.02;

	// All of it is charred. The paint is gone, only its dark shade is left here and there.
	vec3 color = vec3(0.019, 0.0165, 0.016);
	vec3 second = saint < 0.5 ? vec3(0.095, 0.050, 0.034) : SECOND[int(saint)] * 0.34;
	bool is_metal = kind > 2.5 && kind < 4.5 || kind > 10.5 && kind < 11.5;
	float left = smoothstep(0.53 - soft, 0.53 + soft, fine) * (is_metal ? 0.80 : 0.22);
	color = mix(color, second, left);
	// Ash settles on what looks up.
	vec3 up = normalize(cross(dFdy(flying), dFdx(flying)));
	up *= up.z < 0.0 ? -1.0 : 1.0;
	float above = smoothstep(0.35, 0.9, (INV_VIEW_MATRIX * vec4(up, 0.0)).y);
	color = mix(color, vec3(0.098, 0.087, 0.081), above * smoothstep(0.35, 0.85, worn) * 0.50);

	// The ember sits in the cracks, and where its fire was.
	float thin = fwidth(worn) + 0.004;
	float crack = (1.0 - smoothstep(0.004, 0.008 + thin, abs(worn - 0.44))) * clamp(0.012 / thin, 0.25, 1.0);
	float inside = smoothstep(0.36, 0.20, fine);
	bool was_hot = kind > 4.5 && kind < 5.5 || kind > 7.5 && kind < 9.5;
	float ember = (crack * inside + (was_hot ? 0.40 : 0.0) + 0.8 * max(heat - 0.60, 0.0) * smoothstep(0.20, 0.10, worn)) * heat;
	vec3 light = EMBER[int(saint)] * ember * 1.2;
	if (!FRONT_FACING) {
		// Into the open hull: dark, with the last of the fire.
		color = vec3(0.007, 0.006, 0.006);
		light += EMBER[int(saint)] * heat * 0.08 * smoothstep(0.26, 0.12, worn);
	}
	NORMAL = up;
	ALBEDO = color;
	EMISSION = light + (color * 1.6 + 0.008) * fire;
	ROUGHNESS = 0.86;
	SPECULAR = 0.25;
}
