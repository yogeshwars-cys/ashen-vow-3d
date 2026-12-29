shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 deep_color : source_color = vec3(0.045, 0.0, 0.0);
uniform vec3 sheen_color : source_color = vec3(0.22, 0.015, 0.012);

void fragment() {
	vec2 uv = UV * vec2(2.4, 2.4);
	float n = sin(uv.x * 9.0 + TIME * 0.35) * sin(uv.y * 7.0 - TIME * 0.22);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep_color, sheen_color, clamp(n * 0.2 + fres * 0.55, 0.0, 1.0));
	ROUGHNESS = mix(0.42, 0.22, fres);
	METALLIC = 0.0;
	SPECULAR = 0.28;
}
