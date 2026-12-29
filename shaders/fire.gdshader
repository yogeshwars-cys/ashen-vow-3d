// A fire in a brazier: one card turned to the viewer, tongues made of moving smoke noise.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying flat float seed;
varying vec2 at;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = fract(dot(o.xz, vec2(0.37, 0.71)));
	vec3 f = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0) + 1e-4);
	at = vec2(VERTEX.x * 2.0, VERTEX.y);
	VERTEX = vec3(f.z, 0.0, -f.x) * VERTEX.x * 0.95 + vec3(0.0, VERTEX.y * 1.25, 0.0);
}

void fragment() {
	float t = TIME * 0.9 + seed * 20.0;
	float n = texture(cloud, vec2(at.x * 0.22 + seed, at.y * 0.28 - t * 0.55)).r * 0.65 + texture(cloud, vec2(at.x * 0.55 - seed, at.y * 0.6 - t * 1.1)).r * 0.35;
	float x = at.x + (n - 0.5) * 2.6 * at.y;
	float body = 1.0 - smoothstep(0.0, 0.85 * (1.0 - at.y * 0.75) + 0.05, abs(x));
	float heat = clamp(body * 1.05 + (n - 0.55) * 4.2 - at.y * 0.95 + 0.05, 0.0, 1.0) * smoothstep(0.0, 0.10, at.y) * smoothstep(1.0, 0.75, at.y);
	ALBEDO = mix(vec3(0.9, 0.13, 0.02), vec3(1.0, 0.62, 0.22), smoothstep(0.25, 0.9, heat)) * heat * 1.5;
	FOG = vec4(0.0);
}
