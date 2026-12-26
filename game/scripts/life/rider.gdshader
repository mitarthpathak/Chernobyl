// The passengers of the last bus (line_four.gd): the cloth and the faces are
// there, the colour is not, and what light falls on them hardly comes back.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform float cut = 0.0;                 // below this a card of hair has a hole

void fragment() {
	vec4 c = texture(picture, UV);
	if (c.a < cut) {
		discard;
	}
	float grey = dot(c.rgb, vec3(0.30, 0.59, 0.11));
	ALBEDO = mix(vec3(grey), vec3(0.42, 0.46, 0.48), 0.45) * 0.62;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = vec3(0.010, 0.013, 0.014);
}
