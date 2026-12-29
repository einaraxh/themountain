shader_type spatial;
// Falling water in the same blocky style as the painted rock: streaks in square pixels
// that fall at different speeds, with a ragged edge.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.42, 0.66, 0.82);
uniform vec3 foam : source_color = vec3(0.95, 0.97, 1.0);
uniform float speed = 9.0;
uniform float pixel = 0.16;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	float column = floor(UV.x / pixel);
	float fall = UV.y - TIME * speed * (0.75 + 0.5 * hash(vec2(column, 3.0)));
	float row = floor(fall / (pixel * 7.0));
	float streak = hash(vec2(column, row)) * 0.6 + hash(vec2(floor(column / 3.0), floor(fall / (pixel * 22.0)))) * 0.4;
	float edge = min(UV2.x, 1.0 - UV2.x);
	if (edge < 0.16 * hash(vec2(column, row + 7.0))) {
		discard;
	}
	ALBEDO = mix(deep, foam, floor(smoothstep(0.25, 0.85, streak) * 4.0 + 0.5) / 4.0);
}
