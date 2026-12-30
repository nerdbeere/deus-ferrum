shader_type canvas_item;
// Red edges of the screen, with a heartbeat.

uniform float strength = 0.0;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float edge = pow(max(p.x, p.y), 5.0) * 0.6 + pow(length(p) * 0.75, 6.0) * 0.6;
	float beat = 0.8 + 0.2 * sin(TIME * mix(6.0, 14.0, strength));
	COLOR = vec4(0.62, 0.03, 0.02, clamp(edge * strength * beat * 0.6, 0.0, 0.7));
}
