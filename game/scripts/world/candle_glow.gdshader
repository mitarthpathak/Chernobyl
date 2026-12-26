shader_type spatial;
// The inside of a jack-o'-lantern (pumpkin.gd): flesh that a candle lights,
// brighter the nearer it is to the flame.
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform vec3 flame = vec3(0.0, 0.08, 0.0);
uniform float lit = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c = texture(picture, UV).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	float d = max(distance(at, flame), 0.03);
	EMISSION = c * vec3(1.0, 0.52, 0.15) * lit * min(0.030 / (d * d), 5.0);
}
