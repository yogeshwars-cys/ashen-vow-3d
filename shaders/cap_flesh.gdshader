// Cross-section of a cut body: dark meat ring, bone core, embers in the meat.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 meat_dark : source_color = vec3(0.145, 0.02, 0.018);
uniform vec3 meat_mid : source_color = vec3(0.42, 0.07, 0.045);
uniform vec3 bone_color : source_color = vec3(0.902, 0.847, 0.784);
uniform vec3 bone_pore : source_color = vec3(0.62, 0.55, 0.48);
uniform vec3 ember_color : source_color = vec3(1.0, 0.478, 0.165);

varying vec3 wp;

float _hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float _noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = _hash(i);
	float b = _hash(i + vec2(1.0, 0.0));
	float c = _hash(i + vec2(0.0, 1.0));
	float d = _hash(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Distance to the nearest voronoi edge. Small values are cracks.
float _crack(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(_hash(n + g), _hash(n + g + vec2(19.1, 7.7)));
			float d = length(g + o - f);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return md2 - md1;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float fiber = _noise(vec2(ang * 2.2, r * 14.0));
	float grain = _noise(q * 9.0);

	float bone = 1.0 - smoothstep(0.15, 0.28, r);
	float pore = smoothstep(0.55, 0.95, _noise(q * 22.0));
	vec3 bone_col = mix(bone_color, bone_pore, pore * 0.55);

	float ring = smoothstep(0.62, 0.80, r);
	vec3 meat = mix(meat_mid, meat_dark, ring);
	meat *= mix(0.78, 1.08, fiber);
	meat = mix(meat, meat * 0.55, smoothstep(0.86, 1.02, r));

	vec3 albedo = mix(meat, bone_col, bone);
	// Marrow line where bone meets meat.
	float cortex = smoothstep(0.12, 0.18, r) * (1.0 - smoothstep(0.22, 0.32, r));
	albedo = mix(albedo, bone_pore * 0.65, cortex);

	float zone = smoothstep(0.26, 0.36, r) * (1.0 - smoothstep(0.58, 0.76, r));
	float cracks = 1.0 - smoothstep(0.015, 0.07, _crack(q * 7.5 + vec2(ang, r)));
	float ember = zone * cracks * mix(0.65, 1.0, grain);
	float marrow_glow = (1.0 - smoothstep(0.0, 0.1, r)) * 0.35;

	float pulse = 0.82 + 0.18 * sin(TIME * 4.5 + r * 18.0 + ang * 2.0);
	ALBEDO = albedo;
	EMISSION = ember_color * (ember * 2.4 + marrow_glow) * pulse;
	ROUGHNESS = mix(0.78, 0.46, bone);
	SPECULAR = mix(0.35, 0.18, bone);
	METALLIC = 0.0;
}
