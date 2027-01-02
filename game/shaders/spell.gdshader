shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// The pieces of an ability: blocks, dust and a flash. All lengths are in meters.
//
// COLOR:           16 times the motion plus the saint, seed, 1 for an enemy, duration
//                  (0 for an effect without an end)
// INSTANCE_CUSTOM: way back to the previous tick, age in w
// NORMAL:          direction from the middle, on the ground; y is a random number
// UV:              another random number, and block (0), dust (0.5) or flash (1)
// UV2:             number of the piece from 0 to 1, and one more random number

#include "spells/colors.gdshaderinc"
#include "spells/pieces.gdshaderinc"
#include "spells/kiln_pieces.gdshaderinc"
#include "spells/barrow_pieces.gdshaderinc"
#include "spells/shrike_pieces.gdshaderinc"
#include "spells/paragon_pieces.gdshaderinc"
#include "spells/tempest_pieces.gdshaderinc"
#include "spells/toll_pieces.gdshaderinc"
#include "spells/brood_pieces.gdshaderinc"

const float TICK = 1.0 / 30.0;

uniform float alpha = 1.0;
/// The same as for units, see `paint.gdshaderinc`.
uniform sampler3D noise_map : filter_linear, repeat_enable;

varying flat vec3 color;
varying flat vec3 glow;
varying flat float crust;
/// A place on the piece that stays there when the piece moves.
varying vec3 grain;

Piece piece_of(Moment m) {
	switch (m.saint) {
		case KILN: return kiln_piece(m);
		case BARROW: return barrow_piece(m);
		case SHRIKE: return shrike_piece(m);
		case PARAGON: return paragon_piece(m);
		case TEMPEST: return tempest_piece(m);
		case TOLL: return toll_piece(m);
		case BROOD: return brood_piece(m);
	}
	return common_piece(m);
}

void vertex() {
	int code = int(COLOR.r + 0.5);
	Moment m;
	m.motion = code / 16;
	m.saint = code % 16;
	m.size = length(MODEL_MATRIX[0].xyz);
	m.age = INSTANCE_CUSTOM.w + alpha * TICK;
	m.lasts = COLOR.a;
	m.t = m.lasts > 0.0 ? clamp(m.age / m.lasts, 0.0, 1.0) : 0.5;
	m.number = UV2.x;
	m.k = int(UV2.x * PIECES + 0.5);
	m.is_piece = UV.y < 0.25;
	m.is_dust = UV.y > 0.25 && UV.y < 0.75;
	m.is_flash = UV.y > 0.75;
	m.luck = vec3(UV.x, UV2.y, NORMAL.y);
	m.seed = COLOR.g * TAU;
	m.way = turned(NORMAL.xz, m.seed);
	m.out_ = sqrt(m.luck.x) * 0.95;
	m.is_enemy = COLOR.b;
	Piece q = piece_of(m);

	vec3 side = q.side;
	if (dot(side, side) < 0.01) {
		side = normalize(cross(q.axis, abs(q.axis.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	}
	vec3 corner = VERTEX;
	if (m.is_piece) {
		corner.yz *= 1.0 - q.taper * (corner.x * 0.5 + 0.5);
	}
	corner *= q.scale;
	grain = corner * 0.10 + m.luck * 3.0;
	color = q.color;
	glow = q.glow;
	crust = q.crust;
	VERTEX = q.axis * corner.x + side * corner.y + cross(q.axis, side) * corner.z;
	VERTEX = (VERTEX + q.at) / m.size + INSTANCE_CUSTOM.xyz * (1.0 - alpha);
}

void fragment() {
	vec3 normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	normal *= sign(normal.z);
	// Flat facets. The light comes from the upper left.
	float light = 0.40 + 1.15 * max(dot(normal, normalize(vec3(-0.55, 0.75, 0.4))), 0.0);
	float noise = textureLod(noise_map, grain, 0.0).r;
	// The ember is below the skin of the metal, and shines where that is torn.
	float torn = 1.0 - smoothstep(0.02, 0.09, abs(noise - 0.5));
	ALBEDO = color * light * (0.55 + 0.9 * noise) + glow * mix(0.75 + 0.35 * light, torn, crust);
}
