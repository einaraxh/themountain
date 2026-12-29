shader_type spatial;
// Pen lines over the finished picture: where depth jumps (outlines) and where two
// facets meet (creases). Sits on one quad that covers the screen.
render_mode unshaded, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.13, 0.12, 0.25, 0.9);
uniform float thickness = 1.3;
uniform float fade_from = 50.0;
uniform float fade_to = 220.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float far_at(vec2 uv, mat4 unproject) {
	vec4 view = unproject * vec4(uv * 2.0 - 1.0, texture(depth_texture, uv).r, 1.0);
	return -view.z / view.w;
}

vec3 normal_at(vec2 uv) {
	return texture(normal_texture, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	// The same line width at every window size.
	vec2 px = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) / 900.0 * thickness;
	float here = far_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 n = normal_at(SCREEN_UV);
	float bend = 0.0;
	float jump = 0.0;
	float nearest = here;
	for (int i = 0; i < 2; i++) {
		vec2 step_by = i == 0 ? vec2(px.x, 0.0) : vec2(0.0, px.y);
		float a = far_at(SCREEN_UV + step_by, INV_PROJECTION_MATRIX);
		float b = far_at(SCREEN_UV - step_by, INV_PROJECTION_MATRIX);
		// Flat surfaces seen at an angle change evenly, so only a kink counts.
		jump = max(jump, abs(a + b - 2.0 * here) / min(here, min(a, b)));
		nearest = min(nearest, min(a, b));
		bend = max(bend, distance(normal_at(SCREEN_UV + step_by), normal_at(SCREEN_UV - step_by)));
	}
	float line = max(smoothstep(0.03, 0.08, jump), smoothstep(0.25, 0.7, bend) * 0.55);
	line *= 1.0 - smoothstep(fade_from, fade_to, nearest);
	ALBEDO = ink.rgb;
	ALPHA = line * ink.a;
}
