shader_type spatial;
// The lake, the pool and the streams, in the same hard pixels as the ground. Where it is
// shallow the bottom shows, and foam lies along the shore. With `flow` it runs along UV.y.
render_mode specular_disabled, cull_disabled;

uniform vec3 shallow : source_color = vec3(0.42, 0.74, 0.70);
uniform vec3 deep : source_color = vec3(0.10, 0.34, 0.45);
uniform vec3 foam : source_color = vec3(0.93, 0.97, 0.96);
uniform vec3 sky : source_color = vec3(0.72, 0.84, 0.93);
uniform float flow = 0.0;
uniform float pixel = 0.12;
uniform float clear_to = 3.5;
// Only this far along UV.y has the water come yet.
uniform float front = 100000.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (flow > 0.0 && UV.y > front + smooth_noise(UV * 2.0) * 1.5) {
		discard;
	}
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float through = max(VERTEX.z - behind.z / behind.w, 0.0);
	// How deep it is straight down.
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	float down = through * abs(look.y);
	float away = length(VERTEX);
	float size = pixel * (away > 40.0 ? 3.0 : 1.0);
	vec2 at = flow > 0.0 ? UV : world.xz;
	vec2 cell = (floor(at / size) + 0.5) * size;
	vec2 drift = flow > 0.0 ? vec2(0.0, -TIME * flow) : vec2(TIME * 0.25, TIME * 0.18);
	vec2 squash = flow > 0.0 ? vec2(2.4, 0.55) : vec2(0.35, 0.9);
	float wave = smooth_noise(cell * squash + drift * squash) * 0.6 + smooth_noise(cell * squash * 2.7 - drift.yx * 0.7) * 0.4;
	vec3 paint = mix(shallow, deep, smoothstep(0.0, clear_to, down));
	float grazing = pow(1.0 - abs(look.y), 3.0);
	paint = mix(paint, sky, grazing * 0.75);
	paint = mix(paint, sky, step(0.63, wave) * mix(0.35, 0.1, smoothstep(30.0, 250.0, away)));
	float edge = 0.16 + 0.14 * sin(TIME * 0.8 + cell.x * 0.35 + cell.y * 0.2);
	float line = step(down, edge * (0.5 + wave));
	paint = mix(paint, foam, max(line, flow > 0.0 ? step(0.68, wave) * 0.8 : step(0.80, wave) * 0.35 * (1.0 - smoothstep(30.0, 90.0, away))));
	ALBEDO = paint;
	ALPHA = clamp(0.45 + down / clear_to * 0.6 + grazing + line, 0.0, 0.97);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += (0.35 + 0.65 * ATTENUATION) * max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR / PI;
}
