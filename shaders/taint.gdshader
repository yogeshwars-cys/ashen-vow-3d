// Corrupted energy climbing a pillar: a sleeve of dark, wine-red filth. clean 1: a last thread of holy light.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float clean = 0.0;
uniform float anger = 0.0;
varying vec3 own;
varying vec4 haze;

void vertex() {
	own = VERTEX;
	float n = textureLod(cloud, vec2(UV.x * 1.0 + TIME * 0.06, VERTEX.y * 0.7 - TIME * 0.22), 4.0).r;
	VERTEX.xz *= 0.60 + 0.30 * n + 0.35 * smoothstep(0.1, -0.5, VERTEX.y) + anger * 0.9;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
}

void fragment() {
	float h = own.y + 0.5;
	float a1 = texture(cloud, vec2(UV.x * 2.0 + h * 0.7 + TIME * 0.05, h * 0.9 - TIME * 0.35)).r;
	float a2 = texture(cloud, vec2(UV.x * 4.0 - h * 1.1 - TIME * 0.09, h * 2.0 - TIME * 0.6)).r;
	float n = a1 * 0.6 + a2 * 0.4;
	float ends = smoothstep(0.0, 0.10, h) * smoothstep(1.0, 0.62, h);
	float smoke = smoothstep(0.42, 0.72, n) * ends;
	float vein = smoothstep(0.022, 0.0, abs(n - 0.53)) * ends;
	vec3 hot = mix(vec3(0.62, 0.02, 0.05), vec3(1.0, 0.66, 0.30), clean);
	float left = 1.0 - clean * 0.88;
	float a = smoke * 0.80 * (1.0 - clean) * (1.0 - haze.a);
	ALBEDO = vec3(0.012, 0.003, 0.010) * a + hot * (vein * (0.55 + 3.0 * anger) + clean * (1.0 - clean) * 1.1 * n * n * ends) * left * (1.0 - haze.a);
	ALPHA = a;
	FOG = vec4(0.0);
}
