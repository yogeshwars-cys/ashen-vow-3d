// Plain fractured cap for stone and wood. Tint comes from base_color.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 base_color : source_color = vec3(0.17, 0.15, 0.145);
uniform float crack_scale = 6.5;

float _hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float _edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(_hash(n + g), _hash(n + g + vec2(13.4, 3.1)));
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

void fragment() {
	vec2 q = (UV - vec2(0.5)) * vec2(crack_scale);
	float edge = _edge(q);
	float crack = 1.0 - smoothstep(0.02, 0.09, edge);
	float grit = _hash(floor(UV * 48.0));
	vec3 col = base_color * mix(0.82, 1.12, grit);
	col = mix(col, base_color * 0.28, crack);
	// Faint inner grain so a fresh face is not a flat fill.
	float ring = smoothstep(0.2, 0.95, length((UV - vec2(0.5)) * 2.0));
	col = mix(col * 1.05, col * 0.75, ring * 0.45);
	ALBEDO = col;
	ROUGHNESS = mix(0.94, 0.72, crack);
	SPECULAR = 0.08;
	METALLIC = 0.0;
}
