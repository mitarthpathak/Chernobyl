shader_type spatial;
// Compatibility has no built-in SSR. Draw on the actual upward facing
// asphalt after opaque lighting, before the panes, contact shade and HUD.
// Foreground objects and the screen margin end the ray rather than
// stretching the last visible column across the street.
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;
#include "res://scripts/world/shaders/road_water.gdshaderinc"

uniform sampler2D colour : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_buffer : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D water : filter_linear_mipmap, repeat_enable;
uniform float retention;
uniform float rain;
varying vec2 ground;
varying float facing_up;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	facing_up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}

float scene_depth(vec2 uv, mat4 inv) {
	float clip_z = 2.0 * textureLod(depth_buffer, uv, 0.0).r - 1.0;
	vec4 hit = inv * vec4(0.0, 0.0, clip_z, 1.0);
	return -hit.z / hit.w;
}

// Homogeneous coordinates let us advance in metres with one projection.
// Cross the first surface, then refine the crossing four times.
vec3 trace(vec4 start, vec4 ray, mat4 inv) {
	float near_end = 0.0;
	for (int step = 1; step <= 14; step++) {
		float far_end = 0.102 * float(step * (step + 1));
		vec4 clip = start + ray * far_end;
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 edge = min(uv, vec2(1.0) - uv);
		float room = min(edge.x, edge.y);
		if (clip.w <= 0.0 || room < 0.007) { break; }
		float crossing = clip.w - scene_depth(uv, inv);
		if (crossing > 0.0) {
			if (crossing > (far_end - near_end) * abs(ray.w) + 0.8) { break; }
			for (int j = 0; j < 4; j++) {
				float middle = 0.5 * (near_end + far_end);
				vec4 check = start + ray * middle;
				vec2 probe = check.xy / check.w * 0.5 + 0.5;
				float gap = check.w - scene_depth(probe, inv);
				if (gap > 0.0) {
					uv = probe;
					far_end = middle;
					crossing = gap;
				} else {
					near_end = middle;
				}
			}
			float trusted = smoothstep(0.007, 0.085, room);
			trusted *= 1.0 - smoothstep(0.14, 0.47, crossing);
			trusted *= 1.0 - smoothstep(12.0, 21.3, far_end);
			return vec3(uv, trusted);
		}
		near_end = far_end;
	}
	return vec3(0.0);
}

void fragment() {
	vec2 cover = road_water(water, ground, true);
	float puddle = smoothstep(0.135, 0.333, cover.x * retention);
	puddle *= smoothstep(0.81, 0.994, facing_up);
	puddle *= 1.0 - smoothstep(15.0, 24.0, -VERTEX.z);
	if (puddle < 0.01) { discard; }
	vec3 view = normalize(VERTEX);
	vec3 up = VIEW_MATRIX[1].xyz;
	vec3 ray = reflect(view, up);
	vec3 hit = trace(PROJECTION_MATRIX * vec4(VERTEX, 1.0),
			PROJECTION_MATRIX * vec4(ray, 0.0), INV_PROJECTION_MATRIX);
	if (hit.z < 0.01) { discard; }
	// The film is uneven, with a broader footprint across the rough edge.
	float f = pow(clamp(1.0 + dot(view, up), 0.0, 1.0), 5.0);
	vec2 smear = vec2(0.42, 1.82) * (1.6 - 0.8 * puddle) / VIEWPORT_SIZE;
	vec2 uv = hit.xy + smear * (cover.y - 0.22) * 3.5;
	vec3 reflected = textureLod(colour, uv, 0.0).rgb * 0.5;
	reflected += textureLod(colour, uv + smear, 0.0).rgb * 0.25;
	reflected += textureLod(colour, uv - smear, 0.0).rgb * 0.25;
	ALBEDO = reflected;
	ALPHA = rain * hit.z * puddle * mix(0.232, 0.75, f);
}
