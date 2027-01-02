shader_type spatial;
#define SAINT
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/paint.gdshaderinc"

const vec3 f_main = vec3(0.040, 0.205, 0.145);
const vec3 f_second = vec3(0.38, 0.35, 0.26);
const vec3 f_fire = vec3(1.0, 0.60, 0.15);
const vec3 f_iron = vec3(0.024, 0.022, 0.022);
const vec2 f_shine = vec2(0.10, 0.25);

#include "toll.gdshaderinc"
#include "res://game/shaders/rig.gdshaderinc"
