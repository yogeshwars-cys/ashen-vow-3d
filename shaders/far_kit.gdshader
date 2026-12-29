// Far buildings: photographs of the real ones from twelve sides, turned to the viewer and lit like them.
// INSTANCE_CUSTOM: row in the picture, half width, foot, height; metres before the building's own scale. Made by tools/bake_far_kit.gd.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"

uniform sampler2D look : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D form : repeat_disable, filter_linear_mipmap;  // which way it faces, seen from the camera; b = lit windows
uniform float rows = 18.0;
uniform mat4 to_map;
uniform float wet = 0.0;
const float SIDES = 12.0;
varying vec4 haze;
varying flat vec4 cells;  // column of the nearest view and of the next, share of the next, share shown
varying vec2 at;
varying flat float row;
varying flat vec3 face;
varying flat float seed;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - o;
	float shown = smoothstep(reach_big.z, reach_big.w, distance(o, eye_at.xyz));
	vec3 f = normalize(vec3(way.x, 0.0, way.z) + 1e-5);
	vec3 r = vec3(f.z, 0.0, -f.x);
	vec3 l = transpose(mat3(MODEL_MATRIX)) * f;
	float a = mod(atan(l.x, l.z) / TAU * SIDES + SIDES, SIDES);
	cells = vec4(mod(floor(a), SIDES), mod(floor(a) + 1.0, SIDES), smoothstep(0.3, 0.7, fract(a)), shown);
	at = vec2(VERTEX.x + 0.5, 1.0 - VERTEX.y);
	row = INSTANCE_CUSTOM.r;
	face = f;
	seed = fract(dot(o.xz, vec2(0.137, 0.271)));
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 w = o + r * VERTEX.x * 2.0 * INSTANCE_CUSTOM.g * s + vec3(0.0, INSTANCE_CUSTOM.b + VERTEX.y * INSTANCE_CUSTOM.a, 0.0) * s;
	if (shown <= 0.0) w = o;
	haze = air(CAMERA_POSITION_WORLD, w, (to_map * vec4(w, 1.0)).xz, TIME);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float g = grain(FRAGCOORD.xy, TIME);
	if (g > cells.w) discard;
	float turn = fract(g * 7.31 + 0.37);
	vec2 uv = vec2((clamp(at.x, 0.004, 0.996) + (turn < cells.z ? cells.y : cells.x)) / SIDES, (row + clamp(at.y, 0.004, 0.996)) / rows);
	vec2 size = vec2(textureSize(look, 0));
	vec2 dx = dFdx(at) / vec2(SIDES, rows), dy = dFdy(at) / vec2(SIDES, rows);
	vec4 c = textureGrad(look, uv, dx, dy);
	vec2 px = max(abs(dx), abs(dy)) * size;
	ALPHA = c.a * (1.0 + max(log2(max(px.x, px.y)), 0.0) * 0.12);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 m = textureGrad(form, uv, dx, dy).rgb;
	vec2 b = m.rg * 2.0 - 1.0;
	vec3 r = vec3(face.z, 0.0, -face.x);
	vec3 n = normalize(r * b.x + vec3(0.0, b.y, 0.0) + face * sqrt(max(1.0 - dot(b, b), 0.02)));
	ALBEDO = c.rgb * mix(1.0, 0.58, wet);
	ROUGHNESS = mix(0.9, 0.45, wet * 0.8);
	SPECULAR = 0.35;
	EMISSION = vec3(1.0, 0.40, 0.11) * smoothstep(0.35, 0.8, m.b) * (2.2 + 0.4 * sin(TIME * 5.0 + seed * 60.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	FOG = haze;
}
