shader_type spatial;
// The mountain and the ridges far away: a few big facets, sun and snow, and more and more
// of the sky in between. Low down they stand in mist.
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

#include "res://shaders/sky_color.gdshaderinc"

uniform vec3 shade : source_color = vec3(0.33, 0.40, 0.60);
uniform vec3 sun_light : source_color = vec3(1.0, 0.80, 0.56);
uniform vec3 sunward = vec3(-0.55, 0.55, 0.62);
uniform float haze_from = 120.0;
uniform float haze_to = 2600.0;
uniform float mist_top = 40.0;
uniform float mist = 0.55;

varying vec3 world;
varying flat vec3 facing;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float lit = max(dot(facing, normalize(sunward)), 0.0);
	vec3 paint = COLOR.rgb * (shade * (0.8 + 0.3 * facing.y) + sun_light * lit * 1.05);
	vec3 away = world - CAMERA_POSITION_WORLD;
	vec3 back = sky_color(max(normalize(away).y, 0.02));
	float far = 1.0 - exp(-max(length(away) - haze_from, 0.0) / haze_to * 1.6);
	far = max(far, mist * (1.0 - smoothstep(mist_top * 0.3, mist_top, world.y)));
	ALBEDO = mix(paint, back, far);
}
