// The stream from one pillar to the next. A ribbon that turns to the viewer; beads of it run the way it flows.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float long = 100.0;
uniform float gone = 0.0;
varying vec4 haze;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec3 side = normalize(cross(NORMAL, view) + 1e-5);
	float t = UV.y;
	float wob = textureLod(cloud, vec2(t * long * 0.02 - TIME * 0.16, 0.3), 1.0).r - 0.5;
	world += side * (UV.x * (0.75 + 0.001 * distance(world, CAMERA_POSITION_WORLD)) + wob * 2.4 * sin(t * PI)) + vec3(0.0, wob * 1.6, 0.0) * sin(t * PI);
	haze = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float run = UV.y * long;
	float n = texture(cloud, vec2(UV.x * 0.16 + 0.4, run * 0.045 - TIME * 0.55)).r * 0.6 + texture(cloud, vec2(UV.x * 0.4, run * 0.11 - TIME * 1.1)).r * 0.4;
	float body = 1.0 - smoothstep(0.1, 1.0, abs(UV.x + (n - 0.5) * 1.6));
	float bead = pow(0.5 + 0.5 * sin(run * 0.55 - TIME * 7.0), 10.0);
	float left = smoothstep(gone - 0.05, gone + 0.08, UV.y + 0.05) * step(gone, 0.99);  // it dies from its spring onwards
	float a = smoothstep(0.35, 0.75, n * body + body * 0.25) * 0.75 * left * (1.0 - haze.a);
	float glow = (smoothstep(0.06, 0.0, abs(n - 0.52)) * 0.8 + bead * 1.4) * body * left * (1.0 - haze.a);
	ALBEDO = vec3(0.012, 0.003, 0.010) * a + vec3(0.80, 0.03, 0.06) * glow;
	ALPHA = a;
	FOG = vec4(0.0);
}
