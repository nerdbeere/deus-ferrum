shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
// Sparks that rise from the melt. They only move here, so they cost nothing but their pixels.
// INSTANCE_CUSTOM: speed, delay, drift, size.

varying float life;

void vertex() {
	life = fract(TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y);
	vec3 at = MODEL_MATRIX[3].xyz;
	at.y += life * 7.0;
	at.x += sin(life * 5.0 + INSTANCE_CUSTOM.y * 40.0) * 0.8 + life * INSTANCE_CUSTOM.z;
	float size = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.1, life) * (1.0 - life);
	// Always faces the camera.
	vec3 place = (VIEW_MATRIX * vec4(at, 1.0)).xyz + VERTEX * size;
	POSITION = PROJECTION_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float round = 1.0 - smoothstep(0.2, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = mix(vec3(2.6, 1.1, 0.25), vec3(1.0, 0.16, 0.02), life) * round;
}
