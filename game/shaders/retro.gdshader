shader_type spatial;
// Old console surfaces. Light is worked out per corner of each triangle instead of
// per pixel, corners snap to a coarse grid (the PS1 wobble), and rock can get a
// blocky or a smooth finish. Values are filled in by look.gd.
render_mode vertex_lighting, specular_disabled, cull_disabled;

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 1.0;
// Meshes from FacetBuilder: colours sit in the corners, and CUSTOM0 and CUSTOM1
// hold rounded-off normals and blended colours.
uniform bool faceted = false;
// 0 keeps hard facets, 1 is fully rounded.
uniform float roundness = 0.0;
uniform float color_blend = 0.0;
// Lines on screen that corners snap to. 0 is off.
uniform float snap_lines = 0.0;
// Size of one painted square in metres, and how strongly it shows. 0 is off.
uniform float grain_size = 0.25;
uniform float grain = 0.0;

varying vec3 spot;
varying vec3 side;

#include "res://shaders/painted.gdshaderinc"

void vertex() {
	vec3 facet = NORMAL;
	if (faceted) {
		COLOR.rgb = to_linear(mix(COLOR.rgb, CUSTOM1.rgb, color_blend));
		NORMAL = normalize(mix(NORMAL, CUSTOM0.xyz, roundness) + vec3(0.0, 0.0001, 0.0));
		spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		COLOR.rgb = vec3(1.0);
		spot = VERTEX * 2.0; // Small things get finer squares, and carry them along.
	}
	side = facet;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = IN_SHADOW_PASS ? clip : snapped(clip, snap_lines, VIEWPORT_SIZE);
}

void fragment() {
	vec3 paint = color * COLOR.rgb * grain_at(spot, side, grain_size, grain, -VERTEX.z);
	ALBEDO = paint;
	ROUGHNESS = 1.0;
	EMISSION = glow * glow_energy;
}
