// Power, phone and service lines on the non-temporal renderer. A 22 mm
// cable quickly becomes narrower than one sample. Broaden its footprint
// and reduce coverage together so the shape stays continuous in motion.
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled, specular_disabled;

uniform sampler2D jacket : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D finish : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 rubber : source_color = vec3(0.104, 0.099, 0.09);
uniform float radius = 0.013;
varying float coverage;

void vertex() {
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float pixel = 2.0 * max(depth, 0.0) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float filtered = max(radius, pixel * 0.86);
	VERTEX += NORMAL * (filtered - radius);
	coverage = pow(radius / filtered, 0.69);
}

void fragment() {
	ALBEDO = mix(rubber, texture(jacket, UV).rgb, 0.3);
	ROUGHNESS = mix(0.94, texture(finish, UV).g, coverage);
	NORMAL_MAP = texture(relief, UV).rgb;
	ALPHA = coverage;
}
