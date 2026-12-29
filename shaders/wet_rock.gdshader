// The cliff and the ground at its foot. Vertex colour: r = moss and grass, g = seeping water, b = shade in the cracks.
shader_type spatial;
#include "res://shaders/layers.gdshaderinc"

uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D heath_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D heath_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float wet = 0.0;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

float smoke(vec3 p, vec3 w) {
	return texture(cloud, p.zy).r * w.x + texture(cloud, p.xz).r * w.y + texture(cloud, p.xy).r * w.z;
}

void fragment() {
	vec3 n = normalize(way);
	vec3 w = sides_of(n, 4.0);
	vec4 ra, rn, fa, fn, ha, hn, ta, tn;
	vec3 rb, fb, hb, tb;
	three_ways(rock_a, rock_n, at, 5.0, n, w, false, ra, rn, rb);
	three_ways(rock_a, rock_n, at.yzx + 3.1, 1.7, n.yzx, w.yzx, false, fa, fn, fb);
	three_ways(heath_a, heath_n, at, 2.4, n, w, false, ha, hn, hb);
	three_ways(track_a, track_n, at, 2.0, n, w, false, ta, tn, tb);
	float stain = smoke(at * vec3(0.05, 0.018, 0.05), w);
	float fine = smoke(at * 0.45, w);
	vec3 rock = ra.rgb * mix(0.75, 1.30, fa.a) * mix(0.55, 1.35, stain);
	float m = smoothstep(0.38, 0.55, COLOR.r + (fine - 0.5) * 0.5 + (ha.a - ra.a) * 0.25);
	float grit = (1.0 - m) * smoothstep(0.55, 0.75, n.y) * smoothstep(0.42, 0.55, fine + ta.a * 0.2);
	vec3 col = mix(mix(rock, ta.rgb, grit), ha.rgb * mix(vec3(0.75, 0.78, 0.68), vec3(1.2, 1.08, 0.88), stain), m);
	float seep = clamp(COLOR.g * 0.75 + wet * (0.55 + 0.45 * fine), 0.0, 1.0);
	col *= mix(0.12, 1.0, COLOR.b);
	ALBEDO = col * mix(1.0, 0.50, seep);
	ROUGHNESS = mix(mix(rn.b, hn.b, m), 0.30, seep * (1.0 - m * 0.7));
	SPECULAR = mix(0.3, 0.5, seep);
	vec3 b = normalize(mix(rb + (fb.zxy - n) * 0.5, mix(tb, hb, m), max(m, grit)));
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * b);
	AO = COLOR.b * mix(rn.a, hn.a, m);
	AO_LIGHT_AFFECT = 0.45;
}
