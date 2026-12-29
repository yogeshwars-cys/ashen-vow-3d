// A baked material on anything, laid on from three sides. Vertex colour tints it.
shader_type spatial;
#include "res://shaders/layers.gdshaderinc"

uniform sampler2D look : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D form : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile = 2.0;
uniform vec3 tint = vec3(1.0);
uniform bool in_world = false;
uniform bool lying = false;  // the grain runs along the piece, not up it
uniform float wet = 0.0;
uniform float shine = 0.35;
varying vec3 at;
varying vec3 way;

void vertex() {
	at = in_world ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
	way = in_world ? normalize(mat3(MODEL_MATRIX) * NORMAL) : NORMAL;
}

void fragment() {
	vec3 n = normalize(way);
	vec4 a, m;
	vec3 b;
	three_ways(look, form, at, tile, n, sides_of(n, 5.0), lying, a, m, b);
	float soaked = wet * (0.5 + 0.5 * (1.0 - a.a));
	ALBEDO = a.rgb * tint * COLOR.rgb * mix(1.0, 0.55, soaked);
	ROUGHNESS = mix(m.b, 0.28, soaked * 0.8);
	SPECULAR = shine;
	AO = m.a;
	AO_LIGHT_AFFECT = 0.4;
	NORMAL = normalize((in_world ? mat3(VIEW_MATRIX) : mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX)) * (FRONT_FACING ? b : -b));
}
