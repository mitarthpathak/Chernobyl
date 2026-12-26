// Snow lying on the town. One quad over the whole picture, drawn before the
// other see-through things: it reads how far away each point is, works out
// where that is and which way it faces, and lays snow on what looks up and
// has nothing above it. So roofs, cars, steps, fences and branches all take
// it, and porches and rooms stay bare, without a change to any of them.
// Lit like everything else: LIGHT_VERTEX puts the lights where the snow is.
shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, specular_schlick_ggx;

global uniform float climate_snow;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec4 heights_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// where somebody has trodden or driven (snow_tracks.gd): sixteen sheets of the ground round the camera
uniform sampler2DArray tracks : filter_linear_mipmap, repeat_disable;
uniform vec4 sheets[16];               // the place of each (x, z in sheets), and 1 if there is anything on it
const float SHEET = 10.24;
// people and small animals near the camera (snow_tracks.gd): where (x, z), how
// high up snow may stay on them, and how far round that goes. It lies on caps
// and shoulders, not on hands, laps, shoes or a cat.
uniform vec4 warm[16];
uniform int warm_count = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_at(vec2 uv, mat4 inverse_projection) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inverse_projection * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inverse_projection * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return v.xyz / v.w;
}

float trodden(vec2 p, float lod) {
	vec2 t = p / SHEET;
	vec2 cell = floor(t);
	int k = int(mod(cell.x, 4.0) + 4.0 * mod(cell.y, 4.0));
	vec4 s = sheets[k];
	if (s.z < 0.5 || abs(s.x - cell.x) + abs(s.y - cell.y) > 0.5) {
		return 0.0;
	}
	return textureLod(tracks, vec3(t - cell, float(k)), lod).r;
}

void fragment() {
	vec3 c = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (climate_snow <= 0.001 || -c.z > 480.0 || -c.z < 0.0) {
		discard;
	}
	// the way the surface faces, from the nearer neighbour on each side
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 l = view_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 r = view_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 d = view_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 u = view_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 dx = abs(l.z - c.z) < abs(r.z - c.z) ? c - l : r - c;
	vec3 dy = abs(d.z - c.z) < abs(u.z - c.z) ? c - d : u - c;
	vec3 n = normalize(cross(dx, dy));
	n = dot(n, c) > 0.0 ? -n : n;
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * n);
	vec3 p = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;

	vec2 uv = (p.xz - heights_rect.xy) * heights_rect.zw;
	bool mapped = all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)));
	vec2 top = mapped ? textureLod(heights, uv, 0.0).rg : vec2(p.y, 0.0);
	float open_sky = smoothstep(-0.55, -0.25, p.y - top.r);
	float above = smoothstep(0.25, 0.6, p.y - top.r);                 // twigs, wires, people: only a dusting

	float big = textureLod(noise_tex, p.xz * 0.045, 0.0).r;
	float fine = textureLod(noise_tex, p.xz * 0.61 + 0.37, 0.0).r;
	float grain = big * 0.6 + fine * 0.4;
	float slope = smoothstep(0.42, 0.80, wn.y + (fine - 0.5) * 0.25);
	// tarmac holds its warmth: it whitens last
	float amount = climate_snow * mix(1.25, 1.02, top.g) - 0.18 * top.g * (1.0 - climate_snow);
	float cover = smoothstep(0.86 - amount * 0.92, 1.10 - amount * 0.92, grain * 0.6 + 0.42);
	float away = length(c);
	float raised = p.y - top.r;
	if (raised > 0.012 && raised < 2.3 && away < 45.0) {
		float on = smoothstep(0.012, 0.035, raised);
		for (int i = 0; i < warm_count; i++) {
			vec2 off = p.xz - warm[i].xy;
			if (dot(off, off) < warm[i].w * warm[i].w) {
				cover *= mix(1.0, smoothstep(warm[i].z - 0.08, warm[i].z + 0.08, p.y), on);
				above = max(above, on);
			}
		}
	}
	// a print: the snow in it is pressed thin, and gone from what is hard underneath
	float print = 0.0;
	vec2 edge = vec2(0.0);
	if (away < 36.0 && above < 0.5) {
		float grain_wide = away * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / sqrt(max(abs(dot(n, c)) / away, 0.05));
		float lod = clamp(log2(grain_wide / 0.02), 0.0, 6.0);
		float reach = 0.02 * exp2(lod);
		float near = 1.0 - smoothstep(24.0, 36.0, away);
		print = trodden(p.xz, lod) * near;
		edge = vec2(trodden(p.xz + vec2(reach, 0.0), lod) - trodden(p.xz - vec2(reach, 0.0), lod),
			trodden(p.xz + vec2(0.0, reach), lod) - trodden(p.xz - vec2(0.0, reach), lod)) * near / (1.0 + lod);
	}
	cover *= slope * open_sky * mix(1.0, 0.45, above) * smoothstep(0.6, 1.4, away);
	cover *= 1.0 - print * mix(0.50, 0.97, top.g);
	if (cover < 0.01) {
		discard;
	}
	vec2 bump = vec2(textureLod(noise_tex, p.xz * 0.61 + vec2(0.375, 0.37), 0.0).r, textureLod(noise_tex, p.xz * 0.61 + vec2(0.37, 0.375), 0.0).r) - fine;
	wn = normalize(wn + vec3(-bump.x, 0.0, -bump.y) * 2.2 + vec3(edge.x, 0.0, edge.y) * 1.9);
	LIGHT_VERTEX = c + (VIEW_MATRIX * vec4(0.0, 0.03 + away * 0.004, 0.0, 0.0)).xyz;      // on top of the snow, clear of the ground's own shadow
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = mix(vec3(0.62, 0.66, 0.72), vec3(0.86, 0.89, 0.93), smoothstep(0.2, 0.8, cover)) * (1.0 - 0.42 * print);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	ALPHA = cover * 0.97;
}
