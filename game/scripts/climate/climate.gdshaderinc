// Shared by the weather's shaders: the wind and the rain as Climate sets them
// (climate.gd, [shader_globals] in project.godot), and the map of the topmost
// surfaces (sky_heights.gd).

global uniform vec4 climate_wind;      // xy the way it blows (x, z), z strength (1 = the light air of a still day), w gust 0..1
global uniform vec2 climate_drift;     // metres the air has moved since the start
global uniform float climate_rain;     // 0 dry .. 1 a cloudburst

uniform sampler2D heights : filter_linear, repeat_disable;     // r metres, g 1 where hard
uniform vec4 heights_rect = vec4(0.0, 0.0, 1.0, 1.0);          // x0, z0, 1 / width, 1 / depth

const float BLOW = 2.6;                // metres a second for each unit of wind strength

float hash1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// The topmost surface over p (x, z) and how hard it is. The nearest reading,
// or a blend of four where they belong to one surface.
vec2 surface_at(vec2 p) {
	vec2 uv = (p - heights_rect.xy) * heights_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec2(-60.0, 0.0);
	}
	vec2 size = vec2(textureSize(heights, 0));
	vec2 t = uv * size - 0.5;
	ivec2 i = ivec2(floor(t));
	vec2 f = fract(t);
	ivec2 top = ivec2(size) - 1;
	vec2 a = texelFetch(heights, clamp(i, ivec2(0), top), 0).rg;
	vec2 b = texelFetch(heights, clamp(i + ivec2(1, 0), ivec2(0), top), 0).rg;
	vec2 c = texelFetch(heights, clamp(i + ivec2(0, 1), ivec2(0), top), 0).rg;
	vec2 d = texelFetch(heights, clamp(i + ivec2(1, 1), ivec2(0), top), 0).rg;
	float low = min(min(a.r, b.r), min(c.r, d.r));
	float high = max(max(a.r, b.r), max(c.r, d.r));
	if (high - low < 0.45) {
		return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
	}
	return f.x < 0.5 ? (f.y < 0.5 ? a : c) : (f.y < 0.5 ? b : d);
}
