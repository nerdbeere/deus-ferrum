shader_type canvas_item;
// Iron with embers in it. The texture is the cold iron; the embers are light on top of it.

uniform sampler2D embers : source_color, filter_linear_mipmap, repeat_disable;
// 0 is cold, 1 is normal, and more is a flash.
uniform float fire = 1.0;

varying vec4 tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 iron = COLOR;
	vec4 ember = texture(embers, UV);
	// Heat wanders through the cracks, and all of it breathes a little.
	vec2 place = UV / TEXTURE_PIXEL_SIZE / 150.0;
	float heat = 0.85 + 0.7 * noise(place + vec2(TIME * 0.35, TIME * 0.9)) + 0.18 * noise(place * 2.7 + vec2(-TIME * 0.8, TIME * 2.3));
	heat *= 0.94 + 0.06 * sin(TIME * 7.3) * sin(TIME * 3.1);
	float light = ember.a * fire * heat * tint.a;
	float alpha = iron.a + min(light, 1.0) * (1.0 - iron.a);
	COLOR = vec4((iron.rgb * iron.a + ember.rgb * tint.rgb * light) / max(alpha, 0.001), alpha);
}
