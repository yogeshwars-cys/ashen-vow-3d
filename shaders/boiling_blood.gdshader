// Blood that eats the floor: a ragged dark pool, a hot rim, veins that crawl while it lives.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float life = 1.0;
uniform vec3 body = vec3(0.10, 0.004, 0.004);
uniform vec3 hot = vec3(1.0, 0.11, 0.02);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float edge = 0.78 + 0.22 * noise(p * 3.0 + 7.0) - 0.12 * noise(p * 9.0);
	float r = length(p);
	float inside = smoothstep(edge, edge - 0.07, r);
	float crawl = noise(p * 5.0 + vec2(TIME * 0.7, -TIME * 0.5)) - noise(p * 6.0 - vec2(TIME * 0.4, TIME * 0.6));
	float vein = smoothstep(0.09, 0.0, abs(crawl));
	float rim = smoothstep(edge - 0.24, edge - 0.03, r) * inside;
	ALBEDO = body;
	ROUGHNESS = 0.12;
	EMISSION = hot * (vein * 0.55 + rim * 0.65) * life;
	ALPHA = inside * clamp(life * 1.4, 0.0, 1.0) * 0.95;
}
