shader_type sky;

#include "res://shaders/sky_color.gdshaderinc"

void sky() {
	COLOR = sky_color(EYEDIR.y);
	if (LIGHT0_ENABLED) {
		COLOR += vec3(1.0, 0.85, 0.6) * pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 60.0) * 0.35;
	}
}
