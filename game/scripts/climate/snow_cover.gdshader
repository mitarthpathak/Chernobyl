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
	cover *= slope * open_sky * mix(1.0, 0.45, above) * smoothstep(0.6, 1.4, length(c));
	if (cover < 0.01) {
		discard;
	}
	vec2 bump = vec2(textureLod(noise_tex, p.xz * 0.61 + vec2(0.375, 0.37), 0.0).r, textureLod(noise_tex, p.xz * 0.61 + vec2(0.37, 0.375), 0.0).r) - fine;
	wn = normalize(wn + vec3(-bump.x, 0.0, -bump.y) * 2.2);
	LIGHT_VERTEX = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = mix(vec3(0.62, 0.66, 0.72), vec3(0.86, 0.89, 0.93), smoothstep(0.2, 0.8, cover));
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	ALPHA = cover * 0.97;
}
