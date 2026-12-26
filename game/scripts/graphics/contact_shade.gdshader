shader_type spatial;
// Compatibility does not have the engine's SSAO pass or normal buffer.
// Work on opaque depth before glass, particles and the HUD. The screen
// triangle pair covers either the gameplay camera or the free camera.
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler2D depth_buffer : hint_depth_texture, filter_nearest, repeat_disable;
const float REACH = 0.51;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_position(vec2 uv, mat4 inv) {
	float depth = textureLod(depth_buffer, uv, 0.0).r;
	// GL clip depth goes from -1 to +1, including with reverse Z.
	vec4 v = inv * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}

float blocked(vec2 uv, vec3 center, vec3 axis, mat4 inv) {
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return 0.0;
	}
	vec3 delta = view_position(uv, inv) - center;
	float r2 = max(dot(delta, delta), 0.000004);
	float cosine = dot(delta, axis) * inversesqrt(r2);
	float falloff = 1.0 - smoothstep(0.019, REACH * REACH, r2);
	return max(cosine - 0.108, 0.0) * falloff;
}

void fragment() {
	vec3 center = view_position(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 across = dFdx(center);
	vec3 up = dFdy(center);
	vec3 normal = cross(across, up);
	normal *= inversesqrt(max(dot(normal, normal), 1e-18));
	if (dot(normal, center) > 0.0) {
		normal = -normal;
	}
	float distance_m = -center.z;
	if (distance_m > 23.0) {
		discard;
	}
	// Two rings of six paired samples. Distances are in metres, capped
	// on close surfaces. No frame or noise input to shimmer as we move.
	vec2 pixel = 1.0 / VIEWPORT_SIZE;
	float projection = PROJECTION_MATRIX[1][1] * (0.5 * VIEWPORT_SIZE.y);
	float radius = clamp(REACH * projection * 0.54 / max(distance_m, 0.1), 3.0, VIEWPORT_SIZE.y * 0.053);
	float amount = 0.0;
	vec2 direction = vec2(1.0, 0.0);
	mat2 turn = mat2(vec2(0.8660254, 0.5), vec2(-0.5, 0.8660254));
	for (int i = 0; i < 6; i++) {
		float size = i % 2 == 0 ? max(radius * 0.25, 1.4) : radius;
		vec2 offset = round(direction * size) * pixel;
		amount += blocked(SCREEN_UV + offset, center, normal, INV_PROJECTION_MATRIX);
		amount += blocked(SCREEN_UV - offset, center, normal, INV_PROJECTION_MATRIX);
		direction = turn * direction;
	}
	float fade = 1.0 - smoothstep(12.0, 23.0, distance_m);
	ALBEDO = vec3(0.0);
	ALPHA = min(amount * (1.10 / 12.0), 0.28) * fade;
}
