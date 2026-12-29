shader_type spatial;
// Windows and lamp glass in the cloud harbour: dark until the light comes by.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 off : source_color = vec3(0.05, 0.06, 0.11);
uniform vec3 on : source_color = vec3(1.0, 0.62, 0.24);
uniform float energy = 1.7;
uniform float lamp_front = 1000.0;
uniform float cloud_level = -100.0; // Under the clouds only a glimmer is left.
uniform vec3 fog_color : source_color = vec3(0.4, 0.4, 0.6);

varying vec3 spot;
varying float mine;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 home = floor(MODEL_MATRIX[3].xyz * 1.7);
	mine = fract(sin(dot(home, vec3(12.9, 78.2, 37.7))) * 43758.5);
}

void fragment() {
	float lit = smoothstep(lamp_front - 1.0, lamp_front + 1.0, -spot.z - mine * 14.0);
	vec3 color = mix(off, on * energy * (0.75 + 0.5 * mine), lit);
	float deep = clamp((cloud_level - spot.y) * 0.16, 0.0, 1.0);
	ALBEDO = mix(color, fog_color, deep);
}
