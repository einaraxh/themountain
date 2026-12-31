shader_type spatial;
// Rock and masonry in the cloud harbour. How much of each light reaches a corner is
// painted in (CUSTOM0, see painted_builder.gd); the colours of the lights change with
// the dawn, and are set by harbour_air.gd.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sky_light : source_color = vec3(0.3, 0.35, 0.6);
uniform vec3 bounce : source_color = vec3(0.3, 0.3, 0.5); // From the clouds, up.
uniform vec3 dawn_side : source_color = vec3(0.3, 0.2, 0.3); // The glow in the north.
uniform vec3 sun_light : source_color = vec3(1.0, 0.7, 0.4);
uniform float sun_over = 0.0; // Over the rim, onto the peaks.
uniform float sun_through = 0.0; // Through the open gate.
uniform vec3 lamp_light : source_color = vec3(1.0, 0.6, 0.25);
uniform float lamp_front = 1000.0; // Lamps on this side (greater z) are still out.
uniform float lamp_strength = 1.6;
uniform float texture_strength = 0.6;
uniform vec4 lantern = vec4(0.0); // The barge's own: place and strength.

varying vec3 spot;
varying vec4 light;
varying flat vec3 outward;

#include "res://shaders/painted.gdshaderinc"

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	light = CUSTOM0;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outward = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec2 crisp(vec2 uv, vec2 size) {
	vec2 at = uv * size;
	vec2 edge = floor(at + 0.5);
	return (edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / size;
}

void fragment() {
	vec2 uv = crisp(UV, vec2(textureSize(textures, 0).xy));
	vec3 grain = textureGrad(textures, vec3(uv, UV2.x), dFdx(UV), dFdy(UV)).rgb / 0.2140;
	vec3 paint = COLOR.rgb * mix(vec3(1.0), grain, texture_strength);
	vec3 total = mix(bounce, sky_light, outward.y * 0.5 + 0.5) * light.b;
	total += dawn_side * max(-outward.z * 0.8 + 0.2, 0.0) * light.b;
	total += sun_light * (light.g * sun_over + light.r * sun_through);
	total += lamp_light * light.a * lamp_strength * smoothstep(lamp_front - 6.0, lamp_front + 6.0, -spot.z);
	vec3 to_lantern = lantern.xyz - spot;
	float far = length(to_lantern);
	float fade = max(1.0 - far * far / 196.0, 0.0);
	total += lamp_light * lantern.w * fade * fade * max(dot(outward, to_lantern / far), 0.0) / max(far * 0.35, 1.0);
	ALBEDO = paint * total;
}
