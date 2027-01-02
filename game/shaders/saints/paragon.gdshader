shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.46, 0.40, 0.305);
const vec3 f_second = vec3(0.62, 0.325, 0.055);
const vec3 f_fire = vec3(1.0, 0.43, 0.09);
const vec3 f_iron = vec3(0.070, 0.066, 0.062);
const vec2 f_shine = vec2(0.0, 0.5);

#include "paragon.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
