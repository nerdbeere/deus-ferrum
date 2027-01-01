shader_type canvas_item;
// The large picture of the map in the lobby. The picture itself stands still. Here, the melt
// glows brighter and darker as it flows, smoke drifts over the land, and the sea fades out.

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

/// Pictures of the cloud pattern across the map.
const vec2 WIDE = vec2(3.5, 2.0);

void fragment() {
	vec3 color = texture(TEXTURE, UV).rgb;
	vec2 at = UV * WIDE;
	float flow = texture(clouds, at * 2.3 + TIME * vec2(0.016, -0.009)).r * 0.6
			+ texture(clouds, at * 4.1 - TIME * vec2(0.012, 0.021)).g * 0.4;
	float hot = smoothstep(0.12, 0.45, color.r - color.b);
	color *= mix(1.0, 0.62 + 0.80 * smoothstep(0.34, 0.66, flow), hot);
	float smoke = texture(clouds, at * 0.33 + TIME * vec2(0.0065, 0.0022)).b;
	color *= mix(1.0, 0.72, smoothstep(0.42, 0.62, smoke) * (1.0 - hot));
	vec2 edge = min(UV, 1.0 - UV);
	float seen = smoothstep(0.0, 0.035, edge.x) * smoothstep(0.0, 0.06, edge.y);
	COLOR = vec4(color, COLOR.a * seen);
}
