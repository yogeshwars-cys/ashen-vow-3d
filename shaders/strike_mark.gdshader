// Where a tendril will land: a thin closing ring on the floor with a low glow inside.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float close = 0.0; // 0 wide, 1 landed

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float at = mix(0.95, 0.42, close);
	float ragged = sin(a * 9.0 + TIME * 3.0) * 0.012 + sin(a * 23.0 - TIME * 5.0) * 0.008;
	float line = smoothstep(0.035, 0.0, abs(r - at + ragged));
	float pool = smoothstep(at, 0.0, r) * 0.22 * (0.4 + close);
	ALBEDO = vec3(1.0, 0.14, 0.05) * (line * 1.3 + pool);
	ALPHA = clamp(line + pool, 0.0, 1.0);
}
