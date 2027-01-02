shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.075, 0.050, 0.230);
const vec3 f_second = vec3(0.50, 0.165, 0.070);
const vec3 f_fire = vec3(0.72, 0.46, 1.0);
const vec3 f_iron = vec3(0.030, 0.027, 0.030);
const vec2 f_shine = vec2(0.0, 0.35);

#include "tempest.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
