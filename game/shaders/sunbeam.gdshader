shader_type spatial;
// A shaft of light: brightest where you look through the middle, gone at the edges.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.75, 0.87, 1.0, 0.3);

void fragment() {
	float through = abs(dot(NORMAL, VIEW));
	ALBEDO = color.rgb;
	ALPHA = color.a * COLOR.a * through * through;
}
