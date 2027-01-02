shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
// Short bursts of light that face the camera.
//
// COLOR:           kind (0 muzzle, 1 sparks of a hit, 2 glow of an explosion; from 3 on, the hit
//                  of each saint, and from 19 on, the barrel of each), seed, team,
//                  duration of the effect
// INSTANCE_CUSTOM: age in w

#include "spells/colors.gdshaderinc"

const float TICK = 1.0 / 30.0;
const float SAINTS = 3.0;
const float BARRELS = 19.0;

uniform float alpha = 1.0;
uniform vec3 team_colors[13] : source_color;

varying flat float kind;
varying flat float seed;
varying flat float age;
varying flat vec3 tint;

void vertex() {
	kind = COLOR.r;
	seed = COLOR.g;
	float lasts = kind < 0.5 ? 0.10 : (kind < 1.5 ? 0.16 : (kind < 2.5 ? 0.30 : (kind < BARRELS - 0.5 ? 0.17 : 0.12)));
	age = clamp((INSTANCE_CUSTOM.w + alpha * TICK) / lasts, 0.0, 1.0);
	tint = team_colors[int(COLOR.b + 0.5)];
	float size = length(MODEL_MATRIX[0].xyz) * (age < 1.0 ? 0.65 + 0.35 * sqrt(age) : 0.0);
	vec3 at = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	// In front of the unit that shoots or is hit.
	at += normalize(-at) * 0.45;
	POSITION = PROJECTION_MATRIX * vec4(at + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float left = 1.0 - age;
	float soft = max(1.0 - r, 0.0);
	vec3 light;
	if (kind > SAINTS - 0.5) {
		// A star with a white heart. It is the brightest thing in the picture for a moment, so
		// that one sees each attack.
		bool is_hit = kind < BARRELS - 0.5;
		int saint = int(kind + 0.5) - int(is_hit ? SAINTS : BARRELS);
		float angle = atan(p.y, p.x) + seed * TAU;
		float points = saint == PARAGON || saint == SHRIKE ? 2.0 : (saint == TEMPEST ? 3.5 : 2.5);
		float ray = pow(abs(cos(angle * points)), saint == TEMPEST ? 9.0 : 5.0);
		float reach = mix(0.42, 1.0, ray) * (0.75 + 0.25 * age);
		float star = smoothstep(reach, reach * 0.12, r);
		float ring = is_hit ? smoothstep(0.12, 0.0, abs(r - age * 0.95)) * 0.7 : 0.0;
		light = GLOW[saint] * (star * star * 1.9 + soft * soft * 0.5 + ring) + (FLASH[saint] + 0.9) * smoothstep(0.42, 0.05, r) * 1.6 * left;
	} else if (kind > 1.5) {
		light = vec3(0.80, 0.26, 0.05) * soft * soft;
	} else if (kind < 0.5) {
		float angle = atan(p.y, p.x) + seed * TAU;
		// Uneven tongues of fire.
		float star = 0.40 + 0.60 * pow(abs(cos(angle * 2.5)), 6.0) * (0.7 + 0.3 * sin(angle * 3.0));
		float fire = smoothstep(star, star * 0.35, r);
		light = mix(vec3(2.2, 0.75, 0.12), vec3(3.2, 2.5, 1.5), fire * smoothstep(0.5, 0.0, r)) * fire;
		light += tint * soft * soft * 0.6;
	} else {
		float angle = atan(p.y, p.x) + seed * TAU;
		float rays = pow(abs(sin(angle * 3.5 + sin(angle * 2.0))), 14.0);
		light = vec3(2.6, 1.5, 0.6) * (rays * smoothstep(0.35 + 0.65 * age, 0.1, r) + soft * soft * soft * 1.2);
	}
	ALBEDO = light * left * left;
}
