// The sky and its reflection use the same two cloud exposures. Read the
// plates as data: the blue/red separation gives the gaps in the fair sky,
// the neutral overcast plate carries the light under the thicker front.
// Lighting, fog, stars and both discs still follow the current time.
shader_type sky;

uniform sampler2D fair_sky : filter_linear_mipmap, repeat_disable;
uniform sampler2D low_cloud : filter_linear_mipmap, repeat_disable;
uniform sampler2D meadow : filter_linear_mipmap, repeat_enable;
uniform float meadow_visibility = 0.0;
uniform vec3 top_color : source_color = vec3(0.22, 0.38, 0.66);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.7, 0.8);
uniform vec3 haze_color : source_color = vec3(0.6, 0.65, 0.7);
uniform float haze_height = 0.12;

uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.5, 0.53, 0.58);
uniform vec2 drift = vec2(0.0);

uniform float light_glow = 0.5;        // the soft brightness round the sun or moon
uniform float sun_disc = 1.0;          // 0..1
uniform float moon_disc = 0.0;         // 0..1
uniform float sun_size = 1.6;          // degrees across, as drawn (bigger than life, as games do)
uniform float moon_size = 2.6;
uniform float stars = 0.0;             // 0..1
uniform vec3 town_glow : source_color = vec3(0.0);
uniform float sky_time = 0.0;          // seconds, for the stars' twinkle

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Each 2:1 plate spans just over half of the sky. Dissolve between its
// shoulders at the wrap. Explicit LOD avoids a blurred meridian where
// the longitude jumps from one to zero, including in the reflection.
vec3 plate(sampler2D tex, float u, float v, float lod) {
	const float overlap = 0.14;
	const float scale = 1.0 / (1.0 + overlap);
	float x = fract(u);
	vec3 a = textureLod(tex, vec2((x + overlap) * scale, v), lod).rgb;
	if (x > 1.0 - overlap) {
		vec3 b = textureLod(tex, vec2((x + overlap - 1.0) * scale, v), lod).rgb;
		a = mix(a, b, smoothstep(1.0 - overlap, 1.0, x));
	}
	return a;
}

vec4 base_sky(vec3 d, vec3 l, vec3 light, float energy, vec2 sphere, float lod) {
	// Below the skyline the lower hemisphere lights wet surfaces.
	// Do not stretch the last row of the photograph down to the nadir.
	if (d.y <= 0.0) {
		return vec4(haze_color * (1.0 + 0.68 * d.y), 1.0);
	}
	float up = min(d.y, 1.0);
	float facing = max(dot(d, l), 0.0);
	float zenith = smoothstep(0.84, 1.0, up);
	vec3 gradient = mix(horizon_color, top_color, pow(up, 0.65));
	float angle = sphere.x * 2.0 + drift.x;
	// Vary the height of the bank around the dome. The wind moves the
	// high and low cloud independently. Both fade into haze at street level.
	float v = clamp(sphere.y * 2.0 - 0.04 + 0.07 * d.x, 0.0, 1.0);
	vec3 fair = plate(fair_sky, angle + 0.17, v, lod);
	float overcast = smoothstep(0.41, 0.97, cloud_cover);
	float deck = plate(low_cloud, angle - 0.21 + drift.y, v * 0.91, lod).r;
	deck = mix(deck, 0.44, zenith);
	float white = 1.0 - smoothstep(0.03, 0.23, fair.b - fair.r);
	float cumulus = white * smoothstep(0.16, 0.43, fair.r);
	float cover = mix(cumulus * smoothstep(0.0, 0.38, cloud_cover) * (1.0 - zenith),
			1.0, overcast);
	float weight = mix(smoothstep(0.34, 0.9, fair.r), smoothstep(0.26, 0.94, deck), overcast);
	vec3 cloud = mix(cloud_shade, cloud_lit, weight);
	vec3 col = mix(gradient, cloud, cover);
	// Light scatters through the fine edges, even with the disc masked.
	float ray = pow(facing, 6.0);
	float halo = pow(facing, 48.0);
	col += light * energy * light_glow * (0.11 * ray + 0.49 * halo) *
			(1.0 - 0.76 * cover + 0.56 * weight * cover);
	col += town_glow * exp(-up * 7.0) * (0.6 + 0.4 * cover);
	col = mix(col, haze_color, 1.0 - smoothstep(0.0, haze_height, up));
	return vec4(col, cover);
}

// The house preview ends at the edge of a single lot. Its sky continues
// the brown lawn into the woods. Keep the moving sky above the branches.
vec4 field_edge(vec4 sky, vec3 d, vec2 sphere, float lod) {
	if (meadow_visibility <= 0.0 || d.y > 0.59) {
		return sky;
	}
	// Wrap east to west only. Keep even the cubemap mip below the
	// last texel centre so the sky cannot wrap into the ground.
	float v = min(0.5 + (sphere.y - 0.5) * 1.05, 0.995);
	vec2 uv = vec2(sphere.x + 0.24, v);
	vec3 land = textureLod(meadow, uv, lod).rgb;
	float y = dot(land, vec3(0.2126, 0.7152, 0.0722));
	// The sky is several stops brighter than the field. Key it out in
	// linear space and limit the fringe on partly covered pixels.
	float coverage = 1.0 - smoothstep(0.19, 0.69, y);
	coverage *= 1.0 - smoothstep(0.46, 0.59, d.y);
	float grass = smoothstep(0.007, 0.106, -d.y);
	vec3 colour = mix(vec3(y), land, 0.79) * min(1.0, 0.187 / max(y, 0.001));
	colour *= mix(vec3(1.12, 1.0, 0.85), vec3(1.27, 1.01, 0.79), grass);
	float haze = mix(0.071, 0.013, grass) + 0.68 * (haze_height - 0.19);
	float gain = mix(1.46, 4.1, grass);
	colour = haze_color * mix(colour * gain, vec3(1.0), haze);
	return mix(sky, vec4(colour, 1.0), coverage * meadow_visibility);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 l = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	vec3 l_col = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(0.0);
	float l_energy = LIGHT0_ENABLED ? min(LIGHT0_ENERGY, 3.0) : 0.0;

	// Compatibility has no half-resolution sky subpass. A single pass
	// also keeps wispy edges at display resolution on Forward+.
	float lod = AT_CUBEMAP_PASS ? 3.0 : 0.0;
	vec4 sky_layer = base_sky(d, l, l_col, l_energy, SKY_COORDS, lod);
	sky_layer = field_edge(sky_layer, d, SKY_COORDS, lod);
	if (AT_CUBEMAP_PASS) {
		COLOR = sky_layer.rgb;
	} else {
		vec3 col = sky_layer.rgb;
		float cover = sky_layer.a;
		float clear = 1.0 - cover;
		float cos_a = dot(d, l);
		float r = radians(sun_size) * 0.5;
		float rm = radians(moon_size) * 0.5;
		float ang = acos(clamp(cos_a, -1.0, 1.0));

		// the sun: a hot disc with a soft rim; through cloud only a glow is left
		if (sun_disc > 0.0) {
			float disc = 1.0 - smoothstep(r * 0.85, r, ang);
			col += l_col * disc * sun_disc * 18.0 * clear * clear;
			col += l_col * sun_disc * 0.4 * exp(-ang / (r * 3.0)) * mix(0.35, 1.0, clear);
		}
		// the moon: grey markings, darker towards its rim, a halo in the haze
		if (moon_disc > 0.0) {
			vec3 t = normalize(cross(l, abs(l.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 b = cross(t, l);
			vec2 uv = vec2(dot(d, t), dot(d, b)) / rm;
			float rr = dot(uv, uv);
			if (rr < 1.2) {
				float disc = 1.0 - smoothstep(0.92, 1.0, sqrt(rr));
				float maria = textureLod(low_cloud, uv * 0.17 + vec2(0.31, 0.47), 3.0).r;
				float albedo = mix(0.62, 1.0, smoothstep(0.42, 0.62, maria)) * (1.0 - 0.25 * rr);
				col = mix(col, vec3(0.92, 0.95, 1.0) * albedo * 2.4, disc * moon_disc * clear);
			}
			col += vec3(0.75, 0.82, 1.0) * moon_disc * 0.18 * exp(-ang / (rm * 5.0)) * mix(0.5, 1.0, clear);
		}
		// stars: fixed points on the sky sphere, fainter low down and near the moon
		if (stars > 0.0 && d.y > 0.0) {
			vec3 q = d * 300.0;
			vec3 id = floor(q);
			float h = hash13(id);
			if (h > 0.972) {
				vec3 at = id + 0.5 + (hash33(id) - 0.5) * 0.6;
				float dist = length(q - at);
				float size = mix(0.16, 0.3, fract(h * 91.7));
				float s = 1.0 - smoothstep(0.0, size, dist);
				float twinkle = 0.75 + 0.25 * sin(sky_time * (2.0 + 5.0 * fract(h * 37.3)) + h * 60.0);
				float mag = pow(fract(h * 53.1), 3.0) * 2.4 + 0.3;
				float low = smoothstep(0.04, 0.35, d.y);
				float near_moon = 1.0 - moon_disc * exp(-ang / 0.25);
				vec3 tint = mix(vec3(1.0, 0.86, 0.72), vec3(0.78, 0.86, 1.0), fract(h * 13.7));
				col += tint * s * mag * twinkle * stars * low * near_moon * clear * clear;
			}
		}
		COLOR = col;
	}
}
