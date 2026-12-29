// Wet rope of sinew and gold wire.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float heat = 0.0;
uniform float wither = 0.0;

void fragment() {
	float lumps = sin(UV.x * 12.566 + UV.y * 60.0) * 0.5 + sin(UV.x * 31.4 - UV.y * 150.0 + sin(UV.y * 47.0) * 2.0) * 0.3 + sin(UV.x * 62.8 + UV.y * 410.0) * 0.2;
	float twist = clamp(lumps, -1.0, 1.0);
	float wire = smoothstep(0.985, 0.998, sin(UV.x * 6.283 - UV.y * 55.0));
	vec3 meat = mix(vec3(0.055, 0.008, 0.008), vec3(0.34, 0.075, 0.055), pow(twist * 0.5 + 0.5, 1.6));
	ALBEDO = mix(mix(meat, vec3(0.06), wither), vec3(0.85, 0.62, 0.28), wire * (1.0 - wither));
	ROUGHNESS = mix(0.24, 0.9, wither);
	METALLIC = wire * 0.9;
	NORMAL_MAP = normalize(vec3(cos(UV.x * 31.4 - UV.y * 150.0), cos(UV.x * 12.566 + UV.y * 60.0), 1.6)) * 0.5 + 0.5;
	EMISSION = vec3(1.0, 0.22, 0.05) * heat * (0.3 + 0.7 * wire);
}
