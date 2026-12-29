// Shared by the retro surfaces: the wobble and the blocky paint.

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Moves a corner to the nearest point of a coarse grid on the screen.
vec4 snapped(vec4 clip, float lines, vec2 screen) {
	if (lines > 0.0 && clip.w > 0.05) {
		vec2 grid = vec2(lines * screen.x / screen.y, lines) * 0.5;
		clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	}
	return clip;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float painted(vec2 at) {
	// Small speckles, with a few larger patches underneath.
	return hash(floor(at)) * 0.65 + hash(floor(at / 3.0) + 17.0) * 0.27 + hash(floor(at / 9.0) + 5.0) * 0.08;
}

// Squares fade out in the distance, where they would only flicker.
float grain_at(vec3 place, vec3 facing, float size, float strength, float away) {
	vec3 s = abs(facing);
	vec2 at = s.y > s.x && s.y > s.z ? place.xz : s.x > s.z ? place.zy : place.xy;
	return 1.0 + (painted(at / size) - 0.5) * strength * (1.0 - smoothstep(30.0, 90.0, away));
}
