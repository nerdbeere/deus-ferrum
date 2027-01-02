shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.215, 0.007, 0.012);
const vec3 f_second = vec3(0.30, 0.30, 0.33);
const vec3 f_fire = vec3(1.0, 0.085, 0.030);
const vec3 f_iron = vec3(0.014, 0.012, 0.012);
const vec2 f_shine = vec2(0.2, 0.4);

#include "shrike.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
