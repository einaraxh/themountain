shader_type canvas_item;
// Darkens and blurs what is behind the menu, more on the left where the words are.
uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 night : source_color = vec3(0.045, 0.06, 0.105);
uniform float blur = 2.4;
uniform float dark_left = 0.86;
uniform float dark_right = 0.3;
// How much of the dark has come, 0 to 1. For fading it in.
uniform float shown = 1.0;

void fragment() {
	vec3 view = vec3(0.0);
	if (blur > 0.0) {
		// Four taps between the steps of the small copies, or it looks like tiles.
		vec2 step = SCREEN_PIXEL_SIZE * exp2(blur) * 0.75;
		for (int i = 0; i < 4; i++) {
			vec2 off = vec2(i % 2 == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0);
			view += textureLod(behind, SCREEN_UV + off * step, blur).rgb * 0.25;
		}
	} else {
		view = textureLod(behind, SCREEN_UV, 0.0).rgb;
	}
	float dark = mix(dark_left, dark_right, smoothstep(0.05, 0.75, UV.x));
	COLOR = vec4(mix(view, night, dark * shown), 1.0);
}
