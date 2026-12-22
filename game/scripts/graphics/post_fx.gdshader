shader_type canvas_item;
// Operate after the 3D tonemapper, before the HUD and menus.
// Keep all three channels registered on railings, wires and fine lettering.
render_mode unshaded, blend_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform bool detailed = false;
uniform bool filter_edges = false;
uniform float grain_time = 0.0;
uniform float grain = 0.014;
uniform float vignette = 0.165;
uniform vec3 shadow_tint = vec3(0.957, 1.0, 1.046);
uniform vec3 light_tint = vec3(1.028, 1.0, 0.969);
const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 read_color(vec2 p) {
	return textureLod(screen, p, 0.0).rgb;
}

// Estimate the edge tangent in a 3x3 footprint. At strong edges on GL,
// sample along the line. Give an isolated subpixel highlight a little
// coverage in adjacent pixels too. Never run this over temporal AA.
vec3 resolve_detail(vec2 p, vec2 pixel, vec3 c) {
	vec3 nw = read_color(p - pixel);
	vec3 ne = read_color(p + vec2(pixel.x, -pixel.y));
	vec3 sw = read_color(p + vec2(-pixel.x, pixel.y));
	vec3 se = read_color(p + pixel);
	vec4 y = vec4(dot(nw, LUMA), dot(ne, LUMA), dot(sw, LUMA), dot(se, LUMA));
	float center = dot(c, LUMA);
	float lo = min(center, min(min(y.x, y.y), min(y.z, y.w)));
	float hi = max(center, max(max(y.x, y.y), max(y.z, y.w)));
	float span = hi - lo;
	float threshold = max(0.045, hi * 0.14);
	float edge = smoothstep(threshold, threshold * 2.1, span);
	vec3 avg = (nw + ne + sw + se) * 0.25;
	if (filter_edges && edge > 0.0) {
		vec2 tangent = vec2(y.z + y.w - y.x - y.y, y.x + y.z - y.y - y.w);
		vec2 step_uv = tangent * pixel / max(0.055, max(abs(tangent.x), abs(tangent.y)));
		vec3 along = (read_color(p - 0.6 * step_uv) + read_color(p + 0.6 * step_uv)) * 0.5;
		float isolated = smoothstep(0.38, 0.96, abs(dot(c - avg, LUMA)) / span);
		return mix(c, mix(along, avg, 0.28 * isolated), edge * 0.82);
	}
	// A restrained local contrast adjustment brings back low-contrast
	// weave and grain. A hard silhouette or bright lamp gets no halo.
	float amount = (1.0 - edge) * smoothstep(0.018, 0.07, span);
	return c + clamp(c - avg, vec3(-0.05), vec3(0.05)) * (0.18 * amount);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = read_color(uv);
	if (detailed) {
		c = resolve_detail(uv, SCREEN_PIXEL_SIZE, c);
	}
	float y = dot(c, LUMA);
	vec3 toned = c * mix(shadow_tint, light_tint, smoothstep(0.07, 0.72, y));
	c = toned * (y / max(dot(toned, LUMA), 0.0001));
	// Lift near-black detail by at most two code values. Ease smoothly
	// into the shoulder so the paper and paint around lights keep colour.
	float toe = 0.008 * smoothstep(0.0, 0.065, y) * (1.0 - smoothstep(0.085, 0.26, y));
	c += toe;
	c *= 1.0 - 0.028 * smoothstep(0.66, 1.0, y);
	float radius = length((uv - 0.5) * vec2(1.25, 1.0));
	c *= 1.0 - vignette * smoothstep(0.37, 0.95, radius);
	float n = hash(floor(FRAGCOORD.xy) + fract(grain_time * 7.31) * 913.0) - 0.5;
	c += n * grain * (1.0 - 0.78 * smoothstep(0.12, 0.77, y));
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
