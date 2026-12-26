shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The old tufts use quadrants of a 2 x 2 sheet. The larger clumps use
// the whole image. Both now read the same photographed plants, choosing
// one of the grass plumes or seed heads by stand and source quadrant.
uniform sampler2D plants : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool broadleaf = false;
uniform bool split_sheet = false;
uniform float wetness = 0.6;

varying flat float stand;
const int grasses[8] = int[8](1, 3, 6, 7, 9, 11, 12, 14);
const int flowers[8] = int[8](0, 2, 4, 5, 8, 10, 13, 15);

void vertex() {
	stand = mod(floor(MODEL_MATRIX[3].x * 3.7 + MODEL_MATRIX[3].z * 2.1), 8.0);
}

void fragment() {
	vec2 p = UV * (split_sheet ? 2.0 : 1.0);
	vec2 tile = floor(p);
	int index = int(mod(stand + tile.x + 2.0 * tile.y, 8.0));
	int cell = broadleaf ? flowers[index] : grasses[index];
	vec2 base = vec2(float(cell % 4), float(cell / 4));
	vec2 local = fract(p);
	// The stalk in this plate ends a little above the bottom of the cell.
	local.y *= 0.963;
	vec2 uv = (base + clamp(local, vec2(0.012), vec2(0.988))) * 0.25;
	vec4 t = textureGrad(plants, uv, dFdx(p) * 0.25, dFdy(p) * 0.25);
	// Mipmaps average out the blades. Keep sparse tips at a distance,
	// without turning near-edge-on cards into opaque rectangles.
	vec2 footprint = fwidth(p) * vec2(textureSize(plants, 0)) * 0.25;
	float fade = smoothstep(2.0, 24.0, min(footprint.x, footprint.y));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.4, 0.145, fade);
	float root = smoothstep(0.58, 1.0, local.y);
	float damp = wetness * (0.33 + 0.67 * root);
	vec3 stain = mix(vec3(1.0), COLOR.rgb, 0.49);
	ALBEDO = t.rgb * stain * (1.0 - damp * 0.31);
	ROUGHNESS = 0.88 - 0.18 * damp;
	AO = 1.0 - 0.47 * root;
	AO_LIGHT_AFFECT = 0.49;
	SPECULAR = 0.18;
	BACKLIGHT = t.rgb * 0.22;
}
