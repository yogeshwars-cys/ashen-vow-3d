// Smoke that stands over a black fire, seen from across the land.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying flat float seed;
varying vec2 at;
varying vec4 haze;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = INSTANCE_CUSTOM.r;
	float size = INSTANCE_CUSTOM.g;
	vec3 f = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0) + 1e-4);
	at = vec2(VERTEX.x * 2.0, VERTEX.y);
	float up = VERTEX.y * 19.0 * size;
	vec3 world = o + vec3(f.z, 0.0, -f.x) * VERTEX.x * (2.0 + VERTEX.y * 10.0) * size + vec3(0.75, 0.0, 0.42) * up * VERTEX.y * 0.9 + vec3(0.0, up, 0.0);
	haze = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float t = TIME * 0.035 + seed * 9.0;
	float n = texture(cloud, vec2(at.x * 0.24 + seed, at.y * 0.55 - t)).r * 0.6 + texture(cloud, vec2(at.x * 0.5 - seed, at.y * 1.3 - t * 2.1)).r * 0.4;
	float body = pow(max(1.0 - at.x * at.x, 0.0), 2.0);
	ALBEDO = mix(vec3(0.020, 0.017, 0.020), air_near.rgb * 0.35, at.y * 0.6);
	ALPHA = smoothstep(0.35, 0.95, n + body * 0.22 - 0.10) * body * smoothstep(0.0, 0.10, at.y) * smoothstep(1.0, 0.25, at.y) * 0.8;
	FOG = haze;
}
