// The land of Atarax. One flat square of grid, laid down many times and lifted to the height map.
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D slopes : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ground : filter_linear_mipmap_anisotropic, repeat_disable;  // r road, g woods, b hollows, a sunlight
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D blight : repeat_enable, filter_linear_mipmap;
uniform sampler2D heath_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D heath_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float across = 5120.0;  // metres from edge to edge
uniform float wet = 0.0;
uniform bool beyond = false;  // the mountains outside the map
uniform vec4 bare = vec4(0.0);  // ride frame of the ground that has a finer model: origin xz, forward xz
uniform vec4 bare_size = vec4(1.0, -1.0, 1.0, -1.0);  // right from, to; ahead from, to
instance uniform vec4 patch_at;  // corner x z, size, skirt
varying vec3 at;
varying vec3 world;
varying vec2 hump;

float lumps(vec2 p) {
	return (textureLod(cloud, p / 11.0, 1.0).r - 0.5) * 0.24 + (textureLod(cloud, p.yx / 3.1, 2.0).r - 0.5) * 0.12;
}

void vertex() {
	vec2 p = patch_at.xy + VERTEX.xz * patch_at.z;
	float h = textureLod(heights, p / across + 0.5, 0.0).r;
	hump = vec2(0.0);
	float close = 1.0 - smoothstep(24.0, 60.0, distance((MODEL_MATRIX * vec4(p.x, h, p.y, 1.0)).xyz, CAMERA_POSITION_WORLD));
	close *= 1.0 - smoothstep(0.08, 0.30, textureLod(ground, p / across + 0.5, 0.0).r);  // none on roads or under houses, where feet and floors need the true height
	if (close > 0.0 && patch_at.z < 90.0) {  // unevenness finer than the map holds
		float e = 0.35;
		float a = lumps(p);
		hump = vec2(lumps(p + vec2(e, 0.0)) - a, lumps(p + vec2(0.0, e)) - a) / e * close;
		h += a * close;
	}
	VERTEX = vec3(p.x, h - patch_at.w * (1.0 - UV2.x), p.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
	at = vec3(p.x, h, p.y);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float smoke(vec2 p) { return texture(cloud, p).r; }

// One kind of ground, near and far scale mixed so that no pattern shows.
void layer(sampler2D ta, sampler2D tn, vec2 p, vec4 dp, float tile, float far, float swap, out vec4 a, out vec4 n) {
	vec2 u = p / tile;
	vec2 v = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / (tile * 7.3);
	float k = clamp(far + swap * 0.45, 0.0, 1.0);
	vec4 gu = dp / tile;
	vec4 gv = vec4(dp.x * 0.8 - dp.y * 0.6, dp.x * 0.6 + dp.y * 0.8, dp.z * 0.8 - dp.w * 0.6, dp.z * 0.6 + dp.w * 0.8) / (tile * 7.3);
	k = k < 0.03 ? 0.0 : (k > 0.97 ? 1.0 : k);
	a = vec4(0.0);
	n = vec4(0.0);
	if (k < 1.0) {
		a = textureGrad(ta, u, gu.xy, gu.zw) * (1.0 - k);
		n = textureGrad(tn, u, gu.xy, gu.zw) * (1.0 - k);
	}
	if (k > 0.0) {
		a += textureGrad(ta, v, gv.xy, gv.zw) * k;
		n += textureGrad(tn, v, gv.xy, gv.zw) * k;
	}
}

void fragment() {
	vec2 rel = at.xz - bare.xy;
	float ahead = dot(rel, bare.zw);
	float right = dot(rel, vec2(-bare.w, bare.z));
	if (!beyond && right > bare_size.x && right < bare_size.y && ahead > bare_size.z && ahead < bare_size.w) discard;
	vec2 uv = at.xz / across + 0.5;
	vec2 s = texture(slopes, uv).rg * 2.0 - 1.0;
	vec3 n = normalize(vec3(s.x - hump.x, sqrt(max(1.0 - dot(s, s), 0.01)), s.y - hump.y));
	vec4 g = beyond ? vec4(0.0, 0.0, 1.0, 0.8) : texture(ground, uv);
	float d = length(world - CAMERA_POSITION_WORLD);
	vec3 q = at * (beyond ? 0.12 : 1.0);
	float big = smoke(q.xz / 340.0) * 0.6 + smoke(q.zx / 97.0) * 0.4;
	float mid = smoke(q.xz / 31.0);
	float far = smoothstep(14.0, 130.0, d);
	float swap = smoothstep(0.45, 0.6, mid);
	vec3 qx = dFdx(q), qy = dFdy(q);
	vec4 dp = vec4(qx.xz, qy.xz);

	float steep = 1.0 - n.y;
	float cliff = smoothstep(0.13, 0.30, steep + (mid - 0.5) * 0.14);
	float road = smoothstep(0.15, 0.75, g.r) * (1.0 - cliff);
	float shore = beyond ? 0.0 : smoothstep(6.0, 1.0, at.y);

	// only the kinds of ground that show here are read
	vec4 a0 = vec4(0.0), a1 = vec4(0.0), a2 = vec4(0.0), a3 = vec4(0.0);
	vec4 n0 = vec4(0.5), n1 = vec4(0.5), n2 = vec4(0.5), n3 = vec4(0.5);
	vec3 bent = n;
	if (cliff < 0.99) layer(heath_a, heath_n, q.xz, dp, 2.4, far, swap, a0, n0);
	if (cliff < 0.99 && g.g > 0.02) layer(litter_a, litter_n, q.xz, dp, 2.0, far, swap, a1, n1);
	if (max(road, shore) > 0.01) layer(track_a, track_n, q.xz, dp, 2.0, far, swap, a2, n2);
	if (cliff > 0.01) {
		three_ways_at(rock_a, rock_n, q + vec3(0.0, (big - 0.5) * 14.0, 0.0), qx, qy, mix(9.0, 46.0, smoothstep(60.0, 260.0, d)), n, sides_of(n, 4.0), false, a3, n3, bent);

		// rock beds run level through every cliff, and water has streaked them
		float wavy = q.y + (smoke(q.xz / 180.0) - 0.5) * 30.0;
		float beds = smoke(vec2(wavy / 34.0, 0.37 + (q.x + q.z) / 900.0)) * 0.6 + smoke(vec2(wavy / 9.0, 0.11 + (q.x - q.z) / 500.0)) * 0.4;
		vec3 w = sides_of(n, 3.0);
		float streak = smoke(vec2(q.x / 24.0, q.y / 210.0)) * w.z + smoke(vec2(q.z / 24.0, q.y / 210.0)) * w.x + mid * w.y;
		a3.rgb *= mix(0.42, 1.55, clamp(beds * 0.9 + streak * 0.7 - 0.35, 0.0, 1.0));
	}

	a0.rgb *= mix(vec3(0.72, 0.74, 0.66), vec3(1.25, 1.12, 0.90), big);
	a0.rgb = mix(a0.rgb, a0.rgb * vec3(1.22, 0.78, 0.54), smoothstep(0.50, 0.70, smoke(q.zx / 210.0 + 0.3)) * 0.65);  // bracken
	a1.rgb *= 0.75 + 0.6 * mid;
	// the land is dying: the colour has gone out of it, and there are places where nothing will grow again
	a0.rgb = mix(a0.rgb, vec3(dot(a0.rgb, vec3(0.4))) * vec3(1.0, 0.93, 0.78), 0.55) * 0.72;
	a1.rgb = mix(a1.rgb, vec3(dot(a1.rgb, vec3(0.4))), 0.45) * 0.72;
	a2.rgb *= vec3(0.60, 0.54, 0.50);
	a0.rgb *= mix(vec3(1.0), vec3(0.42, 0.36, 0.34), smoothstep(0.50, 0.68, texture(blight, q.xz / 97.0 + 0.4).r * 0.75 + texture(blight, q.zx / 13.0).r * 0.25));
	a2.rgb *= mix(vec3(1.0), vec3(0.50, 0.24, 0.20), smoothstep(0.60, 0.78, texture(blight, q.zx / 19.0 + 0.7).r));  // blood in the mud

	vec4 k = vec4(1.0, g.g * 1.25, max(road, shore) * 1.6, 0.0);
	k.x *= 1.0 - max(road, shore) * 0.8;
	k *= 1.0 - cliff;
	k.w = cliff * 1.2;
	k *= vec4(a0.a, a1.a, a2.a, a3.a) + 0.30;  // whatever stands highest shows
	float top = max(max(k.x, k.y), max(k.z, k.w));
	k = max(k - top + 0.16, 0.0);
	k /= k.x + k.y + k.z + k.w;
	vec3 col = a0.rgb * k.x + a1.rgb * k.y + a2.rgb * k.z + a3.rgb * k.w;
	vec4 m = n0 * k.x + n1 * k.y + n2 * k.z + n3 * k.w;
	vec3 e = slope_of(m) * (1.0 - k.w);
	n = normalize(mix(n, bent, k.w) + vec3(e.x, 0.0, -e.y) * mix(1.0, 0.45, far));

	col *= mix(0.30, 1.0, g.b) * mix(0.50, 1.10, g.a);
	float soaked = wet * (0.45 + 0.55 * (1.0 - m.a));
	ALBEDO = col * mix(1.0, 0.62, soaked);
	ROUGHNESS = mix(m.b, 0.42, soaked * 0.8);
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	AO = g.b * m.a;
	AO_LIGHT_AFFECT = 0.4;
	FOG = air(CAMERA_POSITION_WORLD, world, at.xz, TIME);
}
