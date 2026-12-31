shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
// Matte. From far away it is kept a line or two wide, instead of disappearing.

uniform vec3 color : source_color = vec3(1.0);
uniform float half_width = 0.06;
uniform float least = 0.0009; // Of the distance.

void vertex() {
	float away = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	VERTEX += NORMAL * max(least * away - half_width, 0.0);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
