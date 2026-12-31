shader_type canvas_item;
// Red edges of the screen. They beat once when it gets worse, and then they stay calm.

uniform float strength = 0.0;
// From 1 to 0.
uniform float beat = 0.0;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float edge = pow(max(p.x, p.y), 5.0) * 0.6 + pow(length(p) * 0.75, 6.0) * 0.6;
	COLOR = vec4(0.62 + 0.2 * beat, 0.03, 0.02, clamp(edge * strength * (0.5 + 0.4 * beat), 0.0, 0.7));
}
