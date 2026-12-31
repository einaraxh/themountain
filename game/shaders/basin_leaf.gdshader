shader_type spatial;
// Grass, flowers and leaves. They sway, and are lit as if they were part of the ground.
render_mode specular_disabled, cull_disabled;

uniform float sway = 0.12;
// 1 lights everything from above, 0 each side by itself.
uniform float upright = 1.0;
uniform vec3 through : source_color = vec3(0.55, 0.6, 0.2);

varying float high;

#include "res://shaders/painted.gdshaderinc"

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	high = UV.y;
	float gust = sin(TIME * 1.3 + at.x * 0.13 + at.z * 0.09) * 0.6 + sin(TIME * 2.9 + at.x * 0.7 + at.z * 0.5) * 0.4;
	vec3 push = vec3(gust, 0.0, gust * 0.5) * sway * high;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	vec3 up = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, up, upright));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	if (!FRONT_FACING && upright > 0.5) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (max(facing, 0.0) + max(-facing, 0.0) * through * 0.5) * ATTENUATION * LIGHT_COLOR / PI;
}
