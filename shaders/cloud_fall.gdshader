shader_type spatial;
// Clouds pouring in over the threshold of the gate and down onto the lower ones.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_always;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 lit : source_color = vec3(0.5, 0.5, 0.75);
uniform vec3 shade : source_color = vec3(0.2, 0.22, 0.45);
uniform vec3 sun : source_color = vec3(1.0, 0.7, 0.4);
uniform float sun_through = 0.0;
uniform float clock = 0.0;
uniform float flow = 0.0;
uniform float drop = 24.0;

varying vec3 world;
varying float down;

void vertex() {
	// Flat over the sill, then a long bend down.
	float t = VERTEX.z;
	float x = VERTEX.x;
	down = t;
	float bend = pow(t, 1.8);
	float y = 0.2 - (drop + 1.5) * bend;
	float z = t * 9.0 + 13.0 * sqrt(t) * (0.4 + 0.6 * clamp(drop / 24.0, 0.0, 1.0));
	float roll = sin(t * 26.0 - clock * 7.0 + x * 0.5) * 0.7 + sin(x * 1.1 + t * 9.0 - clock * 4.0) * 0.8;
	VERTEX = vec3(x * (1.0 + t * 0.55), y + roll * 0.6 * flow, z + roll * (0.3 + t));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(world), dFdx(world)));
	if (n.z < 0.0) n = -n;
	float light = smoothstep(-0.2, 1.0, n.y * 0.8 + 0.3 * sin(down * 40.0 - clock * 9.0 + world.x));
	vec3 color = mix(shade, lit, light) + sun * sun_through * light * 0.5;
	ALBEDO = color;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float behind = -view.z / view.w + VERTEX.z;
	ALPHA = smoothstep(0.0, 2.5, behind) * smoothstep(0.0, 0.5, flow) * 0.95;
}
