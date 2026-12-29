// The ember in the chest. Shows through the body when `through` is up.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled, cull_back;

uniform float power = 1.0;
varying vec3 lp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { lp = VERTEX; }

void fragment() {
	float rim = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float beat = 0.75 + 0.25 * sin(TIME * 9.0);
	vec2 q = NORMAL.xy * 5.0;
	float a = noise(q + vec2(TIME * 0.9, 0.0)) - noise(q * 1.3 - vec2(0.0, TIME * 0.7));
	float veins = 0.55 + 0.75 * smoothstep(0.16, 0.0, abs(a));
	ALBEDO = mix(vec3(1.0, 0.25, 0.05), vec3(1.0, 0.62, 0.22), rim * rim) * (rim * 0.95 * veins + 0.12) * beat * power;
	ALPHA = smoothstep(0.05, 0.9, rim) * clamp(power, 0.0, 1.0);
}
