// Loose stones round the player, most of them on roads, slopes and shores.
shader_type spatial;
render_mode world_vertex_coords;
#include "res://shaders/underfoot.gdshaderinc"

uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 tint;

void vertex() {
	vec4 kind;
	vec3 up;
	vec4 own = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec4 at = stand(o, eye_at.xyz, kind, up);
	at.w *= clamp((share - own.b) * 8.0 + 1.0, 0.0, 1.0);
	float want = 0.10 + 0.55 * smoothstep(0.1, 0.4, kind.r) + smoothstep(0.96, 0.80, up.y) + smoothstep(5.0, 2.0, at.y);
	float size = at.w * step(own.r, want) * step(-0.6, at.y);
	size *= 1.0 - smoothstep(0.26, 0.38, kind.r) * (1.0 - smoothstep(0.46, 0.60, kind.r));  // that much bare earth is a floor
	vec3 v = VERTEX - o;
	UV = v.xz * 0.9 + own.gb * 7.0 + v.y;
	VERTEX = at.xyz + v * size - vec3(0.0, 0.015, 0.0);
	tint = mix(vec3(0.75, 0.70, 0.62), vec3(1.2, 1.1, 1.0), own.g) * mix(0.4, 1.0, kind.b) * mix(0.55, 1.05, kind.a);
	haze = air(CAMERA_POSITION_WORLD, VERTEX, at.xz, TIME);
}

void fragment() {
	ALBEDO = texture(rock_a, UV).rgb * tint * 1.25 * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(0.9, 0.35, wet);
	SPECULAR = 0.35;
	FOG = haze;
}
