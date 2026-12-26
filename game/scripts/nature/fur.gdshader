shader_type spatial;
// The coat of an animal: its picture, a soft edge of hair against the light,
// darker and flatter in the rain, a little snow on the back.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float climate_wet;
global uniform float climate_snowing;

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float rough = 0.95;
uniform float fuzz = 0.10;

varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y;
}

void fragment() {
	vec3 c = texture(coat, UV).rgb * tint;
	float wet = clamp(climate_wet, 0.0, 1.0);
	c *= mix(1.0, 0.66, wet);
	float white = smoothstep(0.75, 1.0, high) * climate_snowing * 0.45;
	ALBEDO = mix(c, vec3(0.75, 0.78, 0.82), white);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = mix(rough, 0.55, wet);
	SPECULAR = mix(0.07, 0.3, wet);
	RIM = fuzz * (1.0 - wet * 0.7);
	RIM_TINT = 0.75;
}
