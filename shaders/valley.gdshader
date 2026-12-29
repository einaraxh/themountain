shader_type spatial;
// The valley is a painted backdrop: it ignores the scene's fog and lighting and
// applies its own distance haze, so the height fog can swallow the mountain
// without also swallowing the view.
render_mode unshaded, fog_disabled;

// Clear up to the start, gone at the end. What is gone has the colour of the sky
// behind it, so far peaks melt away.
uniform float haze_start = 150.0;
uniform float haze_distance = 2300.0;
uniform vec3 sun_direction = vec3(0.5, 0.6, 0.3);

#include "res://shaders/sky_color.gdshaderinc"

varying vec3 world;
varying flat vec3 face_normal;

float river_center(float z) {
	return 330.0 + 95.0 * sin(z / 150.0) + 40.0 * sin(z / 61.0 + 1.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float light = 0.62 + 0.45 * max(dot(face_normal, normalize(sun_direction)), 0.0);
	vec3 ground = mix(vec3(0.17, 0.26, 0.27), vec3(0.27, 0.36, 0.45), smoothstep(-215.0, -110.0, world.y));
	ground = mix(ground, vec3(0.80, 0.86, 0.95), smoothstep(-60.0, 40.0, world.y) * smoothstep(0.5, 0.8, face_normal.y));
	vec3 color = ground * light;
	float river = abs(world.x - river_center(world.z));
	color = mix(color, vec3(0.16, 0.62, 0.66), (1.0 - smoothstep(22.0, 24.0, river)) * COLOR.r);
	vec3 away = world - CAMERA_POSITION_WORLD;
	ALBEDO = mix(color, sky_color(normalize(away).y), smoothstep(haze_start, haze_distance, length(away)));
}
