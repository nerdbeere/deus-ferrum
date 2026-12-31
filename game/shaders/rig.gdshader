shader_type spatial;
// Saints and buildings: units with joints. `Rig` in game/units/rig.gd fills the uniforms,
// one material for each kind. The instance data is that of `unit.gdshader`.
//
// UV:  bone, or 100 + 3 * leg + segment (thigh, shin, foot); paint, see paint.gdshaderinc
// UV2: how far cloth is from where it hangs, 0 for all else;
//      from which level of a building on this part exists

#include "land.gdshaderinc"
#include "paint.gdshaderinc"

const int BONES = 32;
const int LEGS = 8;

uniform float alpha = 1.0;
uniform vec3 team_colors[3] : source_color;

/// Pivot, and the bone that carries it. Bone 1 is the body.
uniform vec4 bone_pivot[BONES];
/// Axis, and how fast it turns all the time.
uniform vec4 bone_axis[BONES];
/// How far it turns for each ability; and for an attack, for the charge, at rest, walking.
uniform vec4 bone_cast[BONES];
uniform vec4 bone_turn[BONES];
/// Direction in which it slides, and how fast it moves at rest.
uniform vec4 bone_way[BONES];
/// How far it slides for each ability; and for an attack, for the charge, at rest. The last
/// one is 1 if it turns with the weapon.
uniform vec4 bone_push[BONES];
uniform vec4 bone_slide[BONES];

/// Joints of the legs. The hip has its place in the walk cycle.
uniform vec4 leg_hip[LEGS];
uniform vec4 leg_knee[LEGS];
uniform vec4 leg_foot[LEGS];
/// Half a step, share of the time on the ground, height of a step, and how much the body
/// bobs.
uniform vec4 gait = vec4(1.1, 0.6, 0.5, 0.1);
/// Hovers this high up and down.
uniform float hover = 0.0;

varying flat vec3 albedo;
varying flat vec3 glow;
varying flat float shine;
varying flat float paint;
varying flat float cloaked;
varying flat vec3 tint;
varying vec3 local;

struct Pose {
	vec4 cast;
	float attack;
	float charge;
	float walk;
	float phase;
	float aim;
	float clock;
};

mat3 turning(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(
			t * axis.x + vec3(c, axis.z * s, -axis.y * s),
			t * axis.y + vec3(-axis.z * s, c, axis.x * s),
			t * axis.z + vec3(axis.y * s, -axis.x * s, c));
}

/// The shortest turn from one direction to another.
mat3 between(vec3 from, vec3 to) {
	vec3 axis = cross(from, to);
	float s = length(axis);
	return s < 1e-4 ? mat3(1.0) : turning(axis / s, atan(s, dot(from, to)));
}

void move_bones(inout vec3 v, inout vec3 n, int bone, Pose pose) {
	for (int k = 0; k < 5 && bone > 0; k++) {
		vec3 pivot = bone_pivot[bone].xyz;
		vec4 turn = bone_turn[bone];
		vec4 slide = bone_slide[bone];
		float idle = sin(pose.clock * bone_way[bone].w + float(bone) * 1.7);
		float angle = dot(bone_cast[bone], pose.cast) + turn.x * pose.attack + turn.y * pose.charge
				+ turn.z * idle + turn.w * sin(pose.phase) * pose.walk + bone_axis[bone].w * pose.clock;
		mat3 r = turning(bone_axis[bone].xyz, angle);
		if (slide.w > 0.5) {
			r = turning(vec3(0.0, 1.0, 0.0), -pose.aim) * r;
		}
		float way = dot(bone_push[bone], pose.cast) + slide.x * pose.attack + slide.y * pose.charge + slide.z * idle;
		v = r * (v - pivot) + pivot + bone_way[bone].xyz * way;
		n = r * n;
		if (bone == 1) {
			// Two bobs for each full step, a roll from side to side, and a lean into the walk.
			float bob = gait.w * pose.walk;
			v.y -= bob * (0.5 + 0.5 * cos(pose.phase * 2.0));
			v.z += sin(pose.phase) * bob * 0.6;
			v.y += hover * sin(pose.clock * 1.3);
		}
		bone = int(bone_pivot[bone].w);
	}
}

/// Feet stay where they are while the body passes over them; the knees follow.
void move_leg(inout vec3 v, inout vec3 n, int leg, int segment, Pose pose) {
	vec3 hip = leg_hip[leg].xyz;
	vec3 knee = leg_knee[leg].xyz;
	vec3 foot = leg_foot[leg].xyz;
	float duty = gait.y;
	float cycle = fract(pose.phase / TAU + leg_hip[leg].w);
	float span = 4.0 * gait.x * duty * pose.walk;
	vec3 step_ = vec3(0.0);
	float air = 0.0;
	if (cycle < duty) {
		step_.x = span * (0.5 - cycle / duty);
	} else {
		float s = (cycle - duty) / (1.0 - duty);
		air = sin(s * PI) * pose.walk;
		step_.x = span * (smoothstep(0.0, 1.0, s) - 0.5);
		step_.y = gait.z * air;
	}
	vec3 new_foot = foot + step_;
	vec3 new_hip = hip;
	vec3 unused = vec3(0.0);
	move_bones(new_hip, unused, 1, pose);
	float upper = distance(hip, knee);
	float lower = distance(knee, foot);
	vec3 way = new_foot - new_hip;
	float far = clamp(length(way), abs(upper - lower) + 0.01, (upper + lower) * 0.999);
	vec3 line = normalize(way);
	float along = (upper * upper - lower * lower + far * far) / (2.0 * far);
	// The knee bends to the side where it was built.
	vec3 rest = normalize(foot - hip);
	vec3 pole = (knee - hip) - rest * dot(knee - hip, rest);
	pole -= line * dot(pole, line);
	vec3 new_knee = new_hip + line * along + normalize(pole + vec3(1e-4, 0.0, 0.0)) * sqrt(max(upper * upper - along * along, 0.0));
	if (segment == 0) {
		mat3 r = between(normalize(knee - hip), normalize(new_knee - new_hip));
		v = new_hip + r * (v - hip);
		n = r * n;
	} else if (segment == 1) {
		mat3 r = between(normalize(foot - knee), normalize(new_foot - new_knee));
		v = new_knee + r * (v - knee);
		n = r * n;
	} else {
		mat3 r = turning(vec3(0.0, 0.0, 1.0), -0.45 * air);
		v = new_foot + r * (v - foot);
		n = r * n;
	}
}

/// How far the gesture of an ability is after so many seconds: fast there, slowly back.
float gesture(float seconds) {
	return smoothstep(0.0, 0.09, seconds) * (1.0 - smoothstep(0.38, 0.98, seconds));
}

void vertex() {
	float remaining = 1.0 - alpha;
	int packed = int(COLOR.r + 0.5);
	// Own, enemy or ally.
	int team = (packed & 1) + ((packed >> 23) & 1) * 2;
	float flash = float((packed >> 1) & 15) / 15.0;
	float size = float((packed >> 5) & 15) / 15.0;
	float heat = float((packed >> 14) & 31) / 31.0;
	float condition = floor(COLOR.g / 2000.0);
	float rest = COLOR.g - condition * 2000.0;
	float action = floor(rest / 8.0);
	cloaked = condition == 1.0 ? 1.0 : 0.0;
	tint = vec3(0.0);
	if (condition == 2.0) {
		tint = vec3(0.34, 0.26, 0.1);
	} else if (condition == 3.0) {
		tint = vec3(0.45, 0.05, 0.02);
	} else if (condition == 4.0) {
		tint = vec3(0.05, 0.16, 0.4);
	}

	Pose pose;
	pose.cast = vec4(0.0);
	if (action > 0.5) {
		int slot = int(action) / 32;
		pose.cast[slot] = gesture((mod(action, 32.0) - remaining) / 30.0);
	}
	// First it winds up, against the direction of the recoil. That says that an attack is coming.
	int strike = (packed >> 19) & 15;
	if (strike > 5) {
		float recoil = min(float(strike - 6) / 9.0 + remaining * 0.13, 1.0);
		pose.attack = recoil * recoil * 1.8;
	} else {
		pose.attack = -1.3 * smoothstep(0.0, 5.0, float(strike));
	}
	pose.charge = heat;
	pose.walk = float((packed >> 9) & 31) / 31.0;
	pose.phase = rest - action * 8.0 - length(INSTANCE_CUSTOM.xz) * remaining * PI / (2.0 * gait.x);
	pose.aim = COLOR.b + COLOR.a * remaining;
	pose.clock = TIME + fract(MODEL_MATRIX[3].x * 0.013) * 0.0 + float(INSTANCE_ID) * 1.37;

	local = VERTEX;
	int part = int(UV.x + 0.5);
	if (UV2.y > 0.001 && heat < UV2.y - 0.02) {
		// Not built yet.
		VERTEX = vec3(0.0, -2.0, 0.0);
	} else if (part >= 100) {
		move_leg(VERTEX, NORMAL, (part - 100) / 3, (part - 100) % 3, pose);
	} else {
		if (UV2.x > 0.0) {
			// Cloth and hair lag behind and never hang still.
			float w = UV2.x * UV2.x;
			float wave = sin(pose.clock * 2.3 - UV2.x * 3.0 + VERTEX.z * 1.3);
			VERTEX.x -= w * (0.10 + 0.55 * pose.walk) + w * wave * (0.06 + 0.10 * pose.walk);
			VERTEX.y += w * 0.22 * pose.walk;
			VERTEX.z += w * 0.07 * sin(pose.clock * 1.7 + UV2.x * 2.0);
		}
		move_bones(VERTEX, NORMAL, part, pose);
	}

	float turn = INSTANCE_CUSTOM.w * remaining;
	mat3 body = turning(vec3(0.0, 1.0, 0.0), -turn);
	VERTEX = body * VERTEX * smoothstep(0.0, 1.0, size) + INSTANCE_CUSTOM.xyz * remaining;
	NORMAL = body * NORMAL;

	paint = floor(UV.y + 0.5);
	vec3 base;
	vec3 light;
	float metal;
	get_paint(int(paint), team_colors[team], heat, flash, local.y, base, light, metal);
	albedo = base;
	shine = metal;
	// The melt lights up whoever stands at its shore, mostly from below.
	vec2 at = MODEL_MATRIX[3].xz;
	glow = light + (base * 1.6 + 0.02) * MELT_LIGHT * land_at(at).a * melt_flicker(at) * (1.2 - 0.6 * NORMAL.y);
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
	vec3 color = albedo;
	vec3 light = glow;
	finish_paint(paint, local, color, light);
	// Soot gathers at the foot, and the edge against the ground catches a little light.
	color *= mix(0.62, 1.05, smoothstep(0.0, 3.0, local.y));
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	light += vec3(0.045, 0.040, 0.050) * rim * rim * rim;
	ALBEDO = color;
	EMISSION = light + vec3(0.25, 0.5, 0.75) * cloaked + tint * (0.12 + 0.8 * rim * rim);
	METALLIC = shine;
	ROUGHNESS = 0.7 - shine * 0.5;
}
