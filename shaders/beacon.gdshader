// The red light that stands over an uncut ward. Seen from every hill; gone when one stands in it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float strength = 1.0;
uniform vec3 tint = vec3(1.0, 0.13, 0.05);
varying float dist;
varying vec2 at;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - o;
	dist = length(way.xz);
	vec3 r = normalize(vec3(way.z, 0.0, -way.x) + 1e-5);
	float wide = 1.1 + dist * 0.0045;  // keeps a few points of width however far
	at = vec2(VERTEX.x * 2.0, VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + r * VERTEX.x * 2.0 * wide + vec3(0.0, VERTEX.y * 320.0, 0.0), 1.0)).xyz;
}

void fragment() {
	float core = pow(max(1.0 - abs(at.x), 0.0), 2.2);
	float drift = 0.8 + 0.2 * sin(at.y * 40.0 - TIME * 1.3);
	float a = core * pow(1.0 - at.y, 1.4) * drift * smoothstep(5.0, 60.0, dist) * mix(0.75, 0.38, smoothstep(300.0, 2200.0, dist));
	ALBEDO = tint * a * strength;
}
