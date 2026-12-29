// Skin for everything that dies: painted maps, a flash when struck, and a burn that eats the body to ash.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform float burn : hint_range(0.0, 1.2) = 0.0;
uniform float flash = 0.0;
uniform float inner = 0.0;

varying vec3 lp;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { lp = VERTEX; }

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint;
	float n = noise(lp * 9.0) * 0.65 + noise(lp * 26.0) * 0.35;
	if (burn > 0.001) {
		if (n < burn) {
			discard;
		}
		float edge = smoothstep(burn + 0.14, burn, n);
		col = mix(col, vec3(0.02), smoothstep(0.0, 0.35, burn + 0.25 - n + burn));
		EMISSION = vec3(1.0, 0.34, 0.07) * edge * 6.0;
	}
	ALBEDO = col;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.35;
	if (FRONT_FACING) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	} else {
		ALBEDO = vec3(0.12, 0.015, 0.012);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION += vec3(1.0, 0.75, 0.5) * flash * (0.25 + rim) + vec3(1.0, 0.3, 0.08) * inner * rim;
}
