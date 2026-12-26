// Ferns, goldenrod, cattails: pictures from plants.png, bending with the wind.
// COLOR.a: how high above its root a corner is, 0..1.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform vec4 climate_wind;
global uniform float climate_wet;
global uniform float climate_snow;

uniform sampler2D plant_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 tone;
varying float high;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float dice = fract(sin(dot(foot.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tone = mix(vec3(0.72, 0.74, 0.78), vec3(1.12, 1.05, 0.98), dice);
	high = COLOR.a;
	float ph = dot(foot.xz, vec2(0.61, 0.83));
	float gust = 0.5 + 0.5 * sin(TIME * 0.9 + ph * 0.35);
	float bend = high * high * (0.03 + 0.05 * climate_wind.z * gust + 0.10 * climate_wind.w * max(climate_wind.z - 1.0, 0.0));
	vec3 off = vec3(climate_wind.x, 0.0, climate_wind.y) * bend;
	off += vec3(sin(TIME * 2.9 + ph + VERTEX.x * 4.0), 0.0, cos(TIME * 2.3 + ph + VERTEX.z * 4.0)) * 0.012 * high * climate_wind.z;
	off.y -= climate_snow * 0.10 * high;                     // bowed down
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
}

void fragment() {
	vec4 t = texture(plant_tex, UV);
	vec3 col = t.rgb * tone * mix(0.55, 1.0, smoothstep(0.0, 0.45, high));
	col *= mix(1.0, 0.70, climate_wet);
	ALBEDO = mix(col, vec3(0.80, 0.84, 0.90), climate_snow * 0.45 * smoothstep(0.2, 0.9, high));
	ALPHA = t.a;
	vec2 pixel = fwidth(UV) * vec2(textureSize(plant_tex, 0));
	float mip = log2(max(1.0, min(pixel.x, pixel.y)));
	ALPHA_SCISSOR_THRESHOLD = mix(0.46, 0.16, smoothstep(1.0, 4.5, mip));
	ROUGHNESS = mix(0.85, 0.45, climate_wet);
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.16, 0.13, 0.07);
}
