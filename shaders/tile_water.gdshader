shader_type spatial;
// Streams, falls and still water in the same hard pixels as the ground, in a few whole tones.
// How deep it is, it sees for itself, so that whatever stands in it gets foam round it. On a
// fall COLOR.r is how deep it is, in units of two metres. COLOR.g is how fast it runs along UV.y, and
// COLOR.b how much it foams. UV is in metres. It moves sixteen times a second, like a painting
// that is done anew each time.
render_mode specular_disabled, cull_disabled;

uniform vec3 deep : source_color = vec3(0.15, 0.34, 0.41);
uniform vec3 dark : source_color = vec3(0.18, 0.39, 0.46);
uniform vec3 mid : source_color = vec3(0.23, 0.46, 0.52);
uniform vec3 light_tone : source_color = vec3(0.32, 0.55, 0.59);
uniform vec3 pale : source_color = vec3(0.50, 0.70, 0.72);
uniform vec3 foam : source_color = vec3(0.72, 0.83, 0.83);

// 1 is painted light, the same whatever suns and skies there are.
uniform float own_light = 0.0;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

const float PIXEL = 9.0 / 128.0;

varying vec3 world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float blots(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(UV / PIXEL);
	vec2 off = (cell + 0.5) * PIXEL - UV;
	vec2 across = dFdx(UV);
	vec2 down = dFdy(UV);
	float area = across.x * down.y - across.y * down.x;
	vec2 go = abs(area) < 1e-12 ? vec2(0.0) : vec2(off.x * down.y - off.y * down.x, off.y * across.x - off.x * across.y) / area;
	vec3 shift = dFdx(world) * go.x + dFdy(world) * go.y;
	if (length(shift) > 0.12) {
		go = vec2(0.0);
		shift = vec3(0.0);
	}
	vec3 is = COLOR.rgb + dFdx(COLOR.rgb) * go.x + dFdy(COLOR.rgb) * go.y;
	float depth = is.r * 2.0;
	if (is.g < 0.9) {
		vec2 seen = SCREEN_UV + go / VIEWPORT_SIZE;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(seen * 2.0 - 1.0, texture(depth_texture, seen).r, 1.0);
		vec3 here = (VIEW_MATRIX * vec4(world + shift, 1.0)).xyz;
		vec3 look = world + shift - CAMERA_POSITION_WORLD;
		depth = max(here.z - behind.z / behind.w, 0.0) * abs(look.y) / max(-here.z, 0.1);
	}
	float time = floor(TIME * 16.0) / 16.0;
	vec2 at = (cell + 0.5) * PIXEL;
	// Running water is drawn out along its way, still water lies in bands across.
	float runs = smoothstep(0.05, 0.3, is.g);
	vec2 still = vec2(at.x * 0.7 + time * 0.12, at.y * 1.9 + sin(at.x * 0.5 + time * 0.5) * 0.4);
	vec2 stream = vec2(at.x * 3.2, at.y * 0.75 - time * (1.0 + is.g * 6.0));
	float wave = mix(blots(still) * 0.6 + blots(still * 2.3 + 7.0) * 0.4, blots(stream) * 0.6 + blots(stream * vec2(2.1, 1.7) + 7.0) * 0.4, runs);
	float tone = wave * 2.6 + (1.0 - smoothstep(0.0, 1.5, depth)) * 1.9 - 0.4;
	vec3 paint = tone < 0.75 ? deep : tone < 1.55 ? dark : tone < 2.35 ? mid : tone < 3.0 ? light_tone : pale;
	// Along the shore, and where it breaks.
	float lap = 0.04 + 0.025 * sin(time * 1.1 + blots(cell / 14.0) * 9.0);
	float white = is.b * 1.25 + (wave - 0.5) * 1.5;
	bool edge = depth < lap * (0.6 + wave);
	if (edge || white > 0.62) {
		paint = foam;
	} else if (white > 0.42) {
		paint = pale;
	}
	ALBEDO = paint * (1.0 - own_light);
	EMISSION = paint * own_light;
	ALPHA = edge || white > 0.42 ? 0.95 : clamp(0.42 + floor(depth * 6.0) / 6.0 * 0.62, 0.0, 0.96);
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(world + shift, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += (0.25 + 0.75 * ATTENUATION) * max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR / PI;
}
