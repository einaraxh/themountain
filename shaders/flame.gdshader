shader_type spatial;
// Fire cut like the rest of the game: a few tongues with flat sides, in three plain colours that
// follow the height. Each tongue has its own time in COLOR.r and how high it can reach in COLOR.g.
// UV.y is 0 at its foot and 1 at its tip.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 heart : source_color = vec3(1.0, 0.90, 0.55);
uniform vec3 middle : source_color = vec3(1.0, 0.60, 0.16);
uniform vec3 tip : source_color = vec3(0.90, 0.26, 0.09);

varying flat float side;

void vertex() {
	float own = COLOR.r * 40.0;
	float up = UV.y;
	// Flares up and sinks back, never in step with its neighbours.
	float high = 0.72 + 0.20 * sin(TIME * (5.0 + COLOR.r * 3.0) + own) + 0.12 * sin(TIME * 11.3 + own * 1.7);
	VERTEX.y *= high;
	float lick = up * up * 0.34 * COLOR.g;
	VERTEX.x += lick * (sin(TIME * 4.1 + own - up * 3.0) - 0.45);
	VERTEX.z += lick * sin(TIME * 3.3 + own * 2.3 - up * 2.5);
	side = COLOR.b;
}

void fragment() {
	vec3 paint = UV.y < 0.30 ? heart : UV.y < 0.62 ? middle : tip;
	ALBEDO = paint * mix(0.86, 1.08, side);
}
