shader_type spatial;
// The planking of the barge: painted colours, lit by the hour, with its own lantern.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 light : source_color = vec3(1.0);
uniform vec3 lamp_light : source_color = vec3(1.0, 0.6, 0.25);

varying vec3 local;
varying flat vec3 side;
varying flat vec3 outward;

#include "res://shaders/painted.gdshaderinc"

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	local = VERTEX;
	side = NORMAL;
	outward = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 paint = COLOR.rgb * grain_at(vec3(local.x, local.y, local.z * 0.2), side, 0.07, 0.35, -VERTEX.z);
	vec3 total = light * (0.72 + 0.38 * outward.y);
	vec3 to = vec3(0.0, 3.4, -7.15) - local;
	float far = length(to);
	total += lamp_light * 1.3 * max(1.0 - far / 11.0, 0.0) * (0.35 + 0.65 * max(dot(side, to / far), 0.0));
	ALBEDO = paint * total;
}
