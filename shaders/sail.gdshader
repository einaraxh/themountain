shader_type spatial;
// Square sail: hangs in folds, and bellies out towards the bow when the barge moves.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.5, 0.17, 0.15);
uniform vec3 mark : source_color = vec3(0.85, 0.72, 0.5);
uniform float fill = 0.0;
uniform vec3 light : source_color = vec3(1.0);

varying vec3 local;

void vertex() {
	vec2 at = vec2(VERTEX.x / 2.1, VERTEX.y / 1.7);
	float belly = (1.0 - at.x * at.x) * (1.0 - at.y * at.y);
	VERTEX.z -= belly * fill * 1.25;
	VERTEX.z += sin(at.x * 7.0 + TIME * 1.3) * 0.09 * (1.0 - fill) * (0.5 - at.y * 0.5) + sin(TIME * 5.0 + at.x * 3.0) * 0.02 * fill;
	VERTEX.x *= 1.0 - 0.1 * (0.5 - at.y * 0.5);
	local = vec3(at, belly);
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 paint = color * (abs(fract(local.x * 3.0) - 0.5) > 0.46 ? 0.72 : 1.0);
	// A hammer, as over the gate.
	vec2 p = local.xy * vec2(2.1, 1.7);
	if ((abs(p.x) < 0.13 && p.y > -1.0 && p.y < 0.5) || (abs(p.x) < 0.75 && p.y > 0.3 && p.y < 0.92)) paint = mark;
	ALBEDO = paint * light * (0.75 + 0.35 * abs(n.x + 0.4 * n.y) + 0.1 * local.z);
}
