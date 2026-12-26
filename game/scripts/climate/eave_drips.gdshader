// Water running off the roofs: one falling drop for every place on the eaves
// (SkyHeights.eaves), each with its own beat, and the splash where it lands.
// The instance's position is the edge of the roof; INSTANCE_CUSTOM: the ground
// below, a phase, a beat and a rank (the last ranks run only in heavy rain).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, ambient_light_disabled;

uniform float flow : hint_range(0.0, 1.0) = 0.0;       // follows the rain, and runs on for a while after it
uniform vec3 sky_light = vec3(0.4);

varying float strength;
varying float splash;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	vec3 top = MODEL_MATRIX[3].xyz;
	float beat = mix(0.55, 1.5, s.z);
	float t = fract(TIME / beat + s.y) * beat;
	float fall_time = sqrt(max(top.y - s.x, 0.0) / 4.905);
	float away = distance(top, CAMERA_POSITION_WORLD);
	float pixel = 2.0 * away / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - top));
	vec3 world;
	strength = 1.0 - smoothstep(26.0, 34.0, away);
	splash = 0.0;
	if (t < fall_time) {
		float wide = max(0.006, pixel * 0.9);
		float len = 0.02 + min(9.81 * t * 0.035, 0.30);
		world = vec3(top.x, top.y - 4.905 * t * t, top.z) + side * VERTEX.x * wide + vec3(0.0, (VERTEX.y + 0.5) * len, 0.0);
		strength *= clamp(0.006 / wide, 0.3, 1.0);
	} else {
		splash = clamp((t - fall_time) / 0.16, 0.0, 1.0);
		float size = 0.13 * (0.5 + 0.5 * splash);
		world = vec3(top.x, s.x, top.z) + side * VERTEX.x * size + vec3(0.0, (VERTEX.y + 0.5) * size, 0.0);
	}
	if (s.w > flow || away > 34.0 || splash >= 1.0) {
		world = vec3(0.0, -500.0, 0.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float a;
	if (splash > 0.0) {
		vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
		a = 0.0;
		for (int i = 0; i < 5; i++) {
			vec2 bead = vec2((float(i) - 2.0) * 0.4 * splash, (2.4 + float((i * 3) % 5) * 0.3) * splash - 3.0 * splash * splash);
			a += smoothstep(0.14, 0.05, length(q - bead));
		}
		a = min(a, 1.0) * (1.0 - splash);
	} else {
		a = (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.5, UV.y);
	}
	ALBEDO = vec3(0.80, 0.84, 0.90);
	EMISSION = sky_light * 1.2;
	ALPHA = a * strength * 0.8;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? 0.12 : 0.55) / PI;
}
