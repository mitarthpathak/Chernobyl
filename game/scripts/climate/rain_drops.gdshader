// The rain close by: a few thousand streaks in a box that goes with the
// camera (precipitation.gd). Nothing is moved by script: each drop's place comes
// from its four random numbers, the time and how far the wind has blown, and
// it wraps round when it leaves the box. Under a roof there is none
// (sky_heights.gd). INSTANCE_CUSTOM: x, z, y in the box and a rank: the drops
// with the highest ranks only fall when it pours.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

#include "res://scripts/climate/climate.gdshaderinc"

uniform vec3 eye;
uniform vec3 box = vec3(20.0, 12.0, 20.0);
uniform vec3 sky_light = vec3(0.4);     // what a drop shows of the sky (climate.gd)
uniform float cabin = 0.0;              // the camera sits in a car: no drop nearer than this

varying float strength;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float pace = 8.2 + 2.2 * hash1(s.w * 91.7);
	vec2 blow = climate_wind.xy * climate_wind.z * BLOW;
	vec3 p = vec3(s.x * box.x + climate_drift.x, s.z * box.y - TIME * pace, s.y * box.z + climate_drift.y);
	p = eye + (fract((p - eye) / box + 0.5) - 0.5) * box;
	vec3 fall = normalize(vec3(blow.x, -pace, blow.y));
	vec3 look = p - CAMERA_POSITION_WORLD;
	float away = length(look);
	vec3 side = normalize(cross(fall, look / max(away, 0.01)));
	float len = mix(0.30, 0.52, climate_rain) * (0.7 + 0.6 * s.z);
	// never thinner than a pixel, only fainter
	float pixel = 2.0 * away / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float wide = max(0.0034, pixel * 0.95);
	strength = clamp(0.0034 / wide, 0.22, 1.0) * smoothstep(max(0.5, cabin), max(1.3, cabin + 0.5), away) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, away));
	vec3 world = p + side * VERTEX.x * wide + fall * VERTEX.y * len;
	float ground = surface_at(p.xz).r;
	if (s.w > climate_rain * 1.05 || p.y + fall.y * len * 0.5 < ground) {
		world = vec3(0.0, -500.0, 0.0);
		strength = 0.0;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.75, UV.y);
	ALBEDO = vec3(0.78, 0.82, 0.88);
	EMISSION = sky_light;
	ALPHA = strength * across * along * 0.62;
	ROUGHNESS = 1.0;
}

void light() {
	// a drop throws light every way, so a street lamp lights the rain all round it
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.10 : 0.55) / PI;
}
