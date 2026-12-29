// Things strewn over the ground round the player: grass, ferns, stones. The same few thousand are used everywhere: each has its place in a
// square that repeats over the whole land, and only the one nearest the eyes is drawn. Works where scene and map are the same space.
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D slopes : filter_linear, repeat_disable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float across = 5120.0;
uniform float span = 44.0;  // side of the repeating square
uniform float wet = 0.0;
uniform float share = 1.0;  // how many of them stand; the rest have shrunk away, the last of each layout first
varying vec4 haze;

float lumps(vec2 p) {  // as in atarax_land.gdshader
	return (textureLod(cloud, p / 11.0, 1.0).r - 0.5) * 0.24 + (textureLod(cloud, p.yx / 3.1, 2.0).r - 0.5) * 0.12;
}

// Where this one stands now. w = 1 near, 0 at the edge of the square.
vec4 stand(vec3 origin, vec3 eye, out vec4 kind, out vec3 up) {
	vec2 p = eye.xz + mod(origin.xz - eye.xz + span * 0.5, span) - span * 0.5;
	float d = distance(p, eye.xz);
	vec2 uv = p / across + 0.5;
	float h = textureLod(heights, uv, 0.0).r;
	kind = textureLod(ground, uv, 0.0);
	h += lumps(p) * (1.0 - smoothstep(24.0, 60.0, distance(vec3(p.x, h, p.y), eye))) * (1.0 - smoothstep(0.08, 0.30, kind.r));
	vec2 s = textureLod(slopes, uv, 0.0).rg * 2.0 - 1.0;
	up = vec3(s.x, sqrt(max(1.0 - dot(s, s), 0.01)), s.y);
	return vec4(p.x, h, p.y, 1.0 - smoothstep(0.33 * span, 0.49 * span, d));
}
