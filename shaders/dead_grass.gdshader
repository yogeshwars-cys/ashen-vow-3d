shader_type spatial;
render_mode cull_disabled;

void vertex() {
	float h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.2) + 0.5 * sin(TIME * 4.1 + w.x);
	VERTEX.x += s * 0.055 * h * h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.25, 1.0, UV.y);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = COLOR.rgb * 0.5;
}
