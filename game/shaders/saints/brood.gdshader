shader_type spatial;
#define SAINT
#define PLATES
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.430, 0.205, 0.016);
const vec3 f_second = vec3(0.62, 0.40, 0.070);
const vec3 f_fire = vec3(1.0, 0.52, 0.025);
const vec3 f_iron = vec3(0.021, 0.020, 0.021);
const vec2 f_shine = vec2(0.05, 0.25);
varying vec4 plate_at;

#include "brood.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
