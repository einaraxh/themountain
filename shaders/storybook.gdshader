shader_type spatial;
// Flat paint: a surface is either lit or in shade, with one step in between.
render_mode specular_disabled, cull_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 1.0;
uniform bool faceted = false;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	COLOR.rgb = faceted ? to_linear(COLOR.rgb) : vec3(1.0);
}

void fragment() {
	ALBEDO = color * COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = glow * glow_energy;
}

void light() {
	float amount = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = smoothstep(0.08, 0.11, amount) * 0.45 + smoothstep(0.42, 0.45, amount) * 0.55;
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
