shader_type spatial;
// Ground, rock, stone and timber in the basin. Painted textures in hard pixels. The sun
// and its shadows are real, but land on whole texture pixels, so they look painted too.
// COLOR.a is how open a corner lies to the sky: nooks and halls are darker.
render_mode specular_disabled, cull_disabled;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float texture_strength = 0.75;
// Light that comes back up from the ground.
uniform vec3 bounce : source_color = vec3(0.45, 0.36, 0.22);
uniform float bounce_strength = 0.35;

varying vec3 world;
varying flat vec3 world_side;

#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/lantern.gdshaderinc"

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_side = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec2 crisp(vec2 uv, vec2 size) {
	vec2 at = uv * size;
	vec2 edge = floor(at + 0.5);
	return (edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / size;
}

// The middle of the texture pixel this point is in, so that each pixel gets one light.
vec3 pixel_middle(vec3 at, vec2 uv, vec2 size) {
	vec2 off = (floor(uv * size) + 0.5) / size - uv;
	vec2 across = dFdx(uv);
	vec2 down = dFdy(uv);
	float area = across.x * down.y - across.y * down.x;
	if (abs(area) < 1e-12) {
		return at;
	}
	vec2 go = vec2(off.x * down.y - off.y * down.x, off.y * across.x - off.x * across.y) / area;
	vec3 shift = dFdx(at) * go.x + dFdy(at) * go.y;
	return length(shift) < 0.12 ? at + shift : at;
}

void fragment() {
	vec2 size = vec2(textureSize(textures, 0).xy);
	vec2 uv = crisp(UV, size);
	vec3 grain = textureGrad(textures, vec3(uv, UV2.x), dFdx(UV), dFdy(UV)).rgb / 0.2140;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), grain, texture_strength);
	ROUGHNESS = 1.0;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	vec3 middle = pixel_middle(world, UV, size);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(middle, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_side, 0.0)).xyz);
	EMISSION = ALBEDO * bounce * bounce_strength * (0.5 - 0.5 * world_side.y) * COLOR.a;
	if (distance(world, lantern_place.xyz) < lantern_place.w + 0.2) {
		EMISSION += ALBEDO * lantern_at(middle, world_side, floor(UV * size), 0.0);
	}
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
