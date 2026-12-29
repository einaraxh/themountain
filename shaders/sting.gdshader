shader_type canvas_item;
// Red from the edges of the screen when he is hurt. The middle stays clear.
void fragment() {
	vec2 out_from = abs(UV - 0.5) * 2.0;
	float edge = length(pow(out_from, vec2(2.4)));
	COLOR.a *= smoothstep(0.25, 1.25, edge);
}
