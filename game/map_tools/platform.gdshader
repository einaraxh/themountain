shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
// Matte, one colour for the top and one for the walls. A stream (MapStream) is only paint: it
// colours what lies under its line, walls too, so that it falls where the ground does.

const int MOST = 128;

uniform vec3 top_color : source_color = vec3(0.5);
uniform vec3 wall_color : source_color = vec3(0.4);
uniform vec3 stream_color : source_color = vec3(0.29, 0.43, 0.49);
uniform vec3 fall_color : source_color = vec3(0.42, 0.57, 0.63);
// The finished surface (MapSkin) has the colour of each place painted on it.
uniform bool painted = false;
// Draws a thin line along every side of every triangle. UV has to say where in it a place is.
uniform bool lined = false;
uniform float line_darkness = 0.3;
uniform vec2 stream[MOST];
uniform int stream_points = 0;
uniform float stream_half_width = 3.0;
// Its corners on the map, X and Z.
uniform vec4 stream_box = vec4(0.0);

varying float up;
varying vec2 place;

void vertex() {
	up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

bool in_stream() {
	if (stream_points < 2 || any(lessThan(place, stream_box.xy)) || any(greaterThan(place, stream_box.zw))) {
		return false;
	}
	float nearest = 1e9;
	for (int i = 1; i < stream_points; i++) {
		vec2 along = stream[i] - stream[i - 1];
		vec2 off = place - stream[i - 1];
		off -= along * clamp(dot(off, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
		nearest = min(nearest, dot(off, off));
	}
	return nearest < stream_half_width * stream_half_width;
}

void fragment() {
	bool top = up > 0.7;
	ALBEDO = painted ? COLOR.rgb : (top ? top_color : wall_color);
	if (in_stream()) {
		ALBEDO = top ? stream_color : fall_color;
	}
	if (lined) {
		vec3 to_side = vec3(UV, 1.0 - UV.x - UV.y);
		vec3 pixel = max(fwidth(to_side), vec3(0.00001));
		vec3 pixels = to_side / pixel;
		float line = 1.0 - smoothstep(0.4, 1.4, min(pixels.x, min(pixels.y, pixels.z)));
		// Far off, where they would only be a grey mist, they fade away.
		line *= 1.0 - smoothstep(0.08, 0.3, max(pixel.x, max(pixel.y, pixel.z)));
		ALBEDO *= 1.0 - line_darkness * line;
	}
	ROUGHNESS = 1.0;
}
