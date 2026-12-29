// Church floor under a leaking roof: hewn stone, and water standing wherever it lies low.
shader_type spatial;
#include "res://shaders/layers.gdshaderinc"

uniform sampler2D hewn_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D hewn_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(0.80, 0.78, 0.76);
uniform float wet : hint_range(0.0, 1.0) = 0.8;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(way);
	vec4 a, m;
	vec3 b;
	three_ways(hewn_a, hewn_n, at, 2.1, n, sides_of(n, 5.0), false, a, m, b);
	float low = texture(cloud, at.xz / 7.0).r * 0.7 + texture(cloud, at.zx / 2.3).r * 0.3;
	float damp = smoothstep(0.36, 0.56, low) * wet * max(n.y, 0.0);
	float pool = smoothstep(0.50, 0.60, low + (0.5 - a.a) * 0.22) * wet * smoothstep(0.9, 0.99, n.y);
	ALBEDO = a.rgb * tint * COLOR.rgb * mix(1.0, 0.42, max(damp, pool));
	ROUGHNESS = mix(mix(m.b, 0.42, damp), 0.05, pool);
	SPECULAR = mix(0.35, 0.5, pool);
	AO = mix(m.a, 1.0, pool);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mix(b, n, pool * 0.97));
}
