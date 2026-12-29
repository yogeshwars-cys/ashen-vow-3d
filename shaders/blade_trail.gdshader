// Ribbon behind the blade. UV.x runs along the blade, UV.y is age.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(0.92, 0.86, 0.76);
uniform float strength = 0.5;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.9 + POSITION.z * 0.08;
}

void fragment() {
	float age = clamp(UV.y, 0.0, 1.0);
	float edge = smoothstep(0.0, 0.75, UV.x) * (1.0 - smoothstep(0.985, 1.0, UV.x));
	float tip = smoothstep(0.86, 0.985, UV.x) * (1.0 - smoothstep(0.99, 1.0, UV.x));
	float a = (edge * 0.35 + tip * 1.3) * pow(1.0 - age, 1.8);
	ALBEDO = color * strength;
	ALPHA = clamp(a, 0.0, 1.0);
}
