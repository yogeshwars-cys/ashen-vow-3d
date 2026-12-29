// Fire that gives no warmth and never goes out: tongues of black with a sick edge. Cards turned to the viewer. INSTANCE_CUSTOM: r seed, g size.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float strength = 1.0;
uniform vec3 edge : source_color = vec3(0.40, 0.34, 0.44);
uniform float reach = 260.0;
varying flat float seed;
varying vec2 at;
varying vec4 haze;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	seed = INSTANCE_CUSTOM.r;
	float d = distance(o, CAMERA_POSITION_WORLD);
	float size = INSTANCE_CUSTOM.g * strength * (1.0 - smoothstep(reach * 0.8, reach, d));
	vec3 f = normalize((CAMERA_POSITION_WORLD - o) * vec3(1.0, 0.0, 1.0) + 1e-4);
	at = vec2(VERTEX.x * 2.0, VERTEX.y);
	vec3 world = o + (vec3(f.z, 0.0, -f.x) * VERTEX.x * 1.5 + vec3(0.0, VERTEX.y * 2.3, 0.0)) * size + f * size * 0.15;
	haze = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	if (size <= 0.01) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float t = TIME * 0.75 + seed * 20.0;
	float n = textureLod(cloud, vec2(at.x * 0.13 + seed, at.y * 0.11 - t * 0.16), 2.5).r * 0.62 + textureLod(cloud, vec2(at.x * 0.31 - seed, at.y * 0.21 - t * 0.34), 2.5).r * 0.38;
	float x = at.x + (n - 0.5) * 1.1 * at.y;
	float body = 1.0 - smoothstep(0.0, 0.95 * (1.0 - at.y * 0.8) + 0.04, abs(x));
	float heat = clamp(body * 1.15 + (n - 0.52) * 2.1 - at.y * 0.95, 0.0, 1.0) * smoothstep(0.0, 0.06, at.y) * smoothstep(1.0, 0.8, at.y);
	float dark = smoothstep(0.10, 0.30, heat);
	float rim = smoothstep(0.0, 0.12, heat) * (1.0 - smoothstep(0.08, 0.40, heat));
	float vein = smoothstep(0.045, 0.0, abs(n - 0.56)) * dark * (1.0 - at.y) * 0.5;
	vec3 glow = mix(edge, vec3(0.75, 0.07, 0.03), smoothstep(0.42, 0.05, at.y + (n - 0.5) * 0.5)) * (rim * rim * 0.30 + vein * 0.35);
	float a = max(dark * 0.97, rim * 0.45) * (1.0 - haze.a);
	ALBEDO = vec3(0.004, 0.003, 0.006) * a + glow * (1.0 - haze.a);
	ALPHA = a;
	FOG = vec4(0.0);
}
