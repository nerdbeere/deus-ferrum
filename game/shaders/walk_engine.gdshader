shader_type spatial;
// Engines that stand on the plain and next to the road. They burn within `reach` around
// `source`; beyond it their fire is out, and they sink down.
// UV: see unit.gdshader. INSTANCE_CUSTOM.x is a random number.

#include "paint.gdshaderinc"

uniform vec2 source;
uniform float reach = 1000.0;

varying flat float awake;
varying flat float front;
varying flat vec3 albedo;
varying flat vec3 glow;
varying flat float shine;

void vertex() {
	float away = distance(MODEL_MATRIX[3].xz, source) + INSTANCE_CUSTOM.x * 5.0;
	awake = 1.0 - smoothstep(reach - 4.0, reach, away);
	front = exp(-abs(away - reach) * 0.22) * step(0.0, reach);
	int paint = int(UV.y + 0.5);
	// The red of the banners is gray without light.
	vec3 color;
	vec3 light;
	float polish;
	get_paint(paint, mix(vec3(0.075, 0.055, 0.058), vec3(0.25, 0.03, 0.025), awake), 0.0, 0.0, VERTEX.y, color, light, polish);
	albedo = color;
	glow = (paint == 2 ? vec3(4.2, 1.1, 0.2) : light) * awake;
	shine = polish * 0.4;
	float breath = sin(TIME * 1.4 + INSTANCE_CUSTOM.x * 40.0) * 0.012 * awake;
	VERTEX.y *= mix(0.84, 1.0, awake) + breath;
	VERTEX.x += (1.0 - awake) * VERTEX.y * 0.16;
}

void fragment() {
	ALBEDO = albedo;
	EMISSION = glow + vec3(1.0, 0.36, 0.08) * front * 1.1;
	METALLIC = shine;
	ROUGHNESS = 0.75;
}
