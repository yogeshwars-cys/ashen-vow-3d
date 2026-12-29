// Fresh cut rim: gold-white for about a second, then ember, then dark.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float cut_time = 0.0;

void fragment() {
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float r = length(q);
	float rim = smoothstep(0.74, 0.98, r);
	rim *= 1.0 - smoothstep(1.02, 1.28, r);
	float age = max(TIME - cut_time, 0.0);
	float hot = 1.0 - smoothstep(0.55, 1.15, age);
	float ember = smoothstep(0.4, 1.05, age) * (1.0 - smoothstep(1.7, 3.3, age));
	vec3 gold = vec3(1.0, 0.965, 0.863);
	vec3 ember_c = vec3(1.0, 0.42, 0.06);
	vec3 col = gold * hot * 3.4 + ember_c * ember * 1.7;
	float a = rim * clamp(hot + ember * 0.85, 0.0, 1.0);
	if (a < 0.015) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
