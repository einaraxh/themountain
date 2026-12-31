shader_type spatial;
// A flat, drifting cloud sheet. It is solid around the mountain, where it hides
// the base, and breaks up further out so the valley shows through the gaps.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 tint : source_color = vec3(0.88, 0.92, 0.98);
uniform vec3 shade : source_color = vec3(0.70, 0.79, 0.91);
uniform vec2 drift = vec2(0.0016, 0.0009);
uniform float noise_scale = 0.0035;
uniform float solid_radius = 45.0;
uniform float open_radius = 190.0;
uniform float end_radius = 700.0;
uniform float opacity = 0.9;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world.xz * noise_scale + world.y * 0.13;
	float n = texture(noise, uv + drift * TIME).r * 0.65 + texture(noise, uv * 2.7 - drift * TIME * 1.7).r * 0.35;
	float r = length(world.xz);
	float threshold = mix(-0.35, 0.56, smoothstep(solid_radius, open_radius, r));
	float a = smoothstep(threshold, threshold + 0.26, n);
	a *= 1.0 - smoothstep(end_radius * 0.55, end_radius, r);

	// Fade where the sheet meets rock, and close to the camera.
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -view.z / view.w;
	a *= smoothstep(0.0, 14.0, scene_z + VERTEX.z);
	a *= smoothstep(2.0, 22.0, -VERTEX.z);

	ALBEDO = mix(shade, tint, smoothstep(0.25, 0.7, n));
	ALPHA = a * opacity;
}
