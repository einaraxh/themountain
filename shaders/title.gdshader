shader_type canvas_item;
// The letters of the title: from orange down to a dark red, with most of the change across the
// middle. The outline and the shadow keep their own colour.
// Now and then a gleam passes over them.
uniform vec3 high : source_color = vec3(0.98, 0.58, 0.18);
uniform vec3 low : source_color = vec3(0.62, 0.10, 0.09);
// Where on the letters the change begins and ends, 0 is the top. Closer together is sharper.
uniform vec2 change = vec2(0.22, 0.92);
uniform vec3 gleam : source_color = vec3(1.0, 0.93, 0.76);
// Where the letters begin and end, up and down, and how wide the word is, in pixels.
uniform vec2 span = vec2(20.0, 140.0);
uniform float wide = 700.0;
// How far the gleam has come, 0 to 1. At both ends it is outside.
uniform float glint = 0.0;

varying vec2 at;
varying float ink;

void vertex() {
	at = VERTEX;
	ink = COLOR.r;
}

void fragment() {
	if (ink > 0.5) {
		float down = (at.y - span.x) / (span.y - span.x);
		vec3 paint = mix(high, low, smoothstep(change.x, change.y, down));
		float from = at.x + (at.y - span.x) * 0.55 - mix(-90.0, wide + 190.0, glint);
		COLOR.rgb = mix(paint, gleam, 0.85 * (1.0 - smoothstep(10.0, 34.0, abs(from))));
	}
}
