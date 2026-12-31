shader_type spatial;
render_mode shadows_disabled;
// The melt beyond the map, out to the horizon. `terrain.gdshader` draws the rest of it.

#include "land.gdshaderinc"
#include "melt.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 color;
	vec3 up;
	// The map stands still at its border, and so does the distance to its shore.
	EMISSION = melt_surface(world.xz, land_at(world.xz).b, color, up) * 0.58;
	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.26;
	SPECULAR = 0.6;
}
