// The fine twigs of the bare trees (cards cut from twig_atlas.png), moving with
// the same wind as the bark so they stay on their limbs
// (scripts/world/car_tree_detail.gd).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D twig_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wind : hint_range(0.0, 3.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.6;
global uniform float climate_wet;              // the rain (scripts/climate/climate.gd)

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec4 t = texture(twig_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb * mix(1.0, 0.75, max(wetness * 0.5, climate_wet));
	ALPHA = t.a;
	// Thin sprays disappear at a fixed half-opacity cutoff once a pixel
	// spans a whole branch. Use the shorter footprint axis for oblique
	// cards so nearly edge-on twigs do not form dark rectangular clumps.
	vec2 pixel = fwidth(UV) * vec2(textureSize(twig_tex, 0));
	float mip = log2(max(1.0, min(pixel.x, pixel.y)));
	ALPHA_SCISSOR_THRESHOLD = mix(0.48, 0.135, smoothstep(2.0, 6.0, mip));
	ROUGHNESS = mix(0.85, 0.5, max(wetness * 0.4, climate_wet));
	METALLIC = 0.0;
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.08, 0.06, 0.04);
}
