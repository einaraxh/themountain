shader_type spatial;
// Everything that is built from tiles: one painted texture for each material, in hard pixels
// of the same size. Light is painted: it comes softly from the whole sky, so that what faces up
// is bright, and nooks are dark. It changes from one texture pixel to the next and never within
// one. A place can have a sun or lamps on top of that, but needs none.
//
// COLOR.rgb is a tint, half as bright as it is meant, and COLOR.a says what kind of face it is:
//   0    a plain face. CUSTOM1.x is the distance to its edge, which is worn a little lighter.
//   0.5  ground. CUSTOM0.xyz are the materials of the three corners, CUSTOM1.xyz how near they are.
//   1    a fringe, such as hanging turf. CUSTOM1.x is the distance to its hem, y how ragged it is.
// CUSTOM0.w is how open it lies to the sky.
render_mode specular_disabled, cull_disabled, ambient_light_disabled;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 from_above : source_color = vec3(1.0, 0.985, 0.94);
uniform vec3 from_below : source_color = vec3(0.50, 0.51, 0.58);
uniform float brightness = 1.25;
// How much of the texture fades into its own average far away, 0 to 1. For large walls.
uniform float calm_far = 0.0;
// Where that begins and where it is complete, in metres from the camera.
uniform vec2 calm_between = vec2(15.0, 80.0);
// What is closer to the camera than about this is left out. For trees, so that he is never lost in one.
uniform float clear_near = 0.0;

const float PIXEL = 9.0 / 128.0;

varying vec3 world;
varying flat vec3 world_side;
varying flat vec3 kinds;
varying float open;
varying vec4 more;

#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/lantern.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kinds = floor(CUSTOM0.xyz + 0.5);
	open = CUSTOM0.w;
	more = CUSTOM1;
}

vec2 crisp(vec2 uv, vec2 size) {
	vec2 at = uv * size;
	vec2 edge = floor(at + 0.5);
	return (edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / size;
}

// How far it is on the screen to the middle of the texture pixel this point is in.
vec2 to_middle(vec2 uv, vec2 size) {
	vec2 off = (floor(uv * size) + 0.5) / size - uv;
	vec2 across = dFdx(uv);
	vec2 down = dFdy(uv);
	float area = across.x * down.y - across.y * down.x;
	if (abs(area) < 1e-12) {
		return vec2(0.0);
	}
	return vec2(off.x * down.y - off.y * down.x, off.y * across.x - off.x * across.y) / area;
}

float blots(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float reach_of(float kind, float near, vec2 cell) {
	return near + blots(cell / 5.0 + kind * 17.0) * 0.55 + hash(cell + kind * 7.0) * 0.05;
}

void fragment() {
	vec2 size = vec2(textureSize(textures, 0).xy);
	vec2 cell = floor(UV * size);
	if (clear_near > 0.0 && distance(world, CAMERA_POSITION_WORLD) < clear_near * (0.75 + 0.25 * hash(cell))) {
		discard;
	}
	vec2 go = to_middle(UV, size);
	vec3 shift = dFdx(world) * go.x + dFdy(world) * go.y;
	// At the rim of a triangle this can shoot off.
	if (length(shift) > 0.12) {
		go = vec2(0.0);
		shift = vec3(0.0);
	}
	vec3 middle = world + shift;
	vec4 here = more + dFdx(more) * go.x + dFdy(more) * go.y;
	float nook = clamp(open + dFdx(open) * go.x + dFdy(open) * go.y, 0.0, 1.0);

	float kind = kinds.x;
	float stroke = 1.0;
	if (COLOR.a > 0.75) {
		float thread = blots(vec2(cell.x / 3.0, 3.5)) * 0.65 + hash(vec2(cell.x, 8.0)) * 0.35;
		float left = here.x - thread * here.y;
		if (left < 0.0) {
			discard;
		}
		// Light tips.
		stroke = here.y <= 0.0 ? 1.0 : left < PIXEL * 1.2 ? 1.12 : 1.0;
	} else if (COLOR.a > 0.25) {
		// The same material in two corners counts as one.
		vec3 near = here.xyz;
		if (kinds.y == kinds.x) { near.x += near.y; near.y = -9.0; }
		if (kinds.z == kinds.x) { near.x += near.z; near.z = -9.0; }
		else if (kinds.z == kinds.y) { near.y += near.z; near.z = -9.0; }
		vec3 far = vec3(reach_of(kinds.x, near.x, cell), reach_of(kinds.y, near.y, cell), reach_of(kinds.z, near.z, cell));
		float most = max(far.x, max(far.y, far.z));
		float other;
		float next;
		if (most == far.x) {
			next = max(far.y, far.z);
			other = far.y > far.z ? kinds.y : kinds.z;
		} else if (most == far.y) {
			kind = kinds.y;
			next = max(far.x, far.z);
			other = far.x > far.z ? kinds.x : kinds.z;
		} else {
			kind = kinds.z;
			next = max(far.x, far.y);
			other = far.x > far.y ? kinds.x : kinds.y;
		}
		// What lies on top has a light rim, and throws a little shade on what lies below.
		if (other < kind) {
			stroke = most - next < 0.15 ? 0.7 : 1.0;
		} else {
			stroke = most - next < 0.09 ? 1.18 : 1.0;
		}
	} else if (here.x < PIXEL && hash(cell + 3.0) > 0.2) {
		stroke = kind == 5.0 ? 1.1 : 1.22; // Less on plain rock.
	}
	vec4 paint = textureGrad(textures, vec3(crisp(UV, size), kind), dFdx(UV), dFdy(UV));
	if (calm_far > 0.0) {
		paint.rgb = mix(paint.rgb, textureLod(textures, vec3(UV, kind), 6.0).rgb, calm_far * smoothstep(calm_between.x, calm_between.y, -VERTEX.z));
	}
	ALBEDO = paint.rgb * COLOR.rgb * 2.0 * stroke;
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(middle, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_side, 0.0)).xyz);
	EMISSION = ALBEDO * mix(from_below, from_above, smoothstep(-0.9, 0.95, world_side.y)) * brightness * mix(vec3(0.20, 0.21, 0.27), vec3(1.0), nook);
	if (distance(world, lantern_place.xyz) < lantern_place.w + 0.2) {
		EMISSION += ALBEDO * lantern_at(middle, world_side, cell, 0.0);
	}
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
