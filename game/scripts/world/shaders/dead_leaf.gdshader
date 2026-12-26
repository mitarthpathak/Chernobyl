// The last dead leaves hanging on in the bare crowns: local MultiMeshes of small
// cards (scripts/world/car_tree_detail.gd). INSTANCE_CUSTOM holds the foot of
// the leaf's tree (xyz), so it moves with that tree's wind, and which of the
// sixteen leaves of gen/dead_leaves_atlas.png it shows (w, 0..15), plus a
// fraction for its phase.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/world/shaders/detail.gdshaderinc"

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness : hint_range(0.0, 1.0) = 0.6;
uniform float wind : hint_range(0.0, 3.0) = 1.0;

varying vec2 cell_uv;
varying float shade;

// Stalk positions inside the sixteen photographed cells. The maple in cell
// one is upside down. Pivot the flutter at the stalk, clear of the padding.
const vec2 stalk[16] = vec2[16](
	vec2(0.514, 0.088), vec2(0.475, 0.934), vec2(0.553, 0.074), vec2(0.502, 0.092),
	vec2(0.540, 0.061), vec2(0.506, 0.057), vec2(0.482, 0.062), vec2(0.480, 0.057),
	vec2(0.490, 0.049), vec2(0.509, 0.059), vec2(0.515, 0.041), vec2(0.487, 0.082),
	vec2(0.519, 0.059), vec2(0.496, 0.064), vec2(0.496, 0.049), vec2(0.487, 0.088)
);

void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz;
	float cell = floor(INSTANCE_CUSTOM.w);
	float ph = fract(INSTANCE_CUSTOM.w) * 40.0;
	cell_uv = vec2(mod(cell, 4.0), floor(cell / 4.0)) * 0.25;
	shade = 0.75 + fract(INSTANCE_CUSTOM.w * 7.31) * 0.35;
	vec2 pivot = stalk[clamp(int(cell), 0, 15)];
	VERTEX.xy += vec2(0.5 - pivot.x, pivot.y);
	if (pivot.y > 0.5) { VERTEX.xy = -VERTEX.xy; }
	// Flutter on the stalk, then go with the tree.
	float flap = sin(TIME * 5.3 + ph) * 0.5 + sin(TIME * 8.9 + ph * 1.7) * 0.3;
	VERTEX += NORMAL * flap * 0.35 * (-VERTEX.y) * wind;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * tree_wind(w - base, base, TIME, wind);
}

void fragment() {
	vec4 t = texture(leaf_tex, cell_uv + UV * 0.25);
	ALBEDO = t.rgb * shade * (1.0 - 0.22 * wetness);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.86 - 0.24 * wetness;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.45, 0.28, 0.1);
}
