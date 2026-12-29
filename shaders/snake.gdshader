// Scales, belly plates, sores. See snake.gdshaderinc and scripts/enemies/snake_body.gd.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/snake.gdshaderinc"

uniform float long = 3.0;      // metres from neck to tail
uniform float girth = 0.1;     // at its thickest
uniform vec3 back = vec3(0.048, 0.050, 0.026);
uniform vec3 belly = vec3(0.19, 0.165, 0.095);
uniform float gore = 0.0;      // how much of it is other people
uniform float gain = 1.15;
uniform float flash = 0.0;
uniform float inner = 0.0;
uniform float burn = 0.0;
uniform float shy = 0.45;  // nearer to the eye than this it is not drawn, so that nobody looks out from inside it
uniform vec4 gut = vec4(0.0, 0.1, 0.0, 0.0);  // the swollen part: where, half its length (both as shares), how swollen, how far cut open
uniform vec4 gulp = vec4(-1.0, 0.03, 0.0, 0.0);  // venom on its way up: where, length, how thick
varying float round_;
varying float down;
varying vec3 skin;

void vertex() {
	vec3 mid, along, up, side;
	float r;
	bend(UV.y, mid, along, up, side, r);
	float g = exp(-pow((UV.y - gut.x) / gut.y, 2.0));
	float e = exp(-pow((UV.y - gulp.x) / gulp.y, 2.0));
	vec2 o = VERTEX.xy;  // unit circle, y is the back
	round_ = UV.x * TAU;
	down = smoothstep(-0.25, -0.62, o.y);
	float lump = (s_noise(vec3(o * 1.7, UV.y * long / girth * 0.9)) - 0.5) * gore;
	float k = r * (1.0 + g * gut.z * mix(0.45, 1.0, down) + e * gulp.z + lump * 0.42 + 0.03 * sin(TIME * 1.7 + UV.y * 20.0));
	float slit = smoothstep(0.30, 0.0, abs(o.x)) * step(o.y, 0.0) * smoothstep(1.0, 0.3, abs((UV.y - gut.x) / gut.y)) * gut.w;
	k *= 1.0 - slit * 0.55;
	o.y *= o.y < 0.0 ? 0.82 : 1.0;
	VERTEX = mid + (side * o.x + up * o.y) * k;
	NORMAL = normalize(side * o.x + up * o.y);
	TANGENT = along;
	skin = vec3(o * girth, UV.y * long);
}

void fragment() {
	if (length(VERTEX) < shy * (0.75 + 0.25 * fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))))) discard;
	float size = girth * 0.26;
	vec2 p = vec2(round_ * girth, skin.z) / size;
	p.x = round(TAU * girth / size) / (TAU * girth / size) * p.x;
	// scales in offset rows; broad plates underneath
	vec2 c = vec2(p.x, p.y * 0.72);
	float row = floor(c.y);
	vec2 q = vec2(fract(c.x + 0.5 * mod(row, 2.0)) - 0.5, fract(c.y));
	float scale = clamp(1.0 - length(vec2(q.x * 1.7, (q.y - 0.42) * 1.25)) * 1.15, 0.0, 1.0);
	float plate = fract(skin.z / (girth * 0.52));
	float ridge = smoothstep(0.0, 0.18, plate) * smoothstep(1.0, 0.55, plate);
	float h = mix(sqrt(scale), ridge, down);
	float n = s_noise(skin * 0.9 / girth) * 0.6 + s_noise(skin * 2.7 / girth) * 0.4;
	float fine = s_noise(skin * 14.0 / girth);
	float band = smoothstep(0.52, 0.60, s_noise(vec3(cos(round_), sin(round_) * 0.6, skin.z / girth * 0.45) * 1.3));
	vec3 col = mix(back * mix(1.35, 0.45, band), belly * (0.7 + 0.6 * n), down);
	col *= mix(0.30, 1.15, h) * (0.75 + 0.5 * fine);
	float sore = smoothstep(0.60 - 0.08 * gore, 0.70 - 0.05 * gore, n);
	vec3 meat = mix(vec3(0.022, 0.004, 0.004), vec3(0.070, 0.012, 0.010), fine);
	col = mix(col, meat, sore * 0.9);
	col = mix(col, vec3(0.105, 0.09, 0.068) * (0.4 + 0.7 * fine), gore * smoothstep(0.56, 0.64, s_noise(skin * 1.5 / girth + 9.0)) * (1.0 - sore) * 0.8);  // skin that was never a snake's
	float where = abs((skin.z / long - gut.x) / gut.y);
	float swollen = smoothstep(1.3, 0.2, where) * gut.z;
	float seam = smoothstep(0.10, 0.01, abs(sin(round_ * 0.5 + PI * 0.25))) * smoothstep(1.0, 0.6, where);
	col = mix(col, vec3(0.21, 0.10, 0.075) * (0.5 + 0.7 * n), clamp(swollen * down, 0.0, 1.0) * 0.8);
	col = mix(col, meat * 0.8, gut.w * smoothstep(0.75, 0.2, abs(sin(round_ * 0.5 + PI * 0.25)) * 2.2) * smoothstep(1.0, 0.7, where));
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	float bump = (h * (1.0 - sore) + n * 1.4 * (sore + gore * 0.5) + fine * 0.2) * girth;
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2) * 0.13);
	vec3 glow = vec3(0.0);
	if (burn > 0.001) {
		float b = s_noise(skin * 1.5 / girth) * 0.65 + s_noise(skin * 5.0 / girth) * 0.35;
		if (b < burn) discard;
		glow = vec3(1.0, 0.34, 0.07) * smoothstep(burn + 0.14, burn, b) * 5.0;
		col = mix(col, vec3(0.02), smoothstep(0.0, 0.35, burn + 0.25 - b + burn));
	}
	ALBEDO = col * gain;
	ROUGHNESS = mix(mix(0.34, 0.55, down), 0.18, max(sore, gut.w * seam));
	SPECULAR = 0.55;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float throat = exp(-pow((skin.z / long - gulp.x) / gulp.y, 2.0)) * step(0.001, gulp.z);
	EMISSION = glow + vec3(1.0, 0.75, 0.5) * flash * (0.01 + rim * 0.09) + vec3(1.0, 0.25, 0.06) * inner * (seam * 0.55 + swollen * down * 0.006 * (0.6 + 0.4 * sin(TIME * 5.0))) + vec3(0.32, 0.55, 0.05) * throat * (0.3 + 0.7 * n) * 0.8;
}
