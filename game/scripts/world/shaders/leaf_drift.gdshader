shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The Blender mounds are 9 to 17 cm high. Let the bottom two rings
// dissolve into groups of leaves instead of a solid geometric outline.
uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D torn_edge : filter_linear_mipmap, repeat_enable;
uniform sampler2D water : filter_linear_mipmap, repeat_enable;
uniform float wetness = 0.6;

varying vec2 ground;
varying float height;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	height = VERTEX.y;
}

void fragment() {
	vec2 uv = ground * 0.73;
	vec3 dry = texture(leaf_arm, uv).rgb;
	float crest = smoothstep(0.007, 0.088, height);
	float leaves = texture(torn_edge, ground * 0.9).a;
	float wet = wetness * (1.0 - 0.42 * crest + 0.15 * texture(water, ground * 0.25).r);
	float edge = clamp(crest + leaves * 0.82, 0.0, 1.0);
	ALPHA = edge * smoothstep(0.0, 0.012, height);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	vec3 tint = mix(vec3(0.80, 0.84, 0.89), COLOR.rgb, 0.22);
	ALBEDO = texture(leaf_albedo, uv).rgb * tint * (1.0 - 0.31 * wet);
	NORMAL_MAP = texture(leaf_normal, uv).rgb;
	AO = dry.r * mix(0.63, 1.0, crest);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = clamp(dry.g - 0.26 * wet, 0.47, 0.96);
	SPECULAR = 0.24;
}
