shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.165, 0.030, 0.014);
const vec3 f_second = vec3(0.52, 0.19, 0.075);
const vec3 f_fire = vec3(1.0, 0.25, 0.015);
const vec3 f_iron = vec3(0.024, 0.021, 0.021);
const vec2 f_shine = vec2(0.05, 0.4);

#include "kiln.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
