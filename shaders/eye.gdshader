// An eyeball looking down its own -Z.
shader_type spatial;

uniform vec3 iris : source_color = vec3(0.17, 0.19, 0.19);
varying vec3 at;

float hash(float n) { return fract(sin(n * 91.7) * 43758.5453); }

void vertex() { at = normalize(VERTEX); }

void fragment() {
	float r = acos(clamp(-at.z, -1.0, 1.0));
	float a = atan(at.y, at.x);
	float ray = 0.75 + 0.35 * mix(hash(floor(a * 14.0)), hash(floor(a * 14.0) + 1.0), fract(a * 14.0));
	vec3 white = mix(vec3(0.40, 0.355, 0.32), vec3(0.42, 0.20, 0.15), smoothstep(0.5, 1.2, r));
	vec3 col = mix(iris * ray, iris * 0.25, smoothstep(0.34, 0.43, r));
	col = mix(vec3(0.006), col, smoothstep(0.17, 0.20, r));
	col = mix(col, white, smoothstep(0.41, 0.45, r));
	ALBEDO = col * (0.55 + 0.45 * smoothstep(0.9, -0.5, at.y));
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
}
