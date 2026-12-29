// Dead skin, scales and wet flesh for the sculpted dead. Pigment and cavity shade come in the vertex colour; the fine grain,
// the wet shine and the burn are worked out here in the body's own space. Same switches as enemy_skin.gdshader.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 tint = vec3(1.0);
uniform float gain = 1.15;
uniform float wet = 0.55;
uniform float grain_size = 1.0;
uniform float burn : hint_range(0.0, 1.2) = 0.0;
uniform float flash = 0.0;
uniform float inner = 0.0;
uniform float venom = 0.0;   // poison rising in the throat
varying vec3 lp;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { lp = VERTEX; }

void fragment() {
	vec3 col = COLOR.rgb * gain * tint;
	vec3 p = lp * grain_size + 20.0;
	float broad = noise(p * 14.0) * 0.6 + noise(p * 37.0) * 0.4;
	float fine = noise(p * 130.0) * 0.6 + noise(p * 310.0) * 0.4;
	float near = smoothstep(9.0, 1.5, length(VERTEX));
	float h = broad * 0.9 + fine * 0.5;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * 0.0035 / grain_size * near);
	col *= mix(1.0, 0.62 + 0.75 * broad, 0.7) * mix(1.0, 0.75 + 0.5 * fine, near);
	float red = smoothstep(0.02, 0.10, col.r - max(col.g, col.b) * 1.5);
	float damp = max(red, wet * smoothstep(0.42, 0.68, broad));
	ROUGHNESS = mix(0.82, 0.24, damp);
	SPECULAR = mix(0.3, 0.6, damp);
	vec3 glow = vec3(0.0);
	if (burn > 0.001) {
		float n = noise(lp * grain_size * 9.0) * 0.65 + noise(lp * grain_size * 26.0) * 0.35;
		if (n < burn) discard;
		glow = vec3(1.0, 0.34, 0.07) * smoothstep(burn + 0.14, burn, n) * 6.0;
		col = mix(col, vec3(0.02), smoothstep(0.0, 0.35, burn + 0.25 - n + burn));
	}
	ALBEDO = FRONT_FACING ? col : vec3(0.10, 0.012, 0.010);
	SSS_STRENGTH = 0.25;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = glow + vec3(1.0, 0.75, 0.5) * flash * (0.25 + rim) + vec3(1.0, 0.3, 0.08) * inner * rim + vec3(0.35, 0.75, 0.08) * venom * red * 1.4;
}
