// Castle Indrel seen from far: too distant for the scene's lamps, so it carries its own light. Vertex alpha 1 = glowing glass, .6 = a lit house.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"

uniform vec3 sky_light = vec3(0.5, 0.42, 0.36);
uniform vec3 sun_from = vec3(0.49, 0.29, -0.82);  // on the map
uniform vec3 sun_light = vec3(0.5, 0.3, 0.2);
uniform sampler2D masonry_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D masonry_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float glow = 1.0;
uniform mat4 to_map;
varying vec3 at;
varying vec3 facing;
varying vec3 world;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	at = VERTEX;
	facing = normalize(NORMAL);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = sides_of(n, 4.0);
	vec4 a, m;
	vec3 b;
	three_ways(masonry_a, masonry_n, at, 5.0, n, w, false, a, m, b);
	n = normalize(mix(n, b, 0.6));
	float streak = texture(cloud, vec2((at.x + at.z) * 0.030, at.y * 0.006)).r;
	float patchy = texture(cloud, vec2(at.x - at.z, at.y) * 0.013).r;
	float top = 0.34 + 0.66 * max(n.y, 0.0);
	float sun = max(dot(n, normalize(sun_from)), 0.0);
	vec3 col = COLOR.rgb * a.rgb * 5.0 * mix(1.25, 0.40, smoothstep(0.38, 0.70, streak * 0.65 + patchy * 0.35));
	col *= sky_light * top * 2.0 + sun_light * sun;
	float lit = step(0.95, COLOR.a);
	float candle = hash(floor(at / vec3(9.0, 24.0, 9.0)) + 3.0);
	float flick = 0.85 + 0.15 * sin(TIME * 2.3 + candle * 40.0);
	vec3 ember = vec3(0.62, 0.10, 0.030) * smoothstep(0.35, 0.95, candle) * lit * flick;
	ember += COLOR.rgb * step(0.5, COLOR.a) * (1.0 - lit) * 1.1;
	ALBEDO = col + ember * glow * 3.4;
	FOG = air(CAMERA_POSITION_WORLD, world, (to_map * vec4(world, 1.0)).xz, TIME);
	FOG.a *= 1.0 - 0.35 * lit;
}
