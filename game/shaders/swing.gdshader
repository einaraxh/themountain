shader_type spatial;
// A comic swing: see-through white with a brighter edge. The tail runs after the
// head until nothing is left.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float age = 0.0;
uniform float strength = 0.8;

void fragment() {
	// Already most of the way round in the first frame, to match the instant hit.
	float head = mix(0.7, 1.02, min(age * 3.0, 1.0));
	float tail = age * age * 1.05;
	float thin = smoothstep(0.35, 1.0, age);
	// Speed lines: the inner edge frays towards the tail.
	float strands = step(0.5, fract(UV.y * 3.0)) * 0.22 * (1.0 - UV.x);
	if (UV.x > head || UV.x < tail + strands || UV.y < thin * 0.8) {
		discard;
	}
	ALBEDO = vec3(1.0);
	ALPHA = strength * (UV.y > 0.85 ? 1.0 : 0.6) * (1.0 - age * 0.5);
}
