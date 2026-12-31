shader_type spatial;
// PS1 surfaces with the light worked out beforehand. Rock and timber carry their
// light in CUSTOM0, put there by light_baker.gd. Everything else gets one tint for
// the whole object, looked up where it stands.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 1.0;
uniform bool faceted = false;
uniform float snap_lines = 0.0;
uniform float grain_size = 0.25;
uniform float grain = 0.0;
// Small painted textures on rock and timber instead of plain squares.
uniform bool textured = false;
uniform bool soft_pixels = false;
uniform float texture_strength = 1.0;
uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// How much darker loose things are painted towards their underside.
uniform float underside = 0.4;
instance uniform vec3 tint = vec3(1.0);
// Part of someone or something that moves about: the lantern gives each face one light.
instance uniform bool figure = false;

varying vec3 spot;
varying vec3 side;
varying vec3 light;
varying vec3 world;
varying vec3 world_side;
// One corner of the triangle, the same all over it.
varying flat vec3 corner;
// Loose things are painted darker towards their underside.
varying float upper;

#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/lantern.gdshaderinc"

void vertex() {
	side = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	corner = world;
	world_side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (faceted) {
		COLOR.rgb = to_linear(COLOR.rgb);
		light = CUSTOM0.rgb;
		spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		COLOR.rgb = vec3(1.0);
		float up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
		upper = mix(1.0 - underside, 1.0, up * 0.5 + 0.5);
		light = tint * upper;
		spot = VERTEX * 2.0;
	}
	POSITION = snapped(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), snap_lines, VIEWPORT_SIZE);
}

// Square pixels with clean edges at any distance, without shimmering.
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
	// At the rim of a triangle this can shoot off.
	return length(shift) < 0.12 ? at + shift : at;
}

void fragment() {
	vec3 paint = color * COLOR.rgb;
	if (textured && faceted) {
		vec2 uv = soft_pixels ? UV : crisp(UV, vec2(textureSize(textures, 0).xy));
		// The gradients of the plain UV keep the right mipmap across pixel edges.
		vec3 shade = textureGrad(textures, vec3(uv, UV2.x), dFdx(UV), dFdy(UV)).rgb / 0.2140;
		paint *= mix(vec3(1.0), shade, texture_strength);
	} else {
		paint *= grain_at(spot, side, grain_size, grain, -VERTEX.z);
	}
	vec3 lantern = vec3(0.0);
	if (figure) {
		lantern = lantern_on_face(corner) * upper;
	} else if (distance(world, lantern_place.xyz) < lantern_place.w + 0.2) {
		if (textured && faceted) {
			vec2 size = vec2(textureSize(textures, 0).xy);
			lantern = lantern_at(soft_pixels ? world : pixel_middle(world, UV, size), world_side, floor(UV * size), 0.0);
		} else {
			lantern = lantern_at(world, world_side, floor(spot.xy / grain_size) + floor(spot.zz / grain_size), 0.0);
		}
	}
	ALBEDO = paint * (light + lantern) + glow * glow_energy;
}
