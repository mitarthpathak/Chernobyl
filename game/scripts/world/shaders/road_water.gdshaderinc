// The grain in the asphalt and the grazing reflection must agree on
// where the rain collected. Return the film depth and a wider stain.
vec2 road_water(sampler2D water_map, vec2 ground, bool detailed_pass) {
	// Preserve the shallow wheel tracks along both main streets.
	// Crossfade the samples at the junction. Blending the coordinates
	// themselves would pull the water into lines on the far west road.
	vec2 scale = vec2(1.0 / 5.4, 1.0 / 7.7);
	vec2 phase = vec2(0.35, 0.07);
	float east = texture(water_map, ground.yx * scale + phase).r;
	float south = texture(water_map, ground * scale + phase).r;
	float film = mix(east, south, smoothstep(18.0, 23.0, ground.y));
	float patches = 0.0;
	if (detailed_pass) {
		vec2 wash = vec2(ground.x - ground.y, ground.x + ground.y) * 0.053;
		patches = texture(water_map, wash).r;
		film = film * 0.76 + 0.36 * patches;
	}
	return vec2(film, patches);
}
