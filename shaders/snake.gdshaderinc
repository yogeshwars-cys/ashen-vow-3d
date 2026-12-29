// A body bent along a spine that the script lays out: the mesh itself is a straight tube, u round it, v from neck to tail.
uniform vec4 spine[48];  // place, and how thick there
uniform vec4 ups[48];    // which way its back faces
uniform float bones = 24.0;

// A point beside the spine: `off` is across and up from it.
void bend(float t, out vec3 mid, out vec3 along, out vec3 up, out vec3 side, out float r) {
	float f = clamp(t, 0.0, 0.9999) * (bones - 1.0);
	int i = int(f), last = int(bones) - 1;
	float k = f - float(i);
	vec4 a = spine[max(i - 1, 0)], b = spine[i], c = spine[i + 1], d = spine[min(i + 2, last)];
	vec4 p = 0.5 * (2.0 * b + (c - a) * k + (2.0 * a - 5.0 * b + 4.0 * c - d) * k * k + (3.0 * b - a - 3.0 * c + d) * k * k * k);
	mid = p.xyz;
	r = max(p.w, 0.0);
	along = normalize((c.xyz - a.xyz) * (1.0 - k) + (d.xyz - b.xyz) * k + 1e-5);
	up = mix(ups[i].xyz, ups[i + 1].xyz, k);
	up = normalize(up - along * dot(up, along) + 1e-5);
	side = cross(up, along);
}

float s_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float s_noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(s_hash(i), s_hash(i + vec3(1, 0, 0)), f.x), mix(s_hash(i + vec3(0, 1, 0)), s_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(s_hash(i + vec3(0, 0, 1)), s_hash(i + vec3(1, 0, 1)), f.x), mix(s_hash(i + vec3(0, 1, 1)), s_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
