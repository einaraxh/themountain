// The colour of the sky in one direction, so that far things can fade into exactly that.
uniform vec3 zenith : source_color = vec3(0.36, 0.56, 0.86);
uniform vec3 mid : source_color = vec3(0.66, 0.80, 0.95);
uniform vec3 horizon : source_color = vec3(0.93, 0.92, 0.90);
uniform vec3 haze : source_color = vec3(0.80, 0.87, 0.95);

vec3 sky_color(float height) {
	vec3 c = mix(horizon, mid, smoothstep(0.02, 0.25, height));
	c = mix(c, zenith, smoothstep(0.2, 0.9, height));
	return mix(haze, c, smoothstep(-0.03, 0.06, height));
}
