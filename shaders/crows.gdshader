// Birds that wheel over the dead. The mesh is one flock; COLOR: r which bird, g wing (0 body, 1 tip). INSTANCE_CUSTOM: r seed, g radius.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
varying vec4 haze;

void vertex() {
	float k = COLOR.r * 40.0 + INSTANCE_CUSTOM.r * 17.0;
	vec3 r = fract(sin(vec3(k * 12.99, k * 78.23, k * 37.7)) * 43758.5);
	float turn = TIME * (0.16 + 0.14 * r.x) * (r.y > 0.75 ? -1.0 : 1.0) + r.z * TAU;
	float way = r.y > 0.75 ? -1.0 : 1.0;
	float wide = INSTANCE_CUSTOM.g * (0.35 + 0.65 * r.y);
	vec3 out_ = vec3(cos(turn), 0.0, sin(turn));
	vec3 ahead = vec3(-sin(turn), 0.0, cos(turn)) * way;
	vec3 c = MODEL_MATRIX[3].xyz + out_ * wide + vec3(0.0, (r.x - 0.5) * wide * 0.7 + sin(TIME * 0.5 + r.z * 9.0) * 1.5, 0.0);
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + r.x * 30.0));
	float flap = sin(TIME * (9.0 + 3.0 * r.z) + r.y * 20.0) * mix(0.75, 0.10, glide) + 0.12;
	vec3 wing = VERTEX.x * out_ * cos(flap * COLOR.g) + vec3(0.0, abs(VERTEX.x) * sin(flap) * COLOR.g + VERTEX.x * 0.25 * way, 0.0);
	vec3 world = c + (wing - ahead * VERTEX.z) * 0.95;
	haze = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.010, 0.010, 0.012);
	FOG = haze;
}
