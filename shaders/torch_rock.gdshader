shader_type spatial;
// The rock of a dark cave, lit only by torches. Light is worked out once for each texture pixel and
// falls in a few even steps, so it looks painted. torch_cave.gd says where the torches are.
render_mode unshaded, shadows_disabled;

const int MOST = 24;
const float PI2 = 6.28318530718;
// 128 pixels for 9 metres, as on every other tile.
const float TILE = 9.0;
const float PIXELS = 128.0;

// Where each torch burns, and how far it shines in w.
uniform vec4 torches[MOST];
uniform int torch_count = 0;
// What each torch sees around it, one layer each: 1 / the distance to the rock, by direction.
uniform sampler2DArray sight : filter_linear, repeat_enable;
uniform sampler2D wall_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_strength = 1.0;
// What is left without any torch, so that black is not quite black.
uniform vec3 dark = vec3(0.005, 0.007, 0.014);
uniform float steps = 7.0;
uniform vec3 near_light = vec3(1.0, 0.60, 0.27);
uniform vec3 far_light = vec3(0.50, 0.17, 0.06);
uniform float strength = 0.95;
// The one in his hand is a small light next to those he sets out.
uniform float in_hand = 0.55;

global uniform vec4 lantern_place; // The torch in his hand. w is 0 when it is away.

varying vec3 world;
// Round, so that no triangle gets a shade of its own (torch_cave.gd).
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec2 crisp(vec2 at) {
	vec2 edge = floor(at + 0.5);
	return edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5);
}

// How bright one light is here, before shadows.
float shine(vec3 at, vec3 n, vec4 light) {
	vec3 to = light.xyz - at;
	float far = length(to);
	if (far >= light.w) {
		return 0.0;
	}
	float share = 1.0 - far / light.w;
	float turned = smoothstep(-0.05, 0.35, dot(n, to / max(far, 0.01)));
	return share * share * (0.35 + 0.65 * share) * mix(0.22, 1.0, turned) * 1.25;
}

// 1 where the torch sees this place, 0 behind a corner.
float seen(vec3 at, vec3 from, int layer) {
	vec3 way = at - from;
	float far = length(way);
	way /= max(far, 0.01);
	vec2 uv = vec2(atan(way.z, way.x) / PI2, acos(clamp(way.y, -1.0, 1.0)) / (PI2 * 0.5));
	float half_line = 0.5 / float(textureSize(sight, 0).y);
	uv.y = clamp(uv.y, half_line, 1.0 - half_line);
	float rock = 1.0 / max(textureLod(sight, vec3(uv, float(layer)), 0.0).r, 0.001);
	return 1.0 - smoothstep(0.35, 1.1, far - rock - 0.05 * far);
}

void fragment() {
	vec3 n = normalize(cross(dFdy(world), dFdx(world))); // Of the flat face.
	vec3 round_side = normalize(facing);
	n = dot(n, round_side) < 0.0 ? -n : n;
	vec3 s = abs(n);
	bool flat_down = s.y > 0.7;
	// The tile lies on the side of the world that the face looks to most.
	vec2 at = s.y > s.x && s.y > s.z ? world.xz : s.x > s.z ? world.zy : world.xy;
	vec2 grid = at / TILE * PIXELS;
	vec2 cell = floor(grid);
	vec2 off = ((cell + 0.5) - grid) * TILE / PIXELS;
	// The middle of this pixel, on the face.
	vec3 spot = world;
	if (s.y > s.x && s.y > s.z) {
		spot += vec3(off.x, -(n.x * off.x + n.z * off.y) / n.y, off.y);
	} else if (s.x > s.z) {
		spot += vec3(-(n.z * off.x + n.y * off.y) / n.x, off.y, off.x);
	} else {
		spot += vec3(off.x, off.y, -(n.x * off.x + n.y * off.y) / n.z);
	}
	vec2 uv = crisp(grid) / PIXELS;
	vec2 across = dFdx(at) / TILE;
	vec2 down = dFdy(at) / TILE;
	vec3 tile;
	if (flat_down && n.y > 0.0) {
		tile = textureGrad(floor_tile, uv, across, down).rgb / textureLod(floor_tile, uv, 9.0).rgb;
	} else {
		tile = textureGrad(wall_tile, uv, across, down).rgb / textureLod(wall_tile, uv, 9.0).rgb;
	}
	vec3 paint = COLOR.rgb * mix(vec3(1.0), tile, tile_strength);

	float light = shine(spot, round_side, lantern_place) * in_hand;
	for (int i = 0; i < torch_count; i++) {
		float its = shine(spot, round_side, torches[i]);
		if (its > 0.003) {
			light += its * seen(spot, torches[i].xyz, i);
		}
	}
	// A few even steps with a worn border between them.
	float worn = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	light = floor(min(light, 1.0) * steps + 0.35 + worn * 0.4) / steps;
	ALBEDO = paint * (dark + mix(far_light, near_light, clamp(light * 1.25, 0.0, 1.0)) * light * strength);
}
