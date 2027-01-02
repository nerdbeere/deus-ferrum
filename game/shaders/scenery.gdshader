shader_type spatial;
render_mode cull_disabled;
// Dead foundries, scrap and relics. They went through the same fire as the engines, see
// paint.gdshaderinc. COLOR is the paint times the tint of the instance. UV.x is 1 for enamel, which
// came off in pieces, and 0 for bare metal. UV.y says how much a part glows.

uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 fog_extent = vec2(384.0, 256.0);
/// How much light of the melt and of buildings it catches. Less for what lies in the middle of it.
uniform float melt_share = 3.0;
uniform sampler3D noise_map : filter_linear, repeat_enable;

#include "land.gdshaderinc"

const vec3 EMBER = vec3(1.0, 0.25, 0.022);

varying flat vec3 color;
varying flat vec2 part;
varying flat vec3 fire;
varying flat float sight;
varying vec3 local;
varying float above;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	// Every one of them has other wounds.
	local = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz + root.zxy * 0.37;
	above = VERTEX.y;
	// Every plate was hammered by hand.
	float beaten = 0.84 + 0.30 * fract(sin(dot(floor(NORMAL * 9.0 + 0.5), vec3(12.99, 78.23, 37.72))) * 437.58);
	color = pow(COLOR.rgb, vec3(2.2)) * mix(beaten, 1.0, UV.y);
	part = UV;
	vec2 at = root.xz / fog_extent;
	bool outside = any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)));
	sight = outside ? 0.0 : smoothstep(0.15, 0.85, textureLod(fog, at, 0.0).r);
	fire = fire_light(root.xz) * melt_share;
}

void fragment() {
	float worn = textureLod(noise_map, local * 0.085 + 0.37, 0.0).r;
	float fine = textureLod(noise_map, local * 0.33, 0.0).r;
	float both = worn * 0.6 + fine * 0.4;
	float soft = fwidth(both) + 0.02;
	both = mix(both, 0.56, clamp(soft * 3.0 - 0.4, 0.0, 1.0));
	vec3 look = color;
	vec3 light = vec3(0.0);
	float gloss = 0.1;
	if (part.y > 0.01) {
		// A dark skin drifts on all that is still liquid.
		float skin = smoothstep(0.50, 0.60, fine);
		light = color * part.y * (1.6 + 0.4 * sin(TIME * 1.7 + local.x)) * mix(1.15, 0.45, skin);
	} else {
		// Enamel blistered and came off. Below it, and where the fire came out, all is black.
		float left = smoothstep(0.34 - soft, 0.34 + soft, both);
		vec3 bare = mix(vec3(0.015, 0.0125, 0.012), vec3(0.036, 0.031, 0.029), fine);
		vec3 enamel = mix(bare, color * mix(0.45, 1.08, smoothstep(0.34, 0.50, both)), left);
		vec3 metal = color * (0.50 + 0.85 * worn);
		metal = mix(metal, bare, smoothstep(0.36, 0.26, both) * 0.85);
		look = mix(metal, enamel, part.x);
		// Ash lies on what looks up.
		float flat_ = smoothstep(0.55, 0.95, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		look = mix(look, vec3(0.085, 0.077, 0.073), flat_ * smoothstep(0.30, 0.85, worn * 0.75 + fine * 0.25) * 0.50);
		// In the deepest places it never went out.
		light = EMBER * smoothstep(0.155, 0.085, both) * (0.55 + 0.20 * sin(TIME * 0.9 + local.x * 0.6)) * sight;
		gloss = mix(0.28, 0.12, part.x);
	}
	look *= mix(vec3(0.52, 0.55, 0.66), vec3(1.0), sight);
	// Little light gets to its foot.
	look *= mix(0.55, 1.0, smoothstep(0.0, 1.6, above));
	ALBEDO = look;
	EMISSION = light + look * fire;
	ROUGHNESS = 0.86;
	SPECULAR = gloss;
}
