// Blades of grass round the camera (grass_field.gd). Every tuft has its own
// place in a square that repeats, so the field goes with the camera and each
// tuft stays where it is; how high the ground is comes from the weather's map,
// and how much grows there from the lawns' own (bare earth, trodden paths,
// pavement and roofs have none). It leans with the same wind as everything
// else, gives way round the walker's feet and goes under in the snow.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://scripts/climate/climate.gdshaderinc"

global uniform float climate_wet;
global uniform float climate_snow;

uniform sampler2D growth : filter_linear, repeat_disable;          // r how thick it grows, g how high
uniform sampler2D ground : source_color, filter_linear_mipmap, repeat_enable;      // the lawn's own grass, for the colour
uniform vec3 eye;
uniform float side = 9.0;               // metres the square is across
uniform float inner = 0.0;              // a finer field covers this much round the camera
uniform float tall = 1.0;

varying vec3 tone;
varying float up;

void vertex() {
	vec2 seat = MODEL_MATRIX[3].xz;
	vec2 foot = seat + side * floor((eye.xz - seat) / side + 0.5);
	float d1 = hash2(foot * 7.13 + 3.7);
	float d2 = hash2(foot * 3.91 + 11.3);
	float far = length(foot - eye.xz);
	vec2 top = surface_at(foot);
	vec2 uv = (foot - heights_rect.xy) * heights_rect.zw;
	vec2 grow = all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0))) ? textureLod(growth, uv, 0.0).rg : vec2(0.0);
	float here = step(d1, grow.r) * (1.0 - smoothstep(0.02, 0.2, top.g));
	here *= 1.0 - smoothstep(side * 0.36, side * 0.49, far);                  // thins out to nothing
	here *= inner > 0.0 ? smoothstep(inner * 0.30, inner * 0.48, far) : 1.0;
	here *= step(-50.0, top.r);
	// taller where nobody mows, and no two alike
	float patchy = sin(foot.x * 0.61 + 1.3) * sin(foot.y * 0.47 + 0.4) * 0.5 + 0.5;
	float high = here * tall * mix(0.45, 1.25, d2) * mix(0.75, 1.0 + grow.g * 1.5, patchy) * (1.0 - 0.72 * climate_snow);

	// the tuft turned its own way
	float a = d1 * 6.2831853;
	vec3 v = VERTEX - MODEL_MATRIX[3].xyz;
	v = vec3(v.x * cos(a) - v.z * sin(a), v.y, v.x * sin(a) + v.z * cos(a));
	v *= vec3(mix(0.8, 1.25, d2), 1.0, mix(0.8, 1.25, d2)) * (here > 0.0 ? 1.0 : 0.0);
	up = UV.y;
	float h = v.y * high;

	float ph = dot(foot, vec2(0.9, 1.3));
	float gust = 0.5 + 0.5 * sin(TIME * 1.3 - dot(foot, climate_wind.xy) * 0.55 + d2);           // waves run down the wind
	float bend = climate_wind.z * (0.10 + 0.22 * gust) + climate_wind.w * max(climate_wind.z - 1.0, 0.0) * 0.35;
	vec2 lean = climate_wind.xy * bend + vec2(sin(TIME * 3.1 + ph), cos(TIME * 2.7 + ph)) * 0.05 * climate_wind.z;
	lean += climate_wet * vec2(cos(a), sin(a)) * 0.35;                       // beaten down by the rain
	// it gives way round your feet
	vec2 from = foot - eye.xz;
	float near = 1.0 - smoothstep(0.15, 0.62, far);
	near *= step(abs(eye.y - 1.2 - top.r), 1.3);
	lean += normalize(from + vec2(0.001)) * near * 1.6;
	float over = min(length(lean) * up, 1.25);
	vec3 p = vec3(foot.x, top.r - 0.015, foot.y);
	p.xz += v.xz + normalize(lean + vec2(0.0001)) * h * sin(over);
	p.y += h * cos(over);
	VERTEX = p;
	NORMAL = normalize(vec3(lean.x * 0.25 + v.x, 1.6, lean.y * 0.25 + v.z));

	// the lawn's colour where it stands, greener or drier from tuft to tuft
	vec3 lawn = textureLod(ground, foot / 2.5, 4.5).rgb;
	vec3 straw = vec3(0.30, 0.235, 0.115);
	vec3 green = vec3(0.085, 0.105, 0.030);
	vec3 own = mix(green, straw, smoothstep(0.25, 0.8, d2 * 0.65 + patchy * 0.35 + (COLOR.r - 0.5) * 0.5));
	tone = mix(lawn * 1.15, own, 0.62) * mix(0.78, 1.18, COLOR.r);
}

void fragment() {
	vec3 col = tone * mix(0.38, 1.12, up);
	col *= mix(1.0, 0.66, climate_wet);
	ALBEDO = mix(col, vec3(0.78, 0.82, 0.88), climate_snow * smoothstep(0.3, 1.0, up) * 0.75);
	ROUGHNESS = mix(0.88, 0.42, climate_wet);
	SPECULAR = 0.22;
	AO = mix(0.35, 1.0, up);
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = vec3(0.12, 0.11, 0.05) * up;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
