shader_type canvas_item;
// The last step for the retro looks: soften, tint, then squeeze the picture into
// fewer colours, with a dot pattern to hide the steps.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// Size in pixels of the picture before it is blown up to the window.
uniform vec2 picture = vec2(427.0, 240.0);
uniform float blur = 0.0;
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform vec3 tint = vec3(1.0);
// Steps per colour channel. 0 is off.
uniform float steps = 0.0;
uniform float dots = 1.0;
uniform int palette_size = 0;
uniform vec3 palette[16];

float bayer(ivec2 p) {
	const float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[(p.y & 3) * 4 + (p.x & 3)] + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 px = 1.0 / picture;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	if (blur > 0.0) {
		vec3 around = texture(screen, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen, SCREEN_UV - vec2(px.x, 0.0)).rgb
				+ texture(screen, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen, SCREEN_UV - vec2(0.0, px.y)).rgb;
		c = mix(c, around * 0.25, blur);
	}
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saturation);
	c = clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0) * tint;
	float dot_value = bayer(ivec2(SCREEN_UV * picture)) * dots;
	if (palette_size > 0) {
		c += dot_value * 0.1;
		float best = 1e9;
		vec3 pick = c;
		for (int i = 0; i < palette_size; i++) {
			vec3 d = (palette[i] - c) * vec3(0.55, 0.77, 0.4);
			float distance_squared = dot(d, d);
			if (distance_squared < best) {
				best = distance_squared;
				pick = palette[i];
			}
		}
		c = pick;
	} else if (steps > 0.0) {
		c = floor(c * steps + 0.5 + dot_value) / steps;
	}
	COLOR = vec4(c, 1.0);
}
