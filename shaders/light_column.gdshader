// The Light itself: a burning pillar that can be cut. Each cut is a plane whose dark gap widens.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 cuts[3];
uniform float gaps[3];
uniform float power = 1.0;
uniform float hunger = 0.0;
varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float a = atan(VERTEX.z, VERTEX.x);
	float w = noise(vec2(a * 2.0, VERTEX.y * 0.7 - TIME * 2.0)) - 0.5;
	VERTEX.xz *= 1.0 + w * (0.10 + hunger * 0.35);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	float core = pow(face, 1.5);
	float a = UV.x * 24.0;
	float flow = noise(vec2(a, wp.y * 0.55 - TIME * 1.7)) * 0.6 + noise(vec2(a * 2.7, wp.y * 1.6 - TIME * 3.4)) * 0.4;
	float light = core * (0.45 + flow * 0.9);
	float keep = 1.0;
	float rim = 0.0;
	for (int i = 0; i < 3; i++) {
		if (gaps[i] > 0.0) {
			float d = abs(dot(cuts[i].xyz, wp) - cuts[i].w) + (noise(wp.xy * 9.0 + float(i)) - 0.5) * 0.12 * gaps[i];
			keep *= smoothstep(gaps[i] * 0.85, gaps[i], d);
			rim += smoothstep(gaps[i] + 0.10, gaps[i], d) * step(gaps[i] * 0.85, d);
		}
	}
	vec3 gold = mix(vec3(1.0, 0.36, 0.07), vec3(1.0, 0.66, 0.32), light);
	gold = mix(gold, vec3(1.0, 0.16, 0.05), hunger * 0.7);
	ALBEDO = gold * (light * 0.85 * keep + rim * 1.8 * core) * power;
	ALPHA = clamp(core * keep + rim * core, 0.0, 1.0);
}
