shader_type spatial;
render_mode unshaded, shadows_disabled;
// Selection ring. Moves with its unit the same way as unit.gdshader.

uniform float alpha = 1.0;

varying flat vec3 color;

void vertex() {
	VERTEX += INSTANCE_CUSTOM.xyz * (1.0 - alpha);
	VERTEX.y += 0.08;
	color = COLOR.rgb;
}

void fragment() {
	ALBEDO = color;
}
