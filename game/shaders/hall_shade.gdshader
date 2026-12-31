shader_type canvas_item;
// Darkness behind the texts of the selection: from the left, the right and the bottom.
// The noise hides the steps between two dark colors.

uniform vec4 color : source_color;
/// Of the screen, in pixels.
uniform vec2 area = vec2(1600.0, 900.0);

varying vec2 at;

/// `solid` pixels are full, and it ends after `width` pixels.
float shade(float away, float solid, float width) {
	return 1.0 - smoothstep(solid, width, away);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float light = (1.0 - shade(at.x, 150.0, 460.0))
			* (1.0 - shade(area.x - at.x, 500.0, 760.0))
			* (1.0 - 0.85 * shade(area.y - at.y, 170.0, 380.0));
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(color.rgb, 0.9 * (1.0 - light) + noise * 0.016);
}
