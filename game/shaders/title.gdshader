shader_type canvas_item;
// Warm light on top, orange through the face, copper along the foot.
uniform vec3 high : source_color = vec3(1.0, 0.88, 0.48);
uniform vec3 middle : source_color = vec3(1.0, 0.57, 0.15);
uniform vec3 low : source_color = vec3(0.70, 0.27, 0.09);
uniform vec3 gleam : source_color = vec3(1.0, 0.93, 0.76);
uniform bool rim = false;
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
		vec3 paint = mix(high, middle, smoothstep(0.09, 0.55, down));
		paint = mix(paint, low, smoothstep(0.53, 1.0, down));
		if (rim) {
			paint = mix(paint, gleam, mix(0.68, 0.26, clamp(down, 0.0, 1.0)));
		}
		float from = at.x + (at.y - span.x) * 0.55 - mix(-90.0, wide + 190.0, glint);
		COLOR.rgb = mix(paint, gleam, 0.52 * (1.0 - smoothstep(5.0, 26.0, abs(from))));
	}
}
