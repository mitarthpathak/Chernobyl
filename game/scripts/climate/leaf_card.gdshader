// One dry leaf from the photo sheet (4 x 4: maple, oak, birch), for falling_leaves.gd.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float climate_wet;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;

varying vec2 cell;

void vertex() {
	float c = floor(INSTANCE_CUSTOM.z + 0.5);
	cell = vec2(mod(c, 4.0), floor(c * 0.25)) * 0.25;
}

void fragment() {
	vec4 t = texture(leaf_tex, cell + clamp(UV, vec2(0.02), vec2(0.98)) * 0.25);
	ALBEDO = t.rgb * COLOR.rgb * mix(0.85, 0.6, climate_wet);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = mix(0.85, 0.4, climate_wet);
	SPECULAR = 0.35;
	BACKLIGHT = vec3(0.25, 0.16, 0.07);
}
