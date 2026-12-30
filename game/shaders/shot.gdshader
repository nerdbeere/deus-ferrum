shader_type spatial;
render_mode unshaded, shadows_disabled;
// Projectiles and beams. COLOR is the glow, above 1 for bloom.

uniform float alpha = 1.0;

varying flat vec3 glow;
varying float core;

void vertex() {
	core = 1.0 - length(VERTEX.yz);
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
	glow = COLOR.rgb;
}

void fragment() {
	ALBEDO = mix(glow, vec3(max(glow.r, max(glow.g, glow.b))), core * core * 0.25);
}
