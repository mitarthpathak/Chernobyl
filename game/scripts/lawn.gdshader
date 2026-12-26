shader_type spatial;

// The mesh carries Blender's wear mask in alpha and the tint of each lot
// in RGB. The mill road and distant terrain share these world coordinates.
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D water : filter_linear_mipmap, repeat_enable;
uniform float grass_size = 2.5;
uniform float leaf_amount : hint_range(0.0, 1.0) = 0.35;
uniform float tint_gain = 0.8;
uniform float wetness = 0.6;
uniform bool detailed = true;
uniform bool painted = true;

varying vec2 world;

vec2 turn(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Rotate a normal back with the patch of ground it came from.
vec3 normal_at(sampler2D map, vec2 uv, float angle) {
	vec2 xy = texture(map, uv).rg - 0.5;
	return vec3(turn(xy, -angle) + 0.5, 1.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float slow = smoothstep(0.078, 0.385, texture(water, world * 0.035, 1.5).r);
	float fine = smoothstep(0.08, 0.39, texture(water, world * 0.23 + vec2(0.37, 0.61)).r);
	vec2 g = world / grass_size;
	vec3 hay = texture(grass_albedo, g).rgb;
	vec3 relief = texture(grass_normal, g).rgb;
	vec2 response = texture(grass_arm, g).rg;
	if (detailed) {
		vec2 other = turn(g, 0.83) / 1.62;
		float clump = smoothstep(0.34, 0.67, slow);
		hay = mix(hay, texture(grass_albedo, other).rgb, clump);
		relief = mix(relief, normal_at(grass_normal, other, 0.83), clump);
		response = mix(response, texture(grass_arm, other).rg, clump);
	}
	hay *= COLOR.rgb * tint_gain;
	vec2 d = turn(world, 0.4) / 2.0;
	vec2 l = turn(world, 1.9) / 1.8;
	float wear = painted ? COLOR.a : 0.6 * (1.0 - slow);
	float bare = smoothstep(0.39, 0.72, wear + (fine - 0.5) * 0.39);
	float bank = slow * 0.63 + fine * 0.37 + leaf_amount;
	// Break the blend on individual leaves instead of dissolving the
	// whole picture evenly into the grass.
	vec3 dry = texture(leaf_arm, l).rgb;
	float leaves = smoothstep(1.03, 1.27, bank + (dry.r - 0.72) * 0.25);
	leaves *= 1.0 - 0.72 * bare;
	vec3 colour = mix(hay, texture(dirt_albedo, d).rgb * 0.79, bare);
	colour = mix(colour, texture(leaf_albedo, l).rgb * 0.76, leaves);
	relief = mix(relief, normal_at(dirt_normal, d, 0.4), bare);
	NORMAL_MAP = mix(relief, normal_at(leaf_normal, l, 1.9), leaves);
	response = mix(response, texture(dirt_arm, d).rg, bare);
	response = mix(response, dry.rg, leaves);

	float damp = wetness * (0.24 + 0.37 * fine + 0.35 * bare);
	ALBEDO = colour * (1.04 - 0.32 * damp);
	AO = response.r;
	AO_LIGHT_AFFECT = 0.36;
	ROUGHNESS = clamp(response.g - damp * (0.16 + 0.23 * bare), 0.33, 1.0);
	SPECULAR = 0.26 + 0.06 * bare;
}
