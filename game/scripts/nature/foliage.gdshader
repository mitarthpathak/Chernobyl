// Leaves and needles of the trees in projects/09-nature: sprays cut from
// foliage.png, moving with the same wind as their limbs.
// Vertex colour: tint, and in alpha how far from the heart of the crown a leaf
// is: the inside is darker and gets less of the sky. The mesh's normals point
// out of the crown, so it is lit as one round thing and not as a heap of cards.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

global uniform float climate_wet;
global uniform float climate_snow;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind : hint_range(0.0, 3.0) = 1.0;

varying float depth;
varying float up;
varying float needles;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 off = tree_wind(w - base, base, TIME, wind);
	// and every spray shivers on its own
	float ph = dot(VERTEX, vec3(3.1, 2.3, 4.7)) + dot(base.xz, vec2(0.7, 1.3));
	float hard = 0.5 + 0.5 * climate_wind.z;
	off += vec3(sin(TIME * 3.7 + ph), sin(TIME * 4.9 + ph * 1.7) * 0.7, cos(TIME * 4.1 + ph * 1.3)) * 0.018 * hard * (0.4 + climate_wind.w);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	depth = COLOR.a;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	needles = step(0.5, UV.y);
}

void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float inside = mix(0.42, 1.0, smoothstep(0.15, 0.95, depth));
	vec3 col = t.rgb * COLOR.rgb * inside;
	col *= mix(1.0, 0.72, climate_wet);
	// snow stays on the boughs that face up, most of all on needles
	float lum = dot(t.rgb, vec3(0.333));
	float white = climate_snow * smoothstep(-0.1, 0.55, up + (depth - 0.6) * 0.5) * mix(0.45, 0.85, needles);
	white *= smoothstep(0.02, 0.16, lum + 0.05);
	ALBEDO = mix(col, vec3(0.80, 0.84, 0.90), white * 0.8);
	ALPHA = t.a;
	// thin needles vanish at a fixed cut-off once a pixel spans several of them
	vec2 pixel = fwidth(UV) * vec2(textureSize(leaf_tex, 0));
	float mip = log2(max(1.0, min(pixel.x, pixel.y)));
	ALPHA_SCISSOR_THRESHOLD = mix(0.46, 0.18, smoothstep(1.0, 4.5, mip));
	NORMAL_MAP = texture(leaf_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = mix(0.82, 0.42, climate_wet);
	SPECULAR = 0.3;
	AO = mix(0.45, 1.0, smoothstep(0.1, 0.9, depth));
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = mix(vec3(0.34, 0.20, 0.08), vec3(0.05, 0.07, 0.03), needles);
}
