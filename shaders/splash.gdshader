// Swamp water thrown up by something heavy: a torn crown that rises and falls back, or (flat_) the rings that run from it.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_burley;

uniform float t = 0.0;      // 0 the blow, 1 all is still again
uniform float seed = 0.0;
uniform bool flat_ = false;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float around(float a, float n, float y) { // noise that closes on itself round the crown
	vec2 c = vec2(cos(a), sin(a)) * n;
	return noise(c + vec2(seed * 17.0 + y, seed * 31.0 - y));
}

void vertex() {
	if (!flat_) {
		float h = 1.0 - UV.y, a = UV.x * TAU;
		float jag = 0.55 + 0.55 * around(a, 2.4, 0.0) + 0.35 * around(a, 7.0, 4.0);
		float tall = 1.9 * sin(PI * pow(t, 0.55)) * jag;
		float wide = mix(0.25, 0.95, pow(t, 0.6)) * (1.0 + h * h * 0.8);
		VERTEX = vec3(cos(a) * wide, h * tall - 0.05, sin(a) * wide);
		NORMAL = normalize(vec3(cos(a), 0.35, sin(a)));
	}
}

void fragment() {
	vec3 murk = vec3(0.055, 0.058, 0.032), foam = vec3(0.22, 0.22, 0.165);
	float near = smoothstep(0.7, 2.4, length(VERTEX)); // never a sheet across the eyes
	if (flat_) {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p) + 0.05 * (noise(p * 5.0 + seed * 9.0) - 0.5), edge = pow(t, 0.55);
		float ring = smoothstep(0.045, 0.0, abs(r - edge * 0.90)) + 0.7 * smoothstep(0.035, 0.0, abs(r - edge * 0.66)) + 0.4 * smoothstep(0.03, 0.0, abs(r - edge * 0.44));
		float froth = smoothstep(0.52, 0.74, noise(p * 17.0 + seed * 40.0) * 0.6 + noise(p * 43.0) * 0.4) * smoothstep(edge, edge * 0.2, r);
		ALBEDO = mix(murk, foam, clamp(ring * 0.35 + froth, 0.0, 1.0));
		ALPHA = clamp(ring * 0.45 + froth * 0.4, 0.0, 1.0) * (1.0 - t) * smoothstep(1.0, 0.9, r) * near;
		ROUGHNESS = 0.35;
	} else {
		float h = 1.0 - UV.y, a = UV.x * TAU;
		// strands drawn upward: fine across, long along the rise, breaking into beads
		float n = around(a, 15.0, h * 1.3 - t * 1.5) * 0.42 + around(a, 44.0, h * 2.6 - t * 3.0) * 0.33 + around(a, 30.0, h * 16.0 - t * 9.0) * 0.25;
		float hole = mix(0.05, 0.66, smoothstep(0.0, 1.0, t * 0.62 + h * 0.5));
		float body = smoothstep(hole, hole + 0.16, n);
		if (body < 0.02) discard;
		ALBEDO = mix(murk, foam, clamp(h * 0.75 + (1.0 - body) * 0.5, 0.0, 1.0));
		ALPHA = body * mix(0.95, 0.7, h) * (1.0 - smoothstep(0.65, 1.0, t)) * near;
		ROUGHNESS = 0.3;
		SPECULAR = 0.45;
	}
}
