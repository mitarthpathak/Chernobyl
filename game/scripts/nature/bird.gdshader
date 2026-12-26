shader_type spatial;
// Birds of a flock (birds.gd). In INSTANCE_CUSTOM: r where in its beat a bird
// is, g how far the wings go (0 gliding .. 1), b how far they are held up,
// a a little lighter or darker. UV2 has, for a wing, how far out from the
// shoulder a point is and how high above it; the body has 0, 0.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float climate_wet;

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float half_span = 0.4;
uniform float rough = 0.85;

varying float shade;

void vertex() {
	shade = 0.62 + 0.34 * INSTANCE_CUSTOM.a;
	float out_from = UV2.x;
	if (out_from > 0.001) {
		float side = sign(VERTEX.x);
		float beat = INSTANCE_CUSTOM.r * TAU;
		float far = clamp(out_from / half_span, 0.0, 1.0);
		// the hand of the wing follows the arm a little late
		float arm = sin(beat) * 0.95 * INSTANCE_CUSTOM.g + INSTANCE_CUSTOM.b;
		float hand = sin(beat - 0.9) * 0.75 * INSTANCE_CUSTOM.g;
		float a = arm + hand * far;
		float shoulder = abs(VERTEX.x) - out_from;
		float c = cos(a);
		float s = sin(a);
		float up = UV2.y;
		float base = VERTEX.y - up;
		VERTEX.x = side * (shoulder + out_from * c - up * s);
		VERTEX.y = base + out_from * s + up * c;
		NORMAL = normalize(vec3(NORMAL.x * c - side * NORMAL.y * s, NORMAL.y * c + side * NORMAL.x * s, NORMAL.z));
	}
}

void fragment() {
	ALBEDO = texture(coat, UV).rgb * shade * mix(1.0, 0.75, clamp(climate_wet, 0.0, 1.0));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
}
