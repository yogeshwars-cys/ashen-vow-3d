// Hands and sword. Drawn in a thin slice of depth right at the lens, so they never sink into walls.
// `ash` burns the surface away from high burn_axis values downward: charred, ember edge, then gone.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.35;
uniform float metallic = 0.9;
uniform float ash : hint_range(0.0, 1.0) = 0.0;
uniform float burn_from = 0.52;
uniform float burn_to = 0.0;
uniform float heat = 0.0;

varying vec3 lp;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.92 + POSITION.z * 0.08;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint;
	float n = noise(lp * 34.0) * 0.6 + noise(lp * 90.0) * 0.4;
	float along = clamp((lp.y - burn_from) / (burn_to - burn_from), 0.0, 1.0);
	float front = ash * 1.35 - along - n * 0.32;
	if (ash > 0.001 && front > 0.0) {
		discard;
	}
	float near = ash > 0.001 ? smoothstep(-0.32, 0.0, front) : 0.0;
	col = mix(col, vec3(0.045, 0.042, 0.04) + n * 0.05, near);
	ALBEDO = col;
	ROUGHNESS = mix(roughness, 0.95, near);
	METALLIC = metallic * (1.0 - near);
	SPECULAR = 0.5;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	EMISSION = vec3(1.0, 0.36, 0.08) * smoothstep(-0.07, 0.0, front) * step(0.001, ash) * 5.0 + vec3(1.0, 0.72, 0.36) * heat;
}
