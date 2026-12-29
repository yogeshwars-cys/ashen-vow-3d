shader_type particles;

uniform float span = 36.0;
uniform float height = 14.0;
uniform float fall_speed = 1.0;
uniform float drift = 0.55;
uniform float size_min = 0.018;
uniform float size_max = 0.055;
uniform vec3 ash_color : source_color = vec3(0.62, 0.60, 0.57);
uniform float smoke = 0.0;

uint hash_u(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

float rnd(inout uint s) {
	s = hash_u(s + 0x9e3779b9u);
	return float(s & 0xffffffu) / 16777215.0;
}

void start() {
	uint s = hash_u(NUMBER + 17u);
	float rx = rnd(s);
	float ry = rnd(s);
	float rz = rnd(s);
	float rs = rnd(s);
	CUSTOM = vec4(rx * 6.28318, (rx - 0.5) * span, (rz - 0.5) * span, mix(size_min, size_max, rs));
	TRANSFORM[3].xyz = vec3(CUSTOM.y, ry * height, CUSTOM.z);
	COLOR = vec4(ash_color, smoke > 0.5 ? 0.16 : 0.72);
}

void process() {
	float t = fract(TIME / LIFETIME + CUSTOM.x * 0.159155);
	float y;
	if (smoke > 0.5) {
		y = mix(0.4, height * 0.55, t);
	} else {
		y = mix(height, -0.4, t);
	}
	float sway = sin(TIME * 0.45 + CUSTOM.x) * drift;
	float sway_z = cos(TIME * 0.33 + CUSTOM.x * 1.7) * drift * 0.65;
	TRANSFORM[3].xyz = vec3(CUSTOM.y + sway, y, CUSTOM.z + sway_z);
	float s = CUSTOM.w * (smoke > 0.5 ? (1.0 + t * 1.8) : 1.0);
	TRANSFORM[0].xyz = vec3(s, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, s, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, s);
	if (smoke > 0.5) {
		COLOR.a = 0.18 * (1.0 - t) * smoothstep(0.0, 0.15, t);
	} else {
		COLOR.a = 0.55 * smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.82, t);
	}
}
