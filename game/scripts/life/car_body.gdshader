// The surfaces of a car that is still driven (life/street_car.gd).
// The model carries two things in its vertex colours: R, how much road dirt
// reaches this spot (sills, arches, tail), and G, the light the panels keep off
// each other. Paint sits under a clear coat; dirt lies on top of both.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.3);
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rough : hint_range(0.0, 1.0) = 0.4;
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform float flake : hint_range(0.0, 1.0) = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dirt_tint : source_color = vec3(0.30, 0.27, 0.22);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;                  // in the car's own axes: the dirt rides along
	facing = NORMAL;
}

float grain(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	p *= scale;
	return texture(noise_tex, p.zy).r * w.x + texture(noise_tex, p.xz).r * w.y + texture(noise_tex, p.xy).r * w.z;
}

void fragment() {
	vec3 n = normalize(facing);
	float big = grain(at, n, 0.55);
	float fine = grain(at, n, 3.1);
	float up = smoothstep(0.6, 0.95, n.y);
	float spray = smoothstep(0.18, 0.95, COLOR.r + (big - 0.5) * 0.55 + (fine - 0.5) * 0.35);
	float dust = up * smoothstep(0.35, 0.8, big) * 0.30 + 0.07 * fine;
	float cover = clamp((spray * 0.85 + dust) * dirt, 0.0, 0.92);
	ALBEDO = mix(tint, dirt_tint * (0.7 + 0.5 * fine), cover);
	METALLIC = metal * (1.0 - cover);
	ROUGHNESS = mix(rough + flake * 0.1 * (fine - 0.5), 0.92, cover);
	SPECULAR = 0.45;
	CLEARCOAT = coat * (1.0 - cover);
	CLEARCOAT_ROUGHNESS = 0.08 + 0.25 * dust;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.55;
}
