// Leaves coming down and leaves on the move (falling_leaves.gd). Each one
// starts in the air or on the ground near the camera, flutters down, lies,
// and when a gust is strong enough is picked up and bowled along the street
// until the gust drops or something stands in its way. Wet leaves stay put.
shader_type particles;
render_mode disable_velocity;

#include "res://scripts/climate/climate.gdshaderinc"

global uniform float climate_wet;

uniform vec3 eye;
uniform float area = 34.0;
uniform float air = 0.62;              // share that starts in the air

float dice(uint n, uint seed, float k) {
	return hash1(float(n % 4096u) * 0.731 + float(seed % 8192u) * 0.0173 + k * 3.17);
}

mat3 turned(float yaw, float tip, float roll) {
	float cy = cos(yaw), sy = sin(yaw), cx = cos(tip), sx = sin(tip), cz = cos(roll), sz = sin(roll);
	mat3 y = mat3(vec3(cy, 0.0, -sy), vec3(0.0, 1.0, 0.0), vec3(sy, 0.0, cy));
	mat3 x = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cx, sx), vec3(0.0, -sx, cx));
	mat3 z = mat3(vec3(cz, sz, 0.0), vec3(-sz, cz, 0.0), vec3(0.0, 0.0, 1.0));
	return y * x * z;
}

void start() {
	float a = dice(NUMBER, RANDOM_SEED, 1.0);
	float b = dice(NUMBER, RANDOM_SEED, 2.0);
	float c = dice(NUMBER, RANDOM_SEED, 3.0);
	float d = dice(NUMBER, RANDOM_SEED, 4.0);
	vec3 p = eye + vec3((a - 0.5) * area, 0.0, (b - 0.5) * area);
	// upwind of the camera, or they are all blown out of the picture
	p.xz -= climate_wind.xy * max(climate_wind.z - 1.0, 0.0) * 2.2;
	float ground = surface_at(p.xz).r;
	bool falls = d < air && ground < eye.y + 1.0;
	p.y = falls ? max(eye.y, ground) + 1.5 + 7.5 * c : ground + 0.02;
	if (ground < -50.0) {
		p.y = eye.y + 6.0;
	}
	VELOCITY = vec3(0.0, falls ? -0.7 : 0.0, 0.0);
	float size = mix(0.10, 0.17, dice(NUMBER, RANDOM_SEED, 5.0));
	CUSTOM = vec4(a * TAU, falls ? 1.0 : 0.0, floor(dice(NUMBER, RANDOM_SEED, 6.0) * 16.0), size);
	TRANSFORM = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(p, 1.0));
	COLOR = vec4(mix(vec3(0.75, 0.62, 0.5), vec3(1.0, 0.95, 0.85), b), 1.0);
}

void process() {
	float id = hash1(float(NUMBER % 4096u) * 0.37);
	vec3 p = TRANSFORM[3].xyz;
	vec2 top = surface_at(p.xz);
	float ground = top.r + 0.018;
	vec2 wind = climate_wind.xy * climate_wind.z * BLOW;
	float gust = climate_wind.z * (0.55 + 0.75 * climate_wind.w);
	float t = TIME * (1.6 + id) + id * 40.0;
	float air_now = CUSTOM.y;
	if (p.y > ground + 0.03 && ground > -50.0) {
		// falling, and carried
		vec3 want = vec3(wind.x * 0.75, -0.62 - 0.35 * id, wind.y * 0.75);
		want.xz += vec2(sin(t * 1.7), cos(t * 1.3)) * 0.45;
		want.y += sin(t * 2.3) * 0.28;
		VELOCITY = mix(VELOCITY, want, 1.0 - exp(-DELTA * 2.6));
		air_now = min(air_now + DELTA * 4.0, 1.0);
	} else {
		// on the ground: a gust that beats this leaf's grip takes it along
		float grip = 1.35 + 1.5 * id + 1.6 * climate_wet + (1.0 - top.g) * 0.9;
		float pull = gust - grip;
		if (pull > 0.0) {
			vec2 run = wind * clamp(0.25 + pull * 0.35, 0.0, 0.8);
			VELOCITY.xz = mix(VELOCITY.xz, run, 1.0 - exp(-DELTA * 4.0));
			float hop = hash1(floor(t * 1.5) + id * 71.0);
			VELOCITY.y = hop > 0.72 ? pull * 0.9 * hop : 0.0;
			air_now = max(air_now - DELTA * 1.5, 0.45);
		} else {
			VELOCITY.xz *= exp(-DELTA * 5.0);
			VELOCITY.y = 0.0;
			air_now = max(air_now - DELTA * 3.0, 0.0);
		}
	}
	vec3 next = p + VELOCITY * DELTA;
	float ahead = surface_at(next.xz).r + 0.018;
	if (ahead > next.y + 0.35) {
		// a wall, a car, a step too high: it stays against it
		next.xz = p.xz;
		VELOCITY.xz *= -0.15;
		ahead = ground;
	}
	next.y = ahead > -50.0 ? max(next.y, ahead) : next.y;
	CUSTOM.y = air_now;
	CUSTOM.x += DELTA * (0.6 + 2.6 * id) * air_now * (1.0 + length(VELOCITY.xz) * 0.6);
	float yaw = id * TAU + CUSTOM.x * 0.7;
	mat3 b = turned(yaw, mix(-PI * 0.5 + (id - 0.5) * 0.35, sin(CUSTOM.x * 1.3) * 1.5, air_now), mix((id - 0.5) * 0.3, CUSTOM.x * 1.1, air_now));
	// gone at the end of its life, and none where there is no town
	float life = smoothstep(0.0, 0.03, CUSTOM.w > 0.0 ? 1.0 : 0.0);
	float size = CUSTOM.w * life;
	TRANSFORM = mat4(vec4(b[0] * size, 0.0), vec4(b[1] * size, 0.0), vec4(b[2] * size, 0.0), vec4(next, 1.0));
	ACTIVE = true;
}
