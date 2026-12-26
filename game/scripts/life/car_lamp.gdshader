// A coloured lens of a car: tail lamp, turn signal, light bar (life/car_looks.gd).
// It is moulded in flutes a few millimetres wide, which break up what it
// reflects by day and the light of its bulb by night. The bulb is behind the
// middle of the lens (UV 0..1 across it; a small marker has none and is lit evenly).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 lens : source_color = vec4(0.33, 0.012, 0.012, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.03, 0.02, 1.0);
uniform float energy = 0.0;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	bool end = abs(n.x) > abs(n.z);
	vec2 p = vec2(end ? at.z : at.x, at.y) * vec2(150.0, 62.0);
	vec2 cell = fract(p) * 2.0 - 1.0;
	float near = 1.0 - smoothstep(0.25, 0.9, max(fwidth(p.x), fwidth(p.y)));       // too fine to see from further off
	vec3 across = end ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 bent = normalize(n + (across * cell.x * 0.42 + vec3(0.0, 1.0, 0.0) * cell.y * 0.20) * near);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	float flute = mix(0.62, 1.0 - 0.75 * cell.x * cell.x, near);
	vec2 off = (UV - 0.5) * vec2(2.3, 1.7);
	float bulb = UV.x + UV.y > 0.0005 ? 0.30 + 1.25 * exp(-2.6 * dot(off, off)) : 0.8;
	ALBEDO = lens.rgb * (0.65 + 0.75 * flute);
	EMISSION = light.rgb * energy * bulb * (0.45 + 0.9 * flute);
	ROUGHNESS = 0.14;
	SPECULAR = 0.6;
}
