// Arms, legs and heads that stick out of the serpent and go on moving. INSTANCE_CUSTOM: r along it, g round it, b seed, a size.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/snake.gdshaderinc"
uniform float grow = 1.0;    // 0 lying about the swamp, 1 part of it
uniform vec3 pool = vec3(0.0);  // the middle of the water, from the same origin as the spine
uniform float flash = 0.0;
uniform float burn = 0.0;
varying vec3 own;

void vertex() {
	vec3 mid, along, up, side;
	float r;
	bend(INSTANCE_CUSTOM.r, mid, along, up, side, r);
	float s = INSTANCE_CUSTOM.b, a = INSTANCE_CUSTOM.g;
	vec3 out_ = normalize(side * sin(a) + up * cos(a));
	vec3 lean = normalize(out_ + along * (0.5 * sin(s * 31.0) + 0.35 * sin(TIME * (1.1 + s) + s * 40.0)) + cross(out_, along) * 0.45 * sin(TIME * (0.8 + s * 0.7) + s * 90.0));
	vec3 x = normalize(cross(lean, along + 0.01)), z = cross(x, lean);
	own = VERTEX;
	vec3 v = VERTEX * INSTANCE_CUSTOM.a;
	vec3 here = mid + out_ * r * 0.80 + x * v.x - lean * (v.y - 0.26 * INSTANCE_CUSTOM.a) + z * v.z;  // limbs hang down their own y
	float g = clamp(grow * 1.7 - s * 0.7, 0.0, 1.0);
	g = g * g * (3.0 - 2.0 * g);
	float w = s * TAU * 7.0;
	vec3 there = pool + vec3(cos(w), 0.0, sin(w)) * (13.0 + 12.0 * fract(s * 13.0)) + v.xzy;
	VERTEX = mix(there, here, g) + vec3(0.0, sin(g * PI) * 3.0, 0.0);
	NORMAL = normalize(x * NORMAL.x - lean * NORMAL.y + z * NORMAL.z);
	if (grow <= 0.0) VERTEX = vec3(0.0);
}

void fragment() {
	if (length(VERTEX) < 1.0) discard;
	float n = s_noise(own * 21.0) * 0.6 + s_noise(own * 60.0) * 0.4;
	if (burn > 0.0 && n < burn) discard;
	ALBEDO = mix(COLOR.rgb * (0.4 + n) * 0.85, vec3(0.07, 0.010, 0.008), smoothstep(0.55, 0.72, n + 0.2 * own.y));
	ROUGHNESS = mix(0.75, 0.25, smoothstep(0.4, 0.7, n));
	EMISSION = vec3(1.0, 0.75, 0.5) * flash * 0.03;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
