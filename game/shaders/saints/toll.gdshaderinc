// TOLL: a siege bell on four pillars. The bell has burnt black in places, and verdigris runs from
// it over all of her iron. The walls that saw the furnace are still hot.
//
// Own paints: 12 the great bell, 16 the inside of a wall that the furnace has heated
#include "res://game/shaders/saints/base.gdshaderinc"

/// Light of her coals and slag, deeper than `f_fire`.
const vec3 COALS = vec3(1.0, 0.56, 0.13);
/// The middle of the mouth of the bell and its height, in the space of the model: from `HINGE`,
/// `TURN`, `HANGS` and `HIGH` in `tools/saints/toll.gd`, times `Rig.SAINT`.
const vec3 MOUTH = vec3(0.642, 4.430, -0.897);
const float HIGH = 3.144;
/// `TURN` in the same file: around x and around z, in degrees.
const vec2 TURN = vec2(21.0, 9.0);
/// Verdigris that the rain washed down over her iron.
const vec3 STAIN = vec3(0.030, 0.092, 0.072);
/// Where the rain has washed, pale and green.
const vec3 WASH = vec3(0.085, 0.175, 0.145);

void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal) {
	base_paint(paint, base, light, metal);
	if (paint == 12) {
		base = f_main;
		metal = f_shine.x;
	} else if (paint == 13) {
		base = vec3(0.034, 0.050, 0.046);
		metal = 0.1;
	} else if (paint == 16) {
		base = vec3(0.02);
		light = vec3(1.0);
		metal = 0.0;
	} else if (paint == 5) {
		light = COALS * vec3(1.0, 0.72, 0.45) * dot(light, vec3(0.5)) * 0.26;
	} else if (paint == 2 || paint == 9) {
		light = COALS * 1.9;
	}
}

/// Long streaks that run down.
float streaks(vec3 at) {
	float wide = f_noise(vec3(at.x * 2.6, at.y * 0.26, at.z * 2.6));
	float thin = f_noise(vec3(at.x * 8.5, at.y * 0.50, at.z * 8.5));
	float hair = f_noise(vec3(at.x * 24.0, at.y * 1.1, at.z * 24.0));
	return wide * 0.34 + thin * 0.34 + hair * 0.24 + 0.04;
}

/// Where a point is on the bell: share of the height, and the angle around it.
vec2 on_bell(vec3 at) {
	vec2 a = radians(TURN);
	vec3 up = vec3(-sin(a.y) * cos(a.x), cos(a.y) * cos(a.x), sin(a.x));
	vec3 from = at - MOUTH;
	float y = dot(from, up);
	from -= up * y;
	return vec2(y / HIGH, atan(from.z, from.x));
}

/// How much the clapper has worn the lip. It strikes in front and behind.
float struck(vec2 where) {
	float side = pow(abs(cos(where.y)), 6.0);
	float bright = (1.0 - smoothstep(0.035, 0.075, abs(where.x - 0.07))) * (0.30 + 0.70 * side);
	return bright + 0.45 * side * (1.0 - smoothstep(0.05, 0.14, abs(where.x - 0.07)));
}

void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough) {
	base_finish(paint, at, color, light, metal, rough);
	int kind = int(paint + 0.5);
	if (kind == 3 || kind == 6 || kind == 7) {
		// Iron, cast in layers and stained from above.
		float layer = f_noise(vec3(at.x * 1.5, at.y * 9.0, at.z * 1.5));
		color *= (0.60 + 0.34 * layer) * 0.95;
		float stain = smoothstep(0.50, 0.66, streaks(at * 1.15 + 7.0)) * smoothstep(0.6, 3.0, at.y) * 0.60;
		color = mix(color, STAIN, stain);
		if (kind == 7) {
			float hot = max(light.r, max(light.g, light.b));
			light = COALS * vec3(1.0, 0.75, 0.45) * hot * smoothstep(0.22, 0.50, hot) * smoothstep(0.50, 0.75, f_noise(at * 1.3 + 2.0));
		}
		metal *= 1.0 - stain;
		rough = min(rough + 0.1, 1.0);
	} else if (kind == 5) {
		// Coals, not a lamp.
		light *= 0.25 + 1.5 * smoothstep(0.35, 0.75, f_noise(at * 5.5 + vec3(0.0, TIME * 0.15, 0.0)));
	} else if (kind == 12 || kind == 1) {
		// The bell and her other bronze: soot, verdigris and what the rain washed pale.
		float crust = f_noise(at * 6.0) * 0.6 + f_noise(at * 17.0) * 0.4;
		float run = streaks(at);
		vec3 soot = vec3(0.020, 0.021, 0.022) * (0.6 + crust);
		float green = smoothstep(0.36, 0.52, run + 0.10 * (crust - 0.5));
		float wash = smoothstep(0.54, 0.66, streaks(at * 1.1 + 11.0));
		float bare = 0.0;
		float heat = 0.0;
		if (kind == 12) {
			vec2 where = on_bell(at);
			bare = clamp(struck(where), 0.0, 1.0) * 0.8 * smoothstep(0.35, 0.60, crust);
			// It has soaked up heat along the tear, `TEAR` in `tools/saints/toll.gd`.
			float away = abs(where.y - 0.20) - mix(0.58, 0.24, clamp(where.x / 0.85, 0.0, 1.0));
			heat = (1.0 - smoothstep(0.0, 0.30, away)) * (1.0 - smoothstep(0.80, 0.95, where.x));
			green *= smoothstep(0.35, 0.80, where.x) * 0.9 + 0.1;
		}
		color = mix(soot, f_main * (0.8 + crust * 1.4), green);
		color = mix(color, WASH * (0.5 + crust), wash * 0.45);
		color = mix(color, f_second, bare);
		// Every plate is a little different, and soot gathers at her feet.
		float face = 0.86 + 0.28 * f_hash(floor(normal * 9.0 + 0.5));
		color *= (1.0 - 0.6 * heat) * face * mix(0.62, 1.05, smoothstep(0.0, 3.0, at.y));
		light += COALS * vec3(1.0, 0.55, 0.25) * heat * heat * (0.10 + 0.55 * smoothstep(0.52, 0.72, f_noise(at * vec3(5.0, 3.0, 5.0))));
		metal = 0.25 * bare;
		rough = 0.85 - 0.3 * bare;
	} else if (kind == 13) {
		float crust = f_noise(at * 6.0) * 0.6 + f_noise(at * 17.0) * 0.4;
		color = mix(color * (0.45 + crust), vec3(0.022), smoothstep(0.50, 0.70, f_noise(at * 3.0)) * 0.8);
		rough = 0.9;
	} else if (kind == 4) {
		color = mix(vec3(0.022), color, smoothstep(0.45, 0.60, f_noise(at * 4.0) * 0.6 + f_noise(at * 14.0) * 0.4));
	} else if (kind == 16) {
		// Slag floats on what is still liquid.
		float slag = f_noise(at * 3.2 + vec3(0.0, TIME * 0.10, 0.0)) * 0.65 + f_noise(at * 9.0) * 0.35;
		float hot = 1.0 - smoothstep(0.36, 0.55, slag);
		light = COALS * mix(vec3(0.16, 0.06, 0.02), vec3(1.9, 1.55, 1.2), hot);
		color = vec3(0.02);
		rough = 0.9;
	}
}
