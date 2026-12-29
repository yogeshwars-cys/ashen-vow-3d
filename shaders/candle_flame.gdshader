shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, shadows_disabled, depth_draw_never;

uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.82);
uniform vec3 mid_color : source_color = vec3(1.0, 0.55, 0.16);
uniform vec3 outer_color : source_color = vec3(0.45, 0.06, 0.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float flick = sin(TIME * 17.0 + UV.y * 8.0) * 0.07;
	p.x += flick * UV.y;
	p.x *= 1.35;
	float rise = clamp(p.y * 0.5 + 0.5, 0.0, 1.0);
	float width = mix(0.55, 0.12, rise);
	float body = smoothstep(width, width * 0.25, abs(p.x)) * smoothstep(1.05, 0.15, p.y) * smoothstep(-0.85, -0.2, p.y);
	float hot = smoothstep(0.42, 0.0, length((p - vec2(0.0, -0.35)) * vec2(2.4, 1.5)));
	vec3 col = mix(outer_color, mid_color, clamp(body * 1.4, 0.0, 1.0));
	col = mix(col, core_color, hot);
	ALBEDO = col * 3.2;
	ALPHA = body;
}
