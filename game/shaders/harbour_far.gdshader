shader_type spatial;
// Peaks that stand up out of the clouds, far away. They melt into the sky behind them.
render_mode unshaded, fog_disabled, cull_disabled;

#include "res://shaders/sky_color.gdshaderinc"

uniform vec3 rock_light : source_color = vec3(0.25, 0.28, 0.5);
uniform vec3 sun_light : source_color = vec3(1.0, 0.6, 0.4);
uniform float sun_over = 0.0;
uniform vec3 sunward = vec3(0.0, 0.12, -1.0);
uniform vec3 glow : source_color = vec3(0.9, 0.5, 0.4);
uniform float glow_strength = 0.3;
uniform vec2 haze_range = vec2(150.0, 1900.0);

varying vec3 world;
varying flat vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 paint = COLOR.rgb * rock_light * (0.75 + 0.35 * facing.y) + COLOR.rgb * sun_light * sun_over * max(dot(facing, normalize(sunward + vec3(0.35, 0.2, 0.0))), 0.0);
	vec3 away = world - CAMERA_POSITION_WORLD;
	vec3 way = normalize(away);
	vec3 back = sky_color(max(way.y, 0.03));
	float north = max(dot(normalize(vec3(way.x, 0.0, way.z)), vec3(0.0, 0.0, -1.0)), 0.0);
	back = mix(back, glow, glow_strength * pow(north, 3.0) * 0.8);
	float far = smoothstep(haze_range.x, haze_range.y, length(away));
	ALBEDO = mix(paint, back, max(far, 1.0 - smoothstep(-4.0, 40.0, world.y)));
}
