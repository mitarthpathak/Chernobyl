// A tree too far off to be worth its leaves: its picture on two crossed cards
// (tree_cards.png), lit as a round crown. One mesh for every kind: the
// instance says which picture it wears (nature_kit.gd, `far_cell`).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_disabled;

global uniform vec4 climate_wind;
global uniform float climate_snow;

uniform sampler2D cards : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 sheet = vec2(7.0, 3.0);

varying vec3 round_nrm;
varying vec3 tone;

void vertex() {
	// INSTANCE_CUSTOM: the picture's number, half the card's width and its
	// height as shares of the picture, and a throw of the dice
	float cell = floor(INSTANCE_CUSTOM.x + 0.5);
	vec2 at = vec2(mod(cell, sheet.x), floor(cell / sheet.x));
	vec2 side = VERTEX.xz;
	float out_x = side.x + side.y;                     // -1 at one edge, 1 at the other
	UV = (at + vec2(0.5 + INSTANCE_CUSTOM.y * out_x, 1.0 - INSTANCE_CUSTOM.z * VERTEX.y)) / sheet;
	vec3 base = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	float ph = dot(base.xz, vec2(0.173, 0.291));
	float gust = 0.55 + 0.45 * sin(TIME * 0.31 + ph * 0.3) * sin(TIME * 0.127);
	float lean = 0.0016 * h * h * climate_wind.z * (0.6 * sin(TIME * 0.61 + ph) + 0.9 * gust);
	// which way out of the crown this corner is
	vec3 away = normalize(vec3(side.x, 0.15 + 0.95 * VERTEX.y, side.y));
	round_nrm = normalize((VIEW_MATRIX * vec4(normalize(mat3(MODEL_MATRIX) * away), 0.0)).xyz);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(climate_wind.x, 0.0, climate_wind.y) * lean;
	// a crown shades most of its own leaves; a picture does not, so it is darker to begin with
	tone = mix(vec3(0.36, 0.39, 0.42), vec3(0.56, 0.52, 0.47), INSTANCE_CUSTOM.w) * mix(0.62, 1.12, VERTEX.y);
}

void fragment() {
	vec4 t = texture(cards, UV);
	float mip = log2(max(1.0, length(fwidth(UV)) * float(textureSize(cards, 0).x)));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.42, 0.20, smoothstep(1.0, 4.0, mip));
	vec3 n = normalize(round_nrm);
	NORMAL = n;
	float white = climate_snow * smoothstep(0.05, 0.7, (INV_VIEW_MATRIX * vec4(n, 0.0)).y) * 0.55;
	ALBEDO = mix(t.rgb * tone, vec3(0.78, 0.82, 0.88), white);
	ROUGHNESS = 0.95;
	AO = 0.72;
}
