// Reading the baked materials: _a holds colour and height, _n holds slope x, slope y, roughness, shade.
vec3 slope_of(vec4 n) {
	vec2 s = n.rg * 2.0 - 1.0;
	return vec3(s, sqrt(max(1.0 - dot(s, s), 0.05)));
}

// Seen from three sides. `tile` in metres, `w` the weights, `n` the surface's own direction; all in one space.
// `px`, `py`: how p changes from pixel to pixel, taken by the caller outside any branch.
void three_ways_at(sampler2D ta, sampler2D tn, vec3 p, vec3 px, vec3 py, float tile, vec3 n, vec3 w, bool lying, out vec4 a, out vec4 m, out vec3 bent) {
	vec2 ux = lying ? vec2(p.y, p.z) / tile : vec2(p.z, -p.y) / tile;
	vec2 uy = p.xz / tile;
	vec2 uz = lying ? vec2(p.y, p.x) / tile : vec2(p.x, -p.y) / tile;
	vec4 gx = (lying ? vec4(px.yz, py.yz) : vec4(px.z, -px.y, py.z, -py.y)) / tile;
	vec4 gy = vec4(px.xz, py.xz) / tile;
	vec4 gz = (lying ? vec4(px.yx, py.yx) : vec4(px.x, -px.y, py.x, -py.y)) / tile;
	vec4 ax = vec4(0.0), ay = vec4(0.0), az = vec4(0.0);
	vec4 nx = vec4(0.5), ny = vec4(0.5), nz = vec4(0.5);
	w = max(w - 0.07, 0.0);  // a side that hardly shows is not read at all
	if (w.x > 0.0) { ax = textureGrad(ta, ux, gx.xy, gx.zw); nx = textureGrad(tn, ux, gx.xy, gx.zw); }
	if (w.y > 0.0) { ay = textureGrad(ta, uy, gy.xy, gy.zw); ny = textureGrad(tn, uy, gy.xy, gy.zw); }
	if (w.z > 0.0) { az = textureGrad(ta, uz, gz.xy, gz.zw); nz = textureGrad(tn, uz, gz.xy, gz.zw); }
	w *= vec3(ax.a, ay.a, az.a) + 0.35;
	w /= w.x + w.y + w.z;
	a = ax * w.x + ay * w.y + az * w.z;
	m = nx * w.x + ny * w.y + nz * w.z;
	vec3 sx = slope_of(nx), sy = slope_of(ny), sz = slope_of(nz);
	vec3 bx = lying ? vec3(0.0, sx.x, -sx.y) : vec3(0.0, sx.y, sx.x);
	vec3 bz = lying ? vec3(-sz.y, sz.x, 0.0) : vec3(sz.x, sz.y, 0.0);
	bent = normalize(n + bx * w.x + vec3(sy.x, 0.0, -sy.y) * w.y + bz * w.z);
}

void three_ways(sampler2D ta, sampler2D tn, vec3 p, float tile, vec3 n, vec3 w, bool lying, out vec4 a, out vec4 m, out vec3 bent) {
	three_ways_at(ta, tn, p, dFdx(p), dFdy(p), tile, n, w, lying, a, m, bent);
}

vec3 sides_of(vec3 n, float sharp) {
	vec3 w = pow(abs(n), vec3(sharp));
	return w / (w.x + w.y + w.z);
}
