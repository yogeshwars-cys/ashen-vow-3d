shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 tint : source_color = vec3(0.95, 0.72, 0.38);
uniform float density = 0.45;
uniform float use_noise = 0.0;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	float along = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.35, UV.y);
	float n = noise(wpos.xz * 0.35 + vec2(TIME * 0.03, TIME * 0.015));
	n += 0.35 * noise(wpos.xz * 0.9 - vec2(TIME * 0.05, 0.2));
	if (use_noise > 0.5) {
		n = texture(noise_tex, wpos.xz * 0.08 + vec2(TIME * 0.02, TIME * 0.01)).r;
	}
	float dust = mix(0.55, 1.0, n);
	ALBEDO = tint * density * across * along * dust;
	ALPHA = across * along;
}
