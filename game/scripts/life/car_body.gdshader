// The surfaces of a car that is still driven (life/street_car.gd).
// The model carries two things in its vertex colours: R, how much road dirt
// reaches this spot (sills, arches, tail), and G, the light the panels keep off
// each other. Paint sits under a clear coat; dirt lies on top of both. `at` is
// the place on the car in metres (x forward, y up), which is how the second
// colour of the police car and of the mill's bus finds its edge.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.3);
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rough : hint_range(0.0, 1.0) = 0.4;
uniform float coat : hint_range(0.0, 1.0) = 0.0;
uniform float flake : hint_range(0.0, 1.0) = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.6;
uniform vec3 dirt_tint : source_color = vec3(0.30, 0.27, 0.22);
uniform int second = 0;                                    // 1: doors and roof, 2: all above the belt
uniform vec3 tint2 : source_color = vec3(0.8);
uniform float belt = 1.02;
uniform vec2 doors = vec2(-1.1, 0.8);
uniform float rust : hint_range(0.0, 1.0) = 0.0;            // left standing for years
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
	vec3 paint = tint;
	if (second > 0) {
		float soft = max(fwidth(at.y), 0.0005);
		float two = smoothstep(-soft, soft, at.y - belt);
		if (second == 1) {
			float edge = max(fwidth(at.x), 0.0005);
			two = max(two, smoothstep(-edge, edge, at.x - doors.x) * smoothstep(-edge, edge, doors.y - at.x));
		}
		paint = mix(tint, tint2, two);
	}
	// rust starts in the seams and the low panels and runs down from there
	float worn = 0.0;
	if (rust > 0.0) {
		float run = texture(noise_tex, vec2((at.x + at.z) * 1.9, at.y * 0.16)).r;
		worn = smoothstep(0.25, 0.36, 0.46 * big + 0.34 * run + 0.26 * fine + 0.13 * (1.0 - COLOR.g) + 0.15 * COLOR.r + 0.34 * (rust - 0.5));
		paint = mix(paint * mix(1.0, 0.86, big), mix(vec3(0.115, 0.042, 0.016), vec3(0.24, 0.095, 0.030), fine), worn);
	}
	ALBEDO = mix(paint, dirt_tint * (0.7 + 0.5 * fine), cover);
	METALLIC = metal * (1.0 - cover) * (1.0 - worn);
	ROUGHNESS = mix(mix(rough + flake * 0.1 * (fine - 0.5) + 0.25 * rust, 0.95, worn), 0.92, cover);
	SPECULAR = 0.45;
	CLEARCOAT = coat * (1.0 - cover) * (1.0 - worn);
	CLEARCOAT_ROUGHNESS = 0.08 + 0.25 * dust;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.55;
}
