shader_type fog;
// Low mist lying on the ground of the town and the county road, in patches
// that drift slowly (there is no wind to speak of). Thickest in the first
// half metre above the ground, gone by two metres. Only drawn on High, where
// there is volumetric fog (scripts/graphics/graphics_extras.gd).

uniform sampler3D noise_tex : repeat_enable;
uniform float density = 0.9;
uniform float amount = 1.0;           // the weather: 1 on a foggy night, less on a clear day
uniform float height = 1.8;
uniform vec3 albedo : source_color = vec3(0.82, 0.84, 0.88);
uniform vec3 drift = vec3(0.022, 0.0, 0.009);

// Match mill_grade and the two stair runs in tk/west/terrain.py. A single
// sloped plane would put the fog more than four metres below the high path.
float ground(vec3 p) {
	float road = -0.53 - 0.045 * clamp(p.z - 62.0, 0.0, 59.0);
	float bank = max(0.0, min(5.0, (-2.0 - p.x) * 0.46) - 0.42);
	float steps = 1.0 - smoothstep(1.68, 2.2, abs(p.x + 45.0));
	float up = mix(smoothstep(57.45, 58.0, p.z), clamp((p.z - 49.75) / 12.25, 0.0, 1.0), steps);
	float down = mix(smoothstep(120.0, 121.0, p.z), clamp((p.z - 120.0) / 12.25, 0.0, 1.0), steps);
	return road + bank * up * (1.0 - down);
}

void fog() {
	float h = WORLD_POSITION.y - ground(WORLD_POSITION);
	DENSITY = 0.0;
	if (h >= -0.3 && h < height) {
		float fall = 1.0 - smoothstep(0.0, height, h);
		fall *= smoothstep(-0.3, 0.1, h);
		float n = texture(noise_tex, WORLD_POSITION * vec3(0.035, 0.12, 0.035) + drift * TIME).r;
		float m = texture(noise_tex, WORLD_POSITION * vec3(0.09, 0.2, 0.09) - drift * TIME * 1.8).r;
		float patches = smoothstep(0.38, 0.72, n * 0.7 + m * 0.3);
		float edge = clamp(-SDF / 4.0, 0.0, 1.0);
		DENSITY = density * amount * fall * patches * edge;
	}
	ALBEDO = albedo;
}
