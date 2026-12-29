// A rope of poison in the air: thick, bubbling, sick yellow green.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec3 p;

void vertex() {
	float n = textureLod(cloud, VERTEX.xy * 1.6 + TIME * 0.7, 1.0).r - 0.5;
	VERTEX += NORMAL * n * 0.5 * length(VERTEX);
	VERTEX.z += max(VERTEX.z, 0.0) * 2.4;  // it trails
	VERTEX.xy *= 1.0 - 0.6 * smoothstep(0.0, 0.8, VERTEX.z);
	p = VERTEX;
}

void fragment() {
	float n = texture(cloud, p.xy * 2.0 + p.zz - TIME * 0.5).r;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6);
	ALBEDO = mix(vec3(0.06, 0.09, 0.008), vec3(0.34, 0.38, 0.05), n);
	EMISSION = vec3(0.35, 0.52, 0.05) * (rim * 0.9 + smoothstep(0.55, 0.75, n) * 0.6);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
