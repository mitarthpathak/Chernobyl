// Snow close by: flakes that sink, swing and go with the wind, in a box round
// the camera (precipitation.gd). None under a roof. INSTANCE_CUSTOM as in rain_drops.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

#include "res://scripts/climate/climate.gdshaderinc"

global uniform float climate_snowing;

uniform vec3 eye;
uniform vec3 box = vec3(18.0, 10.0, 18.0);
uniform vec3 sky_light = vec3(0.5);
uniform float cabin = 0.0;

varying float strength;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float pace = 0.75 + 0.65 * hash1(s.w * 53.1);
	float ph = s.w * 61.0;
	vec2 swing = vec2(sin(TIME * (0.8 + s.x) + ph), cos(TIME * (0.7 + s.y) + ph * 1.3)) * 0.22;
	vec3 p = vec3(s.x * box.x + climate_drift.x + swing.x, s.z * box.y - TIME * pace, s.y * box.z + climate_drift.y + swing.y);
	p = eye + (fract((p - eye) / box + 0.5) - 0.5) * box;
	float away = distance(p, CAMERA_POSITION_WORLD);
	float pixel = 2.0 * away / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float real = mix(0.007, 0.015, s.w * s.w);
	float size = max(real, pixel * 1.7);
	strength = clamp(real / size + 0.15, 0.0, 1.0) * smoothstep(max(0.35, cabin), max(0.9, cabin + 0.5), away) * (1.0 - smoothstep(box.x * 0.38, box.x * 0.5, away));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = p + (right * VERTEX.x + up * VERTEX.y) * size;
	if (hash1(s.w * 17.0) > climate_snowing * 1.05 || p.y < surface_at(p.xz).r) {
		world = vec3(0.0, -500.0, 0.0);
		strength = 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.92, 0.94, 0.97);
	EMISSION = sky_light;
	ALPHA = smoothstep(1.0, 0.35, r) * strength * 0.95;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.22 : 0.45) / PI;
}
