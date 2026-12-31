// The lantern the dwarf holds. lantern_tool.gd says where it is.
global uniform vec4 lantern_place; // w is how far it shines, 0 when it is out.
global uniform vec3 lantern_color;

// Three zones of even light. How far the first two reach, as a share of the whole, and
// how bright the outer two are next to the first.
const float LANTERN_CENTRE = 0.32;
const float LANTERN_MIDDLE = 0.64;
const float LANTERN_MIDDLE_LIGHT = 0.45;
const float LANTERN_EDGE_LIGHT = 0.14;
// On figures, what is this close to it, in metres, gets a little more.
const float LANTERN_CLOSE = 0.62;
const float LANTERN_CLOSE_LIGHT = 1.3;

float lantern_zone(float share) {
	return share < LANTERN_CENTRE ? 1.0 : share < LANTERN_MIDDLE ? LANTERN_MIDDLE_LIGHT : share < 1.0 ? LANTERN_EDGE_LIGHT : 0.0;
}

// `pixel` is any whole number per texture pixel: the border between two zones is worn, so
// that it follows the pixels instead of drawing a clean ring. Distance decides how bright
// it is. The angle only keeps what faces away dark, from 90 degrees on, or later with `wrap`.
vec3 lantern_at(vec3 at, vec3 normal, vec2 pixel, float wrap) {
	vec3 to = lantern_place.xyz - at;
	float far = length(to);
	if (far >= lantern_place.w) {
		return vec3(0.0);
	}
	float worn = fract(sin(dot(pixel, vec2(12.9898, 78.233))) * 43758.5453);
	if (dot(normal, to / max(far, 0.001)) + wrap < worn * 0.025) {
		return vec3(0.0);
	}
	return lantern_color * lantern_zone(far / lantern_place.w + worn * 0.08);
}

// The same for a face of a figure: one flat light, whichever way it is turned.
vec3 lantern_on_face(vec3 at) {
	float far = distance(at, lantern_place.xyz);
	if (far >= lantern_place.w) {
		return vec3(0.0);
	}
	return lantern_color * lantern_zone(far / lantern_place.w) * (far < LANTERN_CLOSE ? LANTERN_CLOSE_LIGHT : 1.0);
}
