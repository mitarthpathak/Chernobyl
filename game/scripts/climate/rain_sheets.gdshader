// The rain, or the snow, further off: streaks drawn on open cylinders round
// the camera (precipitation.gd). World-space height keeps them falling when the
// player climbs; the map of roofs cuts them away indoors and under cover.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

#include "res://scripts/climate/climate.gdshaderinc"

uniform float radius = 14.0;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool flakes = false;
uniform vec3 sky_light = vec3(0.4);

varying vec3 world;
varying vec2 around;                   // the way the cylinder runs here (x, z)

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	around = normalize(vec2(-VERTEX.z, VERTEX.x));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float streaks(vec2 p, float wide, float tall, float speed, float seed, float share, float px) {
	float column = floor(p.x / wide);
	float r = hash2(vec2(column, seed));
	float y = p.y / tall + TIME * speed / tall * (0.85 + 0.3 * r) + r * 53.0;
	float row = floor(y);
	float on = step(hash2(vec2(column + seed * 17.0, row)), share);
	float along = fract(y);
	float x = (fract(p.x / wide) - 0.25 - 0.5 * hash2(vec2(row, column + seed))) * wide;
	float thin = max(0.004, px * 0.7);
	return on * smoothstep(0.0, 0.10, along) * smoothstep(0.34, 0.12, along) * smoothstep(thin, 0.0, abs(x)) * min(0.004 / thin + 0.25, 1.0);
}

float specks(vec2 p, float size, float speed, float seed, float share, float px) {
	p.y += TIME * speed;
	p.x += sin(TIME * 0.7 + p.y * 0.9 + seed) * 0.22;
	vec2 cell = floor(p / size);
	float r = hash2(cell + seed);
	vec2 at = (fract(p / size) - 0.2 - 0.6 * vec2(hash2(cell + seed + 3.1), hash2(cell + seed + 7.7))) * size;
	float big = max(0.007, px * 0.9);
	return step(r, share) * smoothstep(big, big * 0.25, length(at)) * min(0.007 / big + 0.3, 1.0);
}

void fragment() {
	float ground = surface_at(world.xz).r;
	if (world.y < ground || amount <= 0.0) {
		discard;
	}
	vec2 p = vec2(UV.x * radius * TAU, world.y);
	float px = 2.0 * radius / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float a = 0.0;
	if (flakes) {
		p.x -= dot(climate_drift, around);
		a = specks(p, 0.36, 1.05, 1.0, amount * 0.75, px) + specks(p + 5.3, 0.50, 1.35, 2.0, amount * 0.75, px);
	} else {
		p.x += (world.y - CAMERA_POSITION_WORLD.y) * dot(climate_wind.xy, around) * climate_wind.z * BLOW / 9.0;
		a = streaks(p, 0.13, 2.6, 9.0, 1.0, amount * 0.55, px) + streaks(p + 3.7, 0.19, 3.4, 10.0, 2.0, amount * 0.6, px);
	}
	float edge = smoothstep(7.0, 4.0, abs(world.y - CAMERA_POSITION_WORLD.y) * 7.0 / (radius * 0.8));
	ALBEDO = vec3(0.80, 0.84, 0.90);
	EMISSION = sky_light;
	ALPHA = clamp(a, 0.0, 1.0) * edge * (flakes ? 0.75 : 0.42);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.12 : 0.55) / PI;
}
