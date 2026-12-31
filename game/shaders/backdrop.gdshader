shader_type canvas_item;
// The picture on the title screen: drifts slowly, with a little snow in front of it.
uniform vec2 area = vec2(1600.0, 900.0);

float chance(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

// One layer of square flakes, `cell` pixels between them.
float flakes(vec2 at, float cell, float wide, float speed) {
	at += vec2(sin(TIME * 0.17 + cell) * 22.0 - TIME * speed * 0.35, -TIME * speed);
	vec2 box = floor(at / cell);
	float luck = chance(box);
	vec2 middle = 0.2 + 0.6 * vec2(chance(box + 7.3), chance(box + 19.1));
	middle.x += sin(TIME * (0.4 + luck) + luck * 40.0) * 0.12;
	vec2 away = abs(fract(at / cell) - middle) * cell;
	return step(max(away.x, away.y), wide * (0.6 + 0.4 * luck)) * step(luck, 0.55) * (0.35 + 0.65 * chance(box + 3.7));
}

void fragment() {
	float close = 1.045 + 0.012 * sin(TIME * 0.05);
	vec2 uv = (UV - 0.5) / close + 0.5 + vec2(sin(TIME * 0.041), cos(TIME * 0.033)) * 0.012;
	COLOR = texture(TEXTURE, uv);
	vec2 at = UV * area;
	float snow = flakes(at, 61.0, 1.5, 17.0) * 0.45 + flakes(at + 400.0, 117.0, 2.3, 31.0) * 0.7 + flakes(at + 900.0, 263.0, 4.0, 55.0) * 0.8;
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.97, 0.92), min(snow, 0.9));
}
