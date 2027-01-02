shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.120, 0.225, 0.046);
const vec3 f_second = vec3(0.32, 0.20, 0.035);
const vec3 f_fire = vec3(0.50, 1.0, 0.06);
const vec3 f_iron = vec3(0.030, 0.026, 0.023);
const vec2 f_shine = vec2(0.0, 0.15);

#include "barrow.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
