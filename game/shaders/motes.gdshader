shader_type spatial;
// Snowflakes or dust in a box of air that follows the camera. A mote that leaves
// the box on one side comes back on the other, so the air is always evenly filled.
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;

const int MOST_LAMPS = 8;

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 area = vec3(24.0, 16.0, 24.0);
uniform vec3 drift = vec3(0.0, -1.0, 0.0);
uniform float sway = 0.3;
uniform float size = 0.03;
uniform float opacity = 0.9;
// Dust shows where lamps reach it. xyz is the place, w how far the lamp reaches.
uniform bool lit_by_lamps = false;
uniform int lamp_count = 0;
uniform vec4 lamps[MOST_LAMPS];
uniform vec3 lamp_colors[MOST_LAMPS];

#include "res://shaders/lantern.gdshaderinc"

varying flat vec3 light;
varying flat float strength;

vec3 scatter(int id) {
	uvec3 n = uvec3(uint(id)) * uvec3(1597334677u, 3812015801u, 2798796415u);
	n = (uvec3(n.x ^ n.y ^ n.z) ^ (n >> uvec3(15u))) * uvec3(1597334677u, 3812015801u, 2798796415u);
	return vec3(n >> uvec3(8u)) / 16777216.0;
}

void vertex() {
	vec3 chance = scatter(INSTANCE_ID + 1);
	vec3 phase = chance.yzx * TAU;
	// The speed needs a chance of its own. If it followed the starting height, higher
	// motes would fall faster and all catch up with the lower ones in a single layer.
	float speed = mix(0.7, 1.3, scatter(INSTANCE_ID + 7001).x);
	vec3 place = chance * area + drift * TIME * speed;
	place += sin(phase + TIME * mix(vec3(0.4), vec3(1.1), chance.zxy)) * sway;
	vec3 offset = mod(place - CAMERA_POSITION_WORLD, area) - area * 0.5;
	vec3 world = CAMERA_POSITION_WORLD + offset;

	light = color;
	if (lit_by_lamps) {
		light = vec3(0.0);
		for (int i = 0; i < lamp_count; i++) {
			float near = max(1.0 - distance(world, lamps[i].xyz) / lamps[i].w, 0.0);
			light += color * lamp_colors[i] * near * near;
		}
		float close = max(1.0 - distance(world, lantern_place.xyz) / max(lantern_place.w, 0.001), 0.0);
		light += color * lantern_color * 1.4 * close * close;
	}
	// Come and go softly at the sides of the box, and right in front of the camera.
	vec3 edge = abs(offset) / (area * 0.5);
	strength = 1.0 - smoothstep(0.75, 1.0, max(edge.x, max(edge.y, edge.z)));
	strength *= smoothstep(0.6, 2.0, length(offset));

	vec3 center = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Never smaller than a pixel or so, which would flicker; fainter instead.
	float wide = size * mix(0.6, 1.4, chance.x);
	float least = 1.5 * 2.0 * max(-center.z, 0.0) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	strength *= min(wide / max(least, 0.0001), 1.0);
	VERTEX = center + vec3(VERTEX.xy * max(wide, least), 0.0);
}

void fragment() {
	ALBEDO = light;
	ALPHA = strength * opacity * (lit_by_lamps ? min(max(light.r, max(light.g, light.b)), 1.0) : 1.0);
}
