// The bark of the trees in projects/09-nature, moving with the same wind as the
// leaves on it.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

global uniform float climate_wet;

uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tile = vec2(1.0, 0.55);
uniform vec3 tint = vec3(1.0);
uniform float wind : hint_range(0.0, 3.0) = 1.0;

varying float hgt;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = w.y - base.y;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec3 t = texture(bark_tex, UV * tile).rgb;
	// the foot of an old trunk is dark
	float foot = 1.0 - smoothstep(0.1, 1.1, hgt);
	ALBEDO = t * tint * COLOR.rgb * mix(1.0, 0.45, foot) * mix(0.92, 0.70, climate_wet);
	NORMAL_MAP = texture(bark_nrm, UV * tile).rgb;
	ROUGHNESS = mix(0.72, 0.38, climate_wet);
	SPECULAR = 0.35;
}
