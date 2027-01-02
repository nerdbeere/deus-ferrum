// Units with joints: saints, giants and buildings. `Rig` in game/units/rig.gd fills the uniforms, one
// material for each kind. The instance data is that of `unit.gdshader`.
//
// `rig.gdshader` is for giants and buildings. Each saint has an own surface in `saints/`, which
// defines SAINT and these two functions before it includes this file:
//   void look_paint(int paint, vec3 at, vec3 normal, inout vec3 base, inout vec3 light, inout float metal)
//     for each vertex, in the space of the model before it moves. `base` is the color, `light`
//     what shines. Flat in each face. Paints from 14 on belong to the saint.
//   void look_finish(float paint, vec3 at, vec3 normal, float rim, inout vec3 color, inout vec3 light, inout float metal, inout float rough)
//     for each pixel, in the same space. `rim` is 0 where a face looks at the camera, 1 at edges.
// With PLATES, the mesh says in CUSTOM0 where a corner is on its plate, and `plate_at` has it.
//
// UV:  bone, or 100 + 3 * leg + segment (thigh, shin, foot); paint, see paint.gdshaderinc
// UV2: how far cloth is from where it hangs, 0 for all else;
//      from which level of a building on this part exists

#include "land.gdshaderinc"
#include "paint.gdshaderinc"

const int BONES = 32;
const int LEGS = 8;

uniform float alpha = 1.0;
#ifndef SAINT
uniform vec3 team_colors[13] : source_color;
#endif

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
/// How much later than the body it moves in seconds, and how loose it is: that much further it
/// swings after a blow. How far it turns with each foot that lands, and how far it swings when
/// a walk starts or ends.
uniform vec4 bone_feel[BONES];

/// Joints of the legs. The hip has its place in the walk cycle, the knee how high the leg is
/// raised for an ability, the foot for which one.
uniform vec4 leg_hip[LEGS];
uniform vec4 leg_knee[LEGS];
uniform vec4 leg_foot[LEGS];
/// Half a step, share of the time on the ground, height of a step, and how much the body
/// bobs.
uniform vec4 gait = vec4(1.1, 0.6, 0.5, 0.1);
/// How far it moves over the foot that carries it, how far it rolls to that side, how far it
/// leans into a walk, and how far it shifts its weight at rest.
uniform vec4 weight = vec4(0.0);
/// Its gestures: seconds until the blow lands, how far it winds up before, how far it swings
/// beyond, and seconds until it goes back. Who never winds up has zeros.
uniform vec4 temper = vec4(0.0);
/// Hovers this high up and down.
uniform float hover = 0.0;

// Films need more than the game: a clock that they set themselves (below 0: the usual time), how
// far the charge is beyond its coarse steps, and the slowest speed that fits into the film. All
// other speeds become whole multiples of it, so that a film ends as it began.
uniform float film_clock = -1.0;
uniform float film_charge = 0.0;
uniform float film_speed = 0.0;

varying flat vec3 albedo;
varying flat vec3 glow;
varying flat float shine;
varying flat float paint;
varying flat float cloaked;
varying flat vec3 tint;
varying vec3 local;
#ifdef SAINT
varying flat vec3 model_normal;
#endif

struct Pose {
	/// Which ability, and the seconds since then; negative without one.
	int slot;
	float cast;
	/// How far it has wound up for an attack, and the seconds since the last one.
	float windup;
	float shot;
	float charge;
	float walk;
	/// 1 in the middle of the change from standing to walking and back.
	float brace;
	/// Swings back and then forward when a walk starts, and the other way when it ends.
	float swing;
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

/// 1 just after a foot has landed, 0 in the middle of a step. It falls fast and rises slowly.
float footfall(float phase) {
	float t = phase * 2.0 - 0.8;
	return 0.5 + 0.5 * cos(t + 0.5 * cos(t));
}

/// How far the gesture of an ability is: against its direction first, then all of it with one
/// blow, and slowly back. Late and loose parts follow, and swing beyond.
float fitting(float speed) {
	return film_speed > 0.0 ? sign(speed) * max(round(abs(speed) / film_speed), 1.0) * film_speed : speed;
}

float gesture(float seconds, float late, float loose) {
	float t = seconds - late;
	float u = clamp(t / temper.x, 0.0, 1.0);
	float there = u * u * ((temper.y + 1.0) * u - temper.y);
	float after = max(t - temper.x, 0.0);
	float swing = (temper.z + loose) * exp(-8.0 * after) * sin(21.0 * after);
	float b = clamp((t - temper.w) / (0.84 - temper.w), 0.0, 1.0);
	float back = b * b * (3.0 - 2.0 * b + 25.0 * (temper.z + loose) * b * (1.0 - b) * (1.0 - b));
	// After a second, the instance data does not know of it any more.
	return (there * (1.0 - back) + swing) * (1.0 - smoothstep(0.88, 0.99, seconds));
}

/// How far an attack throws it back. First it winds up, against the direction of the recoil.
/// That says that an attack is coming.
float recoil(Pose pose, float late, float loose) {
	float before = -1.3 * pose.windup;
	if (pose.shot < 0.0) {
		return before;
	}
	float delay = late * 0.5;
	float t = max(pose.shot - delay, 0.0);
	float left = max(1.0 - t / (0.25 - delay), 0.0);
	return mix(before, 1.8 * left * left * cos(loose * 22.0 * t), smoothstep(0.0, 0.034, t));
}

/// The weight goes over the foot that carries it, and at rest slowly from one to the other.
void move_weight(inout vec3 v, inout vec3 n, vec3 pivot, Pose pose) {
	float side = -cos(pose.phase - PI * gait.y) * pose.walk;
	float slow = sin(pose.clock * fitting(0.6));
	float rest = weight.w * slow * (1.5 - 0.5 * slow * slow) * (1.0 - pose.walk);
	// Small enough to do without sines.
	vec3 tilt = vec3(side * weight.y + rest * 0.3, 0.0, -weight.z * (pose.walk + 0.8 * pose.brace));
	v += cross(tilt, v - pivot);
	n += cross(tilt, n);
	v.z += side * weight.x + rest;
	v.y -= gait.w * (pose.walk * (0.6 + footfall(pose.phase)) + 0.5 * pose.brace);
	v += hover * sin(pose.clock * vec3(fitting(0.83), fitting(1.3), fitting(1.07))) * vec3(0.6, 1.0, 0.8);
}

void move_bones(inout vec3 v, inout vec3 n, int bone, Pose pose) {
	for (int k = 0; k < 5 && bone > 0; k++) {
		vec3 pivot = bone_pivot[bone].xyz;
		vec4 turn = bone_turn[bone];
		vec4 slide = bone_slide[bone];
		vec4 feel = bone_feel[bone];
		float idle = sin(pose.clock * fitting(bone_way[bone].w) + float(bone) * 1.7);
		float thrown = recoil(pose, feel.x, feel.y);
		float angle = turn.x * thrown + turn.y * pose.charge + turn.z * idle + fitting(bone_axis[bone].w) * pose.clock;
		float way = slide.x * thrown + slide.y * pose.charge + slide.z * idle;
		if (pose.cast >= 0.0) {
			float done = gesture(pose.cast, feel.x, feel.y);
			angle += bone_cast[bone][pose.slot] * done;
			way += bone_push[bone][pose.slot] * done;
		}
		if (pose.walk > 0.0) {
			// A tenth of a second is about a fifth of the walk cycle.
			float phase = pose.phase - feel.x * 12.0;
			angle += (turn.w * sin(phase) + feel.z * footfall(phase)) * pose.walk + feel.w * pose.swing;
		}
		mat3 r = turning(bone_axis[bone].xyz, angle);
		if (slide.w > 0.5) {
			r = turning(vec3(0.0, 1.0, 0.0), -pose.aim) * r;
		}
		v = r * (v - pivot) + pivot + bone_way[bone].xyz * way;
		n = r * n;
		if (bone == 1) {
			move_weight(v, n, pivot, pose);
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
	// Longer steps early, so that feet slide less while the walk starts.
	float walk = pose.walk * (2.0 - pose.walk);
	float span = 4.0 * gait.x * duty * walk;
	vec3 step_ = vec3(0.0);
	float air = 0.0;
	float toe = 0.0;
	if (cycle < duty) {
		step_.x = span * (0.5 - cycle / duty);
	} else {
		float s = (cycle - duty) / (1.0 - duty);
		// It leaves the ground and lands as fast as the ground passes by. It rises slowly and
		// falls fast.
		step_.x = span * (s * s * (3.0 - 2.0 * s) - 0.5 - (1.0 - duty) / duty * s * (1.0 - s) * (1.0 - 2.0 * s));
		air = sin(s * (0.6 + 0.4 * s) * PI) * walk;
		toe = air * mix(-0.42, 0.28, s);
	}
	// While it starts or stops, it lifts the foot to its place.
	step_.y = gait.z * air + abs(step_.x) * pose.brace * 0.35;
	if (pose.cast >= 0.0 && pose.slot == int(leg_foot[leg].w)) {
		step_.y += leg_knee[leg].w * sin(clamp(pose.cast / (temper.x * 1.25), 0.0, 1.0) * PI);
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
	// A leg that is too short takes its foot along.
	new_foot = new_hip + line * far;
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
		mat3 r = turning(vec3(0.0, 0.0, 1.0), toe);
		v = new_foot + r * (v - foot);
		n = r * n;
	}
}

void vertex() {
	float remaining = 1.0 - alpha;
	int packed = int(COLOR.r + 0.5);
	// Own, enemy or ally.
	int team = int(COLOR.g / 32000.0);
	float flash = float((packed >> 1) & 15) / 15.0;
	float size = float((packed >> 5) & 15) / 15.0;
	float heat = float((packed >> 14) & 31) / 31.0;
	float walk = COLOR.g - float(team) * 32000.0;
	float condition = floor(walk / 2000.0);
	float rest = walk - condition * 2000.0;
	float action = floor(rest / 8.0);
	cloaked = condition == 1.0 ? 1.0 : 0.0;
	tint = vec3(0.0);
	if (condition == 2.0) {
		tint = vec3(0.34, 0.26, 0.1);
	} else if (condition == 3.0) {
		tint = vec3(0.45, 0.05, 0.02);
	} else if (condition == 4.0) {
		tint = vec3(0.05, 0.16, 0.4);
	} else if (condition == 5.0) {
		tint = vec3(0.08, 0.42, 0.22);
	} else if (condition == 6.0) {
		tint = vec3(0.6, 0.48, 0.1);
	} else if (condition == 7.0) {
		tint = vec3(0.30, 0.48, 0.02);
	}

	Pose pose;
	pose.slot = int(action) / 32;
	pose.cast = action > 0.5 ? (mod(action, 32.0) - remaining) / 30.0 : -1.0;
	int strike = (packed >> 19) & 15;
	bool winds_up = temper.y > 0.0;
	pose.windup = 0.0;
	pose.shot = -1.0;
	if (strike > 5) {
		// The recoil takes a quarter of a second, that is 7.5 ticks.
		pose.windup = winds_up ? 1.0 : 0.0;
		pose.shot = (round(float(15 - strike) / 9.0 * 7.5) + 1.0 - remaining) / 30.0;
	} else if (winds_up) {
		pose.windup = smoothstep(0.0, 5.0, float(strike));
	}
	pose.charge = heat + film_charge;
	float moved = length(INSTANCE_CUSTOM.xz);
	pose.walk = float((packed >> 9) & 31) / 31.0;
	// Each tick it comes 0.3 closer to 1 or 0, see `snapshot.rs`. This is how far it was before.
	float change = (min(moved * 10.0, 1.0) - pose.walk) * 0.43;
	pose.walk = clamp(pose.walk - sign(change) * max(abs(change) - 0.03, 0.0) * remaining, 0.0, 1.0);
	pose.brace = 4.0 * pose.walk * (1.0 - pose.walk);
	pose.swing = pose.brace * (2.0 * pose.walk - 1.0) * 2.6;
	pose.phase = rest - action * 8.0 - moved * remaining * PI / (2.0 * gait.x);
	pose.aim = COLOR.b + COLOR.a * remaining;
	pose.clock = (film_clock < 0.0 ? TIME : film_clock) + float(INSTANCE_ID) * 1.37;

	local = VERTEX;
#ifdef SAINT
	model_normal = NORMAL;
#endif
#ifdef PLATES
	plate_at = CUSTOM0;
#endif
	float beaten = hammered(NORMAL);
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
			float wave = sin(pose.clock * fitting(2.3) - UV2.x * 3.0 + VERTEX.z * 1.3);
			// A blow makes them fly up.
			float blown = pose.cast >= 0.0 ? gesture(pose.cast, 0.1, 0.5) : 0.0;
			VERTEX.x -= w * (0.10 + 0.55 * pose.walk + 0.35 * blown) + w * wave * (0.06 + 0.10 * pose.walk);
			VERTEX.y += w * (0.22 * pose.walk + 0.12 * footfall(pose.phase - 1.2) * pose.walk + 0.15 * abs(blown));
			VERTEX.z += w * 0.07 * sin(pose.clock * fitting(1.7) + UV2.x * 2.0);
		}
		move_bones(VERTEX, NORMAL, part, pose);
		if (UV2.x > 0.0) {
			// Chains and hems that are too long lie on the ground.
			VERTEX.y = max(VERTEX.y, 0.02);
		}
	}

	float turn = INSTANCE_CUSTOM.w * remaining;
	mat3 body = turning(vec3(0.0, 1.0, 0.0), -turn);
	VERTEX = body * VERTEX * smoothstep(0.0, 1.0, size) + INSTANCE_CUSTOM.xyz * remaining;
	NORMAL = body * NORMAL;

	paint = floor(UV.y + 0.5);
	vec3 base;
	vec3 light;
	float metal;
#ifdef SAINT
	// A saint does not show its team. Its health bar does.
	get_paint(int(paint), vec3(1.0), heat, flash, local.y, base, light, metal);
	look_paint(int(paint), local, model_normal, base, light, metal);
#else
	get_paint(int(paint), team_colors[team], heat, flash, local.y, base, light, metal);
#endif
	albedo = base * beaten;
	shine = metal;
	// The melt and the towers light up whoever stands close to them, mostly from below.
	vec2 at = MODEL_MATRIX[3].xz;
	glow = light + (base * 1.6 + 0.02) * fire_light(at) * (1.2 - 0.6 * NORMAL.y);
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
	finish_paint(paint, local, 0, color, light);
#ifndef SAINT
	// They are larger than common engines, so what came off them is larger too.
	wear_paint(paint, local * 0.3, 0, color, light);
#endif
	// Soot gathers at the foot, and the edge against the ground catches a little light.
	color *= mix(0.62, 1.05, smoothstep(0.0, 3.0, local.y));
	float rim = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	float metal = shine;
	float rough = 0.7 - shine * 0.5;
#ifdef SAINT
	look_finish(paint, local, model_normal, rim, color, light, metal, rough);
#endif
	light += vec3(0.045, 0.040, 0.050) * rim * rim * rim;
	ALBEDO = color;
	EMISSION = light + vec3(0.25, 0.5, 0.75) * cloaked + tint * (0.03 + 0.5 * rim * rim * rim);
	METALLIC = metal;
	ROUGHNESS = rough;
}
