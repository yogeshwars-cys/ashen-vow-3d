// Skin, wool, leather, steel and hair for the sculpted figures. Pigment and cavity shade come in the vertex colour;
// the fine grain is worked out here in the figure's own space, so it never swims.
shader_type spatial;

uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float weave = 0.0;     // cloth threads
uniform float pores = 0.0;     // skin
uniform float cracks = 0.0;    // leather
uniform float strands = 0.0;   // hair
uniform float wear = 0.0;      // scratches and rust on steel
uniform float fuzz = 0.0;      // light caught by loose fibres
uniform float rings = 0.0;     // chain mail
uniform float bleed = 0.0;     // light under the skin
uniform float wet = 0.0;
uniform float gain = 1.0;
uniform float talk = 0.0;      // 0..1, how far the jaw is down

varying vec3 at;
varying vec3 nrm;
varying float jaw;

float hash(vec3 p) {  // no sine: cards round it differently from one cell to the next, which shows as blocks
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

const mat3 TURN = mat3(vec3(0.0, 0.8, 0.6), vec3(-0.8, 0.36, -0.48), vec3(-0.6, -0.48, 0.64));
float clouds(vec3 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = TURN * p * 2.1 + 3.7;
		a *= 0.5;
	}
	return v / 0.94;
}

float threads(vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 uv = a.x > a.y && a.x > a.z ? p.zy : (a.y > a.z ? p.xz : p.xy);
	uv *= 620.0;
	float warp = sin(uv.x) * sin(uv.y * 0.5 + step(0.0, sin(uv.x * 0.5)) * PI);
	return warp * 0.5 + 0.5;
}

// Height of the nearest link in rows of interlocking rings.
float links(vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 uv = (a.x > a.y && a.x > a.z ? p.zy : (a.y > a.z ? p.xz : p.xy)) * 125.0;
	float h = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 q = uv + vec2(0.5, 0.5) * float(k);
		vec2 c = fract(q) - 0.5;
		float ring = abs(length(c) - 0.36);
		h = max(h, (1.0 - smoothstep(0.05, 0.17, ring)) * (0.65 + 0.35 * sin(atan(c.y, c.x) + float(k) * PI)));
	}
	return h;
}

float grain(vec3 p, vec3 n) {
	float h = 0.0;
	if (weave > 0.0) h += weave * (threads(p, n) * 0.55 + noise(p * 260.0) * 0.7 + noise(p * 70.0) * 0.9);
	if (pores > 0.0) h += pores * (noise(p * 900.0) * 0.6 + noise(p * 380.0) * 0.8);
	if (cracks > 0.0) h += cracks * (abs(noise(p * 150.0) - 0.5) * 2.4 + noise(p * 480.0) * 0.5);
	if (strands > 0.0) h += strands * (noise(p * vec3(1500.0, 90.0, 1500.0)) + noise(p * vec3(700.0, 60.0, 700.0)));
	if (wear > 0.0) h += wear * (noise(p * vec3(90.0, 900.0, 90.0)) * 0.12 + clouds(p * 60.0) * 0.9);
	if (rings > 0.0) h += links(p, n) * 2.6 * rings;
	return h;
}

void vertex() {
	at = VERTEX;
	nrm = NORMAL;
	jaw = COLOR.a;
	VERTEX += vec3(0.0, -0.0062, 0.0018) * talk * COLOR.a;
}

void fragment() {
	float near = smoothstep(4.5, 0.8, length(VERTEX));
	vec3 n = normalize(nrm);
	vec3 col = COLOR.rgb;
	float shade = clamp(dot(col, vec3(0.6)) * 3.0, 0.0, 1.0);
	float h = grain(at, n);
	// bump from the way the grain changes across the screen
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	float hx = dFdx(h), hy = dFdy(h);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (hx * r1 + hy * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * 0.00042 * near);
	float mottled = clouds(at * 40.0);
	if (rings > 0.0) {
		float l = links(at, n);
		col *= mix(0.55, 0.18 + 1.1 * l, near);
	}
	if (weave > 0.0) col *= mix(1.0, 0.72 + 0.5 * h / max(weave * 2.0, 0.01), near * 0.8);
	if (strands > 0.0) col *= 0.45 + 0.75 * noise(at * vec3(1100.0, 70.0, 1100.0));
	if (cracks > 0.0) col *= 0.7 + 0.5 * mottled;
	float m = metal, r = rough;
	if (wear > 0.0) {
		float rust = smoothstep(0.50, 0.74, clouds(at * 24.0));
		col = mix(col, vec3(0.075, 0.040, 0.024) * (0.6 + mottled), rust * wear);
		m *= 1.0 - rust * 0.8 * wear;
		r = mix(r + mottled * 0.16, 0.9, rust * wear);
	}
	r = mix(r, 0.26, wet * smoothstep(0.35, 0.7, mottled));
	ALBEDO = col * gain * mix(1.0, 0.7, wet);
	ROUGHNESS = r;
	METALLIC = m;
	SPECULAR = 0.35;
	RIM = fuzz;
	RIM_TINT = 0.7;
	SSS_STRENGTH = bleed;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
