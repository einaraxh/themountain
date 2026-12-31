shader_type spatial;
// The sea of clouds: a rolling surface with facets, lit from the north. The barge ploughs
// it, the horns make rings in it, and it goes soft wherever it meets something solid.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_always;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 lit : source_color = vec3(0.5, 0.5, 0.75);
uniform vec3 shade : source_color = vec3(0.2, 0.22, 0.45);
uniform vec3 haze : source_color = vec3(0.4, 0.4, 0.6);
uniform vec3 sun : source_color = vec3(1.0, 0.7, 0.4);
uniform float sun_through = 0.0;
uniform float sun_open = 0.0; // The same, for the open sea.
uniform vec3 lamp_light : source_color = vec3(1.0, 0.6, 0.25);
uniform vec4 lantern = vec4(0.0);
uniform vec3 sunward = vec3(0.0, 0.12, -1.0);
uniform vec2 haze_range = vec2(60.0, 1500.0);

uniform float swell = 0.75;
uniform float clock = 0.0;
// Where the barge has been: place, age from 0 to 1, and how hard it was going.
const int TRAIL = 28;
uniform vec4 trail[TRAIL];
uniform vec4 hull = vec4(0.0, 0.0, 0.0, 1.0); // Place, and which way it points.
// The bells of the horns: place, how strongly they sound, and for how long.
uniform vec4 horns[3];
uniform bool puff = false;

varying vec3 world;
varying float crest;

float wave(vec2 p, float t) {
	// Round heaps with creases between them.
	vec2 q = p + 3.5 * vec2(sin(p.y * 0.11 - t * 0.10), sin(p.x * 0.09 + t * 0.08));
	float big = sqrt(abs(sin(q.x * 0.15 + t * 0.10) * sin(q.y * 0.17 - t * 0.09)));
	vec2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q;
	float small = sqrt(abs(sin(r.x * 0.37 - t * 0.16) * sin(r.y * 0.33 + t * 0.13)));
	return (big - 0.55) * 1.7 + (small - 0.55) * 1.1;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 at = world.xz;
	float far = length(at - CAMERA_POSITION_WORLD.xz);
	float h = wave(at, clock) * swell;
	// Great slow banks further out.
	h += (sin(at.x * 0.023 + 1.0) * sin(at.y * 0.019 + clock * 0.03) * 3.0) * smoothstep(130.0, 420.0, length(at - vec2(0.0, -20.0)));
	float cut = 0.0;
	float swept = 0.0;
	for (int i = 0; i < TRAIL; i++) {
		vec4 w = trail[i];
		if (w.w <= 0.0) continue;
		float d = distance(at, w.xy);
		float young = (1.0 - w.z) * w.w;
		float open = 1.4 + w.z * 3.5;
		cut = max(cut, exp(-d * d / (open * open)) * young);
		float rim = d - open * 1.7; // Not pow(): that is undefined below zero.
		swept = max(swept, young * exp(-rim * rim * 0.6)); // The highest one: added up they become a mountain.
	}
	h += 0.6 * swept;
	h = mix(h, -0.55, clamp(cut, 0.0, 0.85));
	// Flat and low against the hull, so that nothing washes over the deck.
	vec2 off = at - hull.xy;
	vec2 bow = vec2(sin(hull.z), cos(hull.z)) * -1.0;
	vec2 beside = vec2(dot(off, vec2(-bow.y, bow.x)) / 2.6, dot(off, bow) / 5.6);
	h = mix(-0.35, h, smoothstep(0.75, 1.5, length(beside)) * hull.w + (1.0 - hull.w));
	for (int i = 0; i < 3; i++) {
		float r = distance(at, horns[i].xy);
		float reach = clamp(horns[i].w * 14.0 - r, 0.0, 1.0);
		h += horns[i].z * reach * (sin(r * 0.62 - horns[i].w * 3.6) * 0.75 * exp(-r / 34.0) - 1.6 * exp(-r * r / 26.0));
	}
	if (puff) h *= 0.6;
	world.y += h;
	crest = h;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(world), dFdx(world)));
	if (n.y < 0.0) n = -n;
	float away = distance(world, CAMERA_POSITION_WORLD);
	float light = dot(n, normalize(vec3(sunward.x, 0.55, sunward.z)));
	light = smoothstep(0.35, 1.0, light) * 0.6 + smoothstep(-1.0, 0.9, crest) * 0.55;
	// Blocks of paint, like the textures on the rock.
	float grain = (hash(floor(world.xz * 3.0)) - 0.5) * 0.03 * (1.0 - smoothstep(20.0, 60.0, away));
	vec3 color = mix(shade, lit, clamp(light + grain, 0.0, 1.0));
	float shaft = 1.0 - smoothstep(12.0, 17.0, abs(world.x) + (world.z + 118.0) * 0.012);
	float beam = world.z < -116.0 ? sun_open : sun_through * shaft;
	color += sun * beam * smoothstep(0.35, 0.95, light) * 0.62;
	vec3 to_lantern = lantern.xyz - world;
	color += lamp_light * lantern.w * 0.5 * exp(-length(to_lantern) * 0.3) * (0.4 + 0.6 * max(dot(n, normalize(to_lantern)), 0.0));
	ALBEDO = mix(color, haze, smoothstep(haze_range.x, haze_range.y, away));

	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float behind = -view.z / view.w + VERTEX.z;
	float a = smoothstep(0.0, 2.6, behind) * smoothstep(0.4, 3.0, -VERTEX.z);
	ALPHA = puff ? a * 0.92 : a;
}
