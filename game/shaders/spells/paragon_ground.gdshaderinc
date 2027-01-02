// Paragon: the gilding hall. The ground is broken enamel, and gold runs in its cracks like the
// repair of a broken bowl. Light from below is pale gold, never fire.

const vec3 PARAGON_LIGHT = vec3(1.9, 1.30, 0.50);

/// Only some of the cracks are filled, so that it is a repair and not a net. `share` from 0 to 1.
float paragon_some(Ground g, float share) {
	float lot = g.wide + (g.fine - 0.5) * 0.35;
	return smoothstep(0.70 - 0.30 * share, 0.75 - 0.30 * share, lot);
}

/// Gold that lies in a crack: dull, with a slow glint that walks over it.
vec3 paragon_gilt(Ground g, float heat) {
	float glint = smoothstep(0.80, 1.0, sin((g.at.x + g.at.y) * 1.3 + g.wide * 14.0 - TIME * 2.2));
	vec3 dull = METAL[PARAGON] * (0.65 + 0.9 * g.fine);
	return mix(dull, GLOW[PARAGON], clamp(heat + 0.5 * glint, 0.0, 1.0));
}

/// Flakes of ivory enamel that broke off and lie about.
vec4 paragon_flakes(vec4 below, Ground g, float strength) {
	float flake = smoothstep(0.76, 0.79, g.piece) * smoothstep(0.10, 0.16, g.shard) * smoothstep(0.3, 0.45, g.seam);
	return over(below, BODY[PARAGON] * (0.45 + 0.75 * g.fine), flake * strength);
}

/// The banner: a calm place with mended ground. The gold at the rim goes black from the far side to
/// the near side, and when both ends meet, the banner is gone.
vec4 paragon_field(Ground g) {
	float grown = g.radius * min(g.t * 30.0, 1.05);
	float there = 1.0 - smoothstep(grown - 0.6, grown, g.away);
	vec4 color = vec4(SOOT, (0.20 + 0.18 * g.edge) * there);
	// Wide seams only, so that units stay clear.
	float inlay = (1.0 - smoothstep(0.05, 0.10 + 0.09 * g.fine, g.seam)) * there * burnt(g, g.radius) * paragon_some(g, 0.45);
	color = over(color, paragon_gilt(g, 0.5 * exp(-g.t * 30.0)), inlay * 0.88);
	float roots = cracked(g, 0.45) * (1.0 - smoothstep(0.15, 0.6, g.edge + (g.wide - 0.5)));
	color = over(color, paragon_gilt(g, 0.25), roots);
	color = paragon_flakes(color, g, 0.55 * there * (1.0 - smoothstep(0.35, 0.7, g.edge)));

	// The band of the time: broken plates of enamel set in gold.
	float inward = (1.0 - g.edge) * g.radius;
	float band = smoothstep(0.34, 0.40, inward) * (1.0 - smoothstep(0.78 + 0.35 * g.wide, 0.86 + 0.35 * g.wide, inward)) * there;
	float joint = smoothstep(0.02, 0.06, g.shard);
	// 0 at the far side, 1 at the near side.
	float turn = acos(clamp(-g.p.y / max(g.away, 0.01), -1.0, 1.0)) / PI;
	float kept = step(g.t + (g.piece - 0.5) * 0.02, turn);
	vec3 plate = mix(METAL[PARAGON] * 1.5, BODY[PARAGON] * 1.8, step(0.55, g.piece));
	plate = mix(plate, GLOW[PARAGON] * 0.8, 1.0 - joint);
	color = over(color, mix(SOOT * 1.5, plate, kept), band * mix(0.75, joint * 0.25 + 0.72, kept));
	// Where it goes black now, it glows.
	float now_ = (1.0 - smoothstep(0.0, 0.035, abs(turn - g.t))) * band;
	color = over(color, PARAGON_LIGHT, now_);
	return with_border(color, g, 1.0);
}

/// Before the miracle: light rises in the cracks, from the rim to the middle. The dark in the middle
/// is the time that is left.
vec4 paragon_gather(Ground g) {
	float dark = (1.0 - g.t) * g.radius * 1.05;
	float lit = smoothstep(dark - 0.5, dark + 0.9, g.away + (g.wide - 0.5) * 1.8);
	vec4 color = vec4(SOOT, 0.30 + 0.25 * g.t);
	float some = paragon_some(g, 0.1 + 0.35 * g.t);
	float below = exp(-g.seam * 2.6) * lit * g.t * some;
	color = over(color, GLOW[PARAGON] * 0.45, below * 0.6);
	float crack = cracked(g, lit * (0.1 + 0.4 * g.t)) * lit * some;
	color = over(color, mix(GLOW[PARAGON] * 0.8, PARAGON_LIGHT, g.t * g.t), crack);
	return with_border(color, g, 1.0);
}

vec4 paragon_zone(int which, Ground g) {
	if (which == 12) {
		return paragon_field(g);
	}
	return paragon_gather(g);
}

vec4 paragon_wave(int motion, Ground g) {
	float front = wave_front(g.t) * g.radius;
	float behind = front - g.away + (g.wide - 0.5) * 1.2;
	float passed = smoothstep(0.0, 0.25, behind);
	float fade = 1.0 - smoothstep(0.35, 1.0, g.t);
	float crest = passed * smoothstep(2.2, 0.0, behind);
	if (motion == BLESS) {
		// Only gold that runs outward through the cracks.
		float soft = burnt(g, g.radius) * fade;
		float crack = cracked(g, 0.15 + 0.2 * crest) * passed * soft * paragon_some(g, 0.4);
		return vec4(mix(paragon_gilt(g, 0.2), GLOW[PARAGON], crest), crack * (0.6 + 0.35 * crest));
	}
	if (motion == WALL) {
		// The stun: the enamel of the ground bursts, and the gold under it flares.
		vec4 color = vec4(SOOT, passed * 0.55 * fade);
		color = paragon_flakes(color, g, passed * fade);
		float open = 0.75 - 0.45 * g.t;
		color = over(color, mix(paragon_gilt(g, 1.0 - g.t * 2.0), PARAGON_LIGHT, crest), cracked(g, open) * passed * fade * paragon_some(g, 0.65));
		color = over(color, FLASH[PARAGON], (1.0 - smoothstep(0.0, 0.12, g.t)) * (1.0 - g.edge) * 0.6);
		return with_border(color, g, fade * passed);
	}
	// The miracle: light breaks out of the ground.
	float burst = 1.0 - smoothstep(0.05, 0.75, g.t);
	vec4 color = vec4(SOOT, passed * 0.45 * fade);
	float some = paragon_some(g, 0.2 + 0.45 * burst);
	float spill = exp(-g.seam * 2.0) * passed * burst * some;
	color = over(color, GLOW[PARAGON] * 0.85, spill * 0.6);
	float crack = cracked(g, (0.2 + 0.8 * burst) * (1.1 - 0.7 * g.edge)) * passed * fade * some;
	color = over(color, mix(paragon_gilt(g, 0.35), mix(GLOW[PARAGON], PARAGON_LIGHT, burst * burst), max(burst, crest)), crack);
	// A short flash, only in the middle: the area is so large that it would hide everything.
	color = over(color, GLOW[PARAGON], (1.0 - smoothstep(0.0, 0.10, g.t)) * (1.0 - smoothstep(0.0, 0.45, g.edge)) * 0.6);
	return with_border(color, g, fade * passed);
}

/// What stays: the ground is mended with gold, and it goes dull.
vec4 paragon_mark(Ground g) {
	float fade = 1.0 - smoothstep(0.55, 1.0, g.t);
	float burn = burnt(g, g.radius * 0.8);
	vec4 color = vec4(SOOT, burn * 0.35);
	color = paragon_flakes(color, g, burn * 0.6);
	color = over(color, paragon_gilt(g, 0.4 * (1.0 - smoothstep(0.0, 0.3, g.t))), cracked(g, 0.22) * burn * paragon_some(g, 0.45));
	color.a *= fade;
	return color;
}
