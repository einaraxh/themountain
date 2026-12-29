shader_type sky;
// Night turning into morning over the clouds. The sun comes up in the north, straight
// behind the sea gate. The colours are set by harbour_air.gd.

#include "res://shaders/sky_color.gdshaderinc"

uniform vec3 glow : source_color = vec3(0.9, 0.5, 0.4);
uniform float glow_strength = 0.3;
uniform float stars = 1.0;
uniform vec3 sunward = vec3(0.0, 0.1, -1.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.6);
uniform float sun_up = 0.0;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	vec3 color = sky_color(EYEDIR.y);
	vec3 flat_way = normalize(vec3(EYEDIR.x, 0.0, EYEDIR.z));
	float north = max(dot(flat_way, normalize(vec3(sunward.x, 0.0, sunward.z))), 0.0);
	color = mix(color, glow, glow_strength * pow(north, 3.0) * exp(-max(EYEDIR.y, 0.0) * 4.5));
	// Square stars, on a grid over the sky.
	vec3 cell = floor(EYEDIR * 150.0);
	float star = step(0.9972, hash(cell)) * smoothstep(0.05, 0.4, EYEDIR.y);
	vec3 inside = abs(fract(EYEDIR * 150.0) - 0.5);
	star *= step(max(inside.x, max(inside.y, inside.z)), 0.36) * (0.35 + 0.65 * hash(cell + 9.0));
	color += vec3(0.85, 0.9, 1.0) * star * stars;
	float near_sun = dot(EYEDIR, normalize(sunward));
	color += sun_color * sun_up * (smoothstep(0.99935, 0.9995, near_sun) * 1.6 + pow(max(near_sun, 0.0), 90.0) * 0.5 + pow(max(near_sun, 0.0), 9.0) * 0.2);
	COLOR = color;
}
