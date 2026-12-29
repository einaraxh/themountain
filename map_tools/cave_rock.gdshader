shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
// Stage 2 of a cave (CaveMap): the painted light of platform.gdshader with a tile of stone over it, in
// hard pixels. The tile lies on the side of the world that a face looks to most.

// 128 pixels for 9 metres, as on every other tile.
const float TILE = 9.0;
const float PIXELS = 128.0;

uniform sampler2D wall_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_strength = 0.5;
// As in platform.gdshader.
uniform bool painted = true;
uniform bool lined = false;
uniform float line_darkness = 0.3;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 crisp(vec2 at) {
	vec2 edge = floor(at + 0.5);
	return edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5);
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 s = abs(n);
	vec2 at = s.y > s.x && s.y > s.z ? world.xz : s.x > s.z ? world.zy : world.xy;
	vec2 uv = crisp(at / TILE * PIXELS) / PIXELS;
	vec2 across = dFdx(at) / TILE;
	vec2 down = dFdy(at) / TILE;
	vec3 tile = n.y > 0.7
			? textureGrad(floor_tile, uv, across, down).rgb / textureLod(floor_tile, uv, 9.0).rgb
			: textureGrad(wall_tile, uv, across, down).rgb / textureLod(wall_tile, uv, 9.0).rgb;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), tile, tile_strength);
	if (lined) {
		vec3 to_side = vec3(UV, 1.0 - UV.x - UV.y);
		vec3 pixel = max(fwidth(to_side), vec3(0.00001));
		vec3 pixels = to_side / pixel;
		float line = 1.0 - smoothstep(0.4, 1.4, min(pixels.x, min(pixels.y, pixels.z)));
		line *= 1.0 - smoothstep(0.08, 0.3, max(pixel.x, max(pixel.y, pixel.z)));
		ALBEDO *= 1.0 - line_darkness * line;
	}
	ROUGHNESS = 1.0;
}
