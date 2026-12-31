shader_type canvas_item;
// The curtain between the menu and a match: soot closes over the screen from its edges, and
// burns away from the middle. Its rim glows and is made of small flakes.

// 0 is open, 1 is closed.
uniform float closed = 0.0;
uniform vec3 soot : source_color;
uniform vec3 blood : source_color;
uniform vec3 ember : source_color;
uniform vec3 white_heat : source_color;

// Part of the way in which a flake cools down.
const float COOLING = 0.1;
// Flakes from the top to the bottom of the screen.
const float FLAKES = 64.0;

vec2 random(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// When the soot comes to a place, from 0 to 1. Large tongues make the rim uneven.
float comes(vec2 p, vec2 screen) {
	float edge = length(p - screen * 0.5) / length(screen * 0.5);
	float tongues = sin(p.x * 9.0 + sin(p.y * 7.0) * 1.7) * sin(p.y * 11.0 + sin(p.x * 6.0) * 1.4);
	return clamp(1.0 - edge, 0.0, 1.0) * 0.8 + 0.1 + 0.1 * tongues;
}

void fragment() {
	vec2 screen = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 p = UV * screen * FLAKES;
	vec2 flake;
	vec2 middle;
	float nearest = 1e9;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = floor(p) + vec2(float(x), float(y));
			vec2 point = cell + random(cell);
			float far = distance(point, p);
			if (far < nearest) {
				nearest = far;
				middle = point;
				flake = random(cell + 71.0);
			}
		}
	}
	float front = closed * (1.0 + COOLING * 1.5) - COOLING * 0.5;
	float age = (front - comes(middle / FLAKES, screen)) / COOLING - (flake.x - 0.5) * 0.6;
	vec3 color = mix(white_heat, ember, smoothstep(0.0, 0.08, age));
	color = mix(color, blood, smoothstep(0.08, 0.35, age));
	color = mix(color, soot * (0.8 + 0.4 * flake.y), smoothstep(0.25, 0.7, age));
	// The glow falls on what is not covered yet.
	float ahead = (front - comes(UV * screen, screen)) / COOLING;
	float light = 0.55 * pow(smoothstep(-1.6, 0.2, ahead), 2.0) * smoothstep(0.0, 0.1, closed);
	float cover = step(0.0, age);
	COLOR = vec4(mix(ember, color, cover), max(light, cover));
}
