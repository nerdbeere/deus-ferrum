shader_type spatial;
render_mode unshaded, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// Strategic icons and radar blips: always the same size on the screen.
//
// COLOR: team, picture, size in pixels, selected (1) or blip (2)

uniform float alpha = 1.0;
/// Visibility of unit icons; blips are always there.
uniform float fade = 1.0;
uniform float pixel_scale = 1.0;
uniform vec3 team_colors[13] : source_color;
uniform sampler2D atlas : source_color, filter_linear_mipmap;

const vec2 GRID = vec2(4.0, 12.0);

varying flat vec3 color;
varying flat float selected;
varying flat float opacity;

void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - alpha);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	bool is_blip = COLOR.a > 1.5;
	selected = is_blip ? 0.0 : COLOR.a;
	float size = COLOR.b * pixel_scale * (1.0 + 0.2 * selected);
	// The projection already flips Y.
	clip.xy += VERTEX.xy * vec2(1.0, -1.0) * size * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	float picture = floor(COLOR.g + 0.5);
	UV = (UV + vec2(mod(picture, GRID.x), floor(picture / GRID.x))) / GRID;
	color = team_colors[int(COLOR.r + 0.5)];
	opacity = is_blip ? 0.55 + 0.35 * sin(TIME * 4.0 + world.x) : fade;
}

void fragment() {
	vec4 picture = texture(atlas, UV);
	// White areas take the team color, dark ones light up when selected.
	vec3 dark = mix(vec3(0.015), vec3(1.0), selected);
	ALBEDO = mix(dark, color, picture.r);
	ALPHA = picture.a * opacity;
}
