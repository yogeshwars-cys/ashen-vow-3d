// Standing water: black, still, skinned over with scum. One flat sheet a pond; the height map says where it ends.
shader_type spatial;
render_mode depth_draw_never;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float across = 5120.0;
uniform float foul = 1.0;   // 1 the bog, 0 a pond
uniform float boil = 0.0;   // something is coming up
uniform vec2 heart = vec2(0.0);  // where
uniform vec2 reach = vec2(100.0); // it lies inside this oval, and its bank all round it
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float ring(vec2 p, float t) {  // a bubble breaks and its ring runs out
	vec2 c = floor(p);
	float r = air_hash(c);
	float s = fract(t * 0.35 + r * 7.0);
	vec2 o = vec2(air_hash(c + 3.7), air_hash(c + 9.1)) * 0.5 + 0.25;
	float d = length(fract(p) - o);
	return sin((d - s * 0.4) * 60.0) * smoothstep(0.06, 0.0, abs(d - s * 0.4)) * (1.0 - s) * step(0.35, r);
}

void fragment() {
	vec2 p = world.xz;
	float a = texture(cloud, p / 9.0 + TIME * 0.004).r;
	float b = texture(cloud, p.yx / 3.7 - TIME * 0.007).r;
	float deep = world.y - texture(heights, p / across + 0.5).r + (a - 0.5) * 0.10;
	if (deep < 0.0 || length((p - heart) / reach) > 1.0) discard;
	float d = length(world - CAMERA_POSITION_WORLD);
	float near = smoothstep(40.0, 6.0, d);
	float far_heart = length(p - heart);
	float seethe = boil * smoothstep(19.0, 4.0, far_heart);
	float h = (ring(p / 1.7, TIME) + ring(p.yx / 2.9 + 5.0, TIME * 0.8)) * near * 0.35;
	float wade = length(p - eye_at.xz);  // the knight's own ripples
	h += sin(wade * 9.0 - TIME * 7.0) * exp(-wade * 0.9) * 0.6 * step(eye_at.y - world.y, 2.6);
	h += seethe * (texture(cloud, p / 2.3 + vec2(TIME * 0.31, 0.0)).r + texture(cloud, p.yx / 1.4 - TIME * 0.4).r - 1.0) * 1.1;
	vec3 dx = dFdx(world), dz = dFdy(world);
	float hx = dFdx(h), hy = dFdy(h);
	vec2 g = vec2(hx * dz.z - hy * dx.z, hy * dx.x - hx * dz.x) / (dx.x * dz.z - dx.z * dz.x + 1e-6);
	vec3 n = normalize(vec3((a - 0.5) * 0.10 - clamp(g.x, -4.0, 4.0) * 0.05, 1.0, (b - 0.5) * 0.10 - clamp(g.y, -4.0, 4.0) * 0.05));
	float skin = texture(cloud, p / 17.0 + 0.2).r * 0.55 + texture(cloud, p / 4.1 + TIME * 0.001).r * 0.3 + b * 0.15;
	skin = mix(skin, texture(cloud, p.yx / 71.0 + p / 131.0).r, 0.42);  // no two stretches alike, seen from the cliffs
	float scum = smoothstep(0.50, 0.60, skin + 0.05 * foul - 0.10 * smoothstep(0.5, 2.0, deep)) * (1.0 - seethe);
	float grit = texture(cloud, p * 1.3).r;
	vec3 col = mix(vec3(0.007, 0.007, 0.004), vec3(0.048, 0.055, 0.013) * (0.2 + 1.5 * grit), scum * 0.95);
	col = mix(col, vec3(0.060, 0.012, 0.006), smoothstep(0.55, 0.72, texture(cloud, p.yx / 26.0 + 0.6).r) * 0.6 * foul);  // and blood
	col = mix(col, vec3(0.050, 0.054, 0.022), seethe * smoothstep(0.55, 0.8, grit + h * 0.2));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	float shine = pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 5.0) * 0.62 + 0.02;
	vec3 sky = mix(air_near.rgb, air_far.rgb, pow(clamp(dot(normalize(reflect(-view, n).xz + 1e-4), air_light.xz) * 0.5 + 0.5, 0.0, 1.0), air_far.a));
	ALBEDO = col;
	EMISSION = sky * shine * (1.0 - scum * 0.75) * 0.8;
	ROUGHNESS = mix(0.22, 0.8, scum);
	SPECULAR = mix(0.08, 0.03, max(scum, seethe));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = max(smoothstep(0.0, 0.32, deep) * 0.95, scum * smoothstep(0.0, 0.05, deep) * 0.9);
	FOG = air(CAMERA_POSITION_WORLD, world, p, TIME);
}
