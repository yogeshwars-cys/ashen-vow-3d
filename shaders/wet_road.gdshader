// Ground on the road into Atarax. Vertex colour: r = trodden mud, g = standing water, b = shade.
// Every pattern repeats with the land tile, so the seam never shows.
shader_type spatial;

uniform sampler2D heath_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D heath_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float tile = 96.0;
uniform float rain = 0.0;
varying vec3 at;

vec2 rings(vec2 p, float t) {  // slope of the rings that drops make
	vec2 c = floor(p);
	vec2 h = fract(sin(vec2(dot(c, vec2(12.9, 78.2)), dot(c, vec2(39.3, 11.1)))) * 4375.5);
	vec2 d = fract(p) - 0.3 - 0.4 * h;
	float k = fract(t + h.x + h.y);
	float r = length(d);
	return d / max(r, 0.01) * sin((r - k * 0.3) * 70.0) * smoothstep(0.06, 0.0, abs(r - k * 0.3)) * (1.0 - k);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = at.xz / tile;
	vec4 ga = texture(heath_a, p * 40.0), gn = texture(heath_n, p * 40.0);
	vec4 ma = texture(track_a, p * 48.0), mn = texture(track_n, p * 48.0);
	vec4 far = texture(track_a, p.yx * 9.0);
	float patches = texture(cloud, p * 5.0).r * 0.6 + texture(cloud, p * 17.0).r * 0.4;
	vec3 grass = ga.rgb * mix(vec3(1.2, 1.08, 0.88), vec3(0.72, 0.75, 0.66), patches);
	vec3 mud = ma.rgb * mix(0.85, 0.50, patches) * (0.6 + 0.8 * far.a) * vec3(0.92, 0.86, 0.80);
	float m = smoothstep(-0.12, 0.12, COLOR.r + (patches - 0.5) * 0.7 - 0.45 + (ma.a - ga.a) * 0.35);
	float water = smoothstep(0.40, 0.56, COLOR.g * 0.80 + (0.5 - patches) * 1.5 + (0.42 - ma.a) * 0.55);
	vec3 col = mix(grass, mud, m);
	vec4 n = mix(gn, mn, m);
	float soaked = max(rain * 0.8, smoothstep(0.0, 0.5, water));
	ALBEDO = mix(col * mix(1.0, 0.50, soaked), vec3(0.014, 0.013, 0.012), water * 0.9) * COLOR.b;
	vec2 s = (n.rg * 2.0 - 1.0) * (1.0 - water);
	if (rain > 0.0) s += (rings(at.xz * 5.0, TIME * 1.3) + rings(at.xz * 7.3 + 3.7, TIME * 1.7)) * 0.30 * rain * max(water, m * 0.25);
	NORMAL_MAP = vec3(s.x * 0.5 + 0.5, 0.5 - s.y * 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(n.b, 0.34, soaked * m), 0.05, water);
	SPECULAR = 0.5;
	AO = mix(n.a, 1.0, water);
	AO_LIGHT_AFFECT = 0.4;
}
