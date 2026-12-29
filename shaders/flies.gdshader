// A swarm over the dead: each fly finds its own way from its number. Only near ones are drawn. INSTANCE_CUSTOM: r seed, g size of the swarm.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float d = distance(o, CAMERA_POSITION_WORLD);
	if (d > 34.0) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float k = floor(float(VERTEX_ID) / 4.0) + INSTANCE_CUSTOM.r * 100.0;
		vec3 r = fract(sin(vec3(k * 12.99, k * 78.23, k * 37.7)) * 43758.5);
		float t = TIME * (1.6 + 2.2 * r.x) + r.y * 60.0;
		vec3 p = vec3(sin(t * 1.3 + r.z * 9.0) + 0.5 * sin(t * 3.1), 0.55 * sin(t * 1.9 + r.x * 7.0) + 0.3 * sin(t * 4.7), cos(t * 1.1 + r.y * 5.0) + 0.5 * cos(t * 2.7)) * (0.35 + 0.5 * r.z) * INSTANCE_CUSTOM.g;
		p += o + vec3(0.0, 0.75 * INSTANCE_CUSTOM.g, 0.0);
		POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0) + vec4(VERTEX.xy * 0.011 * (0.7 + 0.6 * abs(sin(t * 40.0))), 0.0, 0.0));
	}
}

void fragment() { ALBEDO = vec3(0.008, 0.008, 0.010); }
