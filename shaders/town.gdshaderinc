// Buildings of Atarax. Vertex alpha: 0 stone, .2 timber, .4 roof planks, .6 cloth, .8 dark opening, 1 lit window.
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"

uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D planks_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D planks_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform mat4 to_map;
uniform float wet = 0.0;
varying vec3 at;
varying vec3 way;
varying vec3 world;
varying flat float seed;
#ifdef FADING
uniform vec2 comes = vec2(-2.0, -1.0);  // metres over which this version comes in
uniform vec2 goes = vec2(9000.0, 9001.0);  // and goes again
varying flat vec2 shown;
#endif

void vertex() {
	seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271)));
	if (COLOR.a > 0.5 && COLOR.a < 0.7) VERTEX.z += sin(TIME * 2.6 + VERTEX.x * 2.2 + VERTEX.y + seed * 40.0) * 0.16 * VERTEX.x;
	at = VERTEX;
	way = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef FADING
	float d = distance(MODEL_MATRIX[3].xyz, eye_at.xyz);
	shown = vec2(smoothstep(comes.x, comes.y, d), smoothstep(goes.x, goes.y, d));
	if (shown.x <= 0.0 || shown.y >= 1.0) VERTEX = vec3(0.0);
#endif
}

float smoke(vec3 p, vec3 w) { return texture(cloud, p.zy).r * w.x + texture(cloud, p.xz).r * w.y + texture(cloud, p.xy).r * w.z; }

void fragment() {
#ifdef FADING
	float g = grain(FRAGCOORD.xy, TIME);
	if (g >= shown.x || g < shown.y) discard;
#endif
	vec3 n = normalize(way);
	vec3 w = sides_of(n, 4.0);
	float a = COLOR.a;
	float worn = smoke(at * 0.11 + seed, w);
	float is_wood = step(0.1, a) * step(a, 0.5);
	vec4 sa, sn, pa, pn;
	vec3 sb, pb;
	vec3 ax = dFdx(at), ay = dFdy(at);
	if (is_wood > 0.5) {
		three_ways_at(planks_a, planks_n, at + seed * 3.0, ax, ay, 1.6, n, w, a > 0.3, pa, pn, pb);
		sa = pa; sn = pn; sb = pb;
	} else {
		three_ways_at(rock_a, rock_n, at + seed * 9.0, ax, ay, 3.6, n, w, false, sa, sn, sb);
	}
	vec3 col = COLOR.rgb * sa.rgb * mix(5.2, 6.4, is_wood);
	float streak = smoke(vec3(at.x * 0.35, at.y * 0.05, at.z * 0.35) + seed, w);
	col *= mix(1.15, 0.48, smoothstep(0.42, 0.72, streak) * (1.0 - is_wood * 0.5));
	float moss = smoothstep(0.50, 0.70, worn + 0.22 * n.y - 0.02 * at.y) * step(a, 0.5);
	col = mix(col, vec3(0.075, 0.082, 0.034) * (0.5 + sa.a), moss * 0.65);
	if (a > 0.5) col = COLOR.rgb * (0.6 + 0.6 * worn);
	float flesh = step(0.72, a) * step(a, 0.78);  // the dead: skin, bone, rope, gore
	float fine = smoke(at * 1.9 + seed, w);
	float furrow = smoke(vec3(at.x * 2.6, at.y * 0.55, at.z * 2.6) + seed, w);
	if (flesh > 0.5) col = COLOR.rgb * (0.35 + 0.7 * fine + 0.7 * furrow);
	ALBEDO = col * mix(1.0, 0.58, wet);
	ROUGHNESS = mix(sn.b, 0.42, wet * 0.8);
	if (flesh > 0.5) ROUGHNESS = mix(0.78, 0.22, clamp(smoothstep(0.01, 0.05, COLOR.r - COLOR.g * 1.7) + wet * smoothstep(0.45, 0.65, fine) * 0.8, 0.0, 1.0));
	SPECULAR = 0.35;
	AO = sn.a;
	AO_LIGHT_AFFECT = 0.4;
	float lit = step(0.95, a) * step(0.35, fract(seed * 7.3 + floor(at.x / 2.5) * 0.37));
	EMISSION = vec3(1.0, 0.40, 0.11) * lit * (2.6 + 0.4 * sin(TIME * 5.0 + seed * 60.0));
	if (a > 0.95 && lit < 0.5) ALBEDO = vec3(0.01);
	BACKLIGHT = step(0.5, a) * step(a, 0.7) * COLOR.rgb;
	vec3 b = a > 0.5 ? n : sb;
	if (flesh > 0.5) {  // furrows of bark and skin
		float h = furrow + fine * 0.5;
		vec3 r1 = cross(ay, n), r2 = cross(n, ax);
		float det = dot(ax, r1);
		b = normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * 0.10 * smoothstep(26.0, 6.0, length(VERTEX)));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (FRONT_FACING ? b : -b));
	FOG = air(CAMERA_POSITION_WORLD, world, (to_map * vec4(world, 1.0)).xz, TIME);
	FOG.a *= 1.0 - lit * 0.5;
}
