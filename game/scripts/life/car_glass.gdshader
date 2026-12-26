// The glass of the car the player sits in (life/my_car.gd). In the rain drops
// gather on it and run down, faster and slantwise when it drives; the wipers
// take them off: every place on the windscreen knows how long ago a blade came
// by. Snow sticks where no blade reaches. Dry, it is plain tinted glass.
// `at` is the place on the car in metres: x ahead, y up, z to the right.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.05, 0.065, 0.06, 0.34);
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 pivot_l;
uniform vec3 pivot_r;
uniform float blade = 0.52;
uniform float sweep = 1.431;                             // radians a blade goes up
uniform vec4 stroke = vec4(0.0, 100.0, 100.0, 1.5);      // where it is (0..1 up and down), seconds it has rested, rested before, seconds of a stroke
uniform float water : hint_range(0.0, 1.0) = 0.0;        // on the glass
uniform float white : hint_range(0.0, 1.0) = 0.0;        // snow on it
uniform float pace = 0.0;                                // m/s

varying vec3 at;
varying vec3 facing;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float blot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Seconds since a blade went over this place, 100 where none does.
float since(vec3 p, vec3 pivot) {
	vec2 d = vec2(pivot.z - p.z, length(p.xy - pivot.xy) * sign(p.y - pivot.y + 0.001));
	float r = length(d);
	float a = atan(d.y, d.x) / sweep;
	if (r > blade || r < 0.05 || a < -0.04 || a > 1.0) {
		return 100.0;
	}
	float up = acos(1.0 - 2.0 * clamp(a, 0.0, 1.0)) / TAU;
	if (stroke.x <= 0.0) {
		return stroke.y + up * stroke.w;
	}
	if (stroke.x >= 1.0 - up) {
		return (stroke.x - 1.0 + up) * stroke.w;
	}
	return stroke.x >= up ? (stroke.x - up) * stroke.w : (stroke.x + up) * stroke.w + stroke.z;
}

// Drops that sit, of one size: xy where in the drop, z how much of one is here.
// No two have the same outline, and one that has grown too heavy is gone.
vec3 beads(vec2 p, float many, float full) {
	vec2 g = p * many;
	vec2 id = floor(g);
	float a = hash(id);
	float b = hash(id + 17.3);
	float c = hash(id + 41.7);
	float age = fract(c + TIME * (0.05 + 0.10 * a));
	float r = (0.12 + 0.24 * a * a) * smoothstep(0.0, 0.12, age) * smoothstep(1.0, 0.92, age);
	vec2 off = fract(g) - 0.5 - (vec2(a, b) - 0.5) * 0.55;
	off.y *= off.y > 0.0 ? 1.25 : 0.92;                    // they hang
	float turn = atan(off.y, off.x);
	r *= 1.0 + 0.16 * sin(turn * 2.0 + b * 40.0) + 0.09 * sin(turn * 5.0 + c * 40.0);
	float soft = clamp(fwidth(g.x) + fwidth(g.y), 0.02, 0.5) * 0.6;
	return vec3(off / max(r, 0.01), step(b, full) * smoothstep(r + soft, r - soft, length(off)));
}

// Drops that run and leave a wet line.
vec3 runs(vec2 p, float full) {
	float lean = clamp(pace * 0.045, 0.0, 0.8);
	p.x += p.y * lean * 0.35;
	float lane = floor(p.x * 30.0);
	float a = hash(vec2(lane, 3.7));
	float x = fract(p.x * 30.0) - 0.5 - 0.20 * sin(p.y * 31.0 + a * 40.0) * (0.4 + 0.6 * a);
	float down = p.y * 1.7 + TIME * (0.16 + 0.35 * a) * (1.0 - 0.6 * lean) + a * 7.0;
	float cell = floor(down);
	float f = fract(down);
	float on = step(hash(vec2(lane, cell)), full * 0.40);
	vec2 off = vec2(x, (f - 0.12) * 10.0);
	float head = smoothstep(0.24, 0.16, length(off * vec2(1.0, 0.7)));
	float tail = smoothstep(0.10, 0.03, abs(x)) * smoothstep(0.10, 0.16, f) * smoothstep(0.75, 0.2, f) * 0.45;
	return vec3(mix(vec2(x * 7.0, 0.0), off * 4.2, step(tail, head)), max(head, tail) * on);
}

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	vec4 glass = tint;
	glass.a *= FRONT_FACING ? 1.0 : 0.35;                  // the eye is used to it from inside
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) - n * n.y);
	vec3 side = cross(up, n);
	// on a sloping pane the drops are drawn out down the slope
	vec2 p = vec2(dot(at, side), dot(at, up) * mix(1.0, 0.52, smoothstep(0.2, 0.7, abs(n.y))));
	float fresh = 1.0;
	float swept = 0.0;
	if (n.x > 0.35) {
		float t = min(since(at, pivot_l), since(at, pivot_r));
		fresh = smoothstep(0.0, 2.6, t);
		swept = step(t, 90.0);
	}
	float full = water * fresh;
	vec3 lens = vec3(0.0);
	if (full > 0.004) {
		vec3 a = beads(p, 165.0, full * 0.75);
		vec3 b = beads(p * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) + 3.1, 82.0, full * 0.55);
		vec3 d = beads(p * mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) + 7.7, 44.0, full * 0.20);
		vec3 c = runs(p, full);
		lens = b.z > a.z ? b : a;
		lens = d.z > lens.z ? d : lens;
		lens = c.z > lens.z ? c : lens;
	}
	vec3 bent = normalize(n + (side * lens.x + up * lens.y) * 0.55 * lens.z);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(FRONT_FACING ? bent : -bent, 0.0)).xyz);
	// a drop is a small lens: it shows the whole street upside down, the road above and the sky below, with a dark rim
	vec2 from = SCREEN_UV + vec2(-0.10, 0.17) * lens.xy * dot(lens.xy, lens.xy);
	from = mix(from, vec2(0.5), smoothstep(0.35, 0.60, abs(from.y - 0.5)) * 0.35);
	vec3 through = textureLod(screen, clamp(from, 0.02, 0.98), 1.5).rgb;
	through *= mix(1.06, 0.42, smoothstep(0.55, 1.05, length(lens.xy)));
	float snowy = 0.0;
	if (white > 0.01) {
		float lies = clamp(0.55 + 0.6 * n.y, 0.0, 1.0) * (1.0 - swept * (1.0 - smoothstep(4.0, 40.0, fresh * 40.0)));
		snowy = smoothstep(0.62, 0.42, blot(p * 21.0) * 0.6 + blot(p * 60.0) * 0.4 - (white - 0.5) * 0.7) * lies * step(0.02, white);
	}
	ALBEDO = mix(mix(glass.rgb, vec3(0.0), lens.z), vec3(0.80, 0.83, 0.87), snowy);
	EMISSION = through * lens.z * (1.0 - snowy);
	ALPHA = clamp(mix(glass.a, 0.97, lens.z) + snowy, 0.0, 0.97);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.06, 0.8, snowy);
	SPECULAR = 0.6;
}
