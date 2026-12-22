shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Reuse the authored UVs for the grain. The second, metre-scale exposure
// spans adjacent meshes, including the raised lips of the five tar repairs.
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D response : filter_linear_mipmap, repeat_enable;
uniform sampler2D water : filter_linear_mipmap, repeat_enable;
uniform float moisture = 0.85;
uniform float gain = 1.0;
uniform float frequency = 1.0;
uniform float retention = 1.0;
uniform bool detailed = true;

varying vec3 position_ws;
varying float facing_up;

void vertex() {
	position_ws = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing_up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 uv = UV * frequency;
	vec3 stone = texture(aggregate, uv).rgb;
	vec2 dry = texture(response, uv).rg;
	vec2 ground = position_ws.xz;
	// Preserve the shallow wheel tracks along both main streets.
	// Crossfade the samples at the junction. Blending the coordinates
	// themselves would pull the water into lines on the far west road.
	vec2 scale = vec2(1.0 / 5.4, 1.0 / 7.7);
	vec2 phase = vec2(0.35, 0.07);
	float east = texture(water, ground.yx * scale + phase).r;
	float south = texture(water, ground * scale + phase).r;
	float film = mix(east, south, smoothstep(18.0, 23.0, ground.y));
	if (detailed) {
		vec2 wash = vec2(ground.x - ground.y, ground.x + ground.y) * 0.053;
		float patches = texture(water, wash).r;
		film = film * 0.76 + 0.36 * patches;
		stone *= mix(1.09, 0.71, smoothstep(0.12, 0.49, patches));
	}
	float depth = film * retention * smoothstep(0.56, 0.98, facing_up);
	float damp = smoothstep(0.05, 0.53, depth) * moisture;
	float standing = smoothstep(0.29, 0.56, depth + 0.05 * (1.0 - dry.r)) * moisture;
	// Wet pores darken first, then a water film bridges the grains.
	// A soft roughness floor keeps highlights stable at grazing angles.
	ALBEDO = stone * COLOR.rgb * gain * (1.0 - 0.50 * damp);
	NORMAL_MAP = texture(relief, uv).rgb;
	NORMAL_MAP_DEPTH = 0.94 * (1.0 - 0.94 * standing);
	ROUGHNESS = mix(dry.g - 0.29 * damp, 0.16, standing);
	SPECULAR = mix(0.30, 0.43, damp);
	AO = dry.r;
	AO_LIGHT_AFFECT = 0.35;
}
