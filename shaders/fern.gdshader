// Dead fern and saplings under the trees, round the player.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "res://shaders/underfoot.gdshaderinc"

uniform sampler2D spray : source_color, repeat_disable, filter_linear_mipmap;
varying vec3 tint;

void vertex() {
	vec4 kind;
	vec3 up;
	vec4 own = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec4 at = stand(o, eye_at.xyz, kind, up);
	at.w *= clamp((share - own.b) * 8.0 + 1.0, 0.0, 1.0);
	float size = at.w * step(own.r, kind.g * 1.3 + 0.05) * (1.0 - smoothstep(0.1, 0.35, kind.r)) * smoothstep(0.6, 0.75, up.y) * step(2.0, at.y);
	vec3 v = (VERTEX - o) * size;
	v.xz += sin(TIME * vec2(2.3, 1.9) + at.zx) * 0.05 * v.y;
	VERTEX = at.xyz + v - vec3(0.0, 0.03, 0.0);
	tint = mix(vec3(0.34, 0.24, 0.16), vec3(0.26, 0.27, 0.17), own.g) * (0.6 + 0.6 * own.b) * mix(0.35, 1.0, kind.b) * mix(0.55, 1.05, kind.a);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.7));
	haze = air(CAMERA_POSITION_WORLD, VERTEX, at.xz, TIME);
}

void fragment() {
	vec4 s = texture(spray, UV);
	ALPHA = s.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = s.rgb * tint * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(0.9, 0.55, wet);
	SPECULAR = 0.15;
	BACKLIGHT = s.rgb * tint * 0.5;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	FOG = haze;
}
